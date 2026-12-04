{ ... }:
{
  flake.modules.nixos.vaultwarden =
    { ... }:
    {
      services.vaultwarden = {
        enable = true;
        dbBackend = "sqlite";

        config = {
          DOMAIN = "https://vault.tihdizer.online";
          ROCKET_ADDRESS = "127.0.0.1";
          ROCKET_PORT = 8222;
          SIGNUPS_ALLOWED = false;
        };
      };
    };
}
