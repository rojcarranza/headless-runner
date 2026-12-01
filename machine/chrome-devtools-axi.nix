# chrome-devtools-axi is an npm/pnpm project with no flake, so the source comes from the
# `chrome-devtools-axi` input in flake.nix (its tag is the version) and is built here,
# as the dotfiles build it on the person's own Mac.
# Bump: edit the tag in flake.nix, then `nix flake lock path:$PWD/machine`, then
# replace pnpmDeps `hash` with lib.fakeHash and copy the real one from the build error.
{ lib, stdenv, nodejs, pnpm, pnpmConfigHook, fetchPnpmDeps, makeWrapper, chrome-devtools-mcp, src }:

stdenv.mkDerivation (finalAttrs: {
  pname = "chrome-devtools-axi";
  version = (lib.importJSON "${src}/package.json").version;
  inherit src;

  nativeBuildInputs = [ nodejs pnpm pnpmConfigHook makeWrapper ];
  # Host node lets patchShebangs rewrite `#!/usr/bin/env node` to the store's node,
  # so the tool never needs node on PATH.
  buildInputs = [ nodejs ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    fetcherVersion = 5;
    hash = "sha256-r4h1As/mvGOViu305nKRlZ62eqVRUduS/3tJntsf4n0=";
  };

  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/chrome-devtools-axi $out/bin
    cp -r dist package.json skills $out/lib/chrome-devtools-axi/
    # The repository's release-age policy needs registry metadata, which the sandbox lacks.
    pnpm prune --prod --ignore-scripts --offline --config.minimumReleaseAge=0 --config.minimumReleaseAgeStrict=false
    cp -r node_modules $out/lib/chrome-devtools-axi/
    chmod +x $out/lib/chrome-devtools-axi/dist/bin/chrome-devtools-axi.js
    # Use the fixed-version engine from chrome-devtools-mcp.nix instead of
    # `npx chrome-devtools-mcp@latest`, with its usage statistics and update
    # checks off. The bridge starts from this same wrapper, so it inherits both.
    makeWrapper $out/lib/chrome-devtools-axi/dist/bin/chrome-devtools-axi.js $out/bin/chrome-devtools-axi \
      --set-default CHROME_DEVTOOLS_AXI_MCP_PATH ${chrome-devtools-mcp}/${chrome-devtools-mcp.entry} \
      --set CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS 1 \
      --set CHROME_DEVTOOLS_MCP_NO_UPDATE_CHECKS 1
    runHook postInstall
  '';

  meta = {
    description = "Agent-ergonomic browser automation over Chrome DevTools";
    homepage = "https://github.com/kunchenguid/chrome-devtools-axi";
    license = lib.licenses.mit;
    mainProgram = "chrome-devtools-axi";
  };
})
