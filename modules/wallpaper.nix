{ ... }:
{
  flake.modules.homeManager.wallpaper =
    {
      pkgs,
      lib,
      ...
    }:
    let
      dailyArtScript = pkgs.writeShellScriptBin "daily-art-wallpaper" ''
        set -euo pipefail
        export PATH="${
          lib.makeBinPath [
            pkgs.awww
            pkgs.curl
            pkgs.jq
            pkgs.gawk
            pkgs.imagemagick
            pkgs.coreutils
            pkgs.findutils
            pkgs.libnotify
          ]
        }:$PATH"

        CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/art-wallpaper"
        mkdir -p "$CACHE_DIR"

        FORCE=0
        RANDOM_PICK=0

        for arg in "$@"; do
            case "$arg" in
                -f|--force) FORCE=1 ;;
                -r|--random) RANDOM_PICK=1 ;;
            esac
        done

        TODAY=$(date +%Y-%m-%d)

        # Ensure awww-daemon is running and responsive
        if ! awww query >/dev/null 2>&1; then
            rm -f "/run/user/$(id -u)/wayland-"*"-awww-daemon"*.sock 2>/dev/null || true
            awww-daemon &
            sleep 1
        fi

        # Pre-configured outputs (ensures offline displays like TV are always pre-rendered)
        declare -A OUTPUTS_MAP=(
            ["DP-3"]="1920x1080"
            ["DP-5"]="1920x1080"
            ["HDMI-A-1"]="3840x2160"
        )

        # Merge with currently active outputs from awww query
        OUTPUTS_INFO=$(awww query 2>/dev/null || true)
        if [ -n "$OUTPUTS_INFO" ]; then
            while read -r name res; do
                if [ -n "$name" ] && [ -n "$res" ]; then
                    OUTPUTS_MAP["$name"]="$res"
                fi
            done < <(echo "$OUTPUTS_INFO" | awk -F': ' '/: .*: [0-9]+x[0-9]+/ { split($3, a, ","); print $2, a[1] }')
        fi

        SEARCH_FETCHED=0
        TOTAL_COUNT=0

        for OUT_NAME in "''${!OUTPUTS_MAP[@]}"; do
            RES="''${OUTPUTS_MAP[$OUT_NAME]:-1920x1080}"
            WIDTH=$(echo "$RES" | cut -d'x' -f1)
            HEIGHT=$(echo "$RES" | cut -d'x' -f2)

            SCALE_FACTOR=1
            if [ "$WIDTH" -ge 3000 ]; then
                SCALE_FACTOR=2
            fi

            PAD_X=$(( 48 * SCALE_FACTOR ))
            PAD_Y=$(( 48 * SCALE_FACTOR ))
            TITLE_PT=$(( 28 * SCALE_FACTOR ))
            META_PT=$(( 16 * SCALE_FACTOR ))
            GRAD_H=$(( 360 * SCALE_FACTOR ))

            TARGET_BASE="$CACHE_DIR/''${TODAY}-''${OUT_NAME}"
            TARGET_RAW="''${TARGET_BASE}-raw.jpg"
            TARGET_COMPOSED="''${TARGET_BASE}-composed.jpg"
            TARGET_INFO="''${TARGET_BASE}.json"
            CURRENT_COMPOSED="$CACHE_DIR/current-''${OUT_NAME}.jpg"
            CURRENT_INFO="$CACHE_DIR/current-''${OUT_NAME}.json"

            if [ "$FORCE" -eq 1 ] || [ "$RANDOM_PICK" -eq 1 ] || [ ! -f "$TARGET_COMPOSED" ]; then
                if [ "$SEARCH_FETCHED" -eq 0 ]; then
                    SEARCH_FETCHED=1
                    # Fetch highlight paintings collection only when needed
                    SEARCH_RESP=$(curl -fsS --connect-timeout 10 --max-time 15 "https://collectionapi.metmuseum.org/public/collection/v1.1/search?hasImages=true&isHighlight=true&q=painting" || true)
                    TOTAL_COUNT=$(echo "$SEARCH_RESP" | jq -r 'if type == "object" and (.total | type == "number") then .total else 0 end' 2>/dev/null || echo 0)
                    if ! [[ "$TOTAL_COUNT" =~ ^[0-9]+$ ]]; then
                        TOTAL_COUNT=0
                    fi
                fi

                if [ "$TOTAL_COUNT" -gt 0 ]; then
                    if [ "$RANDOM_PICK" -eq 1 ]; then
                        SEED=$(echo "$RANDOM-''${OUT_NAME}-$(date +%s%N)" | cksum | awk '{print $1}')
                    else
                        SEED=$(echo "''${TODAY}-''${OUT_NAME}" | cksum | awk '{print $1}')
                    fi
                    INDEX=$(( SEED % TOTAL_COUNT ))

                    IMG_URL=""
                    IMG_URL_SMALL=""
                    OBJ_DATA=""

                    # Query paginated search results at the selected offset
                    PAGE_RESP=$(curl -fsS --connect-timeout 10 --max-time 15 "https://collectionapi.metmuseum.org/public/collection/v1.1/search?hasImages=true&isHighlight=true&q=painting&offset=''${INDEX}&limit=20" || true)
                    PAGE_COUNT=$(echo "$PAGE_RESP" | jq -r 'if type == "object" and (.objectIDs | type == "array") then (.objectIDs | length) else 0 end' 2>/dev/null || echo 0)

                    for ((i=0; i<PAGE_COUNT; i++)); do
                        OBJECT_ID=$(echo "$PAGE_RESP" | jq -r ".objectIDs[$i]" 2>/dev/null || true)
                        if [ -n "$OBJECT_ID" ] && [ "$OBJECT_ID" != "null" ]; then
                            OBJ_DATA=$(curl -fsS --connect-timeout 5 --max-time 10 "https://collectionapi.metmuseum.org/public/collection/v1/objects/$OBJECT_ID" || true)
                            IMG_URL=$(echo "$OBJ_DATA" | jq -r '.primaryImage // empty' 2>/dev/null || true)
                            IMG_URL_SMALL=$(echo "$OBJ_DATA" | jq -r '.primaryImageSmall // empty' 2>/dev/null || true)
                            if [ -n "$IMG_URL" ] && [ "$IMG_URL" != "null" ]; then
                                break
                            fi
                        fi
                    done

                    if [ -n "$IMG_URL" ] && [ "$IMG_URL" != "null" ]; then
                        TITLE=$(echo "$OBJ_DATA" | jq -r '.title // "Untitled"')
                        ARTIST=$(echo "$OBJ_DATA" | jq -r '.artistDisplayName // "Unknown Artist"')
                        DATE=$(echo "$OBJ_DATA" | jq -r '.objectDate // ""')
                        MUSEUM=$(echo "$OBJ_DATA" | jq -r '.department // "The Metropolitan Museum of Art"')

                        echo "Target $OUT_NAME: Downloading '$TITLE' by $ARTIST..."
                        DOWNLOADED=0
                        if curl -fsSL --connect-timeout 10 --max-time 25 "$IMG_URL" -o "$TARGET_RAW"; then
                            DOWNLOADED=1
                        else
                            rm -f "$TARGET_RAW"
                            if [ -n "$IMG_URL_SMALL" ] && [ "$IMG_URL_SMALL" != "null" ] && [ "$IMG_URL_SMALL" != "$IMG_URL" ]; then
                                echo "Target $OUT_NAME: Primary image failed/timed out, trying smaller image..."
                                if curl -fsSL --connect-timeout 10 --max-time 20 "$IMG_URL_SMALL" -o "$TARGET_RAW"; then
                                    DOWNLOADED=1
                                else
                                    rm -f "$TARGET_RAW"
                                fi
                            fi
                        fi

                        if [ "$DOWNLOADED" -eq 1 ]; then
                            echo "$OBJ_DATA" > "$TARGET_INFO"

                            META_LINE="$ARTIST"
                            if [ -n "$DATE" ]; then
                                META_LINE="$ARTIST | $MUSEUM, $DATE"
                            else
                                META_LINE="$ARTIST | $MUSEUM"
                            fi

                            TITLE_ESC=$(echo "$TITLE" | sed 's/"/\\"/g')
                            META_ESC=$(echo "$META_LINE" | sed 's/"/\\"/g')

                            echo "Target $OUT_NAME: Rendering uncropped image at ''${WIDTH}x''${HEIGHT}..."
                            if ! magick "$TARGET_RAW" \
                                -resize "''${WIDTH}x''${HEIGHT}" \
                                -background "#141617" \
                                -gravity center \
                                -extent "''${WIDTH}x''${HEIGHT}" \
                                \( -size "''${WIDTH}x''${GRAD_H}" gradient:none-"rgba(0,0,0,0.75)" -channel A -evaluate pow 2.2 +channel \) \
                                -gravity south -composite \
                                -gravity southwest \
                                -font "DejaVu-Sans-Bold" -pointsize "$TITLE_PT" \
                                -fill "rgba(0,0,0,0.8)" -annotate "+$(( PAD_X + 2 * SCALE_FACTOR ))+$(( PAD_Y + 30 * SCALE_FACTOR ))" "$TITLE_ESC" \
                                -fill "#ffffff" -annotate "+''${PAD_X}+$(( PAD_Y + 28 * SCALE_FACTOR ))" "$TITLE_ESC" \
                                -font "DejaVu-Sans" -pointsize "$META_PT" \
                                -fill "rgba(0,0,0,0.8)" -annotate "+$(( PAD_X + 2 * SCALE_FACTOR ))+$(( PAD_Y + 2 * SCALE_FACTOR ))" "$META_ESC" \
                                -fill "#e0e0e0" -annotate "+''${PAD_X}+''${PAD_Y}" "$META_ESC" \
                                "$TARGET_COMPOSED"; then
                                rm -f "$TARGET_COMPOSED"
                            fi
                        fi
                    fi
                fi
            fi

            WALLPAPER_TO_APPLY=""
            if [ -f "$TARGET_COMPOSED" ]; then
                ln -sf "$TARGET_COMPOSED" "$CURRENT_COMPOSED"
                [ -f "$TARGET_INFO" ] && cp "$TARGET_INFO" "$CURRENT_INFO"
                WALLPAPER_TO_APPLY="$TARGET_COMPOSED"
            elif [ -f "$CURRENT_COMPOSED" ]; then
                WALLPAPER_TO_APPLY="$CURRENT_COMPOSED"
            else
                LATEST_COMPOSED=$(find "$CACHE_DIR" -type f -name "*-''${OUT_NAME}-composed.jpg" 2>/dev/null | sort -r | head -n1 || true)
                if [ -z "$LATEST_COMPOSED" ]; then
                    LATEST_COMPOSED=$(find "$CACHE_DIR" -type f -name "*-composed.jpg" 2>/dev/null | sort -r | head -n1 || true)
                fi
                if [ -n "$LATEST_COMPOSED" ] && [ -f "$LATEST_COMPOSED" ]; then
                    WALLPAPER_TO_APPLY="$LATEST_COMPOSED"
                    ln -sf "$WALLPAPER_TO_APPLY" "$CURRENT_COMPOSED"
                fi
            fi

            # If this output is currently active in awww, apply wallpaper immediately
            if [ -n "$WALLPAPER_TO_APPLY" ] && echo "$OUTPUTS_INFO" | grep -q ": $OUT_NAME:"; then
                echo "Output $OUT_NAME: Setting wallpaper via awww ($WALLPAPER_TO_APPLY)..."
                awww img -o "$OUT_NAME" "$WALLPAPER_TO_APPLY" --transition-type fade --transition-duration 2 || true
            fi
        done

        # Cleanup old cache files
        find "$CACHE_DIR" -type f \( -name "*.jpg" -o -name "*.json" \) ! -name "current-*" -mtime +7 -delete 2>/dev/null || true
      '';

      niriWatcherScript = pkgs.writeShellScriptBin "daily-art-wallpaper-watcher" ''
        set -euo pipefail
        export PATH="${
          lib.makeBinPath [
            pkgs.niri
            pkgs.gnugrep
            pkgs.coreutils
          ]
        }:$PATH"

        niri msg -j event-stream 2>/dev/null | while read -r line; do
            if echo "$line" | grep -q '"OutputsChanged"'; then
                sleep 1
                ${dailyArtScript}/bin/daily-art-wallpaper || true
            fi
        done
      '';
    in
    {
      home.packages = [
        pkgs.awww
        pkgs.imagemagick
        dailyArtScript
      ];

      systemd.user.services.awww-daemon = {
        Unit = {
          Description = "Awww Wayland Wallpaper Daemon";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${pkgs.awww}/bin/awww-daemon";
          Restart = "on-failure";
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      systemd.user.services.daily-art-wallpaper = {
        Unit = {
          Description = "Daily Art Wallpaper Changer";
          After = [
            "graphical-session.target"
            "awww-daemon.service"
          ];
          Wants = [ "awww-daemon.service" ];
        };
        Service = {
          Type = "oneshot";
          ExecStart = "${dailyArtScript}/bin/daily-art-wallpaper";
        };
      };

      systemd.user.services.daily-art-wallpaper-watcher = {
        Unit = {
          Description = "Watch for Display Hotplug and Apply Art Wallpapers";
          PartOf = [ "graphical-session.target" ];
          After = [
            "graphical-session.target"
            "awww-daemon.service"
          ];
        };
        Service = {
          ExecStart = "${niriWatcherScript}/bin/daily-art-wallpaper-watcher";
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      systemd.user.timers.daily-art-wallpaper = {
        Unit = {
          Description = "Change Art Wallpaper Daily at Midnight";
        };
        Timer = {
          OnCalendar = "daily";
          Persistent = true;
          Unit = "daily-art-wallpaper.service";
        };
        Install = {
          WantedBy = [ "timers.target" ];
        };
      };
    };
}
