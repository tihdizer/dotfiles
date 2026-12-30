{ inputs, ... }:
{
  flake.modules.nixos.skye = {
    imports = with inputs.self.modules.nixos; [
      #= Host
      skye-hardware
      skye-disko
      skye-preservation
      skye-system
      skye-locales
      skye-users
      skye-peripherals
      system-default
      home-manager

      #= Shell
      shell
      sops

      #= Dev
      jcode
      herdr
      github

      #= Networking
      networkmanager
      firewall
      throne
      ssh
      honk

      #= Virtualization
      qemu
      podman
      windows
      docker

      #= TODO: Desktop
      niri
      skye-desktop
      sunshine
      chromium
      telegram

      #= Gaming
      steam
      # prism-launcher
    ];

    networking.hostName = "skye";

    system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;

    home-manager.users.tihdizer = {
      imports = with inputs.self.modules.homeManager; [
        tihdizer
        skye-desktop
      ];
    };
  };
}
