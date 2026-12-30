{ inputs, ... }:
{
  flake.modules.nixos.fuzzel =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.fuzzel ];
    };

  flake.modules.homeManager.fuzzel =
    {
      config,
      options,
      lib,
      pkgs,
      ...
    }:
    let
      rawColors =
        if config ? lib.stylix then
          config.lib.stylix.colors.withHashtag
        else
          inputs.self.lib.fallbackColors;

      colors = builtins.mapAttrs (_: val: lib.removePrefix "#" val) rawColors;

      font =
        if config ? stylix.fonts then
          "${config.stylix.fonts.sansSerif.name}:size=${toString (config.stylix.fonts.sizes.popups or 12)}"
        else
          "DejaVu Sans:size=12";
    in
    {
      stylix = lib.mkIf (options ? stylix) {
        targets.fuzzel.enable = false;
      };
      programs.fuzzel = {
        enable = true;
        settings = {
          main = {
            font = font;
            prompt = "\"󰍉  \"";
            terminal = "${lib.getExe pkgs.kitty} -e";
            icon-theme = "Papirus-Dark";
            icons-enabled = "yes";
            show-actions = "yes";
            lines = 15;
            width = 60;
            horizontal-pad = 24;
            vertical-pad = 16;
            inner-pad = 8;
            line-height = 24;
            fields = "filename,name,generic";
            layer = "overlay";
            exit-on-keyboard-focus-loss = "yes";
          };

          border = {
            width = 2;
            radius = 12;
            selection-radius = 8;
          };

          colors = {
            background = "${colors.base00}f2";
            text = "${colors.base05}ff";
            prompt = "${colors.base0D}ff";
            placeholder = "${colors.base03}ff";
            input = "${colors.base05}ff";
            match = "${colors.base0A}ff";
            selection = "${colors.base02}ff";
            selection-text = "${colors.base05}ff";
            selection-match = "${colors.base0A}ff";
            counter = "${colors.base03}ff";
            border = "${colors.base0D}ff";
          };

          key-bindings = {
            expunge = "Shift+Delete Mod1+Delete";
          };
        };
      };
    };
}
