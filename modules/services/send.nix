# send (firefox send fork)
# https://github.com/timvisee/send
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

  cfg = config.modules.services.send;
  port = lib.my.ports.send;
  redisPort = lib.my.ports.sendRedis;
in
{
  options.modules.services.send = {
    enable = mkEnableOption "send file sharing";
    domain = mkOption {
      type = types.str;
      default = "send.andrecadete.com";
      description = "Public hostname of send";
    };
    maxFileSize = mkOption {
      type = types.ints.positive;
      default = 2 * 1024 * 1024 * 1024; # 2GiB
      description = "Maximum upload size in bytes";
    };
    title = mkOption {
      type = types.str;
      default = "afsc's send";
      description = "Page title";
    };
  };

  config = mkIf cfg.enable {
    services.send = {
      enable = true;
      inherit port;
      baseUrl = "https://${cfg.domain}";
      redis.port = redisPort;
      environment = {
        CUSTOM_TITLE = cfg.title;
        MAX_FILE_SIZE = cfg.maxFileSize;
      };
    };

    # send never deletes files that expire by time, redis just forgets them (garbage maxxing in the big 26)
    systemd.services.send-cleanup = {
      description = "Delete expired send uploads";
      after = [ "redis-send.service" ];
      path = [
        config.services.redis.package
        pkgs.findutils
      ];
      serviceConfig = {
        Type = "oneshot";
        DynamicUser = true;
        User = "send";
        StateDirectory = "send";
        UMask = "0077";
      };
      script = ''
        dir=/var/lib/send/uploads
        [ -d "$dir" ] || exit 0

        # files are named <days>-<id>, skip recent ones since redis only learns about them after the upload
        # i assume 60mins is enough for any upload lol
        find "$dir/" -maxdepth 1 -type f -mmin +60 -print0 | while IFS= read -r -d "" file; do
          name=''${file##*/}
          # only delete on an explicit 0, so nothing is lost if redis is down
          if [ "$(redis-cli -h localhost -p ${toString redisPort} exists "''${name#*-}")" = 0 ]; then
            rm -f -- "$file"
          fi
        done
      '';
    };
    systemd.timers.send-cleanup = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
      };
    };

    modules.services.traefik.exposedServices = mkIf config.modules.services.traefik.enable [
      {
        serverName = cfg.domain;
        inherit port;
      }
    ];

    modules.services.monitor.blackboxEndpoints = [
      {
        alias = "send";
        url = "https://${cfg.domain}";
      }
    ];
  };
}
