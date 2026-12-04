{ ... }:
{
  flake.modules.nixos.mull-locales =
    { ... }:
    {
      i18n = {
        defaultLocale = "en_GB.UTF-8";
        extraLocales = [
          "en_GB.UTF-8/UTF-8"
          "en_US.UTF-8/UTF-8"
        ];
      };

      time.timeZone = "Europe/Moscow";
    };
}
