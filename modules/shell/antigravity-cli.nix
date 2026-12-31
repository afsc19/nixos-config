# Antigravity CLI (agy) - Google's terminal-based AI coding agent (google's claude code)
# https://antigravity.google
{
  pkgs,
  config,
  lib,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.shell.antigravity-cli;
in
{
  options.modules.shell.antigravity-cli.enable = mkEnableOption "Antigravity CLI";

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs.unstable; [
      antigravity-cli
    ];
  };
}
