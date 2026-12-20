{ ... }:
{
  flake.modules.nixos.herdr =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [ herdr ];
    };

  flake.modules.homeManager.herdr =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [ herdr ];

      xdg.configFile."herdr/config.toml".text = ''
        [theme]
        name = "terminal"

        [ui.toast]
        delivery = "system"

        [ui.sound]
        enabled = false
      '';
    };
}
