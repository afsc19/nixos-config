# direnv + nix-direnv, auto loads project flakes (use flake in .envrc)
{
  lib,
  config,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.shell.direnv;
in
{
  options.modules.shell.direnv.enable = mkEnableOption "direnv";

  config.hm = mkIf cfg.enable {
    programs.direnv = {
      enable = true;
      # caches the dev shell so it doesn't re-evaluate every cd
      nix-direnv.enable = true;
      enableZshIntegration = true;
      silent = true;
    };
  };
}
