{ inputs, ... }:
{
  flake.modules.homeManager.tihdizer-herdr = {
    imports = [
      inputs.self.modules.homeManager.herdr
      (
        {
          pkgs,
          lib,
          ...
        }:
        let
          inherit (lib)
            getExe
            mkAfter
            mkBefore
            mkMerge
            ;
          herdr = getExe pkgs.herdr;
          jq = getExe pkgs.jq;
          nextAttentionAgent = getExe (
            pkgs.writeShellScriptBin "herdr-next-attention" ''
              TARGET="$(${herdr} agent list 2>/dev/null | ${jq} -r '
                (.result.agents // [])
                | map(select(.focused == false and (.agent_status == "blocked" or .agent_status == "done")))
                | sort_by((if .agent_status == "blocked" then 0 else 1 end), .state_change_seq)
                | .[0].pane_id // empty
              ')"
              if [ -n "$TARGET" ]; then
                ${herdr} agent focus "$TARGET"
              fi
            ''
          );
        in
        {
          xdg.configFile."herdr/config.toml".text = mkMerge [
            (mkBefore ''
              onboarding = false
            '')
            (mkAfter ''
              [ui]
              agent_panel_sort = "priority"

              [keys]
              open_notification_target = "alt+o"
              previous_agent = "alt+k"
              next_agent = "alt+j"
              focus_agent = "alt+1..9"
              previous_workspace = "alt+shift+k"
              next_workspace = "alt+shift+j"
              switch_workspace = "alt+shift+1..9"
              new_workspace = "alt+shift+n"
              rename_workspace = "alt+shift+r"
              close_workspace = "alt+shift+w"
              goto = "alt+shift+g"
              navigate_workspace_up = "k"
              navigate_workspace_down = "j"
              navigate_pane_up = "up"
              navigate_pane_down = "down"

              [[keys.command]]
              key = "alt+a"
              type = "shell"
              command = "${nextAttentionAgent}"
            '')
          ];
        }
      )
    ];
  };
}
