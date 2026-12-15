{ ... }:
{
  flake.modules.homeManager.tihdizer-niri-ydotool =
    { pkgs, lib, ... }:
    let
      ydotool = lib.getExe pkgs.ydotool;
      ydotoold = lib.getExe' pkgs.ydotool "ydotoold";
      socketPath = "\${XDG_RUNTIME_DIR}/.ydotool_socket";
    in
    {
      home.packages = [ pkgs.ydotool ];

      home.sessionVariables = {
        YDOTOOL_SOCKET = socketPath;
      };

      systemd.user.services.ydotoold = {
        Unit = {
          Description = "ydotool daemon";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${ydotoold} --socket-path=%t/.ydotool_socket --socket-perm=0600";
          Restart = "on-failure";
          RestartSec = 3;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      programs.niri.settings.binds = {
        "Mod+bracketleft" = {
          repeat = true;
          action.spawn = [
            ydotool
            "mousemove"
            "-w"
            "--"
            "0"
            "-3"
          ];
        };
        "Mod+bracketright" = {
          repeat = true;
          action.spawn = [
            ydotool
            "mousemove"
            "-w"
            "--"
            "0"
            "3"
          ];
        };
      };
    };
}
