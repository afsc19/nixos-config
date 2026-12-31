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
          # clientMod = "equicord";
          patch.enable = true;

          # FIXME TEMP phoenix patch wasn't working except on dev or without clientMod (21/12/2026)
          clientMod = null;
          # niri's restricted socket (niri 26.12) stops discord from grabbing ctrl+` globally, which broke the vscode terminal shortcut as of 31/12/2026
          package =
            inputs.nixcord.packages.${pkgs.stdenv.hostPlatform.system}.discord-phoenix-development.overrideAttrs
              (old: {
                preFixup = ''
                  gappsWrapperArgs+=(--run ${lib.escapeShellArg ''
                    if [ -n "$WAYLAND_DISPLAY" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY-restricted" ]; then
                      export WAYLAND_DISPLAY="$WAYLAND_DISPLAY-restricted"
                    fi
                  ''})
                ''
                + old.preFixup;
              });
        };
      };
      config = {
        autoUpdate = true;
        plugins.equicordPhoenix = {
          fakeNitro.enable = true;
          noNitroUpsell.enable = true;
          # FIXME temp Questify depends on AudioPlayerAPI, which breaks notification sounds (as of 14/10/2026)
          # questify.enable = true;
          spotifyCrack = {
            enable = true;
            noSpotifyAutoPause = true;
          };
          musicControls.enable = false;
          channelTabs.enable = false;
          showHiddenChannels.enable = true;
          whoReacted.enable = true;
          previewMessage.enable = true;
          fixSpotifyEmbeds.enable = true;
          disableCallIdle.enable = true;
          iRememberYou.enable = true;
          messageLoggerEnhanced.enable = true;
          permissionsViewer.enable = true;
        };
      };
    };
  };
}
