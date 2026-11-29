# VMWare Workstation configuration.
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.virtualization.vmware;
in
{
  options.modules.virtualization.vmware.enable = mkEnableOption "vmware";

  config = mkIf cfg.enable {
    virtualisation.vmware.host.enable = true;

    # nixpkgs vmware modules don't ship the .ko.cer files the module aggregator expects on kernel 7.3
    # impact is empty certs let the build pass and the modules just stay unsigned
    nixpkgs.overlays = [
      (_: prev: {
        linuxPackages_latest = prev.linuxPackages_latest.extend (
          _: lp: {
            vmware = lp.vmware.overrideAttrs (old: {
              postInstall = (old.postInstall or "") + ''
                for ko in $out/lib/modules/*/misc/*.ko; do
                  touch "$ko.cer"
                done
              '';
            });
          }
        );
      })
    ];
  };
}
