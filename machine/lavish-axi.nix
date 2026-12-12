# lavish-axi is an npm/pnpm project with no flake, so the source comes from the
# `lavish-axi` input in flake.nix (its tag is the version) and is built here,
# as the dotfiles build it on the person's own Mac.
# Bump: edit the tag in flake.nix, then `nix flake lock path:$PWD/machine`, then replace
# pnpmDeps `hash` with lib.fakeHash and copy the real one from the build error.
{ lib, stdenv, nodejs, pnpm, pnpmConfigHook, fetchPnpmDeps, src }:

stdenv.mkDerivation (finalAttrs: {
  pname = "lavish-axi";
  version = (lib.importJSON "${src}/package.json").version;
  inherit src;

  nativeBuildInputs = [ nodejs pnpm pnpmConfigHook ];
  # Host node lets patchShebangs rewrite `#!/usr/bin/env node` to the store's node.
  buildInputs = [ nodejs ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    fetcherVersion = 5;
    hash = "sha256-Uwc/6LX7M3wIs0Cn2C1b0fgp6eDasDBqINSqqxSQKig=";
  };

  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/lavish-axi $out/bin
    cp -r dist package.json plugin.json skills $out/lib/lavish-axi/
    # The repository's release-age and trust policies need registry metadata, which the sandbox lacks.
    pnpm prune --prod --ignore-scripts --offline --config.minimumReleaseAge=0 --config.minimumReleaseAgeStrict=false --config.trustPolicy=off
    cp -r node_modules $out/lib/lavish-axi/
    ln -s $out/lib/lavish-axi/dist/cli.mjs $out/bin/lavish-axi
    chmod +x $out/lib/lavish-axi/dist/cli.mjs
    runHook postInstall
  '';

  # The shebang points at the store's node, so the tool never needs node on PATH.
  meta = {
    description = "Editor for HTML artifacts";
    homepage = "https://github.com/kunchenguid/lavish-axi";
    license = lib.licenses.mit;
    mainProgram = "lavish-axi";
  };
})
