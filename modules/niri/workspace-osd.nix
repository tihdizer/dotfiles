{ inputs, ... }:
{
  flake-file.inputs = {
    ags = {
      url = "github:aylur/ags";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.homeManager.workspace-osd =
    {
      config,
      pkgs,
      ...
    }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      agsPkg = inputs.ags.packages.${system}.ags.override {
        extraPackages = [
          inputs.ags.packages.${system}.io
          inputs.ags.packages.${system}.astal3
        ];
      };

      rawColors =
        if config ? lib.stylix then
          config.lib.stylix.colors.withHashtag
        else
          {
            base00 = "#272e33";
            base01 = "#2e383c";
            base02 = "#414b50";
            base03 = "#859289";
            base05 = "#d3c6aa";
            base06 = "#edeada";
            base0D = "#7fbbb3";
          };

      fontFamily =
        if config ? stylix.fonts then
          config.stylix.fonts.sansSerif.name
        else
          "DejaVu Sans";

      monoFont =
        if config ? stylix.fonts then
          config.stylix.fonts.monospace.name
        else
          "JetBrainsMono Nerd Font";

      osdScript = pkgs.writeText "workspace-osd.tsx" ''
        import app from "ags/gtk3/app"
        import { Astal, Gtk } from "ags/gtk3"
        import { subprocess, exec } from "ags/process"
        import { createState } from "gnim"
        import GLib from "gi://GLib"

        const icons: Record<string, string> = {
            "personal": "󰄛",
            "study": "󱓷",
            "work": "󰈔",
            "comms": "󰭹",
            "games": "󰊗",
            "media": "󰝚",
            "ops": "󰒋",
            "stash": "󰆓",
        }

        const [workspaceName, setWorkspaceName] = createState("Workspace")
        const [workspaceIcon, setWorkspaceIcon] = createState("󰄛")
        const [workspaceIdx, setWorkspaceIdx] = createState("")
        const [currentDate, setCurrentDate] = createState("")
        const [currentTime, setCurrentTime] = createState("")
        const [isVisible, setIsVisible] = createState(false)

        function updateDateTime() {
            const now = GLib.DateTime.new_now_local()
            const dateStr = now.format("%a %-d") || ""
            const timeStr = now.format("%H:%M") || ""
            if (currentDate.peek() !== dateStr) setCurrentDate(dateStr)
            if (currentTime.peek() !== timeStr) setCurrentTime(timeStr)
        }

        updateDateTime()
        GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 1, () => {
            if (isVisible.peek()) {
                updateDateTime()
            }
            return GLib.SOURCE_CONTINUE
        })

        let hideTimer: number | null = null
        let inOverview = false
        let lastFocusedWindowId: number | null = null
        let currentFocusedWs: { id: number, name: string, idx: number } | null = null

        const workspaceMap = new Map<number, { id: number, name: string, idx: number, is_focused: boolean }>()
        const knownWindowIds = new Set<number>()

        function showPopup(name: string, idx: string, keepOpen = false) {
            setWorkspaceName(name)
            setWorkspaceIdx(idx)
            setWorkspaceIcon(icons[name.toLowerCase()] || "󰄛")

            updateDateTime()
            setIsVisible(true)

            if (hideTimer !== null) {
                GLib.source_remove(hideTimer)
                hideTimer = null
            }

            if (!keepOpen && !inOverview) {
                hideTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 1000, () => {
                    setIsVisible(false)
                    hideTimer = null
                    return GLib.SOURCE_REMOVE
                })
            }
        }

        function triggerCurrentWs(keepOpen = false) {
            if (currentFocusedWs) {
                showPopup(currentFocusedWs.name, `#''${currentFocusedWs.idx}`, keepOpen)
            }
        }

        try {
            const initialWs = JSON.parse(exec(["${pkgs.niri}/bin/niri", "msg", "-j", "workspaces"]))
            for (const ws of initialWs) {
                const item = {
                    id: ws.id,
                    name: ws.name || `Workspace ''${ws.idx}`,
                    idx: ws.idx,
                    is_focused: ws.is_focused,
                }
                workspaceMap.set(ws.id, item)
                if (ws.is_focused) {
                    currentFocusedWs = item
                    setWorkspaceName(item.name)
                    setWorkspaceIdx(`#''${item.idx}`)
                    setWorkspaceIcon(icons[item.name.toLowerCase()] || "󰄛")
                }
            }
            const initialWins = JSON.parse(exec(["${pkgs.niri}/bin/niri", "msg", "-j", "windows"]))
            for (const win of initialWins) {
                knownWindowIds.add(win.id)
                if (win.is_focused) {
                    lastFocusedWindowId = win.id
                }
            }
        } catch (e) {
            console.error("workspace-osd initial query failed:", e)
        }

        subprocess(["${pkgs.niri}/bin/niri", "msg", "-j", "event-stream"], (line) => {
            try {
                const event = JSON.parse(line)

                if (event.WindowFocusTimestampChanged) {
                    return
                }

                if (event.WorkspacesChanged) {
                    const prevFocusedId = currentFocusedWs?.id ?? null
                    workspaceMap.clear()
                    let nextFocused: { id: number, name: string, idx: number, is_focused: boolean } | null = null
                    for (const ws of event.WorkspacesChanged.workspaces) {
                        const item = {
                            id: ws.id,
                            name: ws.name || `Workspace ''${ws.idx}`,
                            idx: ws.idx,
                            is_focused: ws.is_focused,
                        }
                        workspaceMap.set(ws.id, item)
                        if (ws.is_focused) nextFocused = item
                    }
                    if (nextFocused) {
                        currentFocusedWs = nextFocused
                        if (nextFocused.id !== prevFocusedId) {
                            triggerCurrentWs()
                        }
                    }
                } else if (event.WorkspaceActivated) {
                    const { id, focused } = event.WorkspaceActivated
                    const ws = workspaceMap.get(id)
                    if (ws && focused) {
                        const changed = !currentFocusedWs || currentFocusedWs.id !== ws.id
                        currentFocusedWs = ws
                        if (changed) {
                            triggerCurrentWs()
                        }
                    }
                } else if (event.WorkspaceActiveWindowChanged) {
                    const { workspace_id } = event.WorkspaceActiveWindowChanged
                    const ws = workspaceMap.get(workspace_id)
                    if (ws && (!currentFocusedWs || currentFocusedWs.id !== ws.id)) {
                        currentFocusedWs = ws
                    }
                } else if (event.WindowsChanged) {
                    knownWindowIds.clear()
                    for (const win of event.WindowsChanged.windows) {
                        knownWindowIds.add(win.id)
                        if (win.is_focused) lastFocusedWindowId = win.id
                    }
                } else if (event.WindowOpenedOrChanged) {
                    const win = event.WindowOpenedOrChanged.window
                    const isNew = !knownWindowIds.has(win.id)
                    knownWindowIds.add(win.id)

                    if (win.is_focused) {
                        const focusChanged = lastFocusedWindowId !== win.id
                        lastFocusedWindowId = win.id
                        if (currentFocusedWs && win.workspace_id === currentFocusedWs.id && (isNew || focusChanged)) {
                            triggerCurrentWs()
                        }
                    } else if (lastFocusedWindowId === win.id) {
                        lastFocusedWindowId = null
                    }
                } else if (event.WindowClosed) {
                    knownWindowIds.delete(event.WindowClosed.id)
                    if (lastFocusedWindowId === event.WindowClosed.id) {
                        lastFocusedWindowId = null
                    }
                } else if (event.WindowFocusChanged) {
                    const winId = event.WindowFocusChanged.id
                    if (winId !== null && winId !== lastFocusedWindowId) {
                        lastFocusedWindowId = winId
                        triggerCurrentWs()
                    }
                } else if (event.WindowLayoutsChanged) {
                    triggerCurrentWs()
                } else if (event.OverviewOpenedOrClosed) {
                    inOverview = event.OverviewOpenedOrClosed.is_open
                    triggerCurrentWs(inOverview)
                }
            } catch (e) {
                console.error("workspace-osd event parse error:", e)
            }
        })

        app.start({
            instanceName: "workspace-osd",
            css: `
                window {
                    background-color: transparent;
                }

                .osd-pill {
                    background-color: rgba(46, 56, 60, 0.75);
                    border: 1px solid ${rawColors.base0D};
                    border-radius: 2px;
                    padding: 3px 10px;
                }

                .osd-icon {
                    font-family: "${monoFont}", monospace;
                    font-size: 13px;
                    color: ${rawColors.base0D};
                    margin-right: 6px;
                }

                .osd-name {
                    font-family: "${fontFamily}", sans-serif;
                    font-size: 12px;
                    font-weight: bold;
                    color: ${rawColors.base06};
                    margin-right: 6px;
                }

                .osd-idx {
                    font-family: "${monoFont}", monospace;
                    font-size: 11px;
                    font-weight: normal;
                    color: ${rawColors.base03};
                    margin-right: 6px;
                }

                .osd-sep {
                    font-family: "${fontFamily}", sans-serif;
                    font-size: 11px;
                    color: ${rawColors.base03};
                    margin-right: 6px;
                }

                .osd-date {
                    font-family: "${fontFamily}", sans-serif;
                    font-size: 12px;
                    color: ${rawColors.base05};
                    margin-right: 6px;
                }

                .osd-time {
                    font-family: "${monoFont}", monospace;
                    font-size: 12px;
                    font-weight: bold;
                    color: ${rawColors.base06};
                }
            `,
            main() {
                return (
                    <window
                        name="workspace-osd"
                        layer={Astal.Layer.OVERLAY}
                        anchor={Astal.WindowAnchor.BOTTOM | Astal.WindowAnchor.RIGHT}
                        marginRight={14}
                        marginBottom={10}
                        visible={isVisible}
                    >
                        <box class="osd-pill" vertical={false} halign={Gtk.Align.END} valign={Gtk.Align.CENTER}>
                            <label class="osd-icon" label={workspaceIcon} />
                            <label class="osd-name" label={workspaceName} />
                            <label class="osd-idx" label={workspaceIdx} />
                            <label class="osd-sep" label="·" />
                            <label class="osd-date" label={currentDate} />
                            <label class="osd-time" label={currentTime} />
                        </box>
                    </window>
                )
            }
        })
      '';

      osdPackage = pkgs.stdenv.mkDerivation {
        pname = "niri-workspace-osd";
        version = "0.1.0";
        dontUnpack = true;

        nativeBuildInputs = [
          agsPkg
          pkgs.wrapGAppsHook3
          pkgs.gobject-introspection
        ];

        buildInputs = [
          pkgs.glib
          pkgs.gjs
          pkgs.gtk3
          inputs.ags.packages.${system}.io
          inputs.ags.packages.${system}.astal3
        ];

        installPhase = ''
          mkdir -p $out/bin
          cp ${osdScript} ./app.tsx
          ags bundle --gtk 3 ./app.tsx $out/bin/niri-workspace-osd
        '';
      };
    in
    {
      home.packages = [
        agsPkg
        osdPackage
      ];

      systemd.user.services.workspace-osd = {
        Unit = {
          Description = "Niri Workspace OSD popup with AGS";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${osdPackage}/bin/niri-workspace-osd";
          Restart = "always";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };
}
