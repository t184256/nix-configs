final: prev:

let
  newerVer = "1.12.0";
  freshSrc = prev.fetchFromGitHub {
    owner = "earendil-works";
    repo = "pi";
    tag = "v${newerVer}";
    # Hash of the github.com/.../archive/... tarball as fetched by nix,
    # which differs from the codeload.github.com copy of the same tag.
    hash = "sha256-ivbJVyL22LtbPofPM7DuOa0G54Vq6iHL6gAtwnRBVfk=";
  };
  freshNpmDepsHash = "sha256-JWqS+tRJQpaG5Jnb2+8ECpWKoDSmLWl4WOYA3ngzqqQ=";
  freshModelData = prev.fetchurl {
    url = "https://registry.npmjs.org/@earendil-works/pi-ai/-/pi-ai-${newerVer}.tgz";
    hash = "sha256-3qgR1nWpa3LXD3V+3Vzp/dV8MUt/qiAqxXDSZFMonAM=";
  };
  localPatches = [
    ./9709-bandaid.patch

    ./forced-prompt-keep-system-messages.patch

    ./rich-exec-suppress-upstream.patch
    ./rich-exec-exit-code.patch
    ./rich-exec-openai.patch
    ./rich-exec-tui.patch

    ./compact-01-edit-spacers.patch
    ./compact-02-interactive-spacers.patch
    ./compact-03-interactive-depad.patch
    ./compact-04-interactive-noborder.patch
    ./compact-05-user-message-depad.patch
    ./compact-06-custom-message-depad.patch
    ./compact-07-tool-execution-spacers-padding.patch
    ./compact-08-bash-execution-spacers-newlines.patch
    ./compact-09-tools-bash-newlines.patch
    ./compact-10-edit-depad.patch
    ./compact-11-footer-no-auto.patch
    ./compact-12-footer-model.patch
    ./compact-13-tui-loader-depad-border-status.patch
    ./compact-14-editor-noborder.patch
    ./compact-15-tool-execution-depad.patch
    ./compact-16-assistant-message-spacers.patch
    ./compact-17-assistant-message-depad.patch
    ./compact-18-footer-one-line.patch
    ./compact-19-editor-background.patch
    ./compact-20-fullscreen-editor-minsize.patch
    ./compact-21-footer-preserve-model.patch
    ./compact-22-bash-execution-noborder.patch
    ./compact-23-footer-routed-model.patch
    ./compact-24-bash-spacers.patch
    ./compact-25-skill-invocation-depad.patch
    ./compact-26-compaction-summary-depad.patch
    ./compact-27-compaction-summary-spacers.patch
    ./compact-28-branch-summary-depad.patch
    ./compact-29-branch-summary-spacers.patch
    ./compact-30-custom-message-spacers.patch
    ./compact-31-custom-entry-depad.patch
    ./compact-32-custom-entry-spacers.patch
    ./compact-33-compacted-history-notice-depad-spacers.patch

    ./clipboard-primary-selection.patch
    ./fullscreen-clipboard-paste.patch
    ./fullscreen-scrollbar-away.patch
  ];
  overrides-fresh = oa: {
    version = newerVer;
    src = freshSrc;
    npmDepsHash = freshNpmDepsHash;
    modelData = freshModelData;
    # preConfigure interpolates modelData when the original derivation is
    # built, so it must be overridden alongside modelData.
    preConfigure = ''
      mkdir -p packages/ai/src/providers/data
      tar --extract --gzip --file=${freshModelData} \
        --directory=packages/ai/src/providers/data \
        --strip-components=4 \
        package/dist/providers/data
    '';
    # the npmDeps sub-derivation needs to be updated as well
    npmDeps = oa.npmDeps.overrideAttrs (_: {
      name = "pi-coding-agent-${newerVer}-npm-deps";
      src = freshSrc;
      outputHash = freshNpmDepsHash;
      patches = localPatches;
    });
  };
  overrides-patches = oa: {
    patches = (oa.patches or []) ++ localPatches;
  };
  pi-coding-agent = prev.pi-coding-agent.overrideAttrs (
    if prev.lib.versionAtLeast prev.pi-coding-agent.version newerVer
    then overrides-patches
    else (oa: (overrides-fresh oa) // (overrides-patches oa))
  );

  # pi extensions: autoimport ./extensions as pkgs.pi-extensions.*.

  extensionPackages = prev.lib.foldl'
    (acc: ext: acc // (ext final prev))
    { } ((import ../../.autoimport).asList ./extensions);

  piExtensions = final.lib.mapAttrs'
    (n: v: final.lib.nameValuePair (final.lib.removePrefix "pi-" n)
      (if builtins.isPath v then final.copyPathToStore v else v))
    extensionPackages;

  # wrap pi with extensions baked in as repeated `-e` flags
  # no ~/.pi/agent discovery needed
  # npm members carry their package dir via passthru.piEntry
  mkPiWithExtensions = { name, extensions ? [ ] }:
    let
      flagOf = e:
        let
          entry =
            if builtins.isPath e || builtins.isString e || !(e ? piEntry)
            then ""
            else e.piEntry;
        in
        "-e ${toString e}" + (if entry == "" then "" else "/${entry}");
    in
    # bundler picking the right entry point
    final.runCommand name {
      pname = name;  # needed for arx / nix-bundle
      meta.mainProgram = "pi";
      nativeBuildInputs = [ final.makeWrapper ];
    } ''
      mkdir -p $out/bin
      makeWrapper ${pi-coding-agent}/bin/pi $out/bin/pi \
        --add-flags "${final.lib.concatStringsSep " "
          (builtins.map flagOf extensions)}"
    '';
in
{
  inherit pi-coding-agent;
  pi-extensions = piExtensions;
  piExtended = mkPiWithExtensions {
    name = "pi-extended";
    extensions = with piExtensions; [
      llama-cpp-stats
      summarize-branch-on-batch
      skills-as-tool-calls
      web-access
      advisor
      hot-compact
      system-reminders
    ];
  };
} // extensionPackages
