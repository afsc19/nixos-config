# A CrowdSec as an Intrusion Prevention System (IPS) configuration
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    optionals
    ;

  cfg = lib.my.uptimewire.fleet."${config.networking.hostName}".crowdsec;
  nginxEnabled = config.modules.services.nginx.enable;
  traefikEnabled = config.modules.services.traefik.enable;
  traefikBouncerKeyFile = config.modules.services.traefik.crowdsec.lapiKeyFile;
in
{
  # Crowdsec is now declared in the uptimewire fleet
  # options.modules.services.ipsec.crowdsec.enable = mkEnableOption "CrowdSec IPS";

  config = mkIf cfg {
    # error fixing
    systemd.tmpfiles.rules = [
      "d /var/lib/crowdsec 0750 crowdsec crowdsec - -"
      "f /var/lib/crowdsec/online_api_credentials.yaml 0640 crowdsec crowdsec - -"
    ]
    ++ optionals traefikEnabled [
      "d ${dirOf traefikBouncerKeyFile} 0750 root traefik - -"
    ];

    services.crowdsec = {
      enable = true;
      package = pkgs.unstable.crowdsec;

      # use LAPI
      settings.config = {
        api = {
          server = {
            enable = true;
            listen_uri = "127.0.0.1:${toString lib.my.ports.crowdsecLAPI}";
            online_client.credentials_path = "/var/lib/crowdsec/online_api_credentials.yaml";
          };
          client.credentials_path = "/var/lib/crowdsec/local_api_credentials.yaml";
        };
        prometheus = {
          enabled = true;
          level = "full";
          listen_addr = "0.0.0.0";
          listen_port = lib.my.ports.prometheusCrowdsec;
        };
      };

      hub.collections = [
        "crowdsecurity/linux"
      ]
      ++ optionals nginxEnabled [
        "crowdsecurity/nginx"
      ]
      # appsec requests come from the traefik bouncer plugin
      ++ optionals traefikEnabled [
        "crowdsecurity/traefik"
        "crowdsecurity/appsec-virtual-patching"
        "crowdsecurity/appsec-generic-rules"
      ];

      settings.acquisitions = [
        # always ssh
        {
          source = "journalctl";
          journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
          labels.type = "syslog";
        }
        {
          source = "appsec";
          listen_addr = "127.0.0.1:${toString lib.my.ports.crowdsecAppSec}";
          appsec_configs = [ "crowdsecurity/appsec-default" ];
          labels.type = "appsec";
        }
      ]
      ++ optionals nginxEnabled [
        # nginx if enabled
        {
          source = "file";
          filenames = [
            "/var/log/nginx/access.log"
            "/var/log/nginx/error.log"
          ];
          labels.type = "nginx";
        }
      ]
      ++ optionals traefikEnabled [
        {
          source = "file";
          filenames = [ "/var/log/traefik/access.log" ];
          labels.type = "traefik";
        }
      ];
    };

    # the traefik bouncer needs lapi, so don't leave it down during activation
    systemd.services.crowdsec.stopIfChanged = false;

    services.crowdsec-firewall-bouncer = {
      enable = true;
      package = pkgs.unstable.crowdsec-firewall-bouncer;

      registerBouncer.enable = false;
      secrets.apiKeyPath = "/var/lib/crowdsec/firewall-bouncer.key";
    };

    # register the bouncer with a non-DynamicUser
    systemd.services.crowdsec-firewall-bouncer-setup = {
      description = "Generate CrowdSec Firewall Bouncer API Key";
      wants = [ "crowdsec.service" ];
      after = [ "crowdsec.service" ];
      before = [ "crowdsec-firewall-bouncer.service" ];
      # rerun whenever crowdsec restarts
      partOf = [ "crowdsec.service" ];
      wantedBy = [ "crowdsec-firewall-bouncer.service" ];
      path = [
        pkgs.crowdsec
        pkgs.coreutils
      ];
      script = ''
        KEY_FILE="/var/lib/crowdsec/firewall-bouncer.key"
        BOUNCER_NAME="nixos-firewall-bouncer"

        CSCLI="/run/current-system/sw/bin/cscli"

        if [ ! -s "$KEY_FILE" ]; then
          echo "generating bouncer API key..."
          tr -dc A-Za-z0-9 </dev/urandom | head -c 32 > "$KEY_FILE"
          chmod 0400 "$KEY_FILE"
          chown crowdsec:crowdsec "$KEY_FILE"
        fi

        # always re-sync the db with the key file, the db can get wiped while the key file sticks around
        $CSCLI bouncers delete "$BOUNCER_NAME" 2>/dev/null || true
        $CSCLI bouncers add "$BOUNCER_NAME" -k "$(cat "$KEY_FILE")"
      '';
      serviceConfig = {
        Type = "oneshot";
        User = "root";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
    # same thing for the traefik bouncer plugin, the key lands where traefik can read it
    systemd.services.crowdsec-traefik-bouncer-setup = mkIf traefikEnabled {
      description = "Generate CrowdSec Traefik Bouncer API Key";
      wants = [ "crowdsec.service" ];
      after = [ "crowdsec.service" ];
      before = [ "traefik.service" ];
      partOf = [ "crowdsec.service" ];
      wantedBy = [ "traefik.service" ];
      path = [ pkgs.coreutils ];
      script = ''
        KEY_FILE="${traefikBouncerKeyFile}"
        BOUNCER_NAME="nixos-traefik-bouncer"

        CSCLI="/run/current-system/sw/bin/cscli"

        if [ ! -s "$KEY_FILE" ]; then
          echo "generating traefik bouncer API key..."
          tr -dc A-Za-z0-9 </dev/urandom | head -c 32 > "$KEY_FILE"
          chmod 0440 "$KEY_FILE"
          chown root:traefik "$KEY_FILE"
        fi

        $CSCLI bouncers delete "$BOUNCER_NAME" 2>/dev/null || true
        $CSCLI bouncers add "$BOUNCER_NAME" -k "$(cat "$KEY_FILE")"
      '';
      serviceConfig = {
        Type = "oneshot";
        User = "root";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 10;
      };
    };

    # rw for cred files in /var/lib/crowdsec itself
    systemd.services.crowdsec.serviceConfig.ReadWritePaths = [ "/var/lib/crowdsec" ];
    systemd.services.crowdsec-setup.serviceConfig.ReadWritePaths = [ "/var/lib/crowdsec" ];

    systemd.services.crowdsec.serviceConfig.ExecStartPre = lib.mkAfter [
      (pkgs.writeShellScript "crowdsec-ensure-machine" ''
        MACHINE="${config.services.crowdsec.name}"
        CRED="${config.services.crowdsec.settings.config.api.client.credentials_path}"
        CSCLI="${lib.getExe' config.services.crowdsec.package "cscli"}"

        # always re-register, the db password and the creds file can drift apart and lapi isn't up yet to check
        # only crowdsec itself uses these creds so rotating them every start is fine
        $CSCLI machines add "$MACHINE" --auto --force --file "$CRED"
      '')
      (pkgs.writeShellScript "crowdsec-fix-lapi-url" ''
        CRED="${config.services.crowdsec.settings.config.api.client.credentials_path}"
        WANT="url: http://${config.services.crowdsec.settings.config.api.server.listen_uri}/"

        if [ -s "$CRED" ] && ! ${pkgs.gnugrep}/bin/grep -qxF "$WANT" "$CRED"; then
          echo "pointing lapi credentials at the current listen_uri..."
          # no sed -i, the sandbox kills it on fchown
          NEW=$(${pkgs.gnused}/bin/sed "s|^url: .*|$WANT|" "$CRED")
          printf '%s\n' "$NEW" > "$CRED"
        fi
      '')
    ];

    users.users.crowdsec.extraGroups =
      optionals nginxEnabled [ "nginx" ] ++ optionals traefikEnabled [ "traefik" ];

    # Whitelist local IPs to prevent CrowdSec from banning the host itself xD
    environment.etc."crowdsec/parsers/s02-enrich/my-whitelist.yaml".text = ''
      name: my/whitelist-local
      description: "Whitelist local IPs to prevent self-banning"
      whitelist:
        reason: "Trust self crawling"
        ip:
          - "127.0.0.1"
          - "::1"
        cidr:
          - "10.0.0.0/8"
          - "172.16.0.0/12"
          - "192.168.0.0/16"
    '';

    # ctf challs are meant to be attacked, so their traffic never counts towards a ban
    environment.etc."crowdsec/parsers/s02-enrich/my-endpoint-whitelist.yaml" = mkIf traefikEnabled {
      text = ''
        name: my/whitelist-endpoints
        description: "Ignore requests to specific endpoints"
        whitelist:
          reason: "CTF challenge and other traffic"
          expression:
            - evt.Meta.target_fqdn endsWith ".chall.ctf.andrecadete.com"
            - evt.Meta.target_fqdn == "drop.andrecadete.com" && evt.Meta.http_path in ["/config", "/server"]
      '';
    };

    # whitelist self's external ip (postoverflow stage) (checks right before ban)
    environment.etc."crowdsec/postoverflows/s01-whitelist/my-domain-whitelist.yaml".text = ''
      name: my/whitelist-domains
      description: "Whitelist self's external ip"
      whitelist:
        reason: "Trust self crawling"
        expression:
          # This does a DNS lookup of your domain and checks if the malicious IP matches it
          - evt.Overflow.Alert.Source.IP in LookupHost("world.${config.networking.hostName}.andrecadete.com")
    '';
  };
}
