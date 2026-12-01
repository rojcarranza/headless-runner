# The browser engine chrome-devtools-axi drives, at the version the dotfiles fix.
# The npm tarball ships it fully bundled (no runtime dependencies), so this only
# unpacks it. chrome-devtools-axi runs `entry` (relative to the output) with its
# own node through CHROME_DEVTOOLS_AXI_MCP_PATH (set in chrome-devtools-axi.nix)
# instead of downloading the newest one with npx on every start.
# Bump: change version, replace hash with lib.fakeHash and copy the real one
# from the build error.
{ lib, stdenvNoCC, fetchurl }:

stdenvNoCC.mkDerivation rec {
  pname = "chrome-devtools-mcp";
  version = "1.14.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/${pname}/-/${pname}-${version}.tgz";
    hash = "sha256-bC6yvfxN0O12KAT+CGibjcIXu5NaWD4CN8nMNHzez4o=";
  };

  sourceRoot = "package";

  dontBuild = true;
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/${pname}
    cp -r out package.json $out/lib/${pname}/
    test -f $out/${passthru.entry}
    runHook postInstall
  '';

  passthru.entry = "lib/${pname}/out/Default/gen/src/bin/${pname}.js";

  meta = {
    description = "MCP server for Chrome DevTools, the engine behind chrome-devtools-axi";
    homepage = "https://github.com/ChromeDevTools/chrome-devtools-mcp";
    license = lib.licenses.asl20;
  };
}
