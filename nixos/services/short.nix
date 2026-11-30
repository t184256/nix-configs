{ pkgs, lib, ... }:

# . <(curl https://s.unboiled.info/ssh)

let
  #selfUrl = "https://raw.githubusercontent.com/t184256/nix-configs/staging/";
  strict = "set -Eeuo pipefail; shopt -s inherit_errexit\n";
  mkScript = name: text: pkgs.writeText ("short-script-" + name) (strict + text);
  scripts = {
    ssh = ''
      mkdir -p ~/.ssh
      curl https://github.com/t184256.keys >> ~/.ssh/authorized_keys
      sudo systemctl start sshd
      id -un
      ip a | grep inet | grep -vwF 127.0.0.1/8 | grep -vwF 'inet6 ::1/128' ||:
    '';
    intermezzo = builtins.readFile ../../misc/inst/intermezzo;
    csb = ''
      FORGE=$(grep -m1 -oP '(?<=git clone https://)[^/]+redhat.com' \
                   /usr/lib/py*/s*/rh_git*/METADATA)
      wget -O /tmp/.managed.entry-point \
              "$FORGE/asosedki/managed/-/raw/staging/csb/entry-point"
      [ "$(sha256sum /tmp/.managed.entry-point | cut -f1 '-d ')" = \
        1427a53217803db45eb9e367345fcd1eff13830551f8c5ed3cac3eca17fd2791 ]
      chmod +x /tmp/.managed.entry-point
      exec /tmp/.managed.entry-point "$@"
    '';
        # OpenSave on DroidDeck: CLI + relay room + Decky-plugin autostart.
    #   curl -fsSL https://s.unboiled.info/os | bash          # prompts room
    #   curl -fsSL https://s.unboiled.info/os | bash -s CODE  # or give it
    os =
      let
        version = "v2.4.1";
        base_url =
          "https://github.com/Liquid-co/OpenSave/releases/download/${version}";
        cli_sha256 =
          "06d9a22df02385640da5ceb3436446b76ae9fc02f87bea0a177e7c3c6e1adf5d";
        plugin_sha256 =
          "5986b49f6ecc6c02525b5793140249853d2fea36629f9721e599a2a14331f647";
      in
      ''
        room_code="''${1:-''${OPENSAVE_ROOM:-}}"
        if [ -z "$room_code" ]; then
          printf 'Room code: ' > /dev/tty
          stty -echo < /dev/tty
          IFS= read -r room_code < /dev/tty
          stty echo < /dev/tty
          printf '\n' > /dev/tty
        fi
        cd /tmp || exit
        curl -fsSLo opensave.tar.gz ${base_url}/opensave-linux-arm64.tar.gz
        echo '${cli_sha256}  opensave.tar.gz' | sha256sum -c -
        mkdir -p ~/.local/bin
        tar xzf opensave.tar.gz -C ~/.local/bin --strip-components 1 \
            opensave-linux-arm64/opensave-cli
        curl -fsSLo opensave-decky.zip ${base_url}/OpenSave-decky-plugin.zip
        echo '${plugin_sha256}  opensave-decky.zip' | sha256sum -c -
        plugin_dir=~/homebrew/plugins/OpenSave
        rm -rf "$plugin_dir"
        python3 -m zipfile -e opensave-decky.zip ~/homebrew/plugins
        sed -i '/async def _main(self):/a\        await self.start_daemon()' \
            "$plugin_dir/main.py"
        opensave=~/.local/bin/opensave-cli
        "$opensave" config set relay-url wss://saves.unboiled.info
        nohup "$opensave" daemon >/dev/null 2>&1 &
        until "$opensave" daemon status >/dev/null 2>&1; do sleep 0.5; done
        "$opensave" relay join "$room_code"
        # Hand off to Decky: the patched plugin starts the daemon again
        # when the next Game Mode session boots.
        "$opensave" daemon stop
        rm -f opensave.tar.gz opensave-decky.zip
      '';
  };
  short-scripts-dir = pkgs.linkFarm "short-scripts" (lib.mapAttrsToList
    (name: text: { inherit name; path = mkScript name text; }) scripts
  );
in
{
  services.nginx = {
    enable = true;
    virtualHosts."s.unboiled.info" = {
      enableACME = true;
      forceSSL = true;
      root = short-scripts-dir;
    };
  };
  security.acme.certs."s.unboiled.info".email = "monk@unboiled.info";
  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
