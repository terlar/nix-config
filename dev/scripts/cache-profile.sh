#!/usr/bin/env bash
# Build a profile so cachix pushes its closure. Skips flake evaluation when
# the registry path is already in the cache.
#
# Usage: dev/scripts/cache-profile.sh <profile>
set -euo pipefail

profile="${1:?usage: cache-profile.sh <profile>}"
cache="https://terlar.cachix.org"

path="$(dev/scripts/profile-path.sh "$profile")"
if [[ -n $path ]] && nix path-info --store "$cache" "$path" >/dev/null 2>&1; then
	echo "profile-$profile: $path already in cache, skipping"
	exit 0
fi

nix build --no-link ".#profile-$profile"
