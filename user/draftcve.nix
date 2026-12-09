# overlays/draftcve; github:ueno/draftcve

{ pkgs, lib, config, ... }:

let
  toml = pkgs.formats.toml { };

  draftcve = pkgs.writeShellScriptBin "draftcve" ''
    export LLAMA_KEY=$(cat /mnt/secrets/llm)
    exec ${pkgs.draftcve}/bin/draftcve "$@"
  '';

  unboiledProvider = builtins.toJSON {
    name = "unboiled";
    engine = "openai";
    display_name = "unboiled";
    description = "litellm proxy at llm.slop.unboiled.info";
    api_key_env = "LLAMA_KEY";
    base_url = "https://llm.slop.unboiled.info/v1/chat/completions";
    dynamic_models = false;  # static list, no probing of /v1/models
    models = [
      { name = "batch"; context_limit = 262144; }
      { name = "interactive"; context_limit = 262144; }
    ];
    supports_streaming = true;
    requires_auth = true;
  };

  settings = {
    default = {
      provider = "unboiled";
      name = "batch";
    };
  };
in
{
  imports = [ ./config/roles.nix ];
  config = lib.mkIf config.roles.slop {
    nixpkgs.overlays = [ (import ../overlays/draftcve.nix) ];
    home.packages = [ draftcve ];
    xdg.configFile = {
      "draftcve/config.toml".source =
        toml.generate "draftcve-config.toml" settings;
      "draftcve/providers/unboiled.json".text = unboiledProvider;
      "draftcve/cwe".source = pkgs.cwec-catalog;
    };
  };
}
