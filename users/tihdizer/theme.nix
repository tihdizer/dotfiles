{ ... }:
{
  flake.modules.homeManager.tihdizer-theme =
    { pkgs, ... }:
    {
      stylix = {
        enable = true;
        polarity = "dark";
        base16Scheme = "${pkgs.base16-schemes}/share/themes/everforest-dark-hard.yaml";
      };
    };
}
