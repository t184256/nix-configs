_: prev:

{
  draftcve = prev.rustPlatform.buildRustPackage {
    pname = "draftcve";
    version = "0.1.0";

    src = prev.fetchFromGitHub {
      owner = "ueno";
      repo = "draftcve";
      rev = "5fadae2ff01dc66257e65f72ee22b682e52170cd";
      hash = "sha256-gJnCbspS+DMm8q8PdgCLbPL6kiioOSDm9E2ReRkvNNM=";
    };

    cargoHash = "sha256-8MB+UyPRV+IolXrpSmrV7N7iiZLNiwntp1B665K6pxE=";

    # zstd-sys/aws-lc-sys probe system libraries via pkg-config
    # (cargoSetupHook sets ZSTD_SYS_USE_PKG_CONFIG/AWS_LC_SYS_USE_SYSTEM)
    nativeBuildInputs = with prev; [ pkg-config ];
    buildInputs = with prev; [ aws-lc zstd ];
    nativeCheckInputs = [ prev.git ];
  };
}
