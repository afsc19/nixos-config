# Antigravity hub - Google's desktop app for managing multiple AI agents
# https://antigravity.google
{
  pkgs,
  config,
  lib,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.graphical.antigravity-hub;
in
{
  options.modules.graphical.antigravity-hub.enable = mkEnableOption "Antigravity hub";

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs.unstable; [
      antigravity-hub
    ];
  };
}
