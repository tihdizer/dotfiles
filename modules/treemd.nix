{ ... }:
{
  flake.modules.nixos.treemd =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [ treemd ];
    };

  flake.modules.homeManager.treemd =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      colors =
        if config ? lib.stylix then
          config.lib.stylix.colors.withHashtag
        else
          {
            base00 = "#272e33";
            base01 = "#2e383c";
            base02 = "#414b50";
            base03 = "#859289";
            base04 = "#9da9a0";
            base05 = "#d3c6aa";
            base06 = "#edeada";
            base07 = "#fffbef";
            base08 = "#e67e80";
            base09 = "#e69875";
            base0A = "#dbbc7f";
            base0B = "#a7c080";
            base0C = "#83c092";
            base0D = "#7fbbb3";
            base0E = "#d699b6";
            base0F = "#9da9a0";
          };

      baseTheme =
        if (config.stylix.polarity or "dark") == "light" then
          "GitHubLight"
        else
          "Everforest";
    in
    {
      home.packages = with pkgs; [ treemd ];

      xdg.desktopEntries.treemd = {
        name = "Treemd";
        genericName = "Markdown Viewer";
        comment = "Terminal markdown viewer";
        exec = "${lib.getExe pkgs.kitty} -e ${lib.getExe pkgs.treemd} %f";
        terminal = false;
        type = "Application";
        categories = [
          "Utility"
          "TextTools"
        ];
        mimeType = [
          "text/markdown"
          "text/x-markdown"
        ];
      };

      xdg.configFile."treemd/config.toml".text = ''
        [ui]
        theme = "${baseTheme}"

        [theme]
        background = "${colors.base00}"
        foreground = "${colors.base05}"
        heading_1 = "${colors.base0D}"
        heading_2 = "${colors.base0B}"
        heading_3 = "${colors.base0A}"
        heading_4 = "${colors.base0E}"
        heading_5 = "${colors.base0C}"
        border_focused = "${colors.base0D}"
        selection_bg = "${colors.base02}"
        selection_fg = "${colors.base05}"
        status_bar_bg = "${colors.base01}"
        status_bar_fg = "${colors.base05}"
        inline_code_fg = "${colors.base0A}"
        inline_code_bg = "${colors.base01}"
        bold_fg = "${colors.base06}"
        italic_fg = "${colors.base0E}"
        list_bullet = "${colors.base0B}"
        blockquote_border = "${colors.base03}"
        blockquote_fg = "${colors.base04}"
        code_fence = "${colors.base03}"
        code_block_bg = "${colors.base01}"
        title_bar_fg = "${colors.base05}"
        scrollbar_fg = "${colors.base03}"
        selection_indicator_fg = "${colors.base00}"
        selection_indicator_bg = "${colors.base0D}"
        link_fg = "${colors.base0C}"
        table_border = "${colors.base02}"
        warning_fg = "${colors.base0A}"
        search_match_bg = "${colors.base0A}"
        search_match_fg = "${colors.base00}"
        search_current_bg = "${colors.base09}"
        search_current_fg = "${colors.base00}"
        help_key_bg = "${colors.base02}"
        help_key_fg = "${colors.base0D}"
        help_desc_fg = "${colors.base05}"
        footer_bg = "${colors.base01}"
      '';
    };
}
