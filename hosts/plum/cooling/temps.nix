{ pkgs, ... }:

let
  pysensors = ps:  # upstream dist-info is named "sensors", not "pysensors"
    ps.pysensors.overrideAttrs (_: { dontCheckPythonMetadata = true; });
  src = pkgs.runCommand "temps-src" { } ''
    mkdir $out
    cp ${./temps.py} $out/temps.py
    cp ${./common.py} $out/common.py
    cp ${./acoustic_profile.py} $out/acoustic_profile.py
  '';
in

{
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "temps" ''
      py=${pkgs.python3.withPackages (ps: [
        ps.nvidia-ml-py (pysensors ps) ps.psutil
      ])}
      exec $py/bin/python3 ${src}/temps.py "$@"
    '')
  ];
}
