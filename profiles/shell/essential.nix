{
  pkgs,
  ...
}:
{
  # Essential System packages
  environment.systemPackages = with pkgs; [
    # Basic
    vim
    bat
    zig
    wget
    killall
    git
    gh
    tmux

    # Nix
    nixfmt
    nixfmt-tree
    nix-tree

    # Archives
    zip
    unzip
    unrar
    gzip
    gnutar
    xz
    p7zip
    _7zz

    # Disk
    ncdu

    # Transfer / backup
    rsync
    rclone
    restic

    # Utils
    ripgrep
    gnugrep
    binutils
    coreutils
    findutils
    exiftool

    # Misc
    fastfetch
    fetch # animated 3D fetch
    file
    which
    tree
    tldr
    gnused
    gawk
    zstd
    gnupg
    jq # json

    # Networking tools
    mtr # A network diagnostic tool
    iperf3
    dnsutils # `dig` + `nslookup`
    doggo # better `dig`
    ldns # replacement of `dig`, it provides the command `drill`
    aria2 # A lightweight multi-protocol & multi-source command-line download utility
    socat # replacement of openbsd-netcat
    nmap # A utility for network discovery and security auditing
    ipcalc # it is a calculator for the IPv4/v6 addresses
    iw # Wireless interfaces
    tcpdump # To sniff tcp connections
    openssl # To diagnose SSL/TLS

    # Monitoring tools
    btop # replacement of htop/nmon
    iotop # io monitoring
    iftop # network monitoring

    # System call monitoring
    strace # system call monitoring
    ltrace # library call monitoring
    lsof # list open files

    # System tools
    sysstat
    lm_sensors # for `sensors` command
    ethtool
    pciutils # lspci
    usbutils # lsusb
    efibootmgr # manage uefi boot entries

    # nix related
    #
    # it provides the command `nom` works just like `nix`
    # with more details log output
    nix-output-monitor
    agenix

    kitty.terminfo

    # copy stdin to the local terminal's clipboard via OSC 52 (ssh)
    # cat to_download.txt | osc-copy
    (writeShellScriptBin "osc-copy" ''
      printf '\e]52;c;%s\a' "$(base64 -w0)"
    '')
  ];
}
