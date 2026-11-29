{ ... }:
let
  hmModule =
    {
      lib,
      pkgs,
      ...
    }:
    let
      vimZellijNavigator = pkgs.fetchurl {
        url = "https://github.com/hiasr/vim-zellij-navigator/releases/download/0.3.0/vim-zellij-navigator.wasm";
        hash = "sha256-d+Wi9i98GmmMryV0ST1ddVh+D9h3z7o0xIyvcxwkxY0=";
      };
    in
    {
      programs.zellij = {
        enable = true;
        package = pkgs.zellij;
      };

      programs.bash.initExtra = lib.mkAfter ''
        if [[ -z "$ZELLIJ" && $- == *i* && -z "$SSH_CONNECTION" ]]; then
          WS=""
          if [[ -n "$NIRI_SOCKET" ]] && command -v niri >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            WS="$(niri msg -j workspaces 2>/dev/null | jq -r 'first(.[] | select(.is_focused == true) | (.name // (.idx | tostring))) // empty')"
          fi
          [[ -z "$WS" ]] && WS="main"
          exec zellij attach -c "$WS"
        fi

        if [[ -n "$ZELLIJ" ]]; then
          _zellij_set_title_prompt() {
            printf '\033]0;bash\007'
          }
          PROMPT_COMMAND="_zellij_set_title_prompt''${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
          trap '[[ -n "$COMP_LINE" || "$BASH_COMMAND" == "$PROMPT_COMMAND" || "$BASH_COMMAND" == _zellij_set_title_prompt* ]] || printf "\033]0;%s\007" "''${BASH_COMMAND%% *}"' DEBUG
        fi
      '';

      programs.zsh.initContent = lib.mkAfter ''
        if [[ -z "$ZELLIJ" && -n "$PS1" && -z "$SSH_CONNECTION" ]]; then
          WS=""
          if [[ -n "$NIRI_SOCKET" ]] && command -v niri >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            WS="$(niri msg -j workspaces 2>/dev/null | jq -r 'first(.[] | select(.is_focused == true) | (.name // (.idx | tostring))) // empty')"
          fi
          [[ -z "$WS" ]] && WS="main"
          exec zellij attach -c "$WS"
        fi

        if [[ -n "$ZELLIJ" ]]; then
          autoload -Uz add-zsh-hook
          _zellij_set_title_preexec() { print -Pn "\e]0;$1\a"; }
          _zellij_set_title_precmd()  { print -Pn "\e]0;zsh\a"; }
          add-zsh-hook preexec _zellij_set_title_preexec
          add-zsh-hook precmd  _zellij_set_title_precmd
        fi
      '';

      programs.fish.interactiveShellInit = lib.mkAfter ''
        if status is-interactive; and not set -q ZELLIJ; and test -z "$SSH_CONNECTION"
          set -l ws ""
          if set -q NIRI_SOCKET; and command -q niri; and command -q jq
            set ws (niri msg -j workspaces 2>/dev/null | jq -r 'first(.[] | select(.is_focused == true) | (.name // (.idx | tostring))) // empty')
          end
          test -z "$ws"; and set ws "main"
          exec zellij attach -c "$ws"
        end
      '';

      xdg.configFile."zellij/config.kdl" = {
        text = ''
          default_layout "compact"
          default_mode "locked"
          pane_frames false
          simplified_ui true
          auto_layout true
          copy_on_select true
          copy_clipboard "system"
          show_release_notes false
          scroll_buffer_size 50000
          scrollback_editor "nvim"

          keybinds clear-defaults=true {
              locked {
                  bind "Ctrl b" { SwitchToMode "Tmux"; }
                  bind "Ctrl h" {
                      MessagePlugin "file:${vimZellijNavigator}" {
                          name "move_focus"
                          payload "left"
                      };
                  }
                  bind "Ctrl j" {
                      MessagePlugin "file:${vimZellijNavigator}" {
                          name "move_focus"
                          payload "down"
                      };
                  }
                  bind "Ctrl k" {
                      MessagePlugin "file:${vimZellijNavigator}" {
                          name "move_focus"
                          payload "up"
                      };
                  }
                  bind "Ctrl l" {
                      MessagePlugin "file:${vimZellijNavigator}" {
                          name "move_focus"
                          payload "right"
                      };
                  }
              }

              tmux {
                  bind "Esc" "Enter" "Ctrl c" "Ctrl b" { SwitchToMode "Locked"; }
                  bind "s" {
                      LaunchOrFocusPlugin "session-manager" {
                          floating true
                          move_to_focused_tab true
                      };
                      SwitchToMode "Locked";
                  }
                  bind "d" { Detach; }
                  bind "?" {
                      LaunchOrFocusPlugin "configuration" {
                          floating true
                          move_to_focused_tab true
                      };
                      SwitchToMode "Locked";
                  }
                  bind "%" { NewPane "Right"; SwitchToMode "Locked"; }
                  bind "\"" { NewPane "Down"; SwitchToMode "Locked"; }
                  bind "x" { CloseFocus; SwitchToMode "Locked"; }
                  bind "z" { ToggleFocusFullscreen; SwitchToMode "Locked"; }
                  bind "f" { ToggleFloatingPanes; SwitchToMode "Locked"; }
                  bind "e" { TogglePaneEmbedOrFloating; SwitchToMode "Locked"; }
                  bind "h" "Left" { MoveFocus "Left"; SwitchToMode "Locked"; }
                  bind "j" "Down" { MoveFocus "Down"; SwitchToMode "Locked"; }
                  bind "k" "Up" { MoveFocus "Up"; SwitchToMode "Locked"; }
                  bind "l" "Right" { MoveFocus "Right"; SwitchToMode "Locked"; }
                  bind "o" { FocusNextPane; SwitchToMode "Locked"; }
                  bind "r" { SwitchToMode "Resize"; }
                  bind "c" { NewTab; SwitchToMode "Locked"; }
                  bind "n" { GoToNextTab; SwitchToMode "Locked"; }
                  bind "p" { GoToPreviousTab; SwitchToMode "Locked"; }
                  bind "," { SwitchToMode "RenameTab"; TabNameInput 0; }
                  bind "&" { CloseTab; SwitchToMode "Locked"; }
                  bind "Tab" { ToggleTab; SwitchToMode "Locked"; }
                  bind "1" { GoToTab 1; SwitchToMode "Locked"; }
                  bind "2" { GoToTab 2; SwitchToMode "Locked"; }
                  bind "3" { GoToTab 3; SwitchToMode "Locked"; }
                  bind "4" { GoToTab 4; SwitchToMode "Locked"; }
                  bind "5" { GoToTab 5; SwitchToMode "Locked"; }
                  bind "6" { GoToTab 6; SwitchToMode "Locked"; }
                  bind "7" { GoToTab 7; SwitchToMode "Locked"; }
                  bind "8" { GoToTab 8; SwitchToMode "Locked"; }
                  bind "9" { GoToTab 9; SwitchToMode "Locked"; }
                  bind "[" { SwitchToMode "Scroll"; }
                  bind "v" { EditScrollback; SwitchToMode "Locked"; }
              }

              resize {
                  bind "Esc" "Enter" "Ctrl c" "q" { SwitchToMode "Locked"; }
                  bind "h" "Left" { Resize "Increase Left"; }
                  bind "j" "Down" { Resize "Increase Down"; }
                  bind "k" "Up" { Resize "Increase Up"; }
                  bind "l" "Right" { Resize "Increase Right"; }
                  bind "H" { Resize "Decrease Left"; }
                  bind "J" { Resize "Decrease Down"; }
                  bind "K" { Resize "Decrease Up"; }
                  bind "L" { Resize "Decrease Right"; }
                  bind "=" "+" { Resize "Increase"; }
                  bind "-" { Resize "Decrease"; }
              }

              scroll {
                  bind "Esc" "Enter" "Ctrl c" "q" { SwitchToMode "Locked"; }
                  bind "e" { EditScrollback; SwitchToMode "Locked"; }
                  bind "j" "Down" { ScrollDown; }
                  bind "k" "Up" { ScrollUp; }
                  bind "d" "Ctrl d" { HalfPageScrollDown; }
                  bind "u" "Ctrl u" { HalfPageScrollUp; }
                  bind "Ctrl f" "PageDown" { PageScrollDown; }
                  bind "Ctrl b" "PageUp" { PageScrollUp; }
                  bind "g" { ScrollToTop; }
                  bind "G" { ScrollToBottom; }
                  bind "/" "s" { SwitchToMode "EnterSearch"; SearchInput 0; }
              }

              entersearch {
                  bind "Ctrl c" "Esc" { SwitchToMode "Scroll"; }
                  bind "Enter" { SwitchToMode "Search"; }
              }

              search {
                  bind "Esc" "Ctrl c" { SwitchToMode "Locked"; }
                  bind "n" { Search "down"; }
                  bind "N" "p" { Search "up"; }
                  bind "c" { SearchToggleOption "CaseSensitivity"; }
                  bind "w" { SearchToggleOption "Wrap"; }
                  bind "o" { SearchToggleOption "WholeWord"; }
              }

              renametab {
                  bind "Esc" "Ctrl c" { UndoRenameTab; SwitchToMode "Locked"; }
                  bind "Enter" { SwitchToMode "Locked"; }
              }
          }
        '';
      };
    };
in
{
  flake.modules.nixos.zellij =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.zellij ];
    };

  flake.modules.homeManager.zellij = hmModule;
}
