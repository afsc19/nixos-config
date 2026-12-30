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

  secretsDir = "/var/lib/send-secrets";
  generatedFile = "${secretsDir}/secrets.env";
  envFile = if cfg.unlockEnvFile != null then cfg.unlockEnvFile else generatedFile;

  # adds the /unlock page and the upload check
  # only touches server js, so patch the cached build instead of rebuilding everything
  package =
    pkgs.runCommand "send-unlock-${pkgs.send.version}"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta.mainProgram = "send";
      }
      ''
        mkdir -p $out/lib/node_modules
        cp -r ${pkgs.send}/lib/node_modules/send $out/lib/node_modules/
        chmod -R u+w $out
        patch -p1 -d $out/lib/node_modules/send < ${./send-unlock.patch}
        makeWrapper ${lib.getExe pkgs.nodejs} $out/bin/send \
          --add-flags $out/lib/node_modules/send/server/bin/prod.js \
          --set NODE_ENV production
      '';
in
{
  options.modules.services.send = {
    enable = mkEnableOption "send file sharing";
    domain = mkOption {
      type = types.str;
      default = "send.andrecadete.com";
      description = "Public hostname of send";
    };
    vpnDomain = mkOption {
      type = types.str;
      default = "send.${config.networking.hostName}.andrecadete.com";
      description = "Hostname resolving to the vpn ip so uploads need no password through it";
    };
    unlockEnvFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = "/run/agenix/sendEnv";
      description = ''
        Env file containing UNLOCK_KEY=<password>, a random one is generated into ${generatedFile} when null.
        Only browsers that entered it at /unlock, or vpn clients, can upload, see send-unlock.patch.
      '';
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
      inherit port package;
      environmentFile = envFile;
      baseUrl = "https://${cfg.domain}";
      redis.port = redisPort;
      environment = {
        CUSTOM_TITLE = cfg.title;
        UPLOAD_CIDRS = "192.168.100.0/24";
        MAX_FILE_SIZE = cfg.maxFileSize;
        MAX_EXPIRE_SECONDS = 31536000; # 1 year
        MAX_DOWNLOADS = 1000000;
        EXPIRE_TIMES_SECONDS = "300,3600,86400,604800,2592000,31536000,9999999999999";
        DOWNLOAD_COUNTS = "1,2,5,20,100,1000,10000,999999999";
      };
    };

    systemd.services.send = mkIf (cfg.unlockEnvFile == null) {
      requires = [ "send-secrets.service" ];
      after = [ "send-secrets.service" ];
    };

    # without unlockEnvFile the password is generated once, read it with: sudo cat ${generatedFile}
    systemd.services.send-secrets = mkIf (cfg.unlockEnvFile == null) {
      description = "Generate the send unlock password";
      wantedBy = [ "multi-user.target" ];
      before = [ "send.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "send-secrets";
        StateDirectoryMode = "0700";
        UMask = "0077";
      };
      script = ''
        if [ ! -f ${generatedFile} ]; then
          printf 'UNLOCK_KEY=%s\n' "$(${pkgs.openssl}/bin/openssl rand -hex 12)" > ${generatedFile}
        fi
      '';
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
      {
        serverName = cfg.vpnDomain;
        inherit port;
        nebulaOnly = true;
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
