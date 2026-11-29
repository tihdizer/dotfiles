{ ... }:
{
  flake.modules.nixos.bash =
    { ... }:
    {
      programs.bash = {
        enable = true;
        completion.enable = true;
      };
    };

  flake.modules.homeManager.bash =
    { pkgs, ... }:
    {
      programs.bash = {
        enable = true;
        enableCompletion = true;
        initExtra = ''
          if [[ $- == *i* ]]; then
            source "${pkgs.blesh}/share/blesh/ble.sh" --noattach
            ble-bind -f 'C-@' 'auto_complete/accept'
            [[ ! ''${BLE_VERSION-} ]] || ble-attach
          fi
        '';
      };
    };
}
