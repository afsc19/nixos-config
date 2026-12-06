# Spotifast
# https://github.com/crmne/spotifast
{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.graphical.music.spotifast;
in
{
  options.modules.graphical.music.spotifast.enable = mkEnableOption "Spotifast";

  config = mkIf cfg.enable {
    # spotify connect discovery uses mdns too
    networking.firewall.allowedUDPPorts = [ lib.my.ports.mdnsGoogleCast ];

    # overlaid with upstream's flake, see overlays/spotifast
    hm.home.packages = with pkgs.unstable; [
      spotifast
    ];
  };
}
