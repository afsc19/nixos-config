# Grub 2 configuration with fake secure boot (Only avoids secure boot violations)
{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkIf mkDefault;
in
{

  # Use sbctl verify, sbctl status, to check if it's working.
  boot.loader.systemd-boot.enable = false;
  boot.loader.grub = {
    enable = true;
    device = "nodev";
    efiSupport = true;
    useOSProber = mkDefault false;
    default = "saved";

    dedsec-theme = {
      enable = true;
      style = "firewall";
      icon = "white";
      resolution = "1440p";
    };

    extraEntries = mkIf config.boot.loader.efi.canTouchEfiVariables ''
      menuentry "UEFI Firmware Settings" {
        fwsetup
      }
    '';

    # Crucial for Plymouth: Pass the correct video mode from GRUB to the kernel
    gfxmodeEfi = "auto";
    gfxpayloadEfi = "keep";

    extraInstallCommands = ''
      set -e
      if [ -f "${config.my.bootloader.pkiBundle}/keys/db/db.key" ]; then
        # only touch nixos grub, the esp may be shared with other os
        for f in ${config.boot.loader.efi.efiSysMountPoint}/EFI/NixOS*/grubx64.efi; do
          echo "[secureboot] Patching and signing $f"
          # Patch "SecureBoot" -> "SecureB00t" (Both UTF-16LE and ASCII)
          ${pkgs.perl}/bin/perl -0777 -pi -e 's/\x53\x00\x65\x00\x63\x00\x75\x00\x72\x00\x65\x00\x42\x00\x6F\x00\x6F\x00\x74/\x53\x00\x65\x00\x63\x00\x75\x00\x72\x00\x65\x00\x42\x00\x30\x00\x30\x00\x74/g; s/SecureBoot/SecureB00t/g' "$f"
          # Remove explicitly patched grub from db first (to avoid digest errors)
          ${pkgs.sbctl}/bin/sbctl remove-file "$f" || true
          ${pkgs.sbctl}/bin/sbctl sign -s "$f"
        done

        # kernels stay on /boot, which isn't necessarily the esp
        if [ -d /boot/kernels ]; then
          ${pkgs.findutils}/bin/find /boot/kernels -type f -name "*bzImage" -exec ${pkgs.sbctl}/bin/sbctl sign -s {} \;
        fi
      else
        echo "[secureboot] keys missing; skipping signing."
      fi
    '';
  };

  environment.systemPackages = with pkgs; [
    sbctl
  ];
}
