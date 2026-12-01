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
  # Host node lets patchShebangs rewrite `#!/usr/bin/env node` to the store's node.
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
    # `npx chrome-devtools-mcp@latest`, with its usage statistics off; its
    # update check is turned off in chrome-devtools-mcp.nix, because the bridge
    # passes the engine no other CHROME_DEVTOOLS_MCP_* setting.
    # The CLI starts its bridge as `node` by name, and work Macs have no node on
    # PATH, so the store's node goes first; the bridge runs the engine on that
    # same node. The bridge inherits this wrapper's environment.
    makeWrapper $out/lib/chrome-devtools-axi/dist/bin/chrome-devtools-axi.js $out/bin/chrome-devtools-axi \
      --prefix PATH : ${lib.makeBinPath [ nodejs ]} \
      --set-default CHROME_DEVTOOLS_AXI_MCP_PATH ${chrome-devtools-mcp}/${chrome-devtools-mcp.entry} \
      --set CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS 1
    runHook postInstall
  '';

  meta = {
    description = "Agent-ergonomic browser automation over Chrome DevTools";
    homepage = "https://github.com/kunchenguid/chrome-devtools-axi";
    license = lib.licenses.mit;
    mainProgram = "chrome-devtools-axi";
  };
})
