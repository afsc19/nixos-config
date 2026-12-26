# encrypted notes
# obsidian on a gocryptfs vault
# backups are currently set to desolo
{
  pkgs,
  config,
  lib,
  secrets,
  user,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.util.notes;

  cipherDir = "${config.my.homeDirectory}/.notes.enc";
  plainDir = "${config.my.homeDirectory}/Notes";
  desoloHost = "desolo.andrecadete.com"; # nebula

  # unlock -> obsidian -> lock when it closes
  notes = pkgs.writeShellApplication {
    name = "notes";
    runtimeInputs = with pkgs; [
      gocryptfs
      obsidian
      util-linux
      zenity
    ];
    text = ''
      lock() {
        fusermount3 -u "${plainDir}" 2>/dev/null || fusermount -u "${plainDir}" || echo "WARNING: ${plainDir} is still unlocked" >&2
      }

      mkdir -p "${plainDir}"
      # pass popup if needed
      askpass=()
      [ -t 0 ] || askpass=(-extpass zenity -extpass --password -extpass --title=Notes)
      mountpoint -q "${plainDir}" || gocryptfs "''${askpass[@]}" "${cipherDir}" "${plainDir}"
      trap lock EXIT
      obsidian
    '';
  };
in
{
  options.modules.util.notes.enable = mkEnableOption "Encrypted notes (Obsidian + gocryptfs)";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.gocryptfs
      notes
    ];

    hm.xdg.desktopEntries.notes = {
      name = "Notes";
      exec = "notes";
      icon = "${pkgs.obsidian}/share/icons/hicolor/512x512/apps/obsidian.png";
      terminal = false;
      type = "Application";
      categories = [ "Office" ];
    };

    age.secrets.notesRestic = {
      file = secrets.personal.notesRestic;
      owner = user;
    };

    programs.ssh.knownHosts.desolo-nebula = {
      hostNames = [ desoloHost ];
      publicKey = lib.my.keys.hosts.desolo;
    };

    services.restic.backups.notes = {
      inherit user;
      initialize = true;
      paths = [ cipherDir ];
      repository = "sftp:${user}@${desoloHost}:backups/notes";
      passwordFile = config.age.secrets.notesRestic.path;
      timerConfig = {
        OnCalendar = "hourly";
        Persistent = true;
      };
      pruneOpts = [
        "--keep-hourly 24"
        "--keep-daily 30"
        "--keep-monthly 12"
      ];
    };

    services.restic.backups.notes-onedrive = mkIf config.modules.services.onedrive.enable {
      inherit user;
      initialize = true;
      paths = [ cipherDir ];
      repository = "rclone:${config.modules.services.onedrive.remoteName}:Documents/AFSC Home Lab/notes";
      rcloneConfigFile = "${config.my.homeDirectory}/.config/rclone/onedrive-rclone.conf";
      extraOptions = [ "rclone.program=${pkgs.rclone}/bin/rclone" ];
      passwordFile = config.age.secrets.notesRestic.path;
      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
        RandomizedDelaySec = "1h";
      };
      pruneOpts = [
        "--keep-daily 30"
        "--keep-weekly 12"
        "--keep-monthly 24"
      ];
    };
  };
}
