# Laptop PC
{
  profiles,
  pkgs,
  ...
}:

{

  # --- Network ---
  networking.networkmanager.enable = true;

  # --- Time ---
  time.timeZone = "Europe/Lisbon";

  modules = {
    # Audio enabled in the corresponding profile.
    graphical = {
      # Browsers enabled in the corresponding profile.
      # Discord enabled in the corresponding profile.
      # Editors enabled in the corresponding profile.
      music = {
        spotify.enable = true;
        spotifast.enable = true;
        # hiresti.enable = true;
      };
      # androidstudio.enable = true;
      antigravity-hub.enable = true;
      archi.enable = true;
      camunda.enable = true;
      enterprise-architect.enable = true;
      # gnome.enable = true;
      gtk.enable = true;
      obs.enable = true;
      office.enable = true;
      qt.enable = true;
      reader.enable = true;
      remmina.enable = true;
      # rstudio.enable = true;
      stremio.enable = true;
      torrenting.enable = true;
      zapfast.enable = true;
    };
    laptop = {
      battery.enable = true;
      bluetooth.enable = true;
      lid-wakeups.enable = true;
      touchpad.enable = true;
    };
    services = {
      dnscrypt.enable = true;
      local-ddns.client.enable = true;
      monitor.uptimewire.enable = true;
      nebula.enable = true;
      openvpn.enable = true;
      onedrive = {
        enable = true;
        mountPoint = "OneDrive";
        remoteName = "onedrive"; # This must match secrets/personal/rclone
      };
      virtualhere-server = {
        enable = true;
        allowedHosts = [ "local.calidor.andrecadete.com" ];
      };
    };
    shell = {
      antigravity-cli.enable = true;
      claude-code.enable = true;
      direnv.enable = true;
      freebuff.enable = true;
      git.enable = true;
      opencode.enable = true;
      yazi = {
        enable = true;
        installDependencies = true;
      };
      zsh.enable = true;
    };
    util = {
      java.enable = true;
      notes.enable = true;
      python.enable = true;
      veracrypt.enable = true;
    };
    # Virtualization enabled in the laptop-virtualization profile
    virtualization = {
      distrobox = {
        enable = true;
        defaultBoxes = [
          {
            name = "arch";
            image = "docker.io/library/archlinux:latest";
          }
          {
            name = "kali";
            image = "docker.io/kalilinux/kali-rolling";
          }
        ];
      };
    };
    hardware = {
      asus.enable = true;
      razer.enable = true;
      intel.enable = true;
    };
    printing.enable = true;
    personal.enable = true;
    plymouth = {
      enable = true;
      themeName = "glitch";
    };
    thunderbolt.enable = true;
    xdg.enable = true;
  };

  imports = with profiles; [
    cybersec.all

    graphical.browsers
    graphical.discord
    graphical.disk-utils
    graphical.editors
    graphical.games
    graphical.neovim-personal
    graphical.niri
    graphical.video

    mobile.android-tools

    security.agenix
    security.securegrub

    services.ssh
    shell.essential
    audio
    laptop-virtualization
  ];

  # TEMP AD ctfs
  environment.systemPackages = with pkgs; [
    (python3.withPackages (ps: [
      ps.typer
      ps.rich
      ps.requests
      ps.pwntools
    ]))
  ];

  my.networking.wiredInterface = "eth1";
  my.networking.wirelessInterface = "wlo1";
  my.hardware = {
    laptop = true;
    batteryPowered = true;
    graphical = true;
    batteryChargeLimit = 75;
    batteryChargeThresholdRange = 3;
  };
  my.security.fido2.enable = true;
  boot.loader.timeout = 200;

  # use window's esp so it nevers hides (my bios lacking/bug?)
  boot.loader.efi.efiSysMountPoint = "/boot/efi";
  fileSystems."/boot/efi" = {
    device = "/dev/disk/by-uuid/A04D-DA50";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  # --- Firewall ---
  # Open ports in the firewall.
  #networking.firewall.allowedTCPPorts = [ ... ];
  # For Chromecast from chrome (defined in brave.nix)
  #networking.firewall.allowedUDPPortRanges = [ { from = 32768; to = 60999; } ];
  # Or disable the firewall altogether.
  #networking.firewall.enable = false;

  system.stateVersion = "26.11";
}
