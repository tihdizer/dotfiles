{ inputs, ... }:
{
  flake.modules.homeManager.tihdizer-kitty =
    { ... }:
    {
    imports =
      (with inputs.self.modules.homeManager; [
        kitty
      ]);

      programs.kitty = {
        keybindings = {
          "ctrl+h" = "neighboring_window left";
          "ctrl+j" = "neighboring_window bottom";
          "ctrl+k" = "neighboring_window top";
          "ctrl+l" = "neighboring_window right";

          "ctrl+shift+h" = "move_window left";
          "ctrl+shift+j" = "move_window bottom";
          "ctrl+shift+k" = "move_window top";
          "ctrl+shift+l" = "move_window right";

          "ctrl+shift+minus" = "resize_window narrower 3";
          "ctrl+shift+equal" = "resize_window wider 3";
          "ctrl+alt+minus" = "resize_window shorter 3";
          "ctrl+alt+equal" = "resize_window taller 3";

          "ctrl+shift+u" = "previous_tab";
          "ctrl+shift+i" = "next_tab";
          "ctrl+shift+1" = "goto_tab 1";
          "ctrl+shift+2" = "goto_tab 2";
          "ctrl+shift+3" = "goto_tab 3";
          "ctrl+shift+4" = "goto_tab 4";
          "ctrl+shift+5" = "goto_tab 5";
          "ctrl+shift+6" = "goto_tab 6";
          "ctrl+shift+7" = "goto_tab 7";
          "ctrl+shift+8" = "goto_tab 8";
          "ctrl+shift+9" = "goto_tab 9";
          "ctrl+shift+o" = "select_tab";

          "ctrl+shift+t" = "new_tab_with_cwd";
          "ctrl+shift+enter" = "launch --location=vsplit --cwd=current";
          "ctrl+shift+backslash" = "launch --location=hsplit --cwd=current";
          "ctrl+shift+w" = "close_window";
          "ctrl+shift+q" = "close_tab";
          "ctrl+shift+f" = "toggle_layout stack";

          "ctrl+shift+g" = "launch --stdin-source=@last_cmd_output --type=overlay nvim -R -M -";
          "ctrl+shift+b" = "launch --stdin-source=@screen_scrollback --type=overlay nvim -R -M -";
        };

        extraConfig = ''
          map --when-focus-on var:IS_NVIM ctrl+h
          map --when-focus-on var:IS_NVIM ctrl+j
          map --when-focus-on var:IS_NVIM ctrl+k
          map --when-focus-on var:IS_NVIM ctrl+l
        '';
      };
    };
}
