{ inputs, ... }:
{
  flake-file.inputs = {
    preservation = {
      url = "github:nix-community/preservation";
    };
  };

  flake.modules.nixos.skye-preservation =
    {
      lib,
      options,
      ...
    }:
    {
      imports = lib.optional (inputs ? preservation) inputs.preservation.nixosModules.preservation;

      config = lib.mkIf (options ? preservation) {
        preservation = {
          enable = lib.mkDefault true;
          preserveAt."/persistent" = {
            # Persistent system directories across all dotfiles modules
            directories = [
              "/var/log"
              "/var/lib/nixos"
              "/var/lib/systemd/coredump"
              "/var/lib/bluetooth"
              "/var/lib/sops-nix"
              "/var/lib/libvirt"
              "/var/lib/docker"
              "/var/lib/containers"
              "/var/lib/sunshine"
              "/var/lib/honk"
              "/var/lib/xray"
              "/var/lib/OpenRGB"
              "/etc/NetworkManager/system-connections"
            ];

            # Persistent system files
            files = [
              {
                file = "/etc/machine-id";
                inInitrd = true;
                how = "symlink";
                configureParent = true;
              }
              {
                file = "/etc/ssh/ssh_host_rsa_key";
                how = "symlink";
                configureParent = true;
              }
              {
                file = "/etc/ssh/ssh_host_rsa_key.pub";
                how = "symlink";
                configureParent = true;
              }
              {
                file = "/etc/ssh/ssh_host_ed25519_key";
                how = "symlink";
                configureParent = true;
              }
              {
                file = "/etc/ssh/ssh_host_ed25519_key.pub";
                how = "symlink";
                configureParent = true;
              }
            ];

            # Persistent user directories and state for tihdizer
            users.tihdizer = {
              home = "/home/tihdizer";
              directories = [
                # Development & AI Tooling
                "projects"
                ".jcode"
                ".gemini"

                # Core XDG and Application State
                ".local/state"
                ".local/bin"
                ".cache/art-wallpaper"
                ".cache/tele"
                ".cache/nix"
                ".local/share/keyrings"
                ".local/share/direnv"
                ".local/share/zsh"
                ".local/share/atuin"
                ".local/share/zoxide"
                ".local/share/nix"
                ".local/share/icons"
                ".local/share/fonts"
                ".local/share/applications"
                ".local/share/containers"
                ".local/share/transmission"
                ".config/Throne"
                ".config/obs-studio"
                ".config/transmission"
                ".config/libreoffice"
                ".config/onlyoffice"
                ".config/oauth"
                ".config/sunshine"
                ".config/gh"
                ".config/rclone"
                ".config/aven"
                ".config/sops"
                ".config/antigravity"
                ".config/OpenRGB"
                ".config/tele"
                ".config/torlink"
                ".config/bookokrat"
                ".config/blender"
                ".config/lazygit"
                ".config/dconf"
                ".config/freerdp"
                ".local/share/copyq"

                # Secrets, SSH & GPG Keys
                ".ssh"
                ".gnupg"
                ".pki"
                ".android"

                # Gaming
                ".steam"
                ".config/unity3d"

                # Learning
                ".local/share/Anki2"
                ".local/share/dictionaries"
                ".local/share/goldendict"
                ".config/goldendict"

                # Communication, Browsers & Mail
                ".config/chromium-workspaces"
                ".config/vesktop"
                ".config/mozilla"
                ".local/share/TelegramDesktop"
                ".local/share/vesktop"
                ".mozilla"

                # Media & Music
                ".local/share/dev.psysonic.player"
                ".config/dev.psysonic.player"
              ];

              files = [
                ".zsh_history"
              ];
            };
          };
        };
      };
    };
}
