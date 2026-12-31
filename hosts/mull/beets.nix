{ ... }:
{
  flake.modules.nixos.mull-beets =
    { config, pkgs, ... }:
    let
      inboxFolder = "/var/media/inbox";
      musicFolder = "/var/media/music";
      configDir = "/var/lib/beets";

      beetsConfigFile = pkgs.writeText "config.yaml" ''
        directory: ${musicFolder}

        library: ${configDir}/beets_library.db

        import:
          write: yes
          copy: no
          move: yes
          quiet: yes
          resume: no
          autotag: yes
          quiet_fallback: asis
          duplicate_action: merge

        match:
          strong_rec_thresh: 0.30
          medium_rec_thresh: 0.50
          distance_weights:
            data_source: 2.0
            artist: 3.0
            album: 3.0
            media: 1.0
            mediums: 1.0
            year: 1.0
            country: 0.5
            label: 0.5
            catalognum: 0.5
            albumdisambig: 0.5
            album_id: 5.0
            tracks: 2.0
            missing_tracks: 0.0
            unmatched_tracks: 0.0
            track_title: 3.0
            track_artist: 2.0
            track_index: 1.0
            track_length: 2.0
            track_id: 5.0
            medium: 1.0

        paths:
          default: $albumartist/$album/$track - $title
          comp: Compilations/$album/$track - $title
          singleton: Non-Album/$artist - $title

        plugins: fetchart embedart lastgenre scrub musicbrainz fromfilename lyrics

        embedart:
          auto: yes 

        fetchart:
          auto: yes
          maxwidth: 1000

        lyrics:
          sources: lrclib
      '';

      beetsWatchScript = pkgs.writeShellScript "beets-watch" ''
        PATH="${
          pkgs.lib.makeBinPath [
            pkgs.beets
            pkgs.inotify-tools
            pkgs.coreutils
            pkgs.findutils
            pkgs.lsof
          ]
        }"

        mkdir -p "${inboxFolder}" "${musicFolder}" "${configDir}"

        process_inbox() {
          while lsof +D "${inboxFolder}" > /dev/null 2>&1; do
            sleep 3
          done

          prev_size=$(du -sb "${inboxFolder}" 2>/dev/null | cut -f1)
          sleep 15
          curr_size=$(du -sb "${inboxFolder}" 2>/dev/null | cut -f1)

          while [ "$prev_size" != "$curr_size" ] || lsof +D "${inboxFolder}" > /dev/null 2>&1; do
            echo "Files are still growing or being written. Holding off..."
            prev_size=$curr_size
            sleep 5
            curr_size=$(du -sb "${inboxFolder}" 2>/dev/null | cut -f1)
          done

          if [ -z "$(ls -A "${inboxFolder}")" ]; then
            return
          fi

          echo "Transfers fully completed. Running beets import..."
          beet -c "${beetsConfigFile}" import -q "${inboxFolder}" || true
          find "${inboxFolder}" -mindepth 1 -type d -empty -delete

          echo "Triggering Navidrome scan..."
          ${pkgs.runtimeShell} ${config.sops.templates."beets-navidrome-scan.sh".path} || true
        }

        echo "Starting beets watcher on ${inboxFolder}..."
        if [ -n "$(ls -A "${inboxFolder}")" ]; then
          echo "Existing files found in inbox on startup. Waiting for transfers to settle..."
          process_inbox
        fi

        while true; do
          inotifywait -r -e close_write -e moved_to -e create "${inboxFolder}" > /dev/null 2>&1

          echo "Activity detected. Waiting for transfers to settle..."
          sleep 5
          process_inbox
        done
      '';
    in
    {
      sops.secrets.password = {
        sopsFile = ../../secrets/mull.yaml;
      };

      sops.templates."beets-navidrome-scan.sh" = {
        content = ''
          #!${pkgs.runtimeShell}
          SALT="beets-$(${pkgs.coreutils}/bin/date +%s)"
          TOKEN="$(printf '%s%s' '${config.sops.placeholder.password}' "$SALT" | ${pkgs.coreutils}/bin/md5sum | ${pkgs.coreutils}/bin/cut -d' ' -f1)"
          ${pkgs.curl}/bin/curl -s -G "http://127.0.0.1:4533/rest/startScan.view" \
            --data-urlencode "u=tihdizer" \
            --data-urlencode "t=$TOKEN" \
            --data-urlencode "s=$SALT" \
            --data-urlencode "v=1.16.1" \
            --data-urlencode "c=beets" \
            --data-urlencode "f=json"
        '';
        mode = "0750";
        owner = "tihdizer";
        group = "users";
      };

      environment.systemPackages = [
        pkgs.beets
        pkgs.inotify-tools
        pkgs.lsof
      ];

      systemd.tmpfiles.rules = [
        "d ${inboxFolder} 0775 tihdizer users -"
        "d ${musicFolder} 0775 tihdizer users -"
        "d ${configDir} 0750 tihdizer users -"
      ];

      systemd.services.beets-watcher = {
        description = "Beets Automated Music Importer";
        wantedBy = [ "multi-user.target" ];
        after = [
          "rclone-r2-music.service"
        ];
        requires = [
          "rclone-r2-music.service"
        ];

        serviceConfig = {
          Type = "simple";
          User = "tihdizer";
          Group = "users";
          ExecStart = beetsWatchScript;
          Restart = "on-failure";
          RestartSec = "10s";
          MemoryMax = "1G";
          MemoryHigh = "300M";
          CPUQuota = "30%";
        };
      };
    };
}
