{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "opencode-copilot-fusion";
  # renovate: datasource=github-tags depName=opencode-copilot-fusion packageName=IcyHot09/opencode-copilot-fusion
  version = "0.2.3";
  src = fetchFromGitHub {
    owner = "IcyHot09";
    repo = "opencode-copilot-fusion";
    rev = "v${version}";
    hash = "sha256-tNMjAw/LnAuTrQo032wJfCSRQQzwm4cKGCsCWeznqW4=";
  };

  npmDepsHash = "sha256-Bo/eAYP2vI+/n1YsIvhWhrmHeBk5rS4yHGnxJcHBLEE=";

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    cp -r dist package.json $out/

    runHook postInstall
  '';

  meta = {
    description = "GitHub Copilot Fusion routing plugin for opencode";
    homepage = "https://github.com/IcyHot09/opencode-copilot-fusion";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
