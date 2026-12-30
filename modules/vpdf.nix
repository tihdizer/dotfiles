{ inputs, ... }:
let
  mkVpdf =
    pkgs:
    let
      version = "0.0.2";
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "vpdf";
      inherit version;

      src = pkgs.fetchurl {
        url = "https://github.com/letientai299/vpdf/releases/download/v${version}/vpdf-linux-x86_64.tar.gz";
        hash = "sha256-cH9tETD7ab2kgBkuX+b3DaP0jI5B3nGHAyhaQiNCeRo=";
      };

      sourceRoot = ".";

      nativeBuildInputs = [ pkgs.makeWrapper ];

      installPhase = ''
        runHook preInstall
        install -Dm755 vpdf "$out/bin/vpdf"
        wrapProgram "$out/bin/vpdf" \
          --suffix PATH : "${
            pkgs.lib.makeBinPath [
              pkgs.wl-clipboard
              pkgs.xdg-utils
              pkgs.fontconfig
              pkgs.fzf
            ]
          }"
        runHook postInstall
      '';

      meta = {
        description = "Vim-inspired terminal PDF reader powered by MuPDF and the Kitty graphics protocol";
        homepage = "https://github.com/letientai299/vpdf";
        mainProgram = "vpdf";
        platforms = [ "x86_64-linux" ];
      };
    };
in
{
  flake.modules.nixos.vpdf =
    { pkgs, ... }:
    {
      environment.systemPackages = [ (mkVpdf pkgs) ];
    };

  flake.modules.homeManager.vpdf =
    { config, pkgs, ... }:
    let
      colors =
        if config ? lib.stylix then
          config.lib.stylix.colors.withHashtag
        else
          inputs.self.lib.fallbackColors;
    in
    {
      home.packages = [ (mkVpdf pkgs) ];

      xdg.configFile."vpdf/config.toml".text = ''
        [appearance]
        theme = "system"

        [keybindings.normal]
        "zd" = { command = "recolor dark" }
        "zs" = { command = "recolor sepia" }
        "zo" = { command = "recolor off" }
      '';

      xdg.configFile."vpdf/themes/stylix.toml".text = ''
        background = "${colors.base00}"
        foreground = "${colors.base05}"
        surface = "${colors.base01}"
        cursorline = "${colors.base02}"
        muted = "${colors.base03}"
        accent = "${colors.base0D}"
        highlight = "${colors.base0B}"
        match = "${colors.base0A}"
        link = "${colors.base0C}"
        error = "${colors.base08}"
        selection_bg = "${colors.base02}"

        [mode]
        normal = "${colors.base0D}"
        cursor = "${colors.base0C}"
        visual = "${colors.base0E}"
        transient = "${colors.base0A}"
      '';
    };
}
