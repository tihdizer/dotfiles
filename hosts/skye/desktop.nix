{ ... }:
let
  primaryMonitor = "DP-4";
  secondaryMonitor = "DP-5";
  tv = "HDMI-A-2";
in
{
  flake.modules.nixos.skye-desktop = {
    services.greetd.settings.default_session.user = "tihdizer";

    services.sunshine.applications.apps = [
      {
        name = "Main Monitor (${primaryMonitor})";
        output_name = 0;
      }
      {
        name = "Secondary Monitor (${secondaryMonitor})";
        output_name = 1;
      }
      {
        name = "TV (${tv})";
        output_name = 2;
      }
    ];
  };

  flake.modules.homeManager.skye-desktop = {
    programs.niri.settings = {
      outputs = {
        # Primary
        ${primaryMonitor} = {
          mode = {
            width = 1920;
            height = 1080;
            refresh = 60.;
          };
          scale = 1.0;
          position = {
            x = 0;
            y = 0;
          };
        };

        # Secondary
        ${secondaryMonitor} = {
          mode = {
            width = 1920;
            height = 1080;
            refresh = 60.;
          };
          scale = 1.0;
          position = {
            x = 1920;
            y = 0;
          };
        };

        # TV
        ${tv} = {
          mode = {
            width = 3840;
            height = 2160;
            refresh = 60.;
          };
          scale = 2.0;
          position = {
            x = 3840;
            y = 0;
          };
        };
      };

      workspaces = {
        "00-stash".open-on-output = primaryMonitor;
        "01-personal".open-on-output = primaryMonitor;
        "02-comms".open-on-output = primaryMonitor;
        "03-study".open-on-output = primaryMonitor;
        "04-work".open-on-output = primaryMonitor;
        "05-games".open-on-output = primaryMonitor;
        "06-ops".open-on-output = primaryMonitor;
        "07-media".open-on-output = tv;
        "08-secondary".open-on-output = secondaryMonitor;
      };

      spawn-at-startup = [
        { sh = "xprop -root -f _XWAYLAND_GLOBAL_OUTPUT_SCALE 32c -set _XWAYLAND_GLOBAL_OUTPUT_SCALE 2"; }
      ];
    };

    services.mako.settings.output = primaryMonitor;
  };
}
