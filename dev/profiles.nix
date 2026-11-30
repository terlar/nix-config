# CI profiles: the tools a CI job gets on PATH (dev/scripts/enter-profile.sh).
#
# Pure data (no pkgs) so pipelines can read profile names without evaluating
# nixpkgs. Each entry becomes packages.profile-<name>, a buildEnv of:
#   packages: names from this flake's packages
#   nixpkgs:  attribute names from nixpkgs
{
  pre-commit.packages = [ "pre-commit-ci" ];
  # Post-upgrade tasks run as children of renovate, so their tools live here too.
  renovate = {
    packages = [
      "pre-commit-ci"
      "update-nix-installer"
    ];
    nixpkgs = [
      "renovate"
      "nix-update"
    ];
  };
}
