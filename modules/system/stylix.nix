{ inputs, ... }:
{
  flake-file.inputs = {
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.nixos.system-stylix =
    { config, lib, pkgs, ... }:
    {
      imports = [ inputs.stylix.nixosModules.stylix ];

      environment.systemPackages = with pkgs; [
        papirus-icon-theme
        papirus-folders
        bibata-cursors
      ];

      stylix = {
        enable = true;
        homeManagerIntegration.followSystem = false;
        base16Scheme = lib.mkDefault "${pkgs.base16-schemes}/share/themes/everforest-dark-hard.yaml";
        cursor = {
          package = pkgs.bibata-cursors;
          name = "Bibata-Modern-Ice";
          size = 24;
        };
        fonts = {
          monospace = {
            package = pkgs.nerd-fonts.jetbrains-mono;
            name = "JetBrainsMono Nerd Font Mono";
          };
          sansSerif = {
            package = pkgs.dejavu_fonts;
            name = "DejaVu Sans";
          };
          serif = config.stylix.fonts.sansSerif;
          emoji = {
            package = pkgs.noto-fonts-color-emoji;
            name = "Noto Color Emoji";
          };
          sizes = {
            applications = 12;
            terminal = 12;
            desktop = 10;
            popups = 12;
          };
        };
        targets.kmscon.enable = false;
        polarity = "dark";
        # image = ../../assets/;
      };
    };
}
