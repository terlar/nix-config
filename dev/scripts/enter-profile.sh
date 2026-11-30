#!/usr/bin/env bash
# Put a profile's tools on PATH for the rest of a GitHub Actions job.
#
# Fetches the prebuilt path from dev/profile-registry.json, skipping flake
# evaluation. Falls back to evaluating the flake when not in any cache.
#
# Usage: dev/scripts/enter-profile.sh <profile>
set -euo pipefail

profile="profile-${1:?usage: enter-profile.sh <profile>}"

path="$(dev/scripts/profile-path.sh "$1")"
if [[ -z $path ]] || ! nix-store --no-gc-warning --realise "$path" >/dev/null; then
	echo "::warning::$profile not found in nix cache, evaluating flake"
	path="$(nix build --no-link --print-out-paths ".#$profile")"
fi
echo "$path/bin" >>"${GITHUB_PATH:?not running on GitHub Actions}"
