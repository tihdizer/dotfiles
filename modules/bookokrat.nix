{ inputs, ... }:
let
  getPackage = pkgs: inputs.bookokrat.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  flake-file.inputs = {
    bookokrat = {
      url = "github:bugzmanov/bookokrat";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.nixos.bookokrat =
    { pkgs, ... }:
    {
      environment.systemPackages = [ (getPackage pkgs) ];
    };

  flake.modules.homeManager.bookokrat =
    { pkgs, ... }:
    {
      home.packages = [ (getPackage pkgs) ];
    };
}
