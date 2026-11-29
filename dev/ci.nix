{ lib, ... }:

let
  actions = {
    checkout = "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1"; # v7
    install-nix = "cachix/install-nix-action@382a9ed9481c7c1f94f68b72ef105b3417c73877"; # v32
    cachix = "cachix/cachix-action@38b082610b782e7e93e209c35fd730d399dee866"; # v17
    free-disk-space = "jlumbroso/free-disk-space@ceedf095f4ec1a097402bc6bd80831f2e1a6fde6"; # v2.0.0
  };

  nixSetup =
    {
      skipPush ? false,
    }:
    [
      {
        name = "Install Nix";
        uses = actions.install-nix;
        "with".install_url = "https://releases.nixos.org/nix/nix-2.33.0/install";
      }
      {
        name = "Nix cache (cachix)";
        uses = actions.cachix;
        "with" = {
          useDaemon = true;
          name = "terlar";
          authToken = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
        }
        // lib.optionalAttrs skipPush { skipPush = true; };
      }
    ];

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
        defaultRunsOn = "ubuntu-latest";
        checkoutAction = actions.checkout;
        settings = {
          name = workflowName;
          on = {
            push = {
              branches = [ "main" ];
              inherit paths;
            };
            pull_request = {
              branches = [ "main" ];
              inherit paths;
            };
          };
        };
      };

      jobs.${job} = {
        github-actions.name = jobName;
        github-actions.steps = setupSteps ++ nixSetup { inherit skipPush; };
        inherit commands env;
      };
    };
in
{
  first-ci-kit.pipelines = {
    # Pull requests only: lint and flake check.
    "pull-request" = {
      github-actions = {
        defaultRunsOn = "ubuntu-latest";
        checkoutAction = actions.checkout;
        settings = {
          name = "Pull Request";
          on.pull_request.branches = [ "main" ];
        };
      };

      jobSets.nix = {
        jobs = [
          "pre-commit"
          "check"
        ];
        jobDefaults.github-actions.steps = lib.mkOrder 550 (nixSetup { });
      };

      jobs = {
        pre-commit = {
          github-actions.name = "Pre-commit";
          github-actions.env.GITHUB_EVENT_BEFORE = "\${{ github.event.before }}";
          commands = [ "nix run .#pre-commit-ci" ];
        };

        check = {
          github-actions.name = "Check";
          commands = [ "nix flake check" ];
        };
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
          name = "Free disk space";
          uses = actions.free-disk-space;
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
}
