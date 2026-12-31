# Publishes LAN ips as local.<host> and *.local.<host>, without giving devices a cloudflare token
# devices send their LAN ip to the server over nebula and the server picks the names from their nebula ip
{
  config,
  lib,
  pkgs,
  secrets,
  ...
}:
let
  inherit (lib)
    mapAttrsToList
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    types
    ;
  cfg = config.modules.services.local-ddns;
  port = lib.my.ports.localDdns;

  serverConfig = pkgs.writeText "local-ddns.json" (
    builtins.toJSON {
      inherit port;
      inherit (cfg) zone;
      inherit (cfg.server) devices;
      listenAddress = cfg.serverAddress;
      vpnNetworks = [
        "192.168.100.0/24" # nebula
        lib.my.uptimewire.cdir
      ];
    }
  );
in
{
  options.modules.services.local-ddns = {
    zone = mkOption {
      type = types.str;
      default = "andrecadete.com";
      description = "Cloudflare zone the records live in.";
    };

    serverAddress = mkOption {
      type = types.str;
      default = "192.168.100.1"; # sylva
      description = "Nebula address of the host running the server.";
    };

    server = {
      enable = mkEnableOption "the server that updates local.<host> records";

      devices = mkOption {
        type = types.attrsOf types.str;
        default = { };
        example = {
          favilla = "192.168.100.5";
        };
        description = "Hosts allowed to publish their LAN ip, and the nebula ip that identifies each one.";
      };
    };

    client.enable = mkEnableOption "sending this host's LAN ip to the server";
  };

  config = mkMerge [
    (mkIf cfg.server.enable {
      assertions = [
        {
          assertion = config.modules.services.nebula.enable;
          message = "local-ddns.server needs nebula, it's what identifies the devices.";
        }
        {
          assertion = lib.allUnique (builtins.attrValues cfg.server.devices);
          message = "local-ddns.server.devices has two hosts with the same nebula ip.";
        }
      ];

      age.secrets.cloudflareDnsApiToken = {
        file = secrets.server.cloudflareDnsApiToken;
        owner = "acme";
        group = "acme";
        mode = "0400";
      };

      # the nebula module also opens the port, on the nebula interface only
      modules.services.nebula.firewall.inbound = mapAttrsToList (host: _: {
        inherit port host;
        proto = "tcp";
      }) cfg.server.devices;


      systemd.services.local-ddns-server = {
        description = "Updates local.<host> records for nebula devices";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        environment.SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
        serviceConfig = {
          ExecStart = "${lib.getExe pkgs.python3} -I ${./local-ddns.py} ${serverConfig}";
          LoadCredential = "cloudflare:${config.age.secrets.cloudflareDnsApiToken.path}";
          Restart = "on-failure";
          RestartSec = "10s";

          # hardened with AI
          DynamicUser = true;
          CapabilityBoundingSet = "";
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          MemoryMax = "128M";
          PrivateDevices = true;
          ProcSubset = "pid";
          ProtectClock = true;
          ProtectControlGroups = true;
          ProtectHome = true;
          ProtectHostname = true;
          ProtectKernelLogs = true;
          ProtectKernelModules = true;
          ProtectKernelTunables = true;
          ProtectProc = "invisible";
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_UNIX"
          ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          SystemCallArchitectures = "native";
          SystemCallFilter = [
            "@system-service"
            "~@privileged"
          ];
        };
      };
    })

    (mkIf cfg.client.enable {
      assertions = [
        {
          assertion = config.modules.services.nebula.enable;
          message = "local-ddns.client needs nebula to reach the server.";
        }
      ];

      systemd.services.local-ddns-client = {
        description = "Send this host's LAN ip to the local-ddns server";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = with pkgs; [
          curl
          iproute2
          jq
        ];

        # AI generated for ease, carefully reviewed and reworked
        script = ''
          # best default route on a real network card, so a vpn's default route can't win
          dev=
          for candidate in $(ip -4 -j route show default | jq -r 'sort_by(.metric // 0) | .[].dev'); do
            if [ -e "/sys/class/net/$candidate/device" ]; then
              dev=$candidate
              break
            fi
          done
          if [ -z "$dev" ]; then
            echo "no default route on a physical network card, skipping"
            exit 0
          fi
          ip=$(ip -4 -j addr show dev "$dev" scope global | jq -r '[.[].addr_info[]? | .local // empty][0] // empty')
          if [ -z "$ip" ]; then
            echo "no ipv4 on $dev, skipping"
            exit 0
          fi
          curl -sS --fail-with-body --noproxy '*' --max-time 60 -X PUT --data-raw "$ip" http://${cfg.serverAddress}:${toString port}/
        '';
        serviceConfig = {
          Type = "oneshot";
          DynamicUser = true;
          CapabilityBoundingSet = "";
          ProtectHome = true;
          PrivateDevices = true;
        };
      };

      systemd.timers.local-ddns-client = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "1min";
          OnUnitActiveSec = "5min";
        };
      };
    })
  ];
}
