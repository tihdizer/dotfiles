{ inputs, ... }:
{
  flake.modules.homeManager.tihdizer-kitty =
    { pkgs, lib, ... }:
    let
      herdr = lib.getExe pkgs.herdr;
      focusWindowOrTab = pkgs.writeText "focus_window_or_tab.py" ''
        import json
        import os
        import subprocess
        from kittens.tui.handler import result_handler

        HERDR_BIN = "${herdr}"


        def main(args):
            pass


        def herdr_cmdline(window):
            if window is None:
                return None
            for proc in window.child.foreground_processes:
                cmdline = proc.get("cmdline") or ()
                if cmdline and os.path.basename(cmdline[0]) in ("herdr", ".herdr-wrapped"):
                    return cmdline
            cmdline = window.child.cmdline or ()
            if cmdline and os.path.basename(cmdline[0]) in ("herdr", ".herdr-wrapped"):
                return cmdline
            return None


        def extract_herdr_session(cmdline):
            for i, arg in enumerate(cmdline):
                if arg == "--session" and i + 1 < len(cmdline):
                    return cmdline[i + 1]
                if arg.startswith("--session="):
                    return arg.split("=", 1)[1]
            return None


        def focus_herdr_pane(cmdline, direction):
            cmd = [HERDR_BIN]
            session = extract_herdr_session(cmdline)
            if session:
                cmd.extend(["--session", session])
            cmd.extend(["pane", "focus", "--direction", direction, "--current"])
            try:
                res = subprocess.run(
                    cmd,
                    capture_output=True,
                    text=True,
                    timeout=1,
                    check=False,
                )
                if res.returncode != 0 or not res.stdout:
                    return False
                data = json.loads(res.stdout)
                return bool(data.get("result", {}).get("focus", {}).get("changed", False))
            except Exception:
                return False


        @result_handler(no_ui=True)
        def handle_result(args, answer, target_window_id, boss):
            direction = args[1]
            passthrough_key = args[2] if len(args) > 2 else None
            window = boss.window_id_map.get(target_window_id) or boss.active_window

            cmdline = herdr_cmdline(window)
            if cmdline is not None:
                if direction in ("top", "bottom") and passthrough_key:
                    window.send_key(passthrough_key)
                    return
                if direction in ("left", "right") and focus_herdr_pane(cmdline, direction):
                    return

            tab = boss.active_tab
            if tab is None:
                return

            neighbor = tab.neighboring_group_id(direction)
            if neighbor:
                tab.windows.set_active_group(neighbor)
            elif direction == "left":
                boss.previous_tab()
            elif direction == "right":
                boss.next_tab()
      '';
    in
    {
      imports = (
        with inputs.self.modules.homeManager;
        [
          kitty
        ]
      );

      programs.kitty = {
        keybindings = {
          "ctrl+h" = "kitten ${focusWindowOrTab} left ctrl+h";
          "ctrl+j" = "kitten ${focusWindowOrTab} bottom ctrl+j";
          "ctrl+k" = "kitten ${focusWindowOrTab} top ctrl+k";
          "ctrl+l" = "kitten ${focusWindowOrTab} right ctrl+l";

          "ctrl+shift+h" = "move_window left";
          "ctrl+shift+j" = "move_window bottom";
          "ctrl+shift+k" = "move_window top";
          "ctrl+shift+l" = "move_window right";

          "ctrl+shift+minus" = "resize_window narrower 3";
          "ctrl+shift+equal" = "resize_window wider 3";
          "ctrl+alt+minus" = "resize_window shorter 3";
          "ctrl+alt+equal" = "resize_window taller 3";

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
