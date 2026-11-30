#!/usr/bin/env bash
# Print the prebuilt profile store path recorded in dev/profile-registry.json
# (by the generate-profile-registry hook). Empty if not recorded.
#
# Parsed with nix (always present) so the host needs no jq, and no flake
# inputs are fetched.
#
# Usage: dev/scripts/profile-path.sh <profile>
set -euo pipefail

profile="profile-${1:?usage: profile-path.sh <profile>}"
nix eval --raw --impure --expr "(builtins.fromJSON (builtins.readFile ./dev/profile-registry.json)).\"$profile\" or \"\""
