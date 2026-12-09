# philipbrembeck/pi-advisor v0.18.1: automatic async secondary review
final: prev: {
  pi-advisor = prev.stdenv.mkDerivation {
    pname = "pi-advisor";
    version = "0.18.1";

    src = prev.fetchFromGitHub {
      owner = "philipbrembeck";
      repo = "pi-advisor";
      rev = "v0.18.1";
      sha256 = "sha256-zU32hWDYbP1j5gFHMrHaeFtyT2ZqF1Ei/IZBJvpjrL8=";
    };

    patches = [
      ./compact-advice-card.patch
      ./do-not-force-model.patch
      ./do-not-write-config.patch
      ./scout-model.patch
      ./scout-min-chars.patch  # depends on scout-model.patch
      ./single-line-thinking.patch
    ];

    # no runtime deps, no buildNpmPackage, install by copying
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/lib/node_modules/pi-advisor-flow
      cp -r dist extensions package.json CHANGELOG.md LICENSE README.md \
        $out/lib/node_modules/pi-advisor-flow/
    '';
    # install under its upstream npm name, not pname
    passthru.piEntry = "lib/node_modules/pi-advisor-flow";
  };
}
