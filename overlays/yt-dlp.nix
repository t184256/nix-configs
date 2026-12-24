final: prev:
# Doesn't work with non-default python version

let
  newerVer = "2026.12.12";
  newerEjsVer = "0.9.0";  # yt-dlp requires exact ejs version
  overrides-fresh = _: {
    name = "yt-dlp-${newerVer}";
    version = newerVer;
    src = prev.fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = newerVer;
      hash = "sha256-5cO2Eoym8PiAx0fk77C59Yrlk2+YcVaSwNdH7OT4Vzg=";
    };
  };
  yt-dlp-ejs = prev.python3Packages.buildPythonPackage rec {
    pname = "yt-dlp-ejs";
    version = newerEjsVer;
    pyproject = true;
    src = prev.fetchFromGitHub {
      owner = "yt-dlp";
      repo = "ejs";
      tag = version;
      hash = "sha256-FcPmzfDM+mkxAxY4+MsMjgelQdb33z81351pNeBFKaM=";
    };
    pnpmDeps = prev.fetchPnpmDeps {
      inherit pname version src;
      pnpm = prev.pnpm_10;
      fetcherVersion = 3;
      hash = "sha256-95++ahL7kOLuD79jwYy4Qs7K2Ai8OCqib/0ZzN2c4+c=";
    };
    build-system = with prev.python3Packages; [ hatch-vcs hatchling ];
    nativeBuildInputs = [ prev.nodejs prev.pnpmConfigHook prev.pnpm_10 ];
    pythonImportsCheck = [ "yt_dlp_ejs" ];
  };
  python3Packages-ejs = prev.python3Packages.overrideScope (
    _: _: { inherit yt-dlp-ejs; }
  );
  overrides-plugins = oa: {
    propagatedBuildInputs = (oa.propagatedBuildInputs or []) ++ [
      bgutil-ytdlp-pot-provider
    ];
  };
  overrides-fresh-plugins = oa: (overrides-fresh oa) // (overrides-plugins oa);
  stale = !prev.lib.versionAtLeast prev.yt-dlp.version newerVer;
  yt-dlp-base =
    if stale
    then prev.yt-dlp.override { python3Packages = python3Packages-ejs; }
    else prev.yt-dlp;
  yt-dlp = yt-dlp-base.overridePythonAttrs (
    if stale then overrides-fresh-plugins else overrides-plugins
  );
  bgutil-ytdlp-pot-provider = prev.python3Packages.buildPythonPackage rec {
    pname = "bgutil-ytdlp-pot-provider";
    version = "2.0.2";
    pyproject = true;
    src = prev.fetchFromGitHub {
      owner = "Brainicism";
      repo = "bgutil-ytdlp-pot-provider";
      rev = version;
      hash = "sha256-rV85jle5R8je7iR8uZaXEdDuQEh2lf/Eoht+9k6bpC4=";
    };
    postUnpack = "cp source/README.md source/plugin/";
    sourceRoot = "source/plugin";
    build-system = [ prev.python3Packages.hatchling ];
    doCheck = false;
    pythonImportsCheck = [ "yt_dlp_plugins" ];
  };
in
{
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (_: pyPrev: {
        inherit yt-dlp-ejs;
        yt-dlp = pyPrev.toPythonModule yt-dlp;
        #yt-dlp = builtins.trace yt-dlp pyPrev.toPythonModule (yt-dlp.override {
        #  python3Packages = pyFinal;
        #});
        inherit bgutil-ytdlp-pot-provider;
    })
  ];

  inherit yt-dlp;
}
