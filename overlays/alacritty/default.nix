_: super:

{
  alacritty = super.alacritty.overrideAttrs (_: rec {
    name = "alacritty-mod";
    version = "0.17.0";
    src = super.fetchFromGitHub {
      owner = "t184256";
      repo = "alacritty";
      rev = "v${version}-mod";
      sha256 = "sha256-VFj6TTEH0L21TMF7UOvzNVY8iWlwBROdjqsjI6Kto98=";
    };
    cargoDeps = super.rustPlatform.importCargoLock {
      lockFile = ./Cargo.lock;
      outputHashes = {
        "vte-0.15.0" = "sha256-1B2Sd3vDQTmw2zSSbUUyNUd1nFd1IRar5o7qe/df0B4=";
      };
    };
  });
}
