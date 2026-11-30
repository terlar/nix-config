#!/usr/bin/env bash
# Run a CI package from the store path recorded in dev/ci-registry.json,
# skipping flake evaluation. Falls back to the flake when not in any cache.
#
# Usage: dev/ci-run.sh <package> [args...]
set -euo pipefail

name="${1:?usage: ci-run.sh <package> [args...]}"
shift

# Parse with nix: no jq needed on the host, and no flake inputs are fetched.
path="$(nix eval --raw --impure --expr "(builtins.fromJSON (builtins.readFile ./dev/ci-registry.json)).\"$name\" or \"\"")"
if [[ -z $path ]] || ! nix-store --no-gc-warning --realise "$path" >/dev/null; then
	>&2 echo "$name not found in nix cache, evaluating flake"
	path="$(nix build --no-link --print-out-paths ".#$name")"
fi
PATH="$path/bin:$PATH" exec "$path/bin/$name" "$@"
