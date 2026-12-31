{ inputs, ... }:
let
  mkJcode =
    pkgs:
    pkgs.rustPlatform.buildRustPackage {
      pname = "jcode";
      version = inputs.jcode-src.shortRev or "unstable";

      src = inputs.jcode-src;

      cargoLock = {
        lockFile = "${inputs.jcode-src}/Cargo.lock";
        outputHashes = {
          "agentgrep-0.2.0" = "sha256-VkaxpDAH2Pbtplrw+QnyqAauQKeGZ7hYe87G5W3kjGs=";
        };
      };

      doCheck = false;

      nativeBuildInputs = [ pkgs.pkg-config ];
      buildInputs = [ pkgs.openssl ];
    };
in
{
  flake-file.inputs = {
    jcode-src = {
      url = "github:1jehuang/jcode";
      flake = false;
    };
  };

  flake.modules.nixos.jcode =
    { pkgs, ... }:
    {
      environment.systemPackages = [ (mkJcode pkgs) ];
    };

  flake.modules.homeManager.jcode =
    { config, lib, pkgs, ... }:
    {
      options.programs.jcode = {
        package = lib.mkOption {
          type = lib.types.package;
          default = mkJcode pkgs;
          description = "The jcode package built from source via flake";
        };
      };

      config = {
        home.packages = [ config.programs.jcode.package ];
      };
    };
}
