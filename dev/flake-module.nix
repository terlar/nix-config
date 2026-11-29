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
    { config, pkgs, ... }:
    {
      # Run hooks on CI against the changed range, or a chosen subset on all files.
      packages.pre-commit-ci = pkgs.writeShellApplication {
        name = "pre-commit-ci";
        runtimeInputs = [ config.pre-commit.settings.package ];
        runtimeEnv.PRE_COMMIT_CONFIG = config.pre-commit.settings.configFile;
        text = builtins.readFile ./packages/pre-commit-ci/main.bash;
        derivationArgs = {
          nativeBuildInputs = [ pkgs.bats ];
          postCheck = ''
            SUT="$target" bats ${./packages/pre-commit-ci/tests.bats} --tap
          '';
        };
      };

      # Refresh install_sha256 from the official Nix installer checksum.
      packages.update-nix-installer = pkgs.writeShellApplication {
        name = "update-nix-installer";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.curl
          pkgs.gnused
          pkgs.gawk
        ];
        text = builtins.readFile ./update-nix-installer.sh;
      };

      treefmt.programs = {
        fish_indent.enable = true;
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
