{ ... }:
{
  flake.modules.homeManager.tihdizer-packages =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        transmission_4-qt # BitTorrent client
        readest # E-book reader
        onlyoffice-desktopeditors # Office suite
      ];
    };
}
