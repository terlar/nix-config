{ lib, ... }:

let
  actions = {
    checkout = "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1"; # v7
    install-nix = "cachix/install-nix-action@382a9ed9481c7c1f94f68b72ef105b3417c73877"; # v32
    cachix = "cachix/cachix-action@38b082610b782e7e93e209c35fd730d399dee866"; # v17
    cache = "actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9"; # v6.1.0
    create-github-app-token = "actions/create-github-app-token@f418cff399f7aef4c2f0ad47e25ca7a6abbdd6fc"; # v3
  };

  # Composite action inputs cannot read secrets, so the caller passes the token.
  nixSetup =
    {
      skipPush ? false,
      nixCache ? true,
      githubToken ? null,
    }:
    {
      block = "nix-setup";
      inputs = {
        authToken = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
      }
      // lib.optionalAttrs skipPush { inherit skipPush; }
      // lib.optionalAttrs (!nixCache) { nixCache = false; }
      // lib.optionalAttrs (githubToken != null) { inherit githubToken; };
    };

  # Every build depends on the flake itself.
  flakePaths = [
    "flake.nix"
    "flake.lock"
  ];

  # One workflow per build target, filtered by native GitHub path triggers.
  buildPipeline =
    {
      workflowName,
      job,
      jobName,
      paths,
      installable,
      skipPush ? false,
      env ? { },
      setupSteps ? [ ],
    }:
    {
      github-actions = {
        settings.name = workflowName;
        pathTriggers.extraPaths = paths;
      };

      jobs.${job} = {
        github-actions.name = jobName;
        branches.default.triggers = {
          onPush = true;
          onMergeRequest = true;
        };
        steps = setupSteps ++ [
          (nixSetup { inherit skipPush; })
          {
            block = "nix-build";
            inputs = {
              inherit installable;
              store = "https://terlar.cachix.org";
            };
          }
        ];
        inherit env;
      };
    };
in
{
  first-ci-kit = {
    # Tools CI jobs get on PATH (`profile`) from a prebuilt store path.
    profiles = {
      pre-commit.packages = ps: [ ps.pre-commit-ci ];
      # Post-upgrade tasks run as children of renovate, so their tools live here too.
      renovate.packages = ps: [
        ps.pre-commit-ci
        ps.update-nix-installer
        ps.renovate
        ps.nix-update
      ];
    };
    profileRegistry.file = "dev/profile-registry.json";
    profileCache = {
      url = "https://terlar.cachix.org";
      # Builds uncached profiles; the cachix action pushes them.
      warmup = {
        enable = true;
        uploadFlakeInputs = true;
        uploadCommand = "cachix push terlar";
        flakeInputsDirs = [
          "."
          "./dev"
        ];
        pipeline = "profiles";
        jobName = "cache-profiles";
        job = {
          github-actions.name = "Cache CI profiles";
          branches.default.triggers = {
            onPush = true;
            onMergeRequest = true;
          };
          steps = [ (nixSetup { }) ];
        };
      };
    };

    pipelineDefaults.github-actions = {
      defaultRunsOn = "ubuntu-latest";
      pathTriggers.enable = true;
      checkoutAction = actions.checkout;
      stepBlocks.mode = "native";
      settings.concurrency = {
        group = "\${{ github.workflow }}-\${{ github.event.pull_request.number || github.ref }}";
        cancel-in-progress = true;
      };
    };

    stepBlocks = {
      nix-setup = {
        description = "Install Nix and configure the cachix cache";
        inputs = {
          authToken.description = "Cachix auth token";
          skipPush = {
            description = "Do not push to the cache";
            default = false;
          };
          nixCache = {
            description = "Cache Nix fetches and evaluations (~/.cache/nix)";
            default = true;
          };
          githubToken = {
            description = "GitHub token for Nix fetches";
            default = "";
          };
        };
        steps =
          { inputs }:
          [
            {
              github-actions = {
                name = "Install Nix";
                uses = actions.install-nix;
                "with" = {
                  install_url = "https://releases.nixos.org/nix/nix-2.33.0/install";
                  install_sha256 = "46d1cf69bf3ee7db6d7960af2ce819c129c9d628d3cb2488928609b3e8556eed";
                  github_access_token = inputs.githubToken;
                  extra_nix_config = ''
                    accept-flake-config = true
                    max-jobs = auto
                    http-connections = 128
                    max-substitution-jobs = 64
                    download-buffer-size = 524288000
                  '';
                };
              };
            }
            {
              github-actions = {
                name = "Nix cache (cachix)";
                uses = actions.cachix;
                "with" = {
                  useDaemon = true;
                  name = "terlar";
                  inherit (inputs) authToken skipPush;
                };
              };
            }
            {
              github-actions = {
                name = "Cache Nix fetches and evaluations";
                # Native mode passes inputs as expressions, so gate at runtime.
                "if" = "inputs.nixCache == 'true'";
                uses = actions.cache;
                "with" = {
                  path = "~/.cache/nix";
                  key = "nix-\${{ runner.os }}-\${{ hashFiles('flake.lock', 'dev/flake.lock') }}";
                  restore-keys = "nix-\${{ runner.os }}-";
                };
              };
            }
          ];
      };

      nix-build = {
        description = "Build a Nix installable unless already cached";
        inputs = {
          installable.description = "Flake installable to build";
          store.description = "Store to check for cached output";
        };
        steps =
          { inputs }:
          [
            {
              name = "Build ${inputs.installable}";
              run = ''
                out=$(nix eval --raw ${inputs.installable})
                if nix path-info --option narinfo-cache-negative-ttl 0 --store ${inputs.store} "$out" >/dev/null 2>&1; then
                  echo "cached: $out"
                  exit 0
                fi
                nix build --print-build-logs ${inputs.installable}
              '';
            }
          ];
      };

      nix-eval-outputs = {
        description = "Eval selected flake outputs without building";
        inputs.skipPackages = {
          description = "Space-separated package names to skip";
          default = "";
        };
        steps =
          { inputs }:
          [
            {
              name = "Eval flake outputs";
              run = ''
                system=$(nix eval --impure --raw --expr builtins.currentSystem)
                skip_packages="${inputs.skipPackages}"

                skip_package() {
                  local name=$1 p
                  for p in $skip_packages; do
                    [ "$p" = "$name" ] && return 0
                  done
                  return 1
                }

                eval_optional() {
                  local attr=$1 out err
                  err=$(mktemp)
                  if out=$(nix eval --raw ".#''${attr}.drvPath" 2>"$err"); then
                    echo "eval: $attr -> $out"
                    rm -f "$err"
                  else
                    if grep -q "does not provide attribute\|attribute .* missing" "$err"; then
                      rm -f "$err"
                      return 0
                    fi
                    echo "eval failed: $attr" >&2
                    cat "$err" >&2
                    rm -f "$err"
                    return 1
                  fi
                }

                eval_required() {
                  local attr=$1 out
                  out=$(nix eval --raw ".#''${attr}.drvPath")
                  echo "eval: $attr -> $out"
                }

                eval_optional "formatter.$system"
                eval_optional "devShells.$system.default"

                names=$(nix eval --raw ".#packages.$system" --apply 'ps: builtins.concatStringsSep "\n" (builtins.attrNames ps)')
                while IFS= read -r name; do
                  [ -n "$name" ] || continue
                  if skip_package "$name"; then
                    echo "skip: packages.$system.$name"
                    continue
                  fi
                  eval_required "packages.$system.$name"
                done <<< "$names"
              '';
            }
          ];
      };
    };

    pipelines = {
      # Pull requests only: lint and flake check.
      "pull-request" = {
        github-actions.settings.name = "Pull Request";

        jobs = {
          pre-commit = {
            steps = [ (nixSetup { }) ];
            profile = "pre-commit";
            github-actions.name = "Pre-commit";
            github-actions.env.GITHUB_EVENT_BEFORE = "\${{ github.event.before }}";
            branches.default.triggers.onMergeRequest = true;
            commands = [ "pre-commit-ci" ];
          };

          check = {
            github-actions.name = "Check";
            branches.default.triggers.onMergeRequest = true;
            steps = [
              (nixSetup { })
              {
                block = "nix-eval-outputs";
                inputs.skipPackages = "home-terje yubikeyInstallerImage";
              }
            ];
          };
        };
      };

      profiles.github-actions = {
        settings.name = "CI profiles";
        pathTriggers.extraPaths = [
          "dev/profile-registry.json"
          "flake.lock"
          "dev/flake.lock"
        ];
      };

      renovate = {
        github-actions = {
          settings = {
            name = "Renovate";
            on = {
              schedule = [ { cron = "0 5 * * *"; } ];
              workflow_dispatch = { };
            };
            concurrency = lib.mkForce {
              group = "renovate";
              cancel-in-progress = false;
            };
            permissions.contents = "read";
          };
          autoTriggers.pullRequest.enable = false;
          pathTriggers.extraPaths = [
            ".github/renovate.json5"
            ".github/renovate-global.js"
          ];
        };

        jobs.renovate = {
          github-actions = {
            name = "Renovate";
            timeout-minutes = 30;
            env = {
              RENOVATE_CONFIG_FILE = ".github/renovate-global.js";
              LOG_LEVEL = "\${{ vars.RENOVATE_LOG_LEVEL || 'info' }}";
            };
          };
          branches.default.triggers.onPush = true;
          steps = lib.mkMerge [
            [
              {
                github-actions = {
                  name = "Create GitHub App token";
                  uses = actions.create-github-app-token;
                  id = "app-token";
                  "with" = {
                    client-id = "\${{ vars.RENOVATE_APP_CLIENT_ID }}";
                    private-key = "\${{ secrets.RENOVATE_APP_PRIVATE_KEY }}";
                  };
                };
              }
              (nixSetup {
                skipPush = true;
                githubToken = "\${{ steps.app-token.outputs.token }}";
              })
            ]
            # After profile-enter; step outputs are only usable in step-level env.
            (lib.mkAfter [
              {
                github-actions = {
                  run = "renovate";
                  env.RENOVATE_TOKEN = "\${{ steps.app-token.outputs.token }}";
                };
              }
            ])
          ];
          profile = "renovate";
        };
      };

      home = buildPipeline {
        workflowName = "Home configuration";
        job = "build-home-configuration";
        jobName = "Build home configuration";
        paths = flakePaths ++ [
          "configurations/home/**"
          "modules/home/**"
        ];
        installable = ".#homeConfigurations.terje.activationPackage";
      };

      nixos = buildPipeline {
        workflowName = "NixOS configuration";
        job = "build-nixos-configuration";
        jobName = "Build NixOS configuration";
        paths = flakePaths ++ [
          "configurations/nixos/**"
          "modules/nixos/**"
          "modules/home/**"
        ];
        installable = ".#nixosConfigurations.kong.config.system.build.toplevel";
      };

      iso = buildPipeline {
        workflowName = "ISO";
        job = "build-iso";
        jobName = "Build ISO";
        paths = flakePaths ++ [
          "configurations/nixos/installer-yubikey/**"
          "packages/drduh-gpg-conf/**"
          "packages/drduh-yubikey-guide/**"
        ];
        skipPush = true;
        env.GC_DONT_GC = "1";
        installable = ".#nixosConfigurations.installer-yubikey.config.system.build.isoImage";
      };
    };
  };
}
