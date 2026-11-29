{
  pkgs,
  config,
  lib,
  user,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.hardware.razer;

in
{
  options.modules.hardware.razer.enable = mkEnableOption "razer";

  config = mkIf cfg.enable {
    hardware.openrazer = {
      enable = true;
      users = [ user ];
      packages.kernel = config.boot.kernelPackages.openrazer.overrideAttrs (_: {
        inherit (pkgs.unstable.linuxPackages.openrazer) version src;
      });
      packages.daemon = pkgs.python3Packages.openrazer-daemon.overrideAttrs (_: {
        inherit (pkgs.unstable.openrazer-daemon) version src;
      });
    };

    environment.systemPackages = with pkgs; [
      polychromatic
    ];
  };
}
