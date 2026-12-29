# Niri + Noctalia Desktop Environment
{
  inputs,
  pkgs,
  lib,
  configDir,
  user,
  ...
}:
let
  ptyxisTheme = "Argonaut";
  ptyxisProfileUUID = "23f46f5c-8d19-4c07-acab-7d4323234252";
in
{

  programs.niri.enable = true;
  # FIXME TEMP niri 26.12 for shm screencasts, fixes discord phoenix screen share (29/12/2026)
  programs.niri.package = pkgs.niri.overrideAttrs (
    final: _: {
      version = "26.12";
      src = pkgs.fetchFromGitHub {
        owner = "niri-wm";
        repo = "niri";
        tag = "v${final.version}";
        hash = "sha256-wEZbbqNJKD1faBXwjys5UPa6My0rahSmk6VC/nAy2A0=";
      };
      cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
        inherit (final) src;
        name = "niri-${final.version}-vendor";
        hash = "sha256-GlP/o9r1b2xsgH7Op26+zRV5KLZIFfyKJ64Tbe/GRT0=";
      };
    }
  );

  services.displayManager.noctalia-greeter = {
    enable = true;
    greeter-args = "-- --session niri";
    passwordless-sync-users = [ user ]; # auto_sync runs on every wallpaper change, skip the polkit password prompt
    settings = {
      session.default = "niri";
      cursor = {
        theme = "Bibata-Modern-Classic";
        size = 24;
        path = "${pkgs.bibata-cursors}/share/icons";
      };
      keyboard = {
        layout = "us";
      };
      appearance.password_style = "random";
      auth.allow_empty_password = false;
      idle.timeout = 60;
    };
  };

  # Copy user avatar to AccountsService so the greeter can read it
  system.activationScripts.user-avatar = lib.stringAfter [ "users" ] ''
        if [ -f /home/${user}/.face ]; then
          mkdir -p /var/lib/AccountsService/{icons,users}
          install -m 0644 /home/${user}/.face /var/lib/AccountsService/icons/${user}
          cat > /var/lib/AccountsService/users/${user} << 'EOF'
    [User]
    Icon=/var/lib/AccountsService/icons/${user}
    EOF
          chmod 0600 /var/lib/AccountsService/users/${user}
        fi
  '';

  # writable include for the whole touchpad section, only created if missing
  # TODO keep in sync with niri-touchpad-toggle below (cant merge blocks)
  systemd.tmpfiles.rules = [
    "f /home/${user}/.config/niri/touchpad.kdl 0644 ${user} users - input {\\n    touchpad {\\n        tap\\n        natural-scroll\\n        scroll-factor horizontal=2.5 vertical=2.5\\n        accel-profile \"adaptive\"\\n        accel-speed 0.7\\n    }\\n}\\n"
  ];

  hm.xdg.configFile."niri/config.kdl".source = ../../config/niri/config.kdl;
  hm.imports = [
    inputs.noctalia.homeModules.default
  ];
  hm.programs.noctalia = {
    enable = true;
    settings = {
      theme = {
        mode = "dark";
        source = "builtin";
        builtin = "Ayu";
      };
      wallpaper = {
        enabled = true;
        directory = "${configDir}/wallpapers";
        default.path = "${configDir}/wallpapers/dedsec1.jpg";
      };
      backdrop.enabled = true;
      battery.warning_threshold = 10;
      calendar = {
        enabled = true;
        refresh_minutes = 5;
        account.personal_google = {
          type = "google";
          name = "Personal Calendar";
        };
      };
      shell = {
        niri_overview_type_to_launch_enabled = true;
        time_format = "{:%H:%M:%S}";
        greeter_sync.auto_sync = true;
      };
      widget.clock.format = "{:%H:%M:%S}";
      widget.clock.anchor = true;

      bar.default.start = [
        "launcher"
        "wallpaper"
        "workspaces"
        "gap1"
        "cpu"
        "ram"
        "disk"
        "temp"
        "net-down"
        "net-up"
        "gap1"
      ];
      widget.gap1 = {
        type = "spacer";
        length = 5;
        expand = true;
      };
      widget.cpu = {
        type = "sysmon";
        stat = "cpu_usage";
        visualization = "gauge";
        show_value = true;
      };
      widget.ram = {
        type = "sysmon";
        stat = "ram_pct";
        visualization = "gauge";
        show_value = true;
      };
      widget.disk = {
        type = "sysmon";
        stat = "disk_used_pct";
        path = "/";
        visualization = "gauge";
        show_value = true;
      };
      widget.temp = {
        type = "sysmon";
        stat = "cpu_temp";
        visualization = "gauge";
        show_value = true;
      };
      widget."net-down" = {
        type = "sysmon";
        stat = "net_rx";
        visualization = "none";
        show_value = true;
      };
      widget."net-up" = {
        type = "sysmon";
        stat = "net_tx";
        visualization = "none";
        show_value = true;
      };

      system.monitor = {
        cpu_poll_seconds = 1.0;
        memory_poll_seconds = 1.0;
        network_poll_seconds = 1.0;
      };

      lockscreen = {
        enabled = true;
        blurred_desktop = true;
        blur_intensity = 0.8;
        tint_intensity = 0.5;
      };
      lockscreen_widgets = {
        enabled = true;
        widget_order = [ "clock" ];
        widget.clock = {
          type = "clock";
          cx = 200.0;
          cy = 80.0;
          settings = {
            clock_style = "digital";
            format = "{:%H:%M:%S}";
            background = false;
            shadow = true;
          };
        };
      };
      idle = {
        pre_action_fade_seconds = 5.0;
        behavior_order = [
          "dim_backlight"
          "idle_notification"
          "lock"
          "screen-off"
          "suspend"
        ];
        behavior = {
          dim_backlight = {
            timeout = 180;
            action = "command";
            command = "brightnessctl -s set 10%";
            resume_command = "brightnessctl -r";
            enabled = true;
          };
          idle_notification = {
            timeout = 545;
            action = "command";
            command = "notify-send 'Idle' 'Going idle'";
            resume_command = "notify-send 'Idle' 'Back from idle'";
            enabled = true;
          };
          lock = {
            timeout = 600;
            action = "lock";
            enabled = true;
          };
          screen-off = {
            timeout = 660;
            action = "screen_off";
            enabled = true;
          };
          suspend = {
            timeout = 900;
            action = "lock_and_suspend";
            enabled = true;
          };
        };
      };
    };
    checkConfig = true; # not necessary in nix, but it's here in case I change my mind
  };

  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };

  # noctalia widgets
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # map super to open overview
  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings = {
        global.overload_tap_timeout = 500;
        main.meta = "overload(meta, M-o)";
      };
    };
  };

  # touchpad palm rejection
  environment.etc."libinput/local-overrides.quirks".text = ''
    [Serial Keyboards]
    MatchUdevType=keyboard
    MatchName=keyd virtual keyboard
    AttrKeyboardIntegration=internal
  '';

  services.gnome.gnome-keyring.enable = true;
  programs.dconf.enable = true;
  services.gvfs.enable = true; # nautilus file manager

  xdg.portal = {
    enable = true;
    config.common.default = "*";
    config.niri = {
      "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
    };
    extraPortals = [
      pkgs.xdg-desktop-portal-gnome # Niri screencasts
      pkgs.xdg-desktop-portal-gtk # standard dialogues
    ];
  };

  # Custom systemd user unit to launch polkit-gnome (that was gnome's job)
  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    description = "polkit-gnome-authentication-agent-1";
    wantedBy = [ "graphical-session.target" ];
    wants = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };

  # 7. Utilities & Environment Variables
  environment.systemPackages = with pkgs; [
    (writeShellScriptBin "niri-touchpad-toggle" ''
      f="$HOME/.config/niri/touchpad.kdl"
      if grep -q flat "$f" 2>/dev/null; then
        profile=adaptive speed=0.5
      else
        profile=flat speed=1.0
      fi
      printf 'input {\n    touchpad {\n        tap\n        natural-scroll\n        scroll-factor horizontal=2.5 vertical=2.5\n        accel-profile "%s"\n        accel-speed %s\n    }\n}\n' "$profile" "$speed" > "$f"
      ${libnotify}/bin/notify-send "Touchpad" "$profile ($speed)"
    '')
    nautilus # file manager
    sushi # file previewer
    seahorse # graphical keyring manager
    qalculate-gtk
    ptyxis
    wl-clipboard
    grim
    slurp
    nwg-displays
    xwayland-satellite
    wl-mirror
    kitty

    # backup in case niri config fails to load
    alacritty
    fuzzel
  ];

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
  };

  # fallback dconf settings
  hm.dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      gtk-theme = "Catppuccin1-Yellow-Dark";
      icon-theme = "Papirus-Dark";
      cursor-theme = "Bibata-Modern-Classic";
      clock-show-seconds = true;
    };

    "org/gnome/desktop/peripherals/mouse" = {
      accel-profile = "flat";
    };

    # ptyxis style
    "org/gnome/Ptyxis" = {
      default-profile-uuid = ptyxisProfileUUID;
      profile-uuids = [ ptyxisProfileUUID ];
    };

    "org/gnome/Ptyxis/Profiles/${ptyxisProfileUUID}" = {
      label = "Default theme";
      palette = ptyxisTheme;
    };
  };

  xdg.terminal-exec = {
    enable = true;
    settings = {
      default = [ "kitty.desktop" ];
    };
  };

  hm.programs.kitty = {
    enable = true;
    settings = {
      confirm_os_window_close = 0;
      background_opacity = "0.7";
      tab_bar_edge = "top";
      tab_bar_style = "powerline";
      tab_bar_min_tabs = 1;
      tab_bar_margin_height = "0.0 4.0";
      active_tab_foreground = "#000000";
      active_tab_background = "#f9e2af";
      active_tab_font_style = "bold-italic";
      inactive_tab_foreground = "#cdd6f4";
      inactive_tab_background = "#313244";
      tab_bar_background = "#11111b";
      
      # allow remote programs over ssh to read+write the clipboard via OSC 52
      clipboard_control = "write-clipboard write-primary read-clipboard read-primary";
    };
  };

  hm.home.sessionVariables = {
    TERMINAL = "kitty";
    # use GNOME Secret Service keyring by gnome-keyring-daemon as org.freedesktop.secrets
    XDG_CURRENT_DESKTOP = "niri:GNOME";
  };
}
