#!/usr/bin/env bash
# Regenerate all workflows after Renovate updates dev/ci.nix or dev/flake.lock.
set -euo pipefail

bundle="$(nix build --no-link --print-out-paths .#ci-pipelines-github-actions)"
nix shell --inputs-from . nixpkgs#yq-go --command bash -eu -c '
  for file in "$1"/*.yml; do
    name="$(basename "$file" .yml)"
    yq --prettyPrint --output-format yaml "$file" > ".github/workflows/$name.yml"
  done
' bash "$bundle"
