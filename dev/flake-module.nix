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
      pkgs,
      ...
    }:
    {
      packages = {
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
        # Lets CI fetch profiles without evaluating the flake.
        first-ci-kit-profile-registry = {
          enable = true;
          files = "^(flake\\.(nix|lock)|dev/.*)$";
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
