# hazrid93/pi-advisor: automatic async secondary model review, every turn
final: prev: {
  pi-advisor = prev.stdenv.mkDerivation {
    pname = "pi-advisor";
    version = "0.8.0";

    src = prev.fetchFromGitHub {
      owner = "hazrid93";
      repo = "pi-advisor";
      rev = "v0.8.0";
      sha256 = "sha256-qlkHZKbbQ837SmNhk3z+8/kT1ILRlKNxevgLcRlNvec=";
    };

    patches = [
      ./interactive-only.patch  # limit to "interactive" model, don't check self
      ./do-not-write-config.patch  # read-only config mount
      ./raise-context-cap.patch  # never trim history, assume hot KV cache
      ./compact-better-rendering.patch  # +rounds +trigger -xml -extra line
    ];

    # no runtime deps, no buildNpmPackage, install by copying
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/lib/node_modules/pi-advisor
      cp -r advisor.ts src package.json README.md LICENSE \
        $out/lib/node_modules/pi-advisor/
    '';
    # install under its upstream npm name, not pname
    passthru.piEntry = "lib/node_modules/pi-advisor";
  };
}
