{ ... }:
{
  flake.modules.nixos.tmux =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.tmux ];
    };

  flake.modules.homeManager.tmux =
    {
      pkgs,
      ...
    }:
    {
      programs.tmux = {
        enable = true;
        baseIndex = 1;
        keyMode = "vi";
        mouse = true;
        escapeTime = 0;
        historyLimit = 50000;
        terminal = "tmux-256color";

        plugins = with pkgs.tmuxPlugins; [
          vim-tmux-navigator
          yank
        ];

        extraConfig = ''
          set -g renumber-windows on
          set -as terminal-features ",*:RGB"
          set -g extended-keys on
          set -as terminal-features ",xterm*:extkeys"
        '';
      };
    };
}
