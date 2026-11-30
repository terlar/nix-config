{
  lib,
  writeShellApplication,
  bats,
  pre-commit,
  pre-commit-config,
}:
# Run hooks on CI against the changed range, or a chosen subset on all files.
writeShellApplication {
  name = "pre-commit-ci";
  runtimeInputs = [ pre-commit ];
  runtimeEnv = {
    # Binary name, not path, so tests can mock it; works for pre-commit and prek.
    PRE_COMMIT = baseNameOf (lib.getExe pre-commit);
    PRE_COMMIT_CONFIG = pre-commit-config;
  };
  text = builtins.readFile ./main.bash;
  derivationArgs = {
    nativeBuildInputs = [ bats ];
    postCheck = ''
      SUT="$target" bats ${./tests.bats} --tap
    '';
  };
}
