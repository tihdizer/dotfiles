{ ... }:
{
  flake.modules.homeManager.tihdizer-agents =
    { pkgs, ... }:
    {

      home.packages = with pkgs; [
        codex # AI code assistant
        antigravity-cli # AI code assistant
      ];

      home.file.".gemini/config/skills.json".text = builtins.toJSON {
        entries = [
          { path = "~/projects/agents/skills"; }
        ];
      };
    };
}
