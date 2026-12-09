# pi-llama-cpp-stats: zero-dep extension, single .ts file

_: prev: {
  pi-llama-cpp-stats = prev.fetchurl {
    name = "pi-llama-cpp-stats.ts";
    url = "https://cdn.jsdelivr.net/npm/pi-llama-cpp-stats@0.1.11/index.ts";
    hash = "sha256-LWh3VBHO/aH89Kk+BLixCRMFQLqtHPfQktEv9cGEoHE==";
  };
}
