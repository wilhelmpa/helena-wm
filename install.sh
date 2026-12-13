#!/usr/bin/env bash
set -euo pipefail

# Helena Desktop all-in-one installer (Compositor + Shell + Session + Themes).
# Supports Arch/CachyOS/Manjaro, Fedora/Nobara, Debian/Ubuntu/Mint, and openSUSE.
# Existing configs and gsettings are backed up before modification and can be
# cleanly reverted via ./uninstall.sh.

REPO_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"

INSTALL_PKGS=1
BUILD_COMPOSITOR=1
BUILD_SHELL=1
INSTALL_SESSION=1
INSTALL_ICONS=1
INSTALL_GTK=1
INSTALL_GHOSTTY=1
INSTALL_MAKO=1
INSTALL_GSETTINGS=1
INSTALL_WEBAPPS=0

FORCE_INTERACTIVE=0
NONINTERACTIVE=0
EXPLICIT_FLAGS=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Presets:
  --interactive          Prompt interactively for Full, Minimal, or Custom setup
  --full                 Full Helena Desktop (packages, helena-wm, helena-shell-rs, session, icons, GTK/Ghostty/Mako)
  --minimal, --shell-only
                         Compositor + Shell + Session only (keeps existing GTK, icons, Ghostty, Mako & gsettings)
  -y, --yes              Run non-interactively with selected options

Components:
  --no-pkgs              Skip system package installation
  --no-compositor        Skip building & installing helena-wm / helena-msg / helena-nag
  --no-shell             Skip building helena-shell-rs
  --no-session           Skip installing system binaries/desktop entry & seeding ~/.config/helena
  --no-icons             Skip Colloid-Nord base icons & Colloid-Nord-Yaru-Blue overlay
  --no-gtk               Skip GTK3/GTK4 configs & Colloid-Grey-Dark-Nord theme
  --no-ghostty           Skip Ghostty config & themes
  --no-mako              Skip Mako notification config
  --no-themes            Skip GTK, Ghostty, and Mako themes (keep existing configs)
  --no-gsettings         Skip GNOME/GTK gsettings changes
  --with-webapps         Install frameless Wayland GPU WebApps (keeps existing profiles)
  -h, --help             Show this help
EOF
}

for arg in "$@"; do
  case "$arg" in
    --interactive) FORCE_INTERACTIVE=1 ;;
    --yes|-y) NONINTERACTIVE=1 ;;
    --full)
      NONINTERACTIVE=1
      INSTALL_PKGS=1
      BUILD_COMPOSITOR=1
      BUILD_SHELL=1
      INSTALL_SESSION=1
      INSTALL_ICONS=1
      INSTALL_GTK=1
      INSTALL_GHOSTTY=1
      INSTALL_MAKO=1
      INSTALL_GSETTINGS=1
      ;;
    --minimal|--shell-only)
      NONINTERACTIVE=1
      INSTALL_PKGS=1
      BUILD_COMPOSITOR=1
      BUILD_SHELL=1
      INSTALL_SESSION=1
      INSTALL_ICONS=0
      INSTALL_GTK=0
      INSTALL_GHOSTTY=0
      INSTALL_MAKO=0
      INSTALL_GSETTINGS=0
      INSTALL_WEBAPPS=0
      ;;
    --no-pkgs) INSTALL_PKGS=0; EXPLICIT_FLAGS=1 ;;
    --no-compositor) BUILD_COMPOSITOR=0; EXPLICIT_FLAGS=1 ;;
    --no-shell) BUILD_SHELL=0; EXPLICIT_FLAGS=1 ;;
    --no-session) INSTALL_SESSION=0; EXPLICIT_FLAGS=1 ;;
    --no-icons) INSTALL_ICONS=0; EXPLICIT_FLAGS=1 ;;
    --no-gtk) INSTALL_GTK=0; EXPLICIT_FLAGS=1 ;;
    --no-ghostty) INSTALL_GHOSTTY=0; EXPLICIT_FLAGS=1 ;;
    --no-mako) INSTALL_MAKO=0; EXPLICIT_FLAGS=1 ;;
    --no-themes)
      INSTALL_GTK=0
      INSTALL_GHOSTTY=0
      INSTALL_MAKO=0
      EXPLICIT_FLAGS=1
      ;;
    --no-gsettings) INSTALL_GSETTINGS=0; EXPLICIT_FLAGS=1 ;;
    --with-webapps) INSTALL_WEBAPPS=1; EXPLICIT_FLAGS=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

ask_yn() {
  local prompt="$1"
  local default="${2:-y}"
  local reply
  if [ "$default" = "y" ]; then
    read -r -p "$prompt [Y/n]: " reply || reply=""
    case "$reply" in
      [nN]|[nN][oO]) return 1 ;;
      *) return 0 ;;
    esac
  else
    read -r -p "$prompt [y/N]: " reply || reply=""
    case "$reply" in
      [yY]|[yY][eE][sS]) return 0 ;;
      *) return 1 ;;
    esac
  fi
}

run_interactive_menu() {
  echo
  echo "=========================================="
  echo "  Helena Desktop Interactive Setup"
  echo "=========================================="
  echo "  1) Full Helena Desktop (Recommended)"
  echo "     - Distro build & runtime packages"
  echo "     - Compositor (helena-wm, helena-msg) + Rust Shell (helena-shell-rs)"
  echo "     - Wayland login session + default ~/.config/helena/"
  echo "     - Colloid-Nord + Colloid-Nord-Yaru-Blue icons"
  echo "     - GTK3/GTK4, Ghostty & Mako themes (existing configs backed up)"
  echo "  2) Minimal (Compositor + Shell + Session only)"
  echo "     - Installs Helena Desktop without touching existing GTK/icons/Ghostty/Mako"
  echo "  3) Custom Selection"
  echo "     - Choose each component individually"
  echo
  local choice
  read -r -p "Select setup mode [1/2/3] (default 1): " choice || choice="1"
  case "${choice:-1}" in
    1)
      INSTALL_PKGS=1
      BUILD_COMPOSITOR=1
      BUILD_SHELL=1
      INSTALL_SESSION=1
      INSTALL_ICONS=1
      INSTALL_GTK=1
      INSTALL_GHOSTTY=1
      INSTALL_MAKO=1
      INSTALL_GSETTINGS=1
      if ask_yn "Also install frameless GPU WebApps (YouTube, Gmail, Calendar, Office, WhatsApp)?" "n"; then
        INSTALL_WEBAPPS=1
      else
        INSTALL_WEBAPPS=0
      fi
      ;;
    2)
      INSTALL_PKGS=1
      BUILD_COMPOSITOR=1
      BUILD_SHELL=1
      INSTALL_SESSION=1
      INSTALL_ICONS=0
      INSTALL_GTK=0
      INSTALL_GHOSTTY=0
      INSTALL_MAKO=0
      INSTALL_GSETTINGS=0
      INSTALL_WEBAPPS=0
      ;;
    3)
      ask_yn "Install required system build & runtime packages?" "y" && INSTALL_PKGS=1 || INSTALL_PKGS=0
      ask_yn "Compile & install Helena compositor (helena-wm / helena-msg)?" "y" && BUILD_COMPOSITOR=1 || BUILD_COMPOSITOR=0
      ask_yn "Compile Helena Rust shell (helena-shell-rs --release)?" "y" && BUILD_SHELL=1 || BUILD_SHELL=0
      ask_yn "Install Helena Wayland session & seed ~/.config/helena?" "y" && INSTALL_SESSION=1 || INSTALL_SESSION=0
      ask_yn "Install Colloid-Nord + Colloid-Nord-Yaru-Blue icons?" "y" && INSTALL_ICONS=1 || INSTALL_ICONS=0
      ask_yn "Apply GTK3/GTK4 configs & Colloid-Grey-Dark-Nord theme?" "y" && INSTALL_GTK=1 || INSTALL_GTK=0
      ask_yn "Apply Ghostty config & themes?" "y" && INSTALL_GHOSTTY=1 || INSTALL_GHOSTTY=0
      ask_yn "Apply Mako notification daemon config?" "y" && INSTALL_MAKO=1 || INSTALL_MAKO=0
      if [ "$INSTALL_GTK" -eq 1 ] || [ "$INSTALL_ICONS" -eq 1 ]; then
        ask_yn "Update GNOME/GTK gsettings (dark scheme, theme, icon-theme, fonts)?" "y" && INSTALL_GSETTINGS=1 || INSTALL_GSETTINGS=0
      else
        INSTALL_GSETTINGS=0
      fi
      ask_yn "Install frameless GPU WebApps?" "n" && INSTALL_WEBAPPS=1 || INSTALL_WEBAPPS=0
      ;;
    *)
      echo "Invalid selection: $choice" >&2
      exit 2
      ;;
  esac
  echo
}

if [ "$FORCE_INTERACTIVE" -eq 1 ]; then
  if [ -t 0 ]; then
    run_interactive_menu
  else
    echo "Warning: --interactive requested without a TTY; proceeding with current options." >&2
  fi
elif [ "$NONINTERACTIVE" -eq 0 ] && [ "$EXPLICIT_FLAGS" -eq 0 ] && [ -t 0 ]; then
  run_interactive_menu
fi

STATE_BACKUPS_DIR="$HOME/.local/state/helena/backups"
BACKUP_DIR=""
NEED_BACKUP=0
if [ "$INSTALL_SESSION" -eq 1 ] || [ "$INSTALL_ICONS" -eq 1 ] || [ "$INSTALL_GTK" -eq 1 ] || [ "$INSTALL_GHOSTTY" -eq 1 ] || [ "$INSTALL_MAKO" -eq 1 ] || [ "$INSTALL_WEBAPPS" -eq 1 ] || [ "$BUILD_COMPOSITOR" -eq 1 ]; then
  NEED_BACKUP=1
  BACKUP_DIR="$STATE_BACKUPS_DIR/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP_DIR/files" "$STATE_BACKUPS_DIR"
  touch "$BACKUP_DIR/entries.tsv" "$BACKUP_DIR/gsettings.tsv" "$BACKUP_DIR/manifest.env"
  ln -sfn "$BACKUP_DIR" "$STATE_BACKUPS_DIR/latest"
fi

set_manifest_var() {
  local key="$1"
  local val="$2"
  [ -n "$BACKUP_DIR" ] || return 0
  local mf="$BACKUP_DIR/manifest.env"
  if [ -f "$mf" ] && grep -q "^${key}=" "$mf"; then
    local tmp="${mf}.tmp"
    grep -v "^${key}=" "$mf" > "$tmp" || true
    mv "$tmp" "$mf"
  fi
  printf '%s=%q\n' "$key" "$val" >> "$mf"
}

backup_entry() {
  local rel="$1"
  [ -n "$BACKUP_DIR" ] || return 0
  local log="$BACKUP_DIR/entries.tsv"
  if awk -F'\t' -v p="$rel" '$1 == p { found=1; exit } END { exit !found }' "$log" 2>/dev/null; then
    return 0
  fi
  local src="$HOME/$rel"
  if [ -e "$src" ] || [ -L "$src" ]; then
    local dst="$BACKUP_DIR/files/$rel"
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
    printf '%s\t1\n' "$rel" >> "$log"
  else
    printf '%s\t0\n' "$rel" >> "$log"
  fi
}

if [ "$NEED_BACKUP" -eq 1 ]; then
  set_manifest_var "CREATED_AT" "$(date -Is)"
  set_manifest_var "REPO_DIR" "$REPO_DIR"
fi

detect_distro() {
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    local ids="${ID:-} ${ID_LIKE:-}"
    case " $ids " in
      *" arch "*|*" archlinux "*|*" cachyos "*|*" endeavour "*|*" manjaro "*) printf 'arch\n'; return ;;
      *" fedora "*|*" rhel "*|*" centos "*|*" nobara "*) printf 'fedora\n'; return ;;
      *" debian "*|*" ubuntu "*|*" pop "*|*" linuxmint "*) printf 'debian\n'; return ;;
      *" opensuse "*|*" suse "*|*" tumbleweed "*|*" leap "*) printf 'opensuse\n'; return ;;
    esac
  fi
  if command -v pacman >/dev/null 2>&1; then printf 'arch\n'
  elif command -v dnf >/dev/null 2>&1; then printf 'fedora\n'
  elif command -v apt-get >/dev/null 2>&1; then printf 'debian\n'
  elif command -v zypper >/dev/null 2>&1; then printf 'opensuse\n'
  else printf 'unknown\n'
  fi
}

install_packages() {
  local distro="$1"
  echo "==> Detected distribution: $distro"
  case "$distro" in
    arch)
      sudo pacman -S --needed --noconfirm \
        git meson ninja gcc pkgconf \
        wlroots scenefx wayland wayland-protocols libxkbcommon libinput pixman \
        libdrm pcre2 libcjson pango cairo libxcb xcb-util-wm \
        rustup swaybg mako swayidle wireplumber pipewire grim wl-clipboard \
        wf-recorder glib2 ddcutil power-profiles-daemon playerctl networkmanager \
        lxqt-policykit python imagemagick xdg-user-dirs xdg-utils
      if ! command -v cargo >/dev/null 2>&1 && command -v rustup >/dev/null 2>&1; then
        rustup default stable
      fi
      ;;
    fedora)
      sudo dnf install -y \
        git meson ninja-build gcc pkgconf-pkg-config \
        wlroots-devel scenefx-devel wayland-devel wayland-protocols-devel \
        libxkbcommon-devel libinput-devel pixman-devel libdrm-devel pcre2-devel \
        cjson-devel pango-devel cairo-devel libxcb-devel xcb-util-wm-devel \
        libglvnd-devel libX11-devel \
        cargo rust swaybg mako swayidle wireplumber pipewire grim wl-clipboard \
        wf-recorder glib2 ddcutil power-profiles-daemon playerctl NetworkManager \
        lxqt-policykit python3 ImageMagick xdg-user-dirs xdg-utils gtk4 gtk3
      ;;
    debian)
      sudo apt-get update
      sudo apt-get install -y \
        git meson ninja-build gcc pkg-config \
        libwlroots-dev wayland-protocols libwayland-dev libxkbcommon-dev \
        libinput-dev libpixman-1-dev libdrm-dev libpcre2-dev libcjson-dev \
        libpango1.0-dev libcairo2-dev libxcb1-dev libxcb-icccm4-dev libxcb-randr0-dev \
        cargo rustc swaybg mako-notifier swayidle wireplumber pipewire \
        grim wl-clipboard wf-recorder libglib2.0-bin ddcutil \
        power-profiles-daemon playerctl network-manager lxqt-policykit python3 \
        imagemagick xdg-user-dirs xdg-utils libgtk-3-0
      echo "Note: Ensure libscenefx >= 0.5 development files are installed before building helena-wm." >&2
      ;;
    opensuse)
      sudo zypper install -y \
        git meson ninja gcc pkgconf-pkg-config \
        wlroots-devel wayland-protocols-devel libxkbcommon-devel libinput-devel \
        pixman-1-devel libdrm-devel pcre2-devel libcjson-devel pango-devel cairo-devel \
        cargo rust swaybg mako swayidle wireplumber pipewire grim wl-clipboard \
        glib2-tools ddcutil power-profiles-daemon playerctl NetworkManager \
        lxqt-policykit python3 ImageMagick xdg-user-dirs xdg-utils
      ;;
    *)
      echo "Unknown distribution — please install build and runtime dependencies manually (see README.md)." >&2
      ;;
  esac
}

install_colloid_base_icons() {
  local icons_root="$HOME/.local/share/icons"
  if [ -d "$icons_root/Colloid-Nord" ]; then
    set_manifest_var "INSTALLED_ICONS_BASE" "0"
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    echo "Note: git not found — skipping Colloid-Nord base icon download." >&2
    set_manifest_var "INSTALLED_ICONS_BASE" "0"
    return 0
  fi
  echo "==> Installing Colloid-Nord base icon theme into ~/.local/share/icons/ ..."
  local tmp_dir
  tmp_dir="$(mktemp -d)"
  if git clone --depth 1 https://github.com/vinceliuice/Colloid-icon-theme.git "$tmp_dir/Colloid-icon-theme"; then
    mkdir -p "$icons_root"
    (cd "$tmp_dir/Colloid-icon-theme" && ./install.sh -t default -s nord -d "$icons_root") || true
    if [ -d "$icons_root/Colloid-Nord" ] || [ -d "$icons_root/Colloid-Nord-Light" ] || [ -d "$icons_root/Colloid-Nord-Dark" ]; then
      set_manifest_var "INSTALLED_ICONS_BASE" "1"
    else
      set_manifest_var "INSTALLED_ICONS_BASE" "0"
    fi
  else
    echo "Warning: Failed to clone Colloid-icon-theme; custom Colloid-Nord-Yaru-Blue overlay will still be installed." >&2
    set_manifest_var "INSTALLED_ICONS_BASE" "0"
  fi
  rm -rf "$tmp_dir"
}

as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

if [ "$INSTALL_PKGS" -eq 1 ]; then
  install_packages "$(detect_distro)"
fi

echo "==> Setting script permissions ..."
chmod +x "$REPO_DIR"/scripts/*.sh "$REPO_DIR"/scripts/*.py "$REPO_DIR"/scripts/helena-shell 2>/dev/null || true
chmod +x "$REPO_DIR"/session/helena-session "$REPO_DIR"/assets/webapps/*.sh 2>/dev/null || true

if [ "$BUILD_COMPOSITOR" -eq 1 ]; then
  echo "==> Building Helena compositor (helena-wm, helena-msg, helena-nag) ..."
  if [ -d "$REPO_DIR/compositor/build" ]; then
    meson setup "$REPO_DIR/compositor/build" "$REPO_DIR/compositor" --reconfigure --prefix=/usr/local --buildtype=release
  else
    meson setup "$REPO_DIR/compositor/build" "$REPO_DIR/compositor" --prefix=/usr/local --buildtype=release
  fi
  ninja -C "$REPO_DIR/compositor/build"
  echo "==> Installing compositor binaries into /usr/local/bin ..."
  if [ -w /usr/local/bin ]; then
    ninja -C "$REPO_DIR/compositor/build" install
  else
    as_root ninja -C "$REPO_DIR/compositor/build" install
  fi
  set_manifest_var "INSTALLED_COMPOSITOR" "1"
fi

if [ "$BUILD_SHELL" -eq 1 ]; then
  if command -v cargo >/dev/null 2>&1; then
    echo "==> Building helena-shell-rs (release) ..."
    (cd "$REPO_DIR/shell" && cargo build --release)
  else
    echo "Warning: cargo not found — install Rust and run 'cargo build --release' in $REPO_DIR/shell." >&2
  fi
fi

if [ "$INSTALL_SESSION" -eq 1 ]; then
  echo "==> Installing Helena session files and seeding ~/.config/helena ..."
  as_root mkdir -p /usr/local/bin /usr/local/share/helena /usr/share/wayland-sessions
  if [ -x "$REPO_DIR/shell/target/release/helena-shell-rs" ]; then
    as_root install -m 0755 "$REPO_DIR/shell/target/release/helena-shell-rs" /usr/local/bin/helena-shell-rs
    set_manifest_var "INSTALLED_SHELL_BIN" "1"
  fi
  as_root install -m 0755 "$REPO_DIR/scripts/helena-shell" /usr/local/bin/helena-shell
  as_root install -m 0755 "$REPO_DIR/session/helena-session" /usr/local/bin/helena-session
  as_root install -m 0644 "$REPO_DIR/session/helena.desktop" /usr/share/wayland-sessions/helena.desktop

  as_root mkdir -p /usr/local/share/helena/scripts /usr/local/share/helena/defaults /usr/local/share/helena/wallpapers /usr/local/share/helena/dotfiles /usr/local/share/helena/xdg-config/ghostty /usr/local/share/helena/xdg-data/icons /usr/local/share/helena/xdg-data/themes
  as_root cp -aT "$REPO_DIR/scripts" /usr/local/share/helena/scripts
  as_root cp -aT "$REPO_DIR/session/defaults" /usr/local/share/helena/defaults
  as_root cp -aT "$REPO_DIR/assets/wallpapers" /usr/local/share/helena/wallpapers
  as_root cp -aT "$REPO_DIR/assets/dotfiles" /usr/local/share/helena/dotfiles
  if [ -d "$REPO_DIR/assets/dotfiles/ghostty" ]; then
    as_root cp -aT "$REPO_DIR/assets/dotfiles/ghostty" /usr/local/share/helena/xdg-config/ghostty
  fi
  if [ -d "$REPO_DIR/assets/dotfiles/icons" ]; then
    as_root cp -aT "$REPO_DIR/assets/dotfiles/icons" /usr/local/share/helena/xdg-data/icons
  fi
  if [ -d "$REPO_DIR/assets/dotfiles/themes" ]; then
    as_root cp -aT "$REPO_DIR/assets/dotfiles/themes" /usr/local/share/helena/xdg-data/themes
  fi
  set_manifest_var "INSTALLED_SESSION" "1"

  CFG_DIR="$HOME/.config/helena"
  mkdir -p "$CFG_DIR"
  for f in config.conf shell-config.json theme.json; do
    if [ ! -e "$CFG_DIR/$f" ] && [ -f "$REPO_DIR/session/defaults/$f" ]; then
      backup_entry ".config/helena/$f"
      cp -a "$REPO_DIR/session/defaults/$f" "$CFG_DIR/$f"
    fi
  done
  if [ ! -e "$CFG_DIR/scripts" ] && [ ! -L "$CFG_DIR/scripts" ]; then
    backup_entry ".config/helena/scripts"
    ln -s "/usr/local/share/helena/scripts" "$CFG_DIR/scripts"
  fi
  if [ ! -e "$CFG_DIR/wallpapers" ] && [ ! -L "$CFG_DIR/wallpapers" ]; then
    backup_entry ".config/helena/wallpapers"
    ln -s "/usr/local/share/helena/wallpapers" "$CFG_DIR/wallpapers"
  fi
fi

if [ "$INSTALL_ICONS" -eq 1 ]; then
  install_colloid_base_icons
fi

if [ "$INSTALL_ICONS" -eq 1 ] || [ "$INSTALL_GTK" -eq 1 ] || [ "$INSTALL_GHOSTTY" -eq 1 ] || [ "$INSTALL_MAKO" -eq 1 ]; then
  echo "==> Applying selected themes & backing up existing configs ..."
  restore_args=(--backup-dir "$BACKUP_DIR")
  [ "$INSTALL_GTK" -eq 0 ] && restore_args+=(--no-gtk)
  [ "$INSTALL_ICONS" -eq 0 ] && restore_args+=(--no-icons)
  [ "$INSTALL_GHOSTTY" -eq 0 ] && restore_args+=(--no-ghostty)
  [ "$INSTALL_MAKO" -eq 0 ] && restore_args+=(--no-mako)
  [ "$INSTALL_GSETTINGS" -eq 0 ] && restore_args+=(--no-gsettings)
  "$REPO_DIR/scripts/restore-theme.sh" "${restore_args[@]}"
fi

if [ "$INSTALL_WEBAPPS" -eq 1 ]; then
  echo "==> Backing up existing WebApp entries & installing WebApps ..."
  for id in \
    youtube-webapp gmail-webapp google-calendar-webapp \
    whatsapp-webapp google-docs-webapp google-sheets-webapp google-slides-webapp; do
    backup_entry ".local/bin/$id"
    backup_entry ".local/share/applications/$id.desktop"
  done
  backup_entry ".local/bin/brave-origin"
  backup_entry ".local/bin/brave-origin-stable"
  backup_entry ".local/share/applications/brave-origin.desktop"
  if "$REPO_DIR/assets/webapps/install-webapps.sh"; then
    set_manifest_var "INSTALLED_WEBAPPS" "1"
  else
    set_manifest_var "INSTALLED_WEBAPPS" "0"
  fi
fi

cat <<EOF

Helena Desktop installation complete!
EOF
if [ -n "$BACKUP_DIR" ]; then
  cat <<EOF
  - Existing user configs & gsettings were backed up to:
    $BACKUP_DIR
  - To revert cleanly at any time, run:
    $REPO_DIR/uninstall.sh
EOF
fi
cat <<EOF

Next steps:
  1. Log out and select "Helena Desktop" in your display manager (GDM/SDDM/greetd),
     or run directly from a TTY: helena-session
  2. Display scaling, resolution & primary monitor work plug-and-play from the Display popup
     (or via monitor_rule in ~/.config/helena/config.conf).
EOF
