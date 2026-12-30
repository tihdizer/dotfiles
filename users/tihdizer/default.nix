{ inputs, ... }:
{
  flake-file.inputs = {
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.homeManager.tihdizer = {
    imports =
      (with inputs.self.modules.homeManager; [
        tihdizer-niri
        tihdizer-userdirs
        tihdizer-projects
        tihdizer-kitty
        tihdizer-herdr
        tihdizer-git
        tihdizer-github
        tihdizer-packages
        tihdizer-starship
        tihdizer-mime
        tihdizer-agents
        tihdizer-theme

        sops
        copyq
        dev
        firefox
        chromium
        chrome
        bottom
        yazi
        mpv
        obs
        scrcpy
        discord
        shell
        television
        usb
        bluetooth
        ssh
        wallpaper
        lab-ubuntu
        torlink
        fuzzel
        anki
        goldendict
        aven
        telegram
        mako
        psysonic
      ])
      ++ [
        inputs.niri.homeModules.niri
      ];

    home.username = "tihdizer";
    home.homeDirectory = "/home/tihdizer";
    home.pointerCursor.enable = true;
    home.stateVersion = "26.05";
  };
}
