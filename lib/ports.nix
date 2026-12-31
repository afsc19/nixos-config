{ ... }:
{
  # Keep a list of ports in a single file to make it easier to keep
  # track of assigned ports across all profiles/modules
  ports = {
    ssh = 22;
    smtp = 25;
    dns = 53;
    http = 80;
    https = 443;
    smtpSubmissionTls = 465;
    smtpSubmission = 587;

    mdnsGoogleCast = 5353;

    nebula = 4242;

    # Monitoring
    grafana = 3000;
    prometheusCrowdsec = 6060;
    crowdsecLAPI = 7421;
    crowdsecAppSec = 7422;
    virtualhere = 7575;
    komodoPeriphery = 8120;
    prometheusServer = 9090;
    cockpit = 9091;
    prometheusExporter = 9100;
    prometheusNginx = 9113;
    prometheusNginxVisitors = 9114;
    prometheusBlackbox = 9115;
    komodoCore = 9120;

    # A more reserved alternative to 8080
    nginxStubStatus = 18080;
    stalwartHttp = 18081;
    # when behind traefik
    nginxBackend = 18082;
    # traefik API, loopback only
    traefikApi = 18083;
    # traefik docker routers as prometheus http_sd targets, for fleet only
    blackboxTraefikTargets = 18084;
    # second traefik reading podman labels, loopback only
    traefikPodman = 18085;
    traefikPodmanApi = 18086;
    traefikPodmanPing = 18087;
    # nginx access log stream (syslog over udp) for the visitors exporter, loopback only
    nginxVisitorsSyslog = 18088;
    # traefik https entrypoint without the crowdsec bouncer (ctf challs), loopback only
    traefikChall = 18089;
    localDdns = 18090;

    mc = 25565;

    ctfd = 50200;
    wastebin = 50201;
    chhotoUrl = 50202;
    changedetection = 50203;
    pairdrop = 50204;
    send = 50205;
    sendRedis = 50206;

    # 51820 is wireguard's default, let's start at 30 to be sure
    wireguardUptimeWire = 51830;
  };
}
