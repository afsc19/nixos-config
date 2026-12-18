# Equibop configuration
{
  config,
  lib,
  inputs,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.graphical.equicord;
in
{
  options.modules.graphical.equicord.enable = mkEnableOption "Nixcord Equicord";

  config.hm = mkIf cfg.enable {
    imports = [ inputs.nixcord.homeModules.nixcord ];
    programs.nixcord = {
      enable = true;
      discord = {
        # electron
        # FIXME VA-API hardware video decode on the Intel iGPU crashes SIGTRAP when a gif loads
        # electron.commandLineArgs = [ "--disable-accelerated-video-decode" ];
        # electron.clientMod = "equicord";

        # native (phoenix)
        phoenix = {
          enable = true;
          clientMod = "equicord";
          # clientMod = null;
          patch.enable = true;

          # FIXME TEMP phoenix patch wasn't working except on dev
          package = inputs.nixcord.packages.${pkgs.stdenv.hostPlatform.system}.discord-phoenix-development;
        };
      };
      config = {
        autoUpdate = true;
        plugins.equicordPhoenix = {
          # fakeNitro.enable = true;
          # noNitroUpsell.enable = true;
          # # FIXME temp Questify depends on AudioPlayerAPI, which breaks notification sounds (as of 14/10/2026)
          # # questify.enable = true;
          # spotifyCrack = {
          #   enable = true;
          #   noSpotifyAutoPause = true;
          # };
          # musicControls.enable = false;
          # channelTabs.enable = false;
          # showHiddenChannels.enable = true;
          # whoReacted.enable = true;
          # previewMessage.enable = true;
          # fixSpotifyEmbeds.enable = true;
          # disableCallIdle.enable = true;
          # iRememberYou.enable = true;
          # messageLoggerEnhanced.enable = true;
          # permissionsViewer.enable = true;
        };
      };
    };
  };
}
