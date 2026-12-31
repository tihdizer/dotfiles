{ ... }:
{
  flake.modules.nixos.mull-restic =
    {
      config,
      pkgs,
      ...
    }:
    let
      secrets = config.sops.secrets;
      placeholder = config.sops.placeholder;

      backupDir = "/run/restic-backups-navidrome";
      database = "/var/lib/navidrome/navidrome.db";
    in
    {
      sops.secrets = {
        r2_account_id.sopsFile = ../../secrets/mull.yaml;
        r2_access_key_id.sopsFile = ../../secrets/mull.yaml;
        r2_secret_access_key.sopsFile = ../../secrets/mull.yaml;
        r2_bucket_backups.sopsFile = ../../secrets/mull.yaml;
        restic_password.sopsFile = ../../secrets/mull.yaml;
      };

      sops.templates."restic-r2.env" = {
        mode = "0400";
        content = ''
          AWS_ACCESS_KEY_ID=${placeholder.r2_access_key_id}
          AWS_SECRET_ACCESS_KEY=${placeholder.r2_secret_access_key}
          AWS_DEFAULT_REGION=auto
        '';
      };

      sops.templates."restic-vaultwarden-repository" = {
        mode = "0400";
        content = "s3:https://${placeholder.r2_account_id}.r2.cloudflarestorage.com/${placeholder.r2_bucket_backups}/vaultwarden";
      };

      sops.templates."restic-navidrome-repository" = {
        mode = "0400";
        content = "s3:https://${placeholder.r2_account_id}.r2.cloudflarestorage.com/${placeholder.r2_bucket_backups}/navidrome";
      };

      services.restic.backups.vaultwarden = {
        initialize = true;
        createWrapper = true;

        repositoryFile = config.sops.templates."restic-vaultwarden-repository".path;

        environmentFile = config.sops.templates."restic-r2.env".path;

        passwordFile = secrets.restic_password.path;

        extraOptions = [
          "s3.bucket-lookup=path"
        ];

        paths = [
          "/run/restic-backups-vaultwarden/data"
        ];

        backupPrepareCommand = ''
          set -euo pipefail
          umask 077

          mkdir -p /run/restic-backups-vaultwarden/data

          ${pkgs.sqlite}/bin/sqlite3 \
            /var/lib/vaultwarden/db.sqlite3 \
            ".backup '/run/restic-backups-vaultwarden/data/db.sqlite3'"

          ${pkgs.rsync}/bin/rsync -a \
            --exclude='/db.sqlite3*' \
            --exclude='/icon_cache/' \
            /var/lib/vaultwarden/ \
            /run/restic-backups-vaultwarden/data/
        '';

        timerConfig = {
          OnCalendar = "hourly";
          Persistent = true;
          RandomizedDelaySec = "5m";
        };

        pruneOpts = [
          "--keep-hourly 24"
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 12"
          "--keep-yearly 3"
        ];
      };

      services.restic.backups.navidrome = {
        initialize = true;
        createWrapper = true;

        repositoryFile = config.sops.templates."restic-navidrome-repository".path;

        environmentFile = config.sops.templates."restic-r2.env".path;

        passwordFile = secrets.restic_password.path;

        extraOptions = [
          "s3.bucket-lookup=path"
        ];

        paths = [
          "${backupDir}/navidrome.db"
        ];

        backupPrepareCommand = ''
          #!${pkgs.bash}/bin/bash
          set -euo pipefail
          umask 077

          mkdir -p "${backupDir}"
          test -f "${database}"

          ${pkgs.sqlite}/bin/sqlite3 "${database}" \
            ".backup '${backupDir}/navidrome.db'"
        '';

        timerConfig = {
          OnCalendar = "03:00";
          Persistent = true;
          RandomizedDelaySec = "15m";
        };

        pruneOpts = [
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 12"
          "--keep-yearly 3"
        ];
      };
    };
}
