# node-gyp leaves DWARF strings in native bindings, and pulls in 280 MB of GCC
_: prev:

let
  tgt = prev.stdenv.cc.bintools.targetPrefix;
  strip = "${prev.stdenv.cc.bintools}/bin/${tgt}strip";
in
{
  meshcentral = prev.meshcentral.overrideAttrs (oa: {
    postFixup = (oa.postFixup or "") + ''
      find "$out" -type f -path "*/build/Release/*.node" |
        xargs --no-run-if-empty ${strip} --strip-debug || :
    '';
  });
}
