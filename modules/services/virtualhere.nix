# VirtualHere usb server (generic static binary stored in a persistent path)
# setup with
# sudo curl -fSL https://www.virtualhere.com/sites/default/files/usbserver/vhusbdx86_64 -o /var/lib/virtualhere/vhusbdx86_64 && sudo chmod 0755 /var/lib/virtualhere/vhusbdx86_64
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  cfg = config.modules.services.virtualhere-server;

  defaultBinary =
    {
      x86_64-linux = "vhusbdx86_64";
      aarch64-linux = "vhusbdarm64";
    }
    .${pkgs.stdenv.hostPlatform.system} or "vhusbdx86_64";

  binaryPath = "${cfg.dataDir}/${cfg.binaryName}";
  configPath = "${cfg.dataDir}/config.ini";
  hasAllowedHosts = cfg.allowedHosts != [ ];

  toggleScript = pkgs.writeShellApplication {
    name = "vh-toggle";
    runtimeInputs = [ pkgs.systemd ] ++ lib.optional config.my.hardware.graphical pkgs.libnotify;
    text = ''
      notify() {
        ${lib.optionalString config.my.hardware.graphical ''
          notify-send -a "VirtualHere" "$1" "$2" 2>/dev/null || true
        ''}
        printf '%s: %s\n' "$1" "$2"
      }

      if systemctl is-active --quiet virtualhere-server.service; then
        systemctl stop virtualhere-server.service
        notify "VirtualHere stopped" "USB server is no longer listening on port ${toString cfg.port}."
      else
        if [ ! -x ${lib.escapeShellArg binaryPath} ]; then
          notify "VirtualHere binary missing" "Expected executable at ${binaryPath}"
          exit 1
        fi
        systemctl start virtualhere-server.service
        notify "VirtualHere started" "USB server is listening on tcp port ${toString cfg.port}."
      fi
    '';
  };
in
{
  options.modules.services.virtualhere-server = {
    enable = mkEnableOption "VirtualHere USB Server";

    autoStart = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to start virtualhere-server automatically at boot. Leave false for manual toggling.";
    };

    dataDir = mkOption {
      type = types.str;
      default = "/var/lib/virtualhere";
      description = "Persistent directory holding the VirtualHere binary, config.ini, and license state.";
    };

    binaryName = mkOption {
      type = types.str;
      default = defaultBinary;
      description = "Filename of the generic VirtualHere server binary inside dataDir."; # stock one is set in defaultBinary
    };

    port = mkOption {
      type = types.port;
      default = lib.my.ports.virtualhere;
      description = "TCP port VirtualHere listens on (must match ServerPort in config.ini if changed from 7575).";
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to open the VirtualHere TCP port on all interfaces.";
    };

    allowedHosts = mkOption {
      type = types.listOf types.str;
      default = [ "local.calidor.andrecadete.com" ]; # hostnames are resolved dynamically on service start btw
      example = [ "local.calidor.andrecadete.com" ];
      description = "IPv4 addresses, CIDRs, or hostnames allowed to reach the VirtualHere tcp port while the service is running.";
    };

    openNebula = mkOption {
      type = types.bool;
      default = config.modules.services.nebula.enable;
      description = "Whether to allow the VirtualHere tcp port over Nebula (when Nebula is enabled).";
    };

    tlpUsbDenylist = mkOption {
      type = types.listOf types.str;
      default = [
        "046d:c261"
        "046d:c262"
      ];
      description = "USB vendor:product IDs excluded from TLP autosuspend when TLP is enabled (defaults to Logitech G920 Xbox/HID modes).";
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Additional command-line arguments passed to the VirtualHere server.";
    };
  };

  config = mkIf cfg.enable {
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0755 root root -"
    ];

    systemd.services.virtualhere-server = {
      description = "VirtualHere USB Server";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = lib.optional cfg.autoStart "multi-user.target";

      path = lib.optionals hasAllowedHosts (with pkgs; [
          coreutils
          gawk
          getent
          iptables
        ]);

      # avoid crash
      unitConfig.ConditionPathExists = binaryPath;

      # virtualhere-fw like nixos-fw
      # resolves dns when runs and adds ips
      preStart = lib.optionalString hasAllowedHosts ''
        iptables -N virtualhere-fw 2>/dev/null || true
        iptables -F virtualhere-fw
        iptables -C nixos-fw -j virtualhere-fw 2>/dev/null || iptables -I nixos-fw 1 -j virtualhere-fw

        for host in ${lib.concatMapStringsSep " " lib.escapeShellArg cfg.allowedHosts}; do
          if [[ "$host" =~ ^[0-9]+(\.[0-9]+){3}(/[0-9]+)?$ ]]; then
            ips="$host"
          else
            ips=$(getent ahostsv4 "$host" | awk '{ print $1 }' | sort -u || true)
          fi

          if [ -z "$ips" ]; then
            echo "virtualhere-server: warning: could not resolve '$host', skipping LAN allow rule" >&2
            continue
          fi

          for ip in $ips; do
            iptables -A virtualhere-fw -p tcp --dport ${toString cfg.port} -s "$ip" -j nixos-fw-accept
          done
        done
      '';

      postStop = lib.optionalString hasAllowedHosts "iptables -F virtualhere-fw 2>/dev/null || true";

      serviceConfig = {
        Type = "simple";
        WorkingDirectory = cfg.dataDir;
        ExecStart = lib.concatStringsSep " " ([ binaryPath "-c" configPath ] ++ map lib.escapeShellArg cfg.extraArgs); # deconcatmaxxing
        Restart = "on-failure";
        RestartSec = "5s";
        KillSignal = "SIGINT";
        TimeoutStopSec = "10s";
      };
    };

    # allow wheel users to start stop and restart only virtualhere-server without a password prompt
    security.polkit = {
      enable = true;
      extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" && action.lookup("unit") == "virtualhere-server.service" && subject.isInGroup("wheel")) {
            return polkit.Result.YES;
          }
        });
      '';
    };

    environment.systemPackages = [ toggleScript ];

    hm.programs.zsh.shellAliases = {
      vh-on = "systemctl start virtualhere-server.service";
      vh-off = "systemctl stop virtualhere-server.service";
      vh-status = "systemctl status virtualhere-server.service --no-pager";
      vh-toggle = "vh-toggle";
    };

    hm.xdg.desktopEntries.virtualhere-toggle = mkIf config.my.hardware.graphical {
      name = "VirtualHere USB Server (Toggle)";
      comment = "Start or stop the VirtualHere USB Server";
      exec = "${lib.getExe toggleScript}";
      icon = "drive-removable-media-usb"; # TODO add this to options?
      terminal = false;
      categories = [
        "Utility"
        "System"
      ];
    };

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.port ];
    networking.firewall.extraStopCommands = mkIf hasAllowedHosts ''
      iptables -D nixos-fw -j virtualhere-fw 2>/dev/null || true
      iptables -F virtualhere-fw 2>/dev/null || true
      iptables -X virtualhere-fw 2>/dev/null || true
    '';

    modules.services.nebula.firewall.inbound = mkIf (cfg.openNebula && config.modules.services.nebula.enable) [
      {
        port = cfg.port;
        proto = "tcp";
        group = "calidor";
      }
    ];

    services.tlp.settings.USB_DENYLIST = mkIf (cfg.tlpUsbDenylist != [ ] && config.services.tlp.enable) (
      lib.concatStringsSep " " cfg.tlpUsbDenylist
    );
  };
}
