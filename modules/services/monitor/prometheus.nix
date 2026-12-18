# Prometheus configuration
{
  config,
  lib,
  pkgs,
  secrets,
  ...
}:
let
  inherit (lib)
    mkIf
    mkMerge
    mapAttrsToList
    optionals
    optional
    ;
  inherit (lib.my.uptimewire) fleet;
  inherit (lib.my.blackbox) ctfchalls hostEndpoints traefikHosts;
  hasPersonalEndpoints = lib.hasAttrByPath [ "host" "blackboxPersonal" ] secrets;
  crowdsecFleet = lib.filterAttrs (_: host: host.crowdsec or false) fleet;
  thisNode = fleet."${config.networking.hostName}" or null;
  blackboxRelabelConfigs = [
    {
      source_labels = [ "__address__" ];
      target_label = "__param_target";
    }
    {
      source_labels = [ "__param_target" ];
      target_label = "instance";
    }
    {
      target_label = "__address__";
      replacement = "127.0.0.1:${toString lib.my.ports.prometheusBlackbox}";
    }
  ];
in
{
  options.modules.services.monitor.blackboxEndpoints = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          alias = lib.mkOption {
            type = lib.types.str;
            description = "Name shown in grafana for this probe.";
          };
          url = lib.mkOption {
            type = lib.types.str;
            description = "URL probed by blackbox (http_2xx).";
          };
        };
      }
    );
    default = [ ];
    description = "Endpoints served by this host, probed by every hub's blackbox exporter.";
  };

  config = mkMerge [
    # Enable Node Exporter on all fleet members
    (mkIf (thisNode != null) {
      services.prometheus.exporters = {
        node = {
          enable = true;
          enabledCollectors = [ "systemd" ];
          port = lib.my.ports.prometheusExporter;
        };
        blackbox = mkIf thisNode.isHub {
          enable = true;
          port = lib.my.ports.prometheusBlackbox;
          configFile = pkgs.writeText "blackbox.yml" ''
            modules:
              http_2xx:
                prober: http
                timeout: 5s
                http:
                  valid_http_versions: ["HTTP/1.1", "HTTP/2.0"]
                  valid_status_codes: []  # Defaults to 2xx
                  method: GET
          '';
        };

        # Only for devices running nginx
        nginx = mkIf config.services.nginx.enable {
          enable = true;
          port = lib.my.ports.prometheusNginx;
          scrapeUri = "http://127.0.0.1:${toString lib.my.ports.nginxStubStatus}/stub_status";
        };
      };
      # Allow prometheusExporter port in nebula's interface
      modules.services.nebula.firewall.inbound = [
        {
          port = lib.my.ports.prometheusExporter;
          proto = "tcp";
          group = "uptime";
        }
      ]
      ++ optional config.services.nginx.enable {
        port = lib.my.ports.nginxStubStatus;
        proto = "tcp";
        group = "uptime";
      }
      ++ optional thisNode.crowdsec {
        port = lib.my.ports.prometheusCrowdsec;
        proto = "tcp";
        group = "uptime";
      };
    })

    # Enable Prometheus Server on hubs
    (mkIf (thisNode != null && thisNode.isHub) {
      age.secrets.blackboxPersonal = mkIf hasPersonalEndpoints {
        file = secrets.host.blackboxPersonal;
        # file_sd picks its parser from the extension
        path = "/run/blackbox-personal.json";
        owner = "prometheus";
        group = "prometheus";
        mode = "0440";
      };

      services.prometheus = {
        enable = true;
        port = lib.my.ports.prometheusServer;
        globalConfig.scrape_interval = "15s";
        retentionTime = "1y";

        scrapeConfigs = [
          {
            job_name = "uptimewire-fleet";
            static_configs = mapAttrsToList (name: data: {
              targets = [ "${data.ip}:${toString lib.my.ports.prometheusExporter}" ];
              labels = {
                alias = name;
              };
            }) fleet;
          }
          {
            job_name = "uptimewire-fleet-nebula";
            static_configs = mapAttrsToList (name: _data: {
              # Considering hostname.andrecadete.com contains nebula's IP addresses.
              targets = [ "${name}.andrecadete.com:${toString lib.my.ports.prometheusExporter}" ];
              labels = {
                alias = name;
              };
            }) fleet;
          }
        ]
        ++ optionals config.modules.services.nginx.enable [
          {
            job_name = "uptimewire-fleet-nginx";
            static_configs = mapAttrsToList (name: data: {
              targets = [ "${data.ip}:${toString lib.my.ports.prometheusNginx}" ];
              labels = {
                alias = name;
              };
            }) fleet;
          }
          {
            job_name = "uptimewire-fleet-nebula-nginx";
            static_configs = mapAttrsToList (name: _data: {
              # Considering hostname.andrecadete.com contains nebula's IP addresses.
              targets = [ "${name}.andrecadete.com:${toString lib.my.ports.prometheusNginx}" ];
              labels = {
                alias = name;
              };
            }) fleet;
          }
        ]
        ++ optionals (crowdsecFleet != { }) [
          {
            job_name = "uptimewire-fleet-crowdsec";
            static_configs = mapAttrsToList (name: data: {
              targets = [ "${data.ip}:${toString lib.my.ports.prometheusCrowdsec}" ];
              labels = {
                alias = name;
              };
            }) crowdsecFleet;
          }
          {
            job_name = "uptimewire-fleet-nebula-crowdsec";
            static_configs = mapAttrsToList (name: _data: {
              # Considering hostname.andrecadete.com contains nebula's IP addresses.
              targets = [ "${name}.andrecadete.com:${toString lib.my.ports.prometheusCrowdsec}" ];
              labels = {
                alias = name;
              };
            }) crowdsecFleet;
          }
        ]
        ++ [
          {
            job_name = "ctf-challs-https";
            metrics_path = "/probe";
            params = {
              module = [ "http_2xx" ];
            };
            static_configs = ctfchalls;
            relabel_configs = blackboxRelabelConfigs;
          }
          {
            job_name = "host-endpoints-https";
            metrics_path = "/probe";
            params = {
              module = [ "http_2xx" ];
            };
            static_configs = builtins.map (endpoint: {
              targets = [ endpoint.url ];
              labels.alias = endpoint.alias;
            }) hostEndpoints;
            relabel_configs = blackboxRelabelConfigs;
          }
        ]
        ++ optional (traefikHosts != [ ]) {
          job_name = "traefik-endpoints-https";
          metrics_path = "/probe";
          params = {
            module = [ "http_2xx" ];
          };
          http_sd_configs = map (host: {
            url = "http://${fleet.${host}.ip}:${toString lib.my.ports.blackboxTraefikTargets}/targets.json";
          }) (builtins.filter (host: fleet ? ${host}) traefikHosts);
          relabel_configs = blackboxRelabelConfigs;
        }
        # Personal endpoints are kept out of the (public) config and nix store:
        # prometheus reads them at runtime from the agenix-decrypted file_sd file.
        ++ optional hasPersonalEndpoints {
          job_name = "personal-endpoints-https";
          metrics_path = "/probe";
          params = {
            module = [ "http_2xx" ];
          };
          file_sd_configs = [ { files = [ config.age.secrets.blackboxPersonal.path ]; } ];
          relabel_configs = blackboxRelabelConfigs;
        };
      };

    })
  ];
}
