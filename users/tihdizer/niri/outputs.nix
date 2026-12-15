{ ... }:
{
  flake.modules.homeManager.tihdizer-niri-outputs =
    { ... }:
    {
      #= Displays
      programs.niri.settings.outputs = {
        # Primary
        "DP-4" = {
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
        "DP-5" = {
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
        "HDMI-A-2" = {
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
    };
}
