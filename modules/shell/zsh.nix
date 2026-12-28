# zsh (with oh-my-zsh) configuration.
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.modules.shell.zsh;
in
{
  options.modules.shell.zsh.enable = mkEnableOption "zsh";

  # Home manager module
  config = mkIf cfg.enable {
    hm = {
      programs.zsh = {
        enable = true;

        shellAliases = {
          clean = "sudo nix-collect-garbage -d";
          cleanold = "sudo nix-collect-garbage --delete-old";
          cleanboot = "sudo /run/current-system/bin/switch-to-configuration boot";

          l = "ls -alh";
          la = "ls -alh";
          lr = "ls -alhR";
          lt = "tree";
          t = "tree";
          lta = "tree -ah";
          ta = "tree -ah";
          ltad = "tree -ah --du";
          tad = "tree -ah --du";

          naut = "nautilus . 2>/dev/null &";

          nixsh = "NIXPKGS_ALLOW_UNFREE=1 nix shell --impure";
          nixup = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild switch --flake ~/nixos-config#$(uname -n))";
          nixup-impure = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild switch --flake ~/nixos-config#$(uname -n) --impure)";
          nixtest = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild test --flake ~/nixos-config#$(uname -n))";
          nixtest-impure = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild test --flake ~/nixos-config#$(uname -n) --impure)";
          nixbuild = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild build --flake ~/nixos-config#$(uname -n))";
          nixbuild-impure = "(OLD_PATH=$PWD; trap \"cd $OLD_PATH; unset OLD_PATH\" EXIT; cd ~/nixos-config && git pull && sudo nixos-rebuild build --flake ~/nixos-config#$(uname -n) --impure)";
          nixdev = "nix develop path:. -c zsh";
          nixdevup = "nix flake update && nix develop path:. -c zsh";

          docker = "sudo docker";
          kctl = "kubectl";

          suz = "sudo -E zsh";

          ssh-test = "ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR";

        };

        # Disable beep when no file is found, per example.
        initContent = ''
                    # unsetopt beep
                    bindkey "^[[1;5C" forward-word # Ctrl + Right Arrow
                    bindkey "^[[1;5D" backward-word # Ctrl + Left Arrow
                    bindkey '^H' backward-kill-word # Ctrl + Backspace
                    bindkey "^[[3;5~" kill-word # Ctrl + Delete

                    initctfflake() {
                      if [[ -f flake.nix ]] then
                        echo "flake.nix already exists"
                      else
                        cat <<'EOF' > flake.nix
          {
            inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
            outputs = { nixpkgs, ... }: let 
              pkgs = nixpkgs.legacyPackages.x86_64-linux;
              pythonEnv = (pkgs.python313.withPackages (ps: [ ps.numpy ps.matplotlib ps.pwntools ]));
            in {
              devShells.x86_64-linux.default = pkgs.mkShell {
                packages = with pkgs; [
                  pythonEnv
                ];

                shellHook = '''
                  ln -sfn ''${pythonEnv} .venv
                ''';
              };
            };
          }
          EOF
                        echo "flake.nix created"
                      fi
                    }

                    
                    # usage: tarpush <local_dir> <user@host>:<remote_dir>
                    # or:    tarpush <local_dir> <user@host> <remote_dir>
                    tarpush() {
                      local host rdir
                      if [[ $# -eq 2 && "$2" == *:* ]] then
                        host="''${2%%:*}"
                        rdir="''${2#*:}"
                      elif [[ $# -eq 3 ]] then
                        host="$2"
                        rdir="$3"
                      else
                        echo "usage: tarpush <local_dir> <user@host>:<remote_dir>\n       tarpush <local_dir> <user@host> <remote_dir>"
                        return 1
                      fi
                      tar -C "$1" -czf - . | ssh "$host" "mkdir -p ''${(q)rdir} && tar -C ''${(q)rdir} -xzf -"
                    }
        '';
        
        history = {
          size = 1000000000;
          save = 1000000000;
          extended = true;
        };

        autosuggestion.enable = true;
        zplug = {
          enable = true;
          plugins = [
            { name = "zsh-users/zsh-autosuggestions"; }
            { name = "zsh-users/zsh-syntax-highlighting"; }
          ];
        };
      };

      # Enable starship (shell theme)
      programs.starship = {
        enable = true;
        enableZshIntegration = true;
      };

      programs.fzf = {
        enable = true;
        enableZshIntegration = true;
      };

    };

    # Enable zsh outside home?
    programs.zsh.enable = true;
  };
}
