{ inputs, ... }:

{
  imports = [
    inputs.dev-flake.flakeModule
    inputs.first-ci-kit.flakeModules.default
    inputs.first-ci-kit.flakeModules.git-hooks
    ./ci.nix
  ];

  dev.name = "terlar/nix-config";

  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Packages CI runs via dev/ci-run.sh; each must provide bin/<name>.
      ciPackages = [
        "pre-commit-ci"
        "renovate"
        "update-nix-installer"
      ];
    in
    {
      packages = {
        renovate = pkgs.buildEnv {
          name = "renovate";
          paths = [
            pkgs.renovate
            pkgs.nix-update
          ];
          pathsToLink = [ "/bin" ];
        };

        pre-commit-ci = pkgs.callPackage ./packages/pre-commit-ci/package.nix {
          pre-commit = config.pre-commit.settings.package;
          pre-commit-config = config.pre-commit.settings.configFile;
        };

        # Refresh install_sha256 from the official Nix installer checksum.
        update-nix-installer = pkgs.writeShellApplication {
          name = "update-nix-installer";
          runtimeInputs = [
            pkgs.coreutils
            pkgs.curl
            pkgs.gnused
            pkgs.gawk
          ];
          text = builtins.readFile ./update-nix-installer.sh;
        };
      };

      treefmt.programs = {
        fish_indent = {
          enable = true;
          # Python is only for fish's completion helpers; keeps ~200M out of CI.
          package = pkgs.fish.override { usePython = false; };
        };
        yamlfmt.enable = true;
      };

      # Generator hook needs nix, unavailable in the flake check sandbox.
      pre-commit.check.enable = false;

      pre-commit.settings.hooks = {
        conform.enable = true;
        first-ci-kit-gen-github-actions = {
          enable = true;
          files = "^(dev/ci\\.nix|dev/flake\\.lock)$";
        };
        # Lets CI fetch its tools from the cache without evaluating the flake (dev/ci-run.sh).
        ci-registry = {
          enable = true;
          name = "ci-registry";
          description = "Record the store path of each CI package in dev/ci-registry.json.";
          pass_filenames = false;
          files = "^(flake\\.(nix|lock)|dev/.*)$";
          entry = lib.getExe (
            pkgs.writeShellApplication {
              name = "ci-registry";
              text = ''
                nix eval --json .#packages.x86_64-linux --apply '
                  ps: builtins.mapAttrs (_: p: p.outPath) { inherit (ps) ${toString ciPackages}; }
                ' | ${lib.getExe pkgs.jq} . > dev/ci-registry.json
              '';
            }
          );
        };
      };

      devshells.default = {
        packages = [ pkgs.nix-update ];

        commands = [
          {
            name = "repl";
            command = ''
              exec nix repl --file "$PRJ_ROOT/dev/repl.nix" "$@"
            '';
            help = "Development REPL";
          }
          {
            name = "nix-update-package";
            command = ''
              name="''${1:?usage: nix-update-package <package>}"
              if grep -q 'datasource=git-refs' "packages/$name/package.nix"; then
                exec nix-update --version=branch --flake "$name"
              else
                exec nix-update --version=skip --flake "$name"
              fi
            '';
            help = "Refresh a package hash after a version bump";
          }
        ];

        env = [
          {
            name = "NIX_USER_CONF_FILES";
            value = toString ./nix.conf;
          }
        ];
      };
    };
}
