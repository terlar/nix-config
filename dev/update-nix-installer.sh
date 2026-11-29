#!/usr/bin/env bash
set -euo pipefail

# Update install_sha256 from the official releases.nixos.org checksum.
files=(dev/ci.nix .github/workflows/renovate.yml)

version=""
for f in "${files[@]}"; do
  v=$(sed -nE 's#.*install_url[[:space:]]*[:=][[:space:]]*"https://releases.nixos.org/nix/nix-([0-9.]+)/install".*#\1#p' "$f" | head -1)
  if [[ -n $v ]]; then version=$v; break; fi
done

[[ -n $version ]] || { echo "no nix installer version found" >&2; exit 1; }

sha=$(curl -fsSL "https://releases.nixos.org/nix/nix-${version}/install.sha256" | awk '{print $1}')
[[ $sha =~ ^[0-9a-f]{64}$ ]] || { echo "bad sha256 for nix ${version}: $sha" >&2; exit 1; }

for f in "${files[@]}"; do
  [[ -f $f ]] || continue
  sed -i -E "s/(install_sha256[[:space:]]*[:=][[:space:]]*\"?)([0-9a-f]{64})(\"?)/\1${sha}\3/" "$f"
done

echo "nix installer ${version}: ${sha}"
