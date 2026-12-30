{ ... }:
{
  flake.modules.homeManager.tihdizer-niri-startup =
    { pkgs, ... }:
    {
      programs.niri.settings.spawn-at-startup = [
        { sh = "systemctl --user reset-failed"; }
        { command = [ "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1" ]; }
        { sh = "sway-audio-idle-inhibit"; }
        # { sh = "${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all"; }
        { sh = "uwsm finalize"; }
        { sh = "daily-art-wallpaper"; }
        { command = [ "${pkgs.swaylock-effects}/bin/swaylock" "-f" ]; }
      ];
    };
}
