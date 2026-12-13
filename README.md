# Helena Desktop

![Rust](https://img.shields.io/badge/Rust-calloop%20%2B%20SCTK-orange?style=flat-square&logo=rust)
![Wayland](https://img.shields.io/badge/Wayland-wlroots%20%2B%20scenefx-blue?style=flat-square&logo=wayland)
![Architecture](https://img.shields.io/badge/Fork%20of-MangoWM%200.19.13-7aa2f7?style=flat-square)
![Linux](https://img.shields.io/badge/Linux-Arch%20%7C%20Fedora%20%7C%20Debian%20%7C%20openSUSE-informational?style=flat-square&logo=linux)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg?style=flat-square)](LICENSE)

**Helena** is a lightweight, unified **Wayland Desktop Environment** combining a customized fork of **[MangoWM](https://github.com/mangowm/mango) (`0.19.13`)** (`helena-wm`, `helena-msg`) and a native Rust desktop shell (`helena-shell-rs`) in a single cohesive repository — built out-of-the-box with zero manual patching required.

> **Upstream Credit:** Helena's Wayland compositor (`compositor/`) is proudly forked from [**MangoWM**](https://github.com/mangowm/mango) by DreamMaoMao and contributors. Full acknowledgments are in [`CREDITS.md`](CREDITS.md).

![Helena Desktop Frosted Glass, GTK4 Theme Sync & Edge Bar](docs/screenshots/hero-glass.webp)

---

## Screenshots

| Minimal Floating Bar & Neon Frosted Glass | Adaptive Glass & Design Control Center |
| :---: | :---: |
| ![Minimal Floating Bar & Neon Frosted Glass](docs/screenshots/glass-minimal.webp) | ![Vibrant Adaptive Glass & Design Panel](docs/screenshots/design-panel-pop.webp) |
| **Application Launcher Grid & Search** | **Display, Scale, Resolution & Night Light** |
| ![Application Launcher](docs/screenshots/apps.webp) | ![Display & Monitors Popup](docs/screenshots/display.webp) |
| **Fan & Thermal Curves (EC / hwmon)** | **Floating Vertical Edge Bar & Power Menu** |
| ![Fan & Thermal Control](docs/screenshots/fan.webp) | ![Floating Left Bar & Power Menu](docs/screenshots/vertical-bar.webp) |

---

## Performance & Unified Architecture

Instead of gluing together separate compositor patches, third-party bars, and heavy Electron/GTK daemons, Helena integrates the compositor, shell, session launcher, and theming pipeline into one fast monorepo:

- **Single Event-Driven Rust Shell (`shell/`):** Built around `calloop`, `smithay-client-toolkit`, `tiny-skia`, `cosmic-text`, and `resvg` — zero Electron, WebView, or heavy toolkit runtime inside the shell.
- **Zero-Poll Wayland & IPC Sync:** Subscribes to `helena-msg watch` event streams and paces redraws strictly via `wl_surface::frame` callbacks (`frame_pending`), keeping idle CPU near `0%`.
- **Dirty-Tile Swizzle & Canvas Reuse:** Reuses offscreen `cached_canvas` surfaces and updates Wayland SHM buffers incrementally with tile-level damage bitmasks (`rgba_pm_to_bgra_tiles`) rather than re-copying full 4K frames.
- **Integrated MangoWM Fork (`compositor/`):** Bar-edge-aware minimize animations (`minimize_direction`), edge-to-edge pixel-perfect 3×3 workspace overview (`wsov_work_area`, bar excluded from individual cells while kept visible on screen unless auto-hidden), and native per-monitor workspace name pill badges synced live via `set_workspace_name` IPC (`helena-wm` & `helena-msg`) — zero external patches required.
- **Non-Blocking Background I/O & Memory Cap:** NetworkManager, PipeWire, `.ics` calendars, IMAP checks, DRM/DDC-CI probes, and thumbnailing run on dedicated background workers; `mallopt(M_ARENA_MAX, 2)` caps allocator arenas under dual-4K HiDPI workloads.
- **Zero Cursor-Warp Interactions:** Window minimize and **Show Desktop** preserve exact cursor position across multi-monitor setups.

---

## Features

### Edge Bar, Workspaces & Dock (`shell/src/bar.rs`, `main.rs`)
- **Flexible Placement & Styles:** Place the bar on **Top, Bottom, Left, or Right** monitor edges in **Full Width**, **Floating** (configurable outer margin & corner radius), or compact **Dock** mode.
- **Goth Corners & Auto-Hide:** Optional concave **Goth Corners** frame windows cleanly in Full Width mode; toggleable **Auto-Hide** reveals on edge hover or fullscreen triggers.
- **Custom Workspace Naming, Deletion, Audio Badge & Controls:** Per-monitor custom workspace names (right-click any workspace pill or open *Layout & Workspaces*) with independent toggles for **Names**, **Numbers**, **Per-Workspace App Icons**, **Layout Indicator** (`Tile`, `Monocle`, `Deck`, `Vertical`, `Right Tile`), and **Dividers**, live **Audio-Playing Indicator** (`pw-dump` → PID/title matching per workspace), plus **drag-and-drop** workspace reordering and **live Workspace Deletion** (`Delete` / `BackSpace` / Middle-Click in the 3×3 overview or `Delete` button in Workspaces popup — automatically shifting windows, layouts, and labels up with zero window loss).
- **Integrated Dock & Context Menu:** Pinned + running apps with **drag-and-drop** reordering, optional **Workspace Isolation**, 3 **Dock Icon Styles** (`Icon`, `Pill`, `Active`), configurable size/radius, and unified right-click **Dock Context Menu**.
- **Per-Monitor MPRIS Media & Quick Shortcuts:** Independent per-monitor **MPRIS** controls (Prev / Play-Pause / Next); left/right/scroll shortcuts across Audio (`±5%` up to `150%`), Brightness (`±5%`), Power Profile cycling, Wallpaper randomization, `nm-connection-editor`, Layout cycling, Show Desktop, Minimized restore, and Recording stop pill.

### 4-Tab Design, Glass & Widgets Control Center (`shell/src/menu.rs`, `theme.rs`, `icons.rs`)
- **Wallpapers Tab:** **38 bundled 4K wallpapers** + **12 tintable SVGs** rasterized with Floyd-Steinberg dithering (`scripts/render-svg-dither.py`), live thumbnail grid, search bar with blinking caret, **Random** picker, **Custom Folder** chooser, SVG Hue/Sat tinting, **Wallpaper Dimming** slider, and optional hardware-friendly **Procedural Lofi Animations** (`FireplaceCabin`, `CozyRain`, `StarryNight`).
- **Colors & Glass Tab:** **Adaptive Wallpaper Palette** or 12 presets; **Bar Opacity/Tone**, **Widget Opacity/Tone**, compositor **Blur Strength**, **Window Blur**, and **Window Opacity** synced live to `helena-wm`; **Overlay/Inner Borders** & Auto/Custom text colors; **Colloid Folder Icon Accent Tinting** (`Original`, `Wallpaper Adaptive`, custom presets); live sync across **GTK4** (`helena-wallpaper-colors.css`), **GTK3**, **Ghostty**, and **Mako**.
- **Layout & Font Tab:** Bar Edge/Style, Goth Corners, Auto-Hide, Dock Size & Icon Style/Radius, Window Border Radius, Inner & Outer Gaps, Horizontal & Vertical Padding, Font Scale/Weight, UI & App Icon Scales.
- **Widgets Tab:** Grouped into **System & Hardware**, **Shell & Utilities**, and **Quick Actions** (*Displays*, *Audio*, *Network*, *Power*) with independent **Show/Hide** & **Label On / Icon Only** toggles plus automatic hardware auto-hide when sensors aren't present.

### Launcher, Hardware Backends & Desktop Utilities
- **Application Launcher (`Super + Space`):** Switchable **Grid** (labels optional) & **List** view, frecency ranking, inline **math evaluator**, local file search (`Desktop`, `Documents`, `Downloads`), and **right-click app context menu** (**Pin/Unpin**, **Hide/Unhide** with header Hidden view, and **Uninstall** for Flatpak/RPM/local apps).
- **Native Frosted Polkit Prompts (`scripts/helena-polkit-agent.py`):** Integrated `org.freedesktop.PolicyKit1.AuthenticationAgent` rendering centered, frosted-glass elevation dialogs inside Helena Shell (supporting Snapper snapshot unlock, DNF/system elevation, retries, and clean cancellation).
- **Display & Monitors:** Dual **Brightness** backend (laptop `/sys/class/backlight/*` via `brightnessctl`/sysfs + external DDC/CI `ddcutil`), native **`wlr-gamma-control` Night Light**, multi-monitor selector, fractional **Scale presets** (`1x`–`2x`), live **DRM Resolution** switcher, and **Set Primary** persisted to `~/.config/helena/config.conf`.
- **NetworkManager (`nmcli`), PipeWire Audio, Fan & Power Profiles:** Full Wi-Fi/Ethernet/VPN UI, WirePlumber sink & stream mixer, K12 EC fan curve + generic **Linux `hwmon`** read-only fallback, multi-standard power profiles (`UPower`, `hadess`, ACPI `platform_profile`), and unified rounded context & **Session/Power** menus.
- **System Updater & Auto-Update (`Updates` widget):** Native update badge & popup (`dnf5`/`dnf`/`pacman`/`apt`/`zypper` + `flatpak`), one-click **Automatic Updates** toggle (`dnf5-automatic.timer`), and safe terminal upgrade with automatic pre-update Btrfs snapshot.
- **Btrfs & Snapper Manager (`Btrfs` widget):** Native frosted-glass Btrfs Data/Metadata monitor, Snapper config tabs (`root` / `home`), instant **`+ Snapshot`**, **Scrub**, **Balance**, and snapshot **Restore / Delete** directly in the bar (automatically hidden on non-Btrfs systems).
- **Calendar, Notifications & Email Alerts:** Interactive monthly calendar & `.ics` agenda (`calendar-urls.local.json`), `mako` notification history & DND, and async IMAP alerts (`mail.local.json`).
- **Native Desktop Icons, Capture & Session Restore:** Layer-shell desktop grid (`desktop.rs`) with 120 FPS drag ghost; **Capture Overlay** (`grim` + `wf-recorder`) for Region/Monitor/Window; **Session Save & Reboot Restore** (`saved-session.json`); outer **Hot Corners** (top corners: 3×3 Overview, bottom corners: Show Desktop); optional frameless GPU WebApps (`assets/webapps/install-webapps.sh`).

---

## Hot Corners

Helena places invisible `4×4 px` `Layer::Overlay` corner sensors (`sync_hot_corners`) on the outermost monitor corners (`550 ms` debounce):

| Corner | Monitor Placement | Action |
| :--- | :--- | :--- |
| **Top-Left** | Leftmost monitor (or single display) | Toggle **3×3 Workspace Overview** (`toggleworkspaceoverview,all`) |
| **Top-Right** | Rightmost monitor (or single display) | Toggle **3×3 Workspace Overview** (`toggleworkspaceoverview,all`) |
| **Bottom-Left** | Leftmost monitor (or single display) | Toggle **Show Desktop** (cursor-preserving) |
| **Bottom-Right** | Rightmost monitor (or single display) | Toggle **Show Desktop** (cursor-preserving) |

---

## Quick Start & Single-Package Installation

> **Zero-Copy Bundling & Side-by-Side Safe:**
> - **All-in-One Package:** Themes (`Colloid-Grey-Dark-Nord`), custom icons (`Colloid-Nord-Yaru-Blue`), Mako, Ghostty defaults, Wayland portals, wallpapers, and binaries live under `/usr/share/helena/` (and `/usr/share/{icons,themes}`) and are wired cleanly via `helena-session` (`XDG_DATA_DIRS`, `XDG_CONFIG_DIRS`, first-run non-destructive GTK4 symlinks).
> - **Zero Clobbering:** Never overwrites an existing `~/.config/mango/`, `/usr/bin/mango`, or custom user GTK/Ghostty/Mako configs.

### Option A: Prebuilt Single Package (Fedora `.rpm` / Arch `PKGBUILD`)

```bash
# Build a local Fedora/RHEL/Nobara single RPM into dist/ (or download from GitHub Releases)
./packaging/build-rpm.sh
sudo dnf install ./dist/helena-desktop-*.rpm
```

On **Arch / CachyOS / Manjaro**, use [`packaging/PKGBUILD`](packaging/PKGBUILD):

```bash
cd packaging && makepkg -si
```

### Option B: From Source via `install.sh` (Interactive & Custom Presets)

```bash
git clone https://github.com/wilhelmpa/helena-wm.git ~/helena-wm
cd ~/helena-wm
./install.sh
```

Non-interactive presets & common flags:

```bash
./install.sh --full       # Full Helena Desktop (packages + helena-wm + shell + session + themes + icons)
./install.sh --minimal    # Compositor + Shell + Wayland session only (zero theme/icon/gsettings changes)
```

| Flag | Description |
| :--- | :--- |
| `--interactive` | Interactive setup menu (*Full* / *Minimal* / *Custom*) |
| `--full` / `--minimal` | Full desktop vs. minimal compositor + shell + session only |
| `--no-pkgs` / `--no-compositor` / `--no-shell` / `--no-session` | Skip specific build/install stages |
| `--no-icons` / `--no-gtk` / `--no-ghostty` / `--no-mako` / `--no-themes` / `--no-gsettings` | Keep your existing desktop themes/configs |
| `--with-webapps` | Also install GPU Wayland WebApp launchers (`youtube-webapp`, etc.) |

After installation, log out and choose **Helena Desktop** in your display manager (GDM/SDDM/greetd), or start directly from a TTY:

```bash
helena-session
```

---

## Clean Uninstallation (Zero Traces)

```bash
# Preview every restore & removal action without modifying files
./uninstall.sh --dry-run

# Interactive restore of original configs + gsettings and cleanup
./uninstall.sh

# Complete zero-trace removal (restores original configs + gsettings, removes binaries/session/backups/repo)
./uninstall.sh --purge
```

---

## Keybindings (`session/defaults/config.conf`)

| Shortcut | Action |
| :--- | :--- |
| `Super + Space` | Open Application Launcher / Search |
| `Super + Return` / `Alt + Return` | Open Ghostty Terminal |
| `Super + B` / `F` / `T` | Open Brave / Files (`nautilus`) / Text Editor |
| `Super + Tab` | Toggle 3×3 Workspace Overview |
| `Super + Left` / `Right` | Switch Workspace Left / Right |
| `Ctrl + 1..9` / `Alt + 1..9` | Jump to / Move Window to Workspace 1–9 |
| `Super + Q` / `Alt + F4` | Close Focused Window |
| `Alt + V` / `Alt + A` / `Alt + F` | Toggle Floating / Maximize / Fullscreen |
| `Super + H` / `Super + Shift + H` | Minimize / Restore Last Minimized Window |
| `Super + W` / `Super + Escape` | Open Design & Wallpapers / Power Menu |
| `Print` / `Super + Shift + S` | Open Capture Overlay (Screenshot / Recording) |

---

## Repository Structure

```text
.
├── compositor/                  # Integrated MangoWM 0.19.13 fork (helena-wm, helena-msg, helena-nag)
├── shell/                       # Native Rust Wayland desktop shell (helena-shell-rs)
├── session/                     # Wayland session entry (helena.desktop, helena-session) & clean defaults
├── packaging/                   # Single-package Fedora RPM spec, build-rpm.sh & Arch PKGBUILD
├── scripts/                     # Runtime helper scripts (helena-shell, start-mako, wallpaper, hardware probes)
├── assets/
│   ├── dotfiles/                # Colloid-Grey-Dark-Nord GTK3/GTK4, Colloid-Nord-Yaru-Blue icons, Ghostty, Mako
│   ├── wallpapers/              # 38 bundled 4K raster wallpapers + 12 tintable SVGs (wallpapers/svg/)
│   └── webapps/                 # Optional frameless Wayland GPU WebApp installer
├── docs/screenshots/            # Showcase screenshots
├── install.sh                   # All-in-one interactive & preset installer (Arch, Fedora, Debian, openSUSE)
├── uninstall.sh                 # Backup-restoring zero-trace uninstaller (--dry-run, --purge)
├── CREDITS.md                   # Upstream credits (MangoWM, dwl, wlroots, scenefx, Colloid, Yaru)
├── THIRD_PARTY_LICENSES.md      # Component license & modification details
└── LICENSE                      # GNU General Public License v3.0 (GPL-3.0)
```

---

## License

**Helena Desktop** is licensed under the **[GNU General Public License v3.0 (GPL-3.0)](LICENSE)**. See [`CREDITS.md`](CREDITS.md) and [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) for upstream attributions.
