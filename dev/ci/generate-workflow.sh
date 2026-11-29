#!/usr/bin/env bash
# Regenerate all workflows and actions after Renovate updates dev/ci.nix or dev/flake.lock.
set -euo pipefail

bundle="$(nix build --no-link --print-out-paths .#ci-pipelines-github-actions)"
nix shell --inputs-from . nixpkgs#yq-go --command bash -eu -c '
  bundle="$1"
  for file in "$bundle"/*.yml; do
    name="$(basename "$file" .yml)"
    yq --prettyPrint --output-format yaml "$file" > ".github/workflows/$name.yml"
  done
  for file in "$bundle"/actions/*/action.yml; do
    [ -e "$file" ] || continue
    name="$(basename "$(dirname "$file")")"
    mkdir -p ".github/actions/$name"
    yq --prettyPrint --output-format yaml "$file" > ".github/actions/$name/action.yml"
  done
' bash "$bundle"
