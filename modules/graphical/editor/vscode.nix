{
  pkgs,
  config,
  inputs,
  lib,
  vscodeAyuThemeDir,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf mkMerge;
  cfg = config.modules.graphical.editor.vscode;
  antigravityCfg = config.modules.graphical.editor.antigravity;

  ayu-high-contrast = pkgs.vscode-utils.buildVscodeExtension {
    name = "ayu-high-contrast-themes";
    src = vscodeAyuThemeDir;
    vscodeExtName = "ayu-high-contrast-themes";
    vscodeExtPublisher = "afsc19";
    vscodeExtUniqueId = "afsc19.ayu-high-contrast-themes";
    version = "1.0.0";
    pname = "ayu-high-contrast-themes";

    unpackPhase = ''
      cp -r $src extension
      chmod -R +w extension
      sourceRoot=extension
    '';

    # Manually install the extension since there's no build process
    buildPhase = ''
      runHook preBuild;
      mkdir -p "$out/vscode/extensions/afsc19.ayu-high-contrast-themes"
      cp -r * "$out/vscode/extensions/afsc19.ayu-high-contrast-themes"
      runHook postBuild;
    '';
  };

  userSettings = {
    "workbench.colorTheme" = "Ayu Dark Bordered High Contrast"; # Custom theme
    "editor.fontSize" = 14;
    "files.refactoring.autoSave" = true;
    "files.autoSave" = "afterDelay";

    "github.copilot.enable" = {
      "*" = false;
    };
    "git.autofetch" = true;
    "explorer.confirmDelete" = false;
    "editor.acceptSuggestionOnEnter" = "off";
    "explorer.confirmDragAndDrop" = false;
    "C_Cpp.clang_format_fallbackStyle" =
      "{BasedOnStyle: Google, IndentWidth: 4, ColumnLimit: 80, AllowShortBlocksOnASingleLine: Empty, AllowShortFunctionsOnASingleLine: Empty, AllowShortIfStatementsOnASingleLine: Never, AllowShortLoopsOnASingleLine: False}";
    "java.referencesCodeLens.enabled" = true;
    "javascript.suggest.completeFunctionCalls" = true;
    "editor.quickSuggestions" = {
      "other" = "off";
    };
    "[java]" = {
      "editor.defaultFormatter" = "redhat.java";
    };
    "[nix]" = {
      "editor.defaultFormatter" = "jnoortheen.nix-ide";
    };
    "[c]" = {
      "editor.defaultFormatter" = "ms-vscode.cpptools";
    };
    "[cpp]" = {
      "editor.defaultFormatter" = "ms-vscode.cpptools";
    };
    "makefile.configureOnOpen" = true;
    "editor.suggest.selectionMode" = "whenTriggerCharacter";
    "chat.tools.terminal.autoApprove" = {
      "zbarimg" = true;
      "strings" = true;
    };
    "keyboard.dispatch" = "keyCode";
    # smooth cursor + tweaks
    "editor.smoothScrolling" = true;
    "editor.cursorSmoothCaretAnimation" = "on";
    "workbench.list.smoothScrolling" = true;
    "terminal.integrated.smoothScrolling" = true;
    "editor.cursorBlinking" = "smooth";
    "terminal.integrated.cursorStyle" = "line";
    "terminal.integrated.cursorBlinking" = true;
  };

  # used by both vscode and antigravity
  sharedExtensions = with pkgs.unstable.vscode-extensions; [
      # Nix
      bbenoist.nix
      jnoortheen.nix-ide

      # env
      mkhl.direnv
      arrterian.nix-env-selector

      # Java
      redhat.java

      # Python
      ms-python.python
      ms-python.black-formatter

      # Rust
      rust-lang.rust-analyzer

      # direnv (loads project nix dev shells)

      # PDFs
      tomoki1207.pdf

      # HEX editor
      ms-vscode.hexeditor

      # CSV colors
      mechatroner.rainbow-csv

      # Markdown
      yzhang.markdown-all-in-one

      # TO DO highlighter
      gruntfuggly.todo-tree

      # Git tools
      eamodio.gitlens

      # Themes
      teabyii.ayu
      # FranRuizSantaclara.high-contrast-theme

      # Custom theme
      ayu-high-contrast

    ]
    # Extensions not packaged in nixpkgs (lowercase)
    ++ (with pkgs.nix-vscode-extensions.vscode-marketplace; [
      # KDL syntax
      kdl-org.kdl

      # Python indentation
      kevinrose.vsc-python-indent

      # JSON formatter
      meezilla.json

      # Astro language support
      astro-build.astro-vscode
    ]);

  # vscode only, some of the microsoft ones don't work in forks like antigravity
  vscodeExtensions = with pkgs.unstable.vscode-extensions; [
      # Claude
      anthropic.claude-code

      # C/C++
      ms-vscode.cpptools
      ms-vscode.cpptools-extension-pack
      ms-vscode.cmake-tools
      ms-vscode.makefile-tools

      # Python
      ms-python.debugpy
      ms-python.vscode-pylance
      ms-python.vscode-python-envs

      # Jupyter
      ms-toolsai.jupyter
      ms-toolsai.jupyter-keymap
      ms-toolsai.jupyter-renderers
      ms-toolsai.vscode-jupyter-cell-tags
      ms-toolsai.vscode-jupyter-slideshow

      # PowerShell
      ms-vscode.powershell

      # Live preview and collab
      ms-vscode.live-server
      ms-vsliveshare.vsliveshare
    ]
    ++ (with pkgs.nix-vscode-extensions.vscode-marketplace; [
      # C/C++ extras
      ms-vscode.cpp-devtools
      ms-vscode.cpptools-themes
    ]);

  # ms cpptools refuses to run outside of real vscode, so antigravity gets clangd
  antigravitySettings = removeAttrs userSettings [ "C_Cpp.clang_format_fallbackStyle" ] // {
    "[c]"."editor.defaultFormatter" = "llvm-vs-code-extensions.vscode-clangd";
    "[cpp]"."editor.defaultFormatter" = "llvm-vs-code-extensions.vscode-clangd";
    "clangd.path" = "${pkgs.unstable.clang-tools}/bin/clangd";
    "clangd.arguments" = [ "--fallback-style=Google" ];
  };
in
{
  options.modules.graphical.editor = {
    vscode.enable = mkEnableOption "vscode";
    antigravity.enable = mkEnableOption "Google Antigravity IDE with the vscode themes and extensions";
  };

  config = mkMerge [
    (mkIf cfg.enable {
      hm.programs.vscode = {
        enable = true;
        package = pkgs.unstable.vscode;
        profiles.default = {
          extensions = sharedExtensions ++ vscodeExtensions;
          # inherit userSettings;
        };
      };

      hm.home.activation.vscodeSettings = {
        after = [ "writeBoundary" ];
        before = [ ];
        data = ''
          userDir=~/.config/Code/User
          rm -f $userDir/settings.json
          cat ${pkgs.writeText "vscode-settings" (builtins.toJSON userSettings)} | ${pkgs.jq}/bin/jq > $userDir/settings.json
          chmod +w $userDir/settings.json
        '';
      };
    })

    (mkIf antigravityCfg.enable {
      home-manager.sharedModules = [
        (import "${inputs.home}/modules/programs/vscode/mkVscodeModule.nix" {
          modulePath = [
            "programs"
            "antigravity-ide"
          ];
          name = "Antigravity IDE";
          packageName = "antigravity-ide";
          nameShort = "Antigravity IDE";
          dataFolderName = ".antigravity-ide"; # hm's wasn't updated yet
          skipVersionCheck = true;
        })
      ];

      hm.programs.antigravity-ide = {
        enable = true;
        package = pkgs.unstable.antigravity-ide;
        profiles.default = {
          extensions = sharedExtensions ++ [
            pkgs.unstable.vscode-extensions.llvm-vs-code-extensions.vscode-clangd
          ];
          userSettings = antigravitySettings;
          mutableUserSettings = true;
        };
      };
    })
  ];
}
