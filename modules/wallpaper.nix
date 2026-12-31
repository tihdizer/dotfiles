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

        # Auto-detect currently active outputs from awww query
        ACTIVE_NAMES=()
        ACTIVE_RES=()
        OUTPUTS_INFO=$(awww query 2>/dev/null || true)
        if [ -n "$OUTPUTS_INFO" ]; then
            while read -r name res; do
                if [ -n "$name" ] && [ -n "$res" ]; then
                    ACTIVE_NAMES+=("$name")
                    ACTIVE_RES+=("$res")
                fi
            done < <(echo "$OUTPUTS_INFO" | awk -F': ' '/: .*: [0-9]+x[0-9]+/ { split($3, a, ","); print $2, a[1] }')
        fi

        # Pre-render 3 generic daily slots (independent of monitor names),
        # or more if >3 monitors are currently connected.
        MIN_SLOTS=3
        NUM_ACTIVE=''${#ACTIVE_NAMES[@]}
        TOTAL_SLOTS=$MIN_SLOTS
        if [ "$NUM_ACTIVE" -gt "$TOTAL_SLOTS" ]; then
            TOTAL_SLOTS=$NUM_ACTIVE
        fi

        SEARCH_FETCHED=0
        TOTAL_COUNT=0

        for ((SLOT=1; SLOT<=TOTAL_SLOTS; SLOT++)); do
            IDX=$(( SLOT - 1 ))
            OUT_NAME=""
            RES="1920x1080"
            if [ "$IDX" -lt "$NUM_ACTIVE" ]; then
                OUT_NAME="''${ACTIVE_NAMES[$IDX]}"
                RES="''${ACTIVE_RES[$IDX]}"
            fi
            SLOT_KEY="slot-''${SLOT}"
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

            TARGET_BASE="$CACHE_DIR/''${TODAY}-''${SLOT_KEY}"
            TARGET_RAW="''${TARGET_BASE}-raw.jpg"
            TARGET_INFO="''${TARGET_BASE}.json"
            TARGET_COMPOSED="''${TARGET_BASE}-''${RES}-composed.jpg"
            CURRENT_COMPOSED="$CACHE_DIR/current-''${SLOT_KEY}.jpg"
            CURRENT_INFO="$CACHE_DIR/current-''${SLOT_KEY}.json"

            # Download raw artwork once per slot per day (skip network if already cached locally)
            if [ "$FORCE" -eq 1 ] || [ "$RANDOM_PICK" -eq 1 ] || [ ! -f "$TARGET_RAW" ]; then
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
                        SEED=$(echo "$RANDOM-''${SLOT_KEY}-$(date +%s%N)" | cksum | awk '{print $1}')
                    else
                        SEED=$(echo "''${TODAY}-''${SLOT_KEY}" | cksum | awk '{print $1}')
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

                        echo "Slot $SLOT_KEY: Downloading '$TITLE' by $ARTIST..."
                        if curl -fsSL --connect-timeout 10 --max-time 25 "$IMG_URL" -o "$TARGET_RAW"; then
                            echo "$OBJ_DATA" > "$TARGET_INFO"
                            rm -f "$TARGET_COMPOSED"
                        else
                            rm -f "$TARGET_RAW"
                            if [ -n "$IMG_URL_SMALL" ] && [ "$IMG_URL_SMALL" != "null" ] && [ "$IMG_URL_SMALL" != "$IMG_URL" ]; then
                                echo "Slot $SLOT_KEY: Primary image failed/timed out, trying smaller image..."
                                if curl -fsSL --connect-timeout 10 --max-time 20 "$IMG_URL_SMALL" -o "$TARGET_RAW"; then
                                    echo "$OBJ_DATA" > "$TARGET_INFO"
                                    rm -f "$TARGET_COMPOSED"
                                else
                                    rm -f "$TARGET_RAW"
                                fi
                            fi
                        fi
                    fi
                fi
            fi

            # Render composed image for this slot's resolution if missing or forced
            if [ -f "$TARGET_RAW" ] && { [ "$FORCE" -eq 1 ] || [ "$RANDOM_PICK" -eq 1 ] || [ ! -f "$TARGET_COMPOSED" ]; }; then
                if [ -f "$TARGET_INFO" ]; then
                    TITLE=$(jq -r '.title // "Untitled"' "$TARGET_INFO")
                    ARTIST=$(jq -r '.artistDisplayName // "Unknown Artist"' "$TARGET_INFO")
                    DATE=$(jq -r '.objectDate // ""' "$TARGET_INFO")
                    MUSEUM=$(jq -r '.department // "The Metropolitan Museum of Art"' "$TARGET_INFO")
                else
                    TITLE="Untitled"
                    ARTIST="Unknown Artist"
                    DATE=""
                    MUSEUM="The Metropolitan Museum of Art"
                fi

                META_LINE="$ARTIST"
                if [ -n "$DATE" ]; then
                    META_LINE="$ARTIST | $MUSEUM, $DATE"
                else
                    META_LINE="$ARTIST | $MUSEUM"
                fi

                TITLE_ESC=$(echo "$TITLE" | sed 's/"/\\"/g')
                META_ESC=$(echo "$META_LINE" | sed 's/"/\\"/g')

                echo "Slot $SLOT_KEY: Rendering uncropped image at ''${WIDTH}x''${HEIGHT}..."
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

            WALLPAPER_TO_APPLY=""
            if [ -f "$TARGET_COMPOSED" ]; then
                ln -sf "$TARGET_COMPOSED" "$CURRENT_COMPOSED"
                [ -f "$TARGET_INFO" ] && cp "$TARGET_INFO" "$CURRENT_INFO"
                WALLPAPER_TO_APPLY="$TARGET_COMPOSED"
            elif [ -f "$CURRENT_COMPOSED" ]; then
                WALLPAPER_TO_APPLY="$CURRENT_COMPOSED"
            else
                LATEST_COMPOSED=$(find "$CACHE_DIR" -type f -name "*-''${SLOT_KEY}-*-composed.jpg" 2>/dev/null | sort -r | head -n1 || true)
                if [ -z "$LATEST_COMPOSED" ]; then
                    LATEST_COMPOSED=$(find "$CACHE_DIR" -type f -name "*-composed.jpg" 2>/dev/null | sort -r | head -n1 || true)
                fi
                if [ -n "$LATEST_COMPOSED" ] && [ -f "$LATEST_COMPOSED" ]; then
                    WALLPAPER_TO_APPLY="$LATEST_COMPOSED"
                    ln -sf "$WALLPAPER_TO_APPLY" "$CURRENT_COMPOSED"
                fi
            fi

            # If this slot maps to a currently active output in awww, apply wallpaper immediately
            if [ -n "$OUT_NAME" ] && [ -n "$WALLPAPER_TO_APPLY" ]; then
                echo "Output $OUT_NAME ($SLOT_KEY): Setting wallpaper via awww ($WALLPAPER_TO_APPLY)..."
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
