_: super:

{
  # patch: lhl/amdtop#5 (open) — show the system fan speed in the CPU
  # stats row for APUs / Strix Halo. Upstream is unmerged; drop this once
  # nixpkgs picks it up.
  amdtop = super.amdtop.overrideAttrs (oa: {
    patches = (oa.patches or []) ++ [ ./5-fan-speed.patch ];
  });
}
