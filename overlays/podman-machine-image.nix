# `podman machine init` pulls quay.io/podman/machine-os:<major.minor>
# pre-pull it. update as nixpkgs updates podman. x86_64-linux only

_: prev:

let
  version = "6.2.1";
in
{
  podmanMachineImage =
    assert version == prev.podman.version;  # update version and hash
    prev.fetchurl {
      url = "https://github.com/podman-container-tools/podman-machine-os/"
        + "releases/download/v${version}/podman-machine.x86_64.qemu.qcow2.zst";
      sha256 = "sha256-Rrw4s0iD0Q+iKgyGhU/hGlqHopmWHO5IRZWE3y1l0kk=";
    };
}
