{ ... }:
{
  flake.modules.nixos.octo-fiesta =
    { config, ... }:
    let
      configDir = "/var/lib/containers/octo-fiesta";
      musicDir = "/var/media/music";
    in
    {
      sops.secrets.password = {
        sopsFile = ../../../secrets/mull.yaml;
      };

      sops.secrets.deezer-token = {
        sopsFile = ../../../secrets/mull.yaml;
      };

      sops.templates."octo-fiesta.env" = {
        content = ''
          Subsonic__AdminUsername=tihdizer
          Subsonic__AdminPassword=${config.sops.placeholder.password}
          Deezer__Arl=${config.sops.placeholder.deezer-token}
        '';
      };

      virtualisation.podman = {
        enable = true;
        defaultNetwork.settings.dns_enabled = true;
      };

      systemd.tmpfiles.rules = [
        "d ${configDir} 0750 tihdizer users -"
      ];

      virtualisation.oci-containers = {
        backend = "podman";

        containers.octo-fiesta = {
          image = "ghcr.io/v1ck3s/octo-fiesta:latest";
          autoStart = true;

          environment = {
            ASPNETCORE_ENVIRONMENT = "Production";
            ASPNETCORE_URLS = "http://127.0.0.1:5274";
            HOME = "/config";

            Library__DownloadPath = "/app/downloads";
            Library__MappingsPath = "/config/.mappings.json";

            Subsonic__Url = "http://127.0.0.1:4533";
            Subsonic__MusicService = "Deezer";
            Subsonic__StorageMode = "Cache";
            Subsonic__CacheDurationHours = "1";
            Subsonic__TrustedProxies = "127.0.0.1";
          };

          environmentFiles = [
            config.sops.templates."octo-fiesta.env".path
          ];

          volumes = [
            "${configDir}:/config:Z"
            "${musicDir}:/app/downloads:rbind,rslave"
          ];

          extraOptions = [
            "--net=host"
            "--user=1000:100"
            "--cpus=0.5"
            "--memory=512m"
            "--memory-swap=768m"
          ];
        };
      };

      systemd.services.podman-octo-fiesta = {
        after = [
          "systemd-tmpfiles-setup.service"
          "navidrome.service"
        ];
        requires = [ "systemd-tmpfiles-setup.service" ];
        wants = [ "navidrome.service" ];
      };
    };
}
