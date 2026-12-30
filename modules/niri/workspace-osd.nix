{ inputs, ... }:
{
  flake-file.inputs = {
    ags = {
      url = "github:aylur/ags";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.homeManager.workspace-osd =
    { config, pkgs, ... }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      agsPkg = inputs.ags.packages.${system}.ags.override {
        extraPackages = [
          inputs.ags.packages.${system}.io
          inputs.ags.packages.${system}.astal4
        ];
      };

      c =
        if config ? lib.stylix then
          config.lib.stylix.colors.withHashtag
        else
          {
            base01 = "#2e383c";
            base02 = "#414b50";
            base03 = "#859289";
            base05 = "#d3c6aa";
            base06 = "#edeada";
            base0D = "#7fbbb3";
          };

      fontFamily = if config ? stylix.fonts then config.stylix.fonts.sansSerif.name else "DejaVu Sans";
      monoFont = if config ? stylix.fonts then config.stylix.fonts.monospace.name else "JetBrainsMono Nerd Font";

      osdScript = pkgs.writeText "workspace-osd.tsx" ''
        import app from "ags/gtk4/app"
        import { Astal, Gtk, Gdk } from "ags/gtk4"
        import { subprocess, exec } from "ags/process"
        import { createState } from "gnim"
        import GLib from "gi://GLib"
        import Gio from "gi://Gio"
        import Cairo from "gi://cairo"

        const MAP_H = 100, MAX_W_PCT = 0.5, GAP = 2, MIN_ICON_WIN = 16, HIDE_MS = 1000
        const wsIcons: Record<string, string> = {
            personal: "󰄛", study: "󱓷", work: "󰈔", comms: "󰭹",
            games: "󰊗", media: "󰝚", ops: "󰒋", stash: "󰆓",
            secondary: "󰍹",
        }
        const rgba = (hex: string, a: number) => {
            const h = hex.replace(/^#/, "")
            return `rgba(''${parseInt(h.slice(0, 2), 16)}, ''${parseInt(h.slice(2, 4), 16)}, ''${parseInt(h.slice(4, 6), 16)}, ''${a})`
        }

        const [wsName, setWsName] = createState("Workspace")
        const [wsIcon, setWsIcon] = createState("󰄛")
        const [wsIdx, setWsIdx] = createState("")
        const [date, setDate] = createState("")
        const [time, setTime] = createState("")
        const [winVis, setWinVis] = createState(false)
        const [pillVis, setPillVis] = createState(false)
        const [mapVis, setMapVis] = createState(false)

        let inOverview = false, pinned = false, tempVis = false
        let timerId: number | null = null
        let winRef: Astal.Window | null = null
        let mapRef: Gtk.Fixed | null = null
        let focusedWs: any = null

        const outputs = new Map<string, [number, number]>()
        const workspaces = new Map<number, any>()
        const windows = new Map<number, any>()
        const iconCache = new Map<string, string | null>()
        let desktopApps: Gio.AppInfo[] | null = null

        const niriJson = (...args: string[]) =>
            JSON.parse(exec(["${pkgs.niri}/bin/niri", "msg", "-j", ...args]))

        function updateClock() {
            const now = GLib.DateTime.new_now_local()
            const d = now.format("%a %-d") || "", t = now.format("%H:%M") || ""
            if (date.peek() !== d) setDate(d)
            if (time.peek() !== t) setTime(t)
        }
        updateClock()
        GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 1, () => {
            if (pillVis.peek()) updateClock()
            return GLib.SOURCE_CONTINUE
        })

        function resolveIcon(appId?: string | null): string | null {
            if (!appId) return null
            if (iconCache.has(appId)) return iconCache.get(appId)!
            const theme = Gdk.Display.get_default() && Gtk.IconTheme.get_for_display(Gdk.Display.get_default()!)
            const has = (n: string) => Boolean(theme?.has_icon(n))
            const low = appId.toLowerCase(), stripped = appId.replace(/^\./, "").replace(/-wrapped$/, "")
            const sLow = stripped.toLowerCase(), seg = low.split(".").pop() || low
            let hit: string | null = [appId, low, stripped, sLow, seg].find((k) => k && has(k)) || null
            if (!hit) {
                desktopApps ??= (() => { try { return Gio.AppInfo.get_all() } catch { return [] } })()
                for (const info of desktopApps) {
                    const di = info as Gio.DesktopAppInfo
                    const id = (di.get_id?.() || "").replace(/\.desktop$/, "").toLowerCase()
                    const wm = (di.get_startup_wm_class?.() || "").toLowerCase()
                    if (id === low || id === sLow || wm === low || wm === sLow || id.endsWith(`.''${seg}`)) {
                        const ic = di.get_icon()
                        const name = ic instanceof Gio.ThemedIcon ? ic.get_names().find(has) : ic?.to_string()
                        if (name && (name.startsWith("/") || has(name))) { hit = name; break }
                    }
                }
            }
            hit ??= has("application-x-executable") ? "application-x-executable" : null
            iconCache.set(appId, hit)
            return hit
        }

        const clickThrough = () => {
            const s = winRef?.get_native()?.get_surface()
            if (s) s.set_input_region(new Cairo.Region())
        }

        const winSig = (w: any) => JSON.stringify([
            w.workspace_id, w.app_id, w.is_focused, w.is_floating,
            w.layout?.pos_in_scrolling_layout,
            w.layout?.tile_size?.map(Math.round),
            w.layout?.tile_pos_in_workspace_view?.map(Math.round),
        ])

        function computeMap() {
            if (!focusedWs) return { w: 0, h: 0, rects: [] as any[] }
            const [outW, outH] = (focusedWs.output && outputs.get(focusedWs.output)) || [1920, 1080]
            const tiled: any[] = [], floating: any[] = []
            for (const w of windows.values()) {
                if (w.workspace_id !== focusedWs.id) continue
                ;(w.is_floating || !w.layout?.pos_in_scrolling_layout ? floating : tiled).push(w)
            }
            if (!tiled.length && !floating.length) return { w: 0, h: 0, rects: [] as any[] }

            const byCol = new Map<number, any[]>()
            for (const w of tiled) {
                const c = w.layout.pos_in_scrolling_layout[0]
                if (!byCol.has(c)) byCol.set(c, [])
                byCol.get(c)!.push(w)
            }
            const cols = Array.from(byCol.entries()).sort((a, b) => a[0] - b[0]).map(([, ws]) => {
                ws.sort((a, b) => a.layout.pos_in_scrolling_layout[1] - b.layout.pos_in_scrolling_layout[1])
                return {
                    ws,
                    width: Math.max(1, ...ws.map((w) => w.layout?.tile_size?.[0] || outW / 2)),
                    totalH: ws.reduce((s, w) => s + (w.layout?.tile_size?.[1] || outH / ws.length), 0),
                }
            })

            const gapW = cols.length > 1 ? (cols.length - 1) * GAP : 0
            const maxH = cols.length ? Math.max(outH, ...cols.map((c) => c.totalH)) : outH
            const sumW = cols.reduce((s, c) => s + c.width, 0)
            const maxW = outW * MAX_W_PCT
            let scale = MAP_H / maxH
            if (sumW > 0 && sumW * scale + gapW > maxW) scale = Math.max(0.01, (maxW - gapW) / sumW)

            const rects: any[] = []
            let totalW = 0
            if (cols.length) {
                let x = 0
                for (const col of cols) {
                    const cw = Math.max(4, col.width * scale)
                    const availH = Math.max(4, MAP_H - Math.max(0, col.ws.length - 1) * GAP)
                    let y = 0
                    for (const w of col.ws) {
                        const th = w.layout?.tile_size?.[1] || outH / col.ws.length
                        const h = col.totalH > 0 ? Math.max(4, (th / col.totalH) * availH) : availH
                        rects.push({ x, y, w: cw, h, app: w.app_id, focused: w.is_focused, floating: false })
                        y += h + GAP
                    }
                    x += cw + GAP
                }
                totalW = Math.max(0, x - GAP)
            } else {
                totalW = Math.min(maxW, outW * scale)
            }

            for (const w of floating) {
                const [sw, sh] = w.layout?.tile_size || w.layout?.window_size || [400, 300]
                const fw = Math.min(totalW || maxW, Math.max(6, sw * scale))
                const fh = Math.min(MAP_H, Math.max(6, sh * scale))
                const pos = w.layout?.tile_pos_in_workspace_view
                const fx = Math.max(0, Math.min(Math.max(0, totalW - fw), pos ? pos[0] * scale : (totalW - fw) / 2))
                const fy = Math.max(0, Math.min(Math.max(0, MAP_H - fh), pos ? pos[1] * scale : (MAP_H - fh) / 2))
                rects.push({ x: fx, y: fy, w: fw, h: fh, app: w.app_id, focused: w.is_focused, floating: true })
            }
            return { w: Math.ceil(totalW), h: MAP_H, rects }
        }

        function renderMap() {
            const fixed = mapRef
            if (!fixed) return
            for (let ch = fixed.get_first_child(); ch;) {
                const next = ch.get_next_sibling()
                fixed.remove(ch)
                ch = next
            }
            const { w, h, rects } = computeMap()
            fixed.set_size_request(w, rects.length ? h : 0)
            for (const r of rects) {
                const rw = Math.max(2, Math.round(r.w)), rh = Math.max(2, Math.round(r.h))
                const box = new Gtk.Box({ orientation: Gtk.Orientation.VERTICAL })
                box.set_size_request(rw, rh)
                box.add_css_class("minimap-win")
                if (r.focused) box.add_css_class("minimap-focused")
                if (r.floating) box.add_css_class("minimap-floating")
                if (rw >= MIN_ICON_WIN && rh >= MIN_ICON_WIN) {
                    const ic = resolveIcon(r.app)
                    if (ic) {
                        const img = new Gtk.Image({
                            pixel_size: Math.max(12, Math.floor(Math.min(rw, rh) * 0.55)),
                            halign: Gtk.Align.CENTER, valign: Gtk.Align.CENTER, hexpand: true, vexpand: true,
                        })
                        ic.startsWith("/") ? img.set_from_file(ic) : img.set_from_icon_name(ic)
                        img.add_css_class("minimap-icon")
                        box.append(img)
                    }
                }
                fixed.put(box, Math.round(r.x), Math.round(r.y))
            }
        }

        const setWs = (ws: any) => {
            focusedWs = ws
            setWsName(ws.name)
            setWsIdx(`#''${ws.idx}`)
            setWsIcon(wsIcons[ws.name.toLowerCase()] || "󰄛")
        }

        const parseWs = (w: any) => ({
            id: w.id, name: w.name || `Workspace ''${w.idx}`, idx: w.idx,
            output: w.output || null, is_focused: Boolean(w.is_focused),
        })

        function syncVis() {
            const active = pinned || inOverview || tempVis
            const showMap = active && computeMap().rects.length > 0
            if (active) updateClock()
            if (showMap) renderMap()
            if (pillVis.peek() !== active) setPillVis(active)
            if (mapVis.peek() !== showMap) setMapVis(showMap)
            if (winVis.peek() !== active) setWinVis(active)
            if (active) GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => { clickThrough(); return GLib.SOURCE_REMOVE })
        }

        function flash() {
            if (timerId !== null) GLib.source_remove(timerId)
            tempVis = true
            syncVis()
            timerId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, HIDE_MS, () => {
                timerId = null; tempVis = false; syncVis()
                return GLib.SOURCE_REMOVE
            })
        }

        try {
            for (const [k, v] of Object.entries(niriJson("outputs") as Record<string, any>))
                if (v?.logical) outputs.set(k, [v.logical.width, v.logical.height])
            for (const raw of niriJson("workspaces")) {
                const ws = parseWs(raw); workspaces.set(ws.id, ws)
                if (ws.is_focused) setWs(ws)
            }
            for (const w of niriJson("windows")) windows.set(w.id, w)
            inOverview = Boolean(niriJson("overview-state")?.is_open)
            syncVis()
        } catch (e) { console.error("workspace-osd init:", e) }

        subprocess(["${pkgs.niri}/bin/niri", "msg", "-j", "event-stream"], (line) => {
            try {
                const ev = JSON.parse(line)
                if (ev.WorkspacesChanged) {
                    const prev = focusedWs?.id
                    workspaces.clear()
                    let next: any = null
                    for (const raw of ev.WorkspacesChanged.workspaces) {
                        const ws = parseWs(raw); workspaces.set(ws.id, ws)
                        if (ws.is_focused) next = ws
                    }
                    if (next) { setWs(next); next.id !== prev ? flash() : mapVis.peek() && renderMap() }
                } else if (ev.WorkspaceActivated?.focused) {
                    const ws = workspaces.get(ev.WorkspaceActivated.id)
                    if (ws) { setWs(ws); flash() }
                } else if (ev.OverviewOpenedOrClosed) {
                    inOverview = Boolean(ev.OverviewOpenedOrClosed.is_open)
                    syncVis()
                } else if (ev.WindowsChanged) {
                    windows.clear()
                    for (const w of ev.WindowsChanged.windows) windows.set(w.id, w)
                    flash()
                } else if (ev.WindowOpenedOrChanged) {
                    const w = ev.WindowOpenedOrChanged.window, prev = windows.get(w.id)
                    const changed = !prev || winSig(prev) !== winSig(w)
                    windows.set(w.id, w)
                    if (changed) flash()
                } else if (ev.WindowClosed) {
                    if (windows.delete(ev.WindowClosed.id)) flash()
                } else if (ev.WindowFocusChanged) {
                    const fid = ev.WindowFocusChanged.id
                    let changed = false
                    for (const w of windows.values()) if (w.is_focused !== (w.id === fid)) { w.is_focused = w.id === fid; changed = true }
                    if (changed) flash()
                } else if (ev.WindowLayoutsChanged) {
                    let changed = false
                    for (const [id, layout] of ev.WindowLayoutsChanged.changes) {
                        const w = windows.get(id)
                        if (w) { w.layout = layout; changed = true }
                    }
                    if (changed) flash()
                }
            } catch (e) { console.error("workspace-osd event:", e) }
        })

        app.start({
            instanceName: "workspace-osd",
            requestHandler(argv, res) {
                const cmd = argv[0] || "toggle"
                if (cmd === "toggle") pinned = !pinned
                else if (cmd === "show") pinned = true
                else if (cmd === "hide") pinned = false
                else return res(`unknown command: ''${cmd}`)
                syncVis()
                res(pinned ? "shown" : "hidden")
            },
            css: `
                window, .minimap-container { background-color: transparent; }
                .minimap-win { background-color: ''${rgba("${c.base02}", 0.5)}; border: 1px solid ${c.base03}; border-radius: 2px; }
                .minimap-win.minimap-focused { background-color: ''${rgba("${c.base0D}", 0.6)}; }
                .minimap-win.minimap-floating { border: 1px solid ${c.base0D}; }
                .minimap-icon { opacity: 0.7; }
                .osd-pill { background-color: ''${rgba("${c.base01}", 0.75)}; border: 1px solid ${c.base0D}; border-radius: 2px; padding: 3px 10px; }
                .osd-icon { font-family: "${monoFont}", monospace; font-size: 13px; color: ${c.base0D}; margin-right: 6px; }
                .osd-name { font-family: "${fontFamily}", sans-serif; font-size: 12px; font-weight: bold; color: ${c.base06}; margin-right: 6px; }
                .osd-idx { font-family: "${monoFont}", monospace; font-size: 11px; color: ${c.base03}; margin-right: 6px; }
                .osd-sep { font-family: "${fontFamily}", sans-serif; font-size: 11px; color: ${c.base03}; margin-right: 6px; }
                .osd-date { font-family: "${fontFamily}", sans-serif; font-size: 12px; color: ${c.base05}; margin-right: 6px; }
                .osd-time { font-family: "${monoFont}", monospace; font-size: 12px; font-weight: bold; color: ${c.base06}; }
            `,
            main() {
                return (
                    <window
                        name="workspace-osd"
                        layer={Astal.Layer.OVERLAY}
                        anchor={Astal.WindowAnchor.BOTTOM | Astal.WindowAnchor.RIGHT}
                        marginRight={14}
                        marginBottom={10}
                        visible={winVis}
                        $={(self) => {
                            winRef = self
                            self.connect("realize", clickThrough)
                            self.connect("map", clickThrough)
                        }}
                    >
                        <box orientation={Gtk.Orientation.VERTICAL} halign={Gtk.Align.END} valign={Gtk.Align.END} spacing={6}>
                            <Gtk.Fixed
                                cssClasses={["minimap-container"]}
                                halign={Gtk.Align.END}
                                valign={Gtk.Align.END}
                                visible={mapVis}
                                $={(self) => { mapRef = self; renderMap() }}
                            />
                            <box class="osd-pill" orientation={Gtk.Orientation.HORIZONTAL} halign={Gtk.Align.END} valign={Gtk.Align.CENTER} visible={pillVis}>
                                <label class="osd-icon" label={wsIcon} />
                                <label class="osd-name" label={wsName} />
                                <label class="osd-idx" label={wsIdx} />
                                <label class="osd-sep" label="·" />
                                <label class="osd-date" label={date} />
                                <label class="osd-time" label={time} />
                            </box>
                        </box>
                    </window>
                )
            },
        })
      '';

      osdPackage = pkgs.stdenv.mkDerivation {
        pname = "niri-workspace-osd";
        version = "0.2.0";
        dontUnpack = true;
        nativeBuildInputs = [ agsPkg pkgs.wrapGAppsHook4 pkgs.gobject-introspection ];
        buildInputs = [
          pkgs.glib pkgs.gjs pkgs.gtk4 pkgs.gtk4-layer-shell
          inputs.ags.packages.${system}.io
          inputs.ags.packages.${system}.astal4
        ];
        installPhase = ''
          mkdir -p $out/bin
          cp ${osdScript} ./app.tsx
          ags bundle --gtk 4 ./app.tsx $out/bin/niri-workspace-osd
        '';
        preFixup = ''
          gappsWrapperArgs+=(--prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.niri ]})
        '';
      };
    in
    {
      home.packages = [ agsPkg osdPackage ];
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
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
}
