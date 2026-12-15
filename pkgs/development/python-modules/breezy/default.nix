{
  lib,
  stdenv,
  buildPythonPackage,
  fetchFromGitHub,
  cargo,
  configobj,
  cython,
  dulwich,
  fastbencode,
  fastimport,
  pygithub,
  runCommand,
  libiconv,
  merge3,
  patiencediff,
  pyyaml,
  tzlocal,
  urllib3,
  breezy,
  launchpadlib,
  testtools,
  installShellFiles,
  rustPlatform,
  rustc,
  setuptools-gettext,
  setuptools-rust,
  testers,
}:

buildPythonPackage (finalAttrs: {
  pname = "breezy";
  version = "3.3.21";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "breezy-team";
    repo = "breezy";
    tag = "brz-${finalAttrs.version}";
    hash = "sha256-S8YHFEWiSnkBFO75jMuEcvVZSnoV9SGCH/Ueodq2zow=";
  };

  cargoDeps = rustPlatform.importCargoLock { lockFile = ./Cargo.lock; };

  postPatch = ''
    ln -s ${finalAttrs.cargoDeps.lockFile} Cargo.lock
  '';

  nativeBuildInputs = [
    installShellFiles
    rustPlatform.cargoSetupHook
    cargo
    rustc
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isDarwin [ libiconv ];

  build-system = [
    cython
    setuptools-gettext
    setuptools-rust
  ];

  dependencies = [
    configobj
    dulwich
    fastbencode
    merge3
    patiencediff
    pyyaml
    tzlocal
    urllib3
  ]
  ++ finalAttrs.passthru.optional-dependencies.launchpad
  ++ finalAttrs.passthru.optional-dependencies.fastimport
  ++ finalAttrs.passthru.optional-dependencies.github;

  optional-dependencies = {
    launchpad = [ launchpadlib ];
    fastimport = [ fastimport ];
    github = [ pygithub ];
  };

  nativeCheckInputs = [ testtools ];

  # multiple failures on sandbox
  doCheck = false;

  checkPhase = ''
    runHook preCheck

    HOME=$TMPDIR $out/bin/brz --no-plugins selftest

    runHook postCheck
  '';

  postInstall = ''
    buildPythonPath "$out ${toString finalAttrs.passthru.dependencies}"
    wrapProgram $out/bin/brz --prefix PYTHONPATH : "$program_PYTHONPATH"

    # symlink for bazaar compatibility
    ln -s "$out/bin/brz" "$out/bin/bzr"

    installShellCompletion --cmd brz --bash contrib/bash/brz
  '';

  pythonImportsCheck = [
    "breezy"
    "breezy.bzr.rio"
  ];

  passthru = {
    tests.version = testers.testVersion {
      package = breezy;
      command = "HOME=$TMPDIR brz --version";
    };
    # Removing a dependency by override must also remove it from the brz wrapper
    tests.override-dependencies =
      let
        withoutGithub = finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
          passthru = prevAttrs.passthru // {
            dependencies = lib.subtractLists prevAttrs.passthru.optional-dependencies.github prevAttrs.passthru.dependencies;
          };
        });
      in
      runCommand "breezy-test-override-dependencies" { } ''
        grep -qF ${pygithub} ${finalAttrs.finalPackage}/bin/brz
        if grep -qF ${pygithub} ${withoutGithub}/bin/brz; then
          echo "brz wrapper still refers to pygithub" >&2
          exit 1
        fi
        HOME=$TMPDIR ${withoutGithub}/bin/brz --version
        touch $out
      '';
  };

  meta = {
    description = "Friendly distributed version control system";
    homepage = "https://www.breezy-vcs.org/";
    changelog = "https://github.com/breezy-team/breezy/blob/${finalAttrs.src.tag}/doc/en/release-notes/brz-${lib.versions.majorMinor finalAttrs.version}.txt";
    license = lib.licenses.gpl2Plus;
    maintainers = [ ];
    mainProgram = "brz";
  };
})
