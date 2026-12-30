{
  inputs,
  lib,
  ...
}:
{
  # Helper functions for creating system / home-manager configurations

  options.flake.lib = lib.mkOption {
    type = lib.types.attrsOf lib.types.unspecified;
    default = { };
  };

  config.flake.lib = {

    # Neutral dark fallback used by modules only when Stylix is disabled.
    fallbackColors = {
      base00 = "#1e1e1e";
      base01 = "#252526";
      base02 = "#3c3c3c";
      base03 = "#6a6a6a";
      base04 = "#9e9e9e";
      base05 = "#d4d4d4";
      base06 = "#e8e8e8";
      base07 = "#ffffff";
      base08 = "#f44747";
      base09 = "#ce9178";
      base0A = "#dcdcaa";
      base0B = "#6a9955";
      base0C = "#4ec9b0";
      base0D = "#569cd6";
      base0E = "#c586c0";
      base0F = "#d16969";
    };

    mkNixos = system: name: {
      ${name} = inputs.nixpkgs.lib.nixosSystem {
        modules = [
          inputs.self.modules.nixos.${name}
          { nixpkgs.hostPlatform = lib.mkDefault system; }
        ];
      };
    };

    mkHomeManager = system: name: {
      ${name} = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        modules = [
          inputs.self.modules.homeManager.${name}
          { nixpkgs.config.allowUnfree = true; }
        ];
      };
    };

  };
}
