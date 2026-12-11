{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation rec {
  pname = "d2-skill";
  # renovate: datasource=github-tags depName=d2-skill packageName=d2lang/d2
  version = "0.11.0";
  src = fetchFromGitHub {
    owner = "d2lang";
    repo = "d2";
    rev = "v${version}";
    hash = "sha256-sqGrKbANXFSGcfQPLF420gBF9Q4AHmWFAuaTXCfYokY=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    cp -r skills $out
    runHook postInstall
  '';

  meta = {
    description = "Agent skill for creating diagrams with D2";
    homepage = "https://github.com/d2lang/d2";
    license = lib.licenses.mpl20;
    platforms = lib.platforms.all;
  };
}
