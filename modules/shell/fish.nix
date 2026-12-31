{ ... }:
{
  flake.modules.nixos.fish =
    { ... }:
    {
      programs.fish = {
        enable = true;
        generateCompletions = true;
      };
    };

  flake.modules.homeManager.fish =
    { ... }:
    {
      programs.fish = {
        enable = true;
        generateCompletions = true;
        interactiveShellInit = ''
          bind \c@ accept-autosuggestion
        '';
      };
    };
}
