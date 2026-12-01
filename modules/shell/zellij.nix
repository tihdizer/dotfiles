{ ... }:
{
  flake.modules.homeManager.zellij = {
    programs.zellij.enable = true;

    xdg.configFile."zellij/config.kdl".text = ''
      default_layout "compact"
      pane_frames false
      simplified_ui true
      copy_on_select true
      show_release_notes false
      scroll_buffer_size 50000
    '';
  };
}
