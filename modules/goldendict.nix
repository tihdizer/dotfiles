{ ... }:
{
  flake.modules.nixos.goldendict =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        goldendict-ng
      ];
    };

  flake.modules.homeManager.goldendict =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      userDictDir = "${config.xdg.dataHome}/dictionaries";

      websites = [
        {
          id = "oxford-learners";
          name = "Oxford Learner's Dictionary";
          url = "https://www.oxfordlearnersdictionaries.com/search/english/?q=%GDWORD%";
          enabled = true;
        }
        {
          id = "oxford-collocations";
          name = "Oxford Collocations";
          url = "https://www.oxfordlearnersdictionaries.com/search/collocations/?q=%GDWORD%";
          enabled = true;
        }
        {
          id = "oed";
          name = "Oxford English Dictionary (OED)";
          url = "https://www.oed.com/search/dictionary/?scope=Entries&q=%GDWORD%";
          enabled = true;
        }
        {
          id = "oxford-american";
          name = "Oxford American Dictionary";
          url = "https://www.oxfordlearnersdictionaries.com/search/american_english/?q=%GDWORD%";
          enabled = false;
        }
        {
          id = "cambridge";
          name = "Cambridge Dictionary";
          url = "https://dictionary.cambridge.org/search/english/direct/?q=%GDWORD%";
          enabled = true;
        }
        {
          id = "collins";
          name = "Collins English Dictionary";
          url = "https://www.collinsdictionary.com/search/?dictCode=english&q=%GDWORD%";
          enabled = true;
        }
        {
          id = "longman";
          name = "Longman Dictionary (LDOCE)";
          url = "https://www.ldoceonline.com/search/english/direct/?q=%GDWORD%";
          enabled = true;
        }
        {
          id = "wordreference";
          name = "WordReference English";
          url = "https://www.wordreference.com/definition/%GDWORD%";
          enabled = true;
        }
        {
          id = "wiktionary";
          name = "Wiktionary (UK / Etymology)";
          url = "https://en.wiktionary.org/w/index.php?go=Go&search=%GDWORD%";
          enabled = true;
        }
        {
          id = "youglish-uk";
          name = "YouGlish Pronunciation (UK)";
          url = "https://youglish.com/pronounce/%GDWORD%/english/uk";
          enabled = true;
        }
      ];

      renderWebsite =
        w:
        ''<website id="${lib.escapeXML w.id}" name="${lib.escapeXML w.name}" url="${lib.escapeXML w.url}" enabled="${if w.enabled then "1" else "0"}" icon="${lib.escapeXML (w.icon or "")}" script="${lib.escapeXML (w.script or "")}"/>'';

      websiteXml = lib.concatMapStringsSep "\n    " renderWebsite websites;

      darkMode = if (config.stylix.polarity or "dark") == "light" then "0" else "1";

      configXml = pkgs.writeText "goldendict-config.xml" ''
        <?xml version="1.0" encoding="UTF-8"?>
        <config version="2">
          <paths>
            <path recursive="1">${lib.escapeXML userDictDir}</path>
          </paths>
          <sounddirs/>
          <websites>
            ${websiteXml}
          </websites>
          <preferences>
            <interfaceStyle>Default</interfaceStyle>
            <newTabsOpenInBackground>1</newTabsOpenInBackground>
            <openWebsiteInNewTab>1</openWebsiteInNewTab>
            <checkForNewReleases>0</checkForNewReleases>
            <darkMode>${darkMode}</darkMode>
            <darkReaderMode>${darkMode}</darkReaderMode>
          </preferences>
        </config>
      '';
    in
    {
      home.packages = with pkgs; [
        goldendict-ng
      ];

      # GoldenDict-ng persists config via Qt's QSaveFile on exit, which follows
      # symlinks into /nix/store and fails on a read-only target. Install a
      # writable copy during activation instead of linking via xdg.configFile.
      home.activation.goldendictConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${pkgs.coreutils}/bin/mkdir -p "${userDictDir}" "${config.xdg.configHome}/goldendict"
        run ${pkgs.coreutils}/bin/install -m 0644 "${configXml}" "${config.xdg.configHome}/goldendict/config"
      '';
    };
}
