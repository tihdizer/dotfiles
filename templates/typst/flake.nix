{
  description = "Typst development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            typst
            tinymist
            typstyle
            corefonts
            liberation_ttf
          ];

          TYPST_FONT_PATHS = "${pkgs.corefonts}/share/fonts/truetype:${pkgs.liberation_ttf}/share/fonts/truetype";
        };
      }
    );
}
