{ lib, ... }:

let
  actions = {
    checkout = "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1"; # v7
    install-nix = "cachix/install-nix-action@382a9ed9481c7c1f94f68b72ef105b3417c73877"; # v32
    cachix = "cachix/cachix-action@38b082610b782e7e93e209c35fd730d399dee866"; # v17
    cache = "actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9"; # v6.1.0
    free-disk-space = "jlumbroso/free-disk-space@ceedf095f4ec1a097402bc6bd80831f2e1a6fde6"; # v2.0.0
  };

  # Composite action inputs cannot read secrets, so the caller passes the token.
  nixSetup =
    {
      skipPush ? false,
      nixCache ? true,
    }:
    {
      block = "nix-setup";
      inputs = {
        authToken = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
      }
      // lib.optionalAttrs skipPush { inherit skipPush; }
      // lib.optionalAttrs (!nixCache) { nixCache = false; };
    };

  enterProfile = name: {
    github-actions = {
      name = "Enter profile ${name}";
      run = "dev/scripts/enter-profile.sh ${name}";
    };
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
      commands,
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
        steps = setupSteps ++ [ (nixSetup { inherit skipPush; }) ];
        inherit commands env;
      };
    };
in
{
  first-ci-kit = {
    pipelineDefaults.github-actions = {
      defaultRunsOn = "ubuntu-latest";
      checkoutAction = actions.checkout;
      stepBlocks.mode = "native";
      settings.concurrency = {
        group = "\${{ github.workflow }}-\${{ github.event.pull_request.number || github.ref }}";
        cancel-in-progress = true;
      };
    };

    stepBlocks.nix-setup = {
      description = "Install Nix and configure the cachix cache";
      inputs = {
        authToken.description = "Cachix auth token";
        skipPush = {
          description = "Do not push to the cache";
          default = false;
        };
        nixCache = {
          description = "Restore and save ~/.cache/nix";
          default = true;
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
                extra_nix_config = "accept-flake-config = true";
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
        ]
        ++ lib.optionals (inputs.nixCache == true || inputs.nixCache == "true") [
          {
            github-actions = {
              name = "Restore Nix cache";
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

    pipelines = {
      # Pull requests only: lint and flake check.
      "pull-request" = {
        github-actions.settings.name = "Pull Request";

        jobSets.nix = {
          tags = [ "nix" ];
          jobDefaults.steps = [ (nixSetup { nixCache = false; }) ];
        };

        jobs = {
          pre-commit = {
            steps = [
              (nixSetup { nixCache = false; })
              (enterProfile "pre-commit")
            ];
            github-actions.name = "Pre-commit";
            github-actions.env.GITHUB_EVENT_BEFORE = "\${{ github.event.before }}";
            branches.default.triggers.onMergeRequest = true;
            commands = [ "pre-commit-ci" ];
          };

          check = {
            tags = [ "nix" ];
            github-actions.name = "Check";
            branches.default.triggers.onMergeRequest = true;
            commands = [ "nix flake check" ];
          };
        };
      };

      flake-inputs = buildPipeline {
        workflowName = "Archive flake inputs";
        job = "archive-flake-inputs";
        jobName = "Archive flake inputs";
        paths = [
          "flake.lock"
          "dev/flake.lock"
        ];
        commands = [
          "nix flake archive --json . && nix flake archive --json ./dev"
        ];
      };

      profiles = buildPipeline {
        workflowName = "CI profiles";
        job = "cache-profiles";
        jobName = "Cache CI profiles";
        paths = [ "dev/profile-registry.json" ];
        # Push every profile to the cache so enter-profile skips flake evaluation.
        commands = map (name: "dev/scripts/cache-profile.sh ${name}") (
          builtins.attrNames (import ./profiles.nix)
        );
      };

      home = buildPipeline {
        workflowName = "Home configuration";
        job = "build-home-configuration";
        jobName = "Build home configuration";
        paths = flakePaths ++ [
          "configurations/home/**"
          "modules/home/**"
        ];
        commands = [
          "nix build --print-build-logs .#homeConfigurations.terje.activationPackage"
        ];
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
        setupSteps = [
          {
            github-actions = {
              name = "Free disk space";
              uses = actions.free-disk-space;
            };
          }
        ];
        commands = [
          "nix build --print-build-logs .#nixosConfigurations.kong.config.system.build.toplevel"
        ];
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
        commands = [
          "nix build --print-build-logs .#nixosConfigurations.installer-yubikey.config.system.build.isoImage"
        ];
      };
    };
  };
}
