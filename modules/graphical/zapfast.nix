# Whatsapp
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.graphical.zapfast;
in
{
  options.modules.graphical.zapfast.enable = mkEnableOption "Zapfast";

  config = mkIf cfg.enable {
    hm.home.packages = with pkgs.unstable; [
      zapfast
    ];
  };
}
