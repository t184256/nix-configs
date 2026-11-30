_: super:

let
  version = "2.4.1";

  common = {
    pname = "opensave";
    inherit version;

    src = super.fetchFromGitHub {
      owner = "Liquid-co";
      repo = "OpenSave";
      rev = "v${version}";
      hash = "sha256-dxz9zQo7oeRgHmi4JM4iojiFMb0wM3h93Qk/8FTHkp8=";
    };

    vendorHash = "sha256-U2Rz0nn/DXkXboORlGaViZ8K3cfMniQ0eNCj7kY6nrU=";
  };
in
{
  opensave = super.buildGoModule (common // {
    subPackages = [ "cmd/opensave-cli" ];
  });

  opensave-relay = super.buildGoModule (common // {
    pname = "opensave-relay";
    subPackages = [ "cmd/opensave-relay" ];
    patches = [ ./relay-limit-room.patch ];
  });
}
