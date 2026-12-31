{ ... }:
{
  flake.modules.nixos.navidrome =
    { ... }:
    {
      users.users.navidrome = {
        isSystemUser = true;
        group = "navidrome";
        extraGroups = [ "users" ];
      };

      users.groups.navidrome = { };

      services.navidrome = {
        enable = true;

        withPlugins = p: [
          p.lyrics-plugin
        ];

        settings = {
          Address = "127.0.0.1";
          Port = 4533;
          MusicFolder = "/var/media/music";
          DataFolder = "/var/lib/navidrome";
          DefaultTheme = "Dark";
          EnableSharing = true;
          EnableInsightsCollector = false;

          Scanner = {
            Schedule = "@every 10m";
          };

          LyricsPriority = "embedded,nd-lyrics";
        };
      };
    };
}
