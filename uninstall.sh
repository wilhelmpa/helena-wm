#!/usr/bin/env bash
set -euo pipefail

# Clean, backup-restoring uninstaller for Helena Desktop.
# Restores pre-install files & gsettings backed up by install.sh / restore-theme.sh
# and leaves unrelated user configs, ~/.config/mango, and browser profiles untouched.

REPO_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
STATE_BACKUPS_DIR="$HOME/.local/state/helena/backups"
BACKUP_DIR=""

ASSUME_YES=0
DRY_RUN=0
NO_STOP=0
KEEP_REPO=0
REMOVE_REPO=0
KEEP_ICONS=0
KEEP_SYSTEM_FILES=0
REMOVE_SYSTEM_FILES=0
REMOVE_WEBAPPS=0
PURGE_BACKUPS=0

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [options]
  -y, --yes                Non-interactive (apply defaults; keeps repo unless --remove-repo)
  --dry-run                Preview all restore/removal actions without modifying anything
  --backup-dir <dir>       Restore from a specific backup directory (default: latest)
  --keep-repo              Keep repository directory (default)
  --remove-repo            Also remove this Helena repository directory after restoring configs
  --purge-backups          Remove ~/.local/state/helena backup state after restoring configs
  --purge                  Zero-trace removal (restore configs + gsettings, remove system binaries/session, WebApp launchers, backups & repo)
  --keep-icons             Do not remove installed Colloid-Nord / Colloid-Nord-Yaru-Blue icons
  --keep-system-files      Do not remove /usr/local/bin/helena-* or /usr/share/wayland-sessions/helena.desktop
  --remove-system-files    Remove /usr/local/bin/helena-*, /usr/local/share/helena & session files (uses sudo if needed)
  --remove-webapps         Remove installed WebApp launchers & .desktop files (keeps browser profiles)
  --no-stop                Do not stop a running helena-shell-rs process
  -h, --help               Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -y|--yes) ASSUME_YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --no-stop) NO_STOP=1; shift ;;
    --keep-repo) KEEP_REPO=1; REMOVE_REPO=0; shift ;;
    --remove-repo) REMOVE_REPO=1; KEEP_REPO=0; shift ;;
    --purge-backups) PURGE_BACKUPS=1; shift ;;
    --purge)
      REMOVE_REPO=1
      KEEP_REPO=0
      PURGE_BACKUPS=1
      REMOVE_SYSTEM_FILES=1
      KEEP_SYSTEM_FILES=0
      REMOVE_WEBAPPS=1
      shift
      ;;
    --keep-icons) KEEP_ICONS=1; shift ;;
    --keep-system-files) KEEP_SYSTEM_FILES=1; REMOVE_SYSTEM_FILES=0; shift ;;
    --remove-system-files) REMOVE_SYSTEM_FILES=1; KEEP_SYSTEM_FILES=0; shift ;;
    --remove-webapps) REMOVE_WEBAPPS=1; shift ;;
    --backup-dir)
      if [ $# -lt 2 ]; then
        echo "Error: --backup-dir requires a directory path." >&2
        exit 2
      fi
      BACKUP_DIR="$2"
      shift 2
      ;;
    --backup-dir=*)
      BACKUP_DIR="${1#--backup-dir=}"
      shift
      ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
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

log_act() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] %s\n' "$1"
  else
    printf '==> %s\n' "$1"
  fi
}

if [ -z "$BACKUP_DIR" ] && [ -e "$STATE_BACKUPS_DIR/latest" ]; then
  BACKUP_DIR="$(readlink -f "$STATE_BACKUPS_DIR/latest" 2>/dev/null || printf '%s' "$STATE_BACKUPS_DIR/latest")"
fi

INSTALLED_COMPOSITOR=0
INSTALLED_SHELL_BIN=0
INSTALLED_SESSION=0
INSTALLED_GTK=0
INSTALLED_ICON_OVERLAY=0
INSTALLED_ICONS_BASE=0
INSTALLED_GHOSTTY=0
INSTALLED_MAKO=0
INSTALLED_GSETTINGS=0
INSTALLED_WEBAPPS=0

if [ -n "$BACKUP_DIR" ] && [ -f "$BACKUP_DIR/manifest.env" ]; then
  # shellcheck disable=SC1091
  . "$BACKUP_DIR/manifest.env"
fi

DO_RESTORE_FILES=1
DO_RESTORE_GSETTINGS=1
DO_REMOVE_ICONS=0
DO_REMOVE_WEBAPPS="$REMOVE_WEBAPPS"
DO_REMOVE_SYSTEM_FILES=0
DO_REMOVE_REPO=0

if [ "$KEEP_ICONS" -eq 0 ] && { [ "$INSTALLED_ICONS_BASE" = "1" ] || [ "$INSTALLED_ICON_OVERLAY" = "1" ]; }; then
  DO_REMOVE_ICONS=1
fi
if [ "$INSTALLED_WEBAPPS" = "1" ]; then
  DO_REMOVE_WEBAPPS=1
fi
if [ "$REMOVE_SYSTEM_FILES" -eq 1 ]; then
  DO_REMOVE_SYSTEM_FILES=1
elif [ "$KEEP_SYSTEM_FILES" -eq 0 ] && { [ "$INSTALLED_COMPOSITOR" = "1" ] || [ "$INSTALLED_SHELL_BIN" = "1" ] || [ "$INSTALLED_SESSION" = "1" ]; }; then
  DO_REMOVE_SYSTEM_FILES=1
fi
if [ "$REMOVE_REPO" -eq 1 ] && [ "$KEEP_REPO" -eq 0 ]; then
  DO_REMOVE_REPO=1
fi

if [ "$ASSUME_YES" -eq 0 ] && [ "$DRY_RUN" -eq 0 ] && [ -t 0 ]; then
  echo
  echo "=========================================="
  echo "  Helena Desktop Uninstaller"
  echo "=========================================="
  if [ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ]; then
    echo "  Backup found: $BACKUP_DIR"
  else
    echo "  No backup manifest found (will clean known Helena overlays only)."
  fi
  echo
  ask_yn "Restore backed-up config files (and remove files added by Helena)?" "y" && DO_RESTORE_FILES=1 || DO_RESTORE_FILES=0
  ask_yn "Restore backed-up GNOME/GTK gsettings?" "y" && DO_RESTORE_GSETTINGS=1 || DO_RESTORE_GSETTINGS=0
  if [ "$KEEP_ICONS" -eq 0 ] && [ "$DO_REMOVE_ICONS" -eq 1 ]; then
    ask_yn "Remove installed Colloid-Nord* / Colloid-Nord-Yaru-Blue icons?" "y" && DO_REMOVE_ICONS=1 || DO_REMOVE_ICONS=0
  fi
  if [ "$DO_REMOVE_WEBAPPS" -eq 1 ] || [ -x "$HOME/.local/bin/youtube-webapp" ]; then
    ask_yn "Remove Helena WebApp launchers & .desktop files (browser profiles are kept)?" "y" && DO_REMOVE_WEBAPPS=1 || DO_REMOVE_WEBAPPS=0
  fi
  if [ "$KEEP_SYSTEM_FILES" -eq 0 ] && { [ -e /usr/local/bin/helena-wm ] || [ -e /usr/share/wayland-sessions/helena.desktop ]; }; then
    local_def="n"
    [ "$DO_REMOVE_SYSTEM_FILES" -eq 1 ] && local_def="y"
    ask_yn "Remove system Helena binaries, /usr/local/share/helena & Wayland session entry?" "$local_def" && DO_REMOVE_SYSTEM_FILES=1 || DO_REMOVE_SYSTEM_FILES=0
  fi
  if [ "$KEEP_REPO" -eq 0 ]; then
    ask_yn "Also remove repository directory ($REPO_DIR)?" "n" && DO_REMOVE_REPO=1 || DO_REMOVE_REPO=0
  fi
  if [ "$DO_REMOVE_REPO" -eq 1 ] && [ -d "$HOME/.local/state/helena" ]; then
    ask_yn "Remove backup snapshots (~/.local/state/helena) for a complete zero-trace uninstall?" "n" && PURGE_BACKUPS=1 || PURGE_BACKUPS=0
  fi
  echo
fi

# 1. Stop running helena-shell-rs daemon
if [ "$NO_STOP" -eq 0 ] && [ "${HELENA_UNINSTALL_NO_STOP:-0}" != "1" ]; then
  if pgrep -x helena-shell-rs >/dev/null 2>&1; then
    log_act "Stopping running helena-shell-rs daemon"
    if [ "$DRY_RUN" -eq 0 ]; then
      "$REPO_DIR/scripts/helena-shell" stop >/dev/null 2>&1 || pkill -x helena-shell-rs >/dev/null 2>&1 || true
    fi
  fi
fi

# 2. Restore backed-up entries (exact reverse order)
RESTORED_WEBAPP_FROM_BACKUP=0
if [ "$DO_RESTORE_FILES" -eq 1 ] && [ -n "$BACKUP_DIR" ] && [ -f "$BACKUP_DIR/entries.tsv" ]; then
  mapfile -t entry_lines < "$BACKUP_DIR/entries.tsv"
  for (( idx=${#entry_lines[@]}-1; idx>=0; idx-- )); do
    line="${entry_lines[$idx]}"
    [ -n "$line" ] || continue
    rel="${line%%	*}"
    existed="${line##*	}"
    case "$rel" in
      ""|/*|*../*|..|*/..)
        echo "Warning: Skipping unsafe backup entry '$rel'." >&2
        continue
        ;;
    esac
    if [ "$KEEP_ICONS" -eq 1 ] && [ "$rel" = ".local/share/icons/Colloid-Nord-Yaru-Blue" ]; then
      continue
    fi
    dst="$HOME/$rel"
    case "$rel" in
      .local/bin/*-webapp|.local/share/applications/*-webapp.desktop)
        RESTORED_WEBAPP_FROM_BACKUP=1
        ;;
    esac
    if [ "$existed" = "1" ]; then
      src="$BACKUP_DIR/files/$rel"
      if [ -e "$src" ] || [ -L "$src" ]; then
        log_act "Restore ~/$rel from backup"
        if [ "$DRY_RUN" -eq 0 ]; then
          rm -rf "$dst"
          mkdir -p "$(dirname "$dst")"
          cp -a "$src" "$dst"
        fi
      fi
    elif [ "$existed" = "0" ]; then
      if [ -e "$dst" ] || [ -L "$dst" ]; then
        log_act "Remove Helena added ~/$rel"
        [ "$DRY_RUN" -eq 0 ] && rm -rf "$dst"
      fi
    fi
  done
  if [ "$DRY_RUN" -eq 0 ] && [ -d "$HOME/.config/helena" ]; then
    rmdir "$HOME/.config/helena" 2>/dev/null || true
  fi
elif [ "$DO_RESTORE_FILES" -eq 1 ]; then
  for rel in \
    ".local/share/themes/Colloid-Grey-Dark-Nord" \
    ".config/gtk-4.0/colloid-grey-nord" \
    ".config/gtk-4.0/helena-wallpaper-colors.css"; do
    dst="$HOME/$rel"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
      log_act "Remove Helena asset ~/$rel"
      [ "$DRY_RUN" -eq 0 ] && rm -rf "$dst"
    fi
  done
fi

# 3. Restore backed-up gsettings
if [ "$DO_RESTORE_GSETTINGS" -eq 1 ] && [ -n "$BACKUP_DIR" ] && [ -f "$BACKUP_DIR/gsettings.tsv" ] && command -v gsettings >/dev/null 2>&1; then
  while IFS=$'\t' read -r schema key raw_val; do
    [ -n "$schema" ] && [ -n "$key" ] || continue
    if [ "$raw_val" = "__UNSET__" ]; then
      log_act "Reset gsettings $schema $key"
      [ "$DRY_RUN" -eq 0 ] && gsettings reset "$schema" "$key" 2>/dev/null || true
    else
      log_act "Restore gsettings $schema $key -> $raw_val"
      [ "$DRY_RUN" -eq 0 ] && gsettings set "$schema" "$key" "$raw_val" 2>/dev/null || true
    fi
  done < "$BACKUP_DIR/gsettings.tsv"
fi

# 4. Remove icons installed by Helena (only base icons if we installed them)
if [ "$DO_REMOVE_ICONS" -eq 1 ]; then
  if [ "$INSTALLED_ICONS_BASE" = "1" ]; then
    for theme_dir in Colloid-Nord Colloid-Nord-Light Colloid-Nord-Dark; do
      d="$HOME/.local/share/icons/$theme_dir"
      if [ -e "$d" ] || [ -L "$d" ]; then
        log_act "Remove Colloid base icon theme ~/.local/share/icons/$theme_dir"
        [ "$DRY_RUN" -eq 0 ] && rm -rf "$d"
      fi
    done
  fi
  yaru_dir="$HOME/.local/share/icons/Colloid-Nord-Yaru-Blue"
  yaru_orig="$HOME/.local/share/icons/.Colloid-Nord-Yaru-Blue-places-orig"
  if [ -e "$yaru_orig" ]; then
    log_act "Remove ~/.local/share/icons/.Colloid-Nord-Yaru-Blue-places-orig"
    [ "$DRY_RUN" -eq 0 ] && rm -rf "$yaru_orig"
  fi
  if [ -e "$yaru_dir" ] && { [ -z "$BACKUP_DIR" ] || [ ! -f "$BACKUP_DIR/entries.tsv" ]; }; then
    log_act "Remove ~/.local/share/icons/Colloid-Nord-Yaru-Blue"
    [ "$DRY_RUN" -eq 0 ] && rm -rf "$yaru_dir"
  fi
fi

# 5. WebApps fallback cleanup (never deletes browser profiles)
if [ "$DO_REMOVE_WEBAPPS" -eq 1 ] && [ "$RESTORED_WEBAPP_FROM_BACKUP" -eq 0 ]; then
  for id in \
    youtube-webapp gmail-webapp google-calendar-webapp \
    whatsapp-webapp google-docs-webapp google-sheets-webapp google-slides-webapp; do
    for p in "$HOME/.local/bin/$id" "$HOME/.local/share/applications/$id.desktop"; do
      if [ -e "$p" ] || [ -L "$p" ]; then
        log_act "Remove WebApp entry $p"
        [ "$DRY_RUN" -eq 0 ] && rm -rf "$p"
      fi
    done
  done
  echo "Note: Browser WebApp profile directories were kept untouched."
fi

# 6. Remove installed system Helena binaries & session files
if [ "$DO_REMOVE_SYSTEM_FILES" -eq 1 ]; then
  sys_targets=(
    /usr/local/bin/helena-wm
    /usr/local/bin/helena-msg
    /usr/local/bin/helena-nag
    /usr/local/bin/helena-shell-rs
    /usr/local/bin/helena-shell
    /usr/local/bin/helena-session
    /usr/local/share/helena
    /usr/share/wayland-sessions/helena.desktop
    /usr/local/share/xdg-desktop-portal/helena-portals.conf
    /usr/local/lib/systemd/user/helena-session.target
    /etc/helena
    /usr/local/share/man/man1/helena-msg.1
    /usr/local/share/man/man1/helena-nag.1
  )
  for p in "${sys_targets[@]}"; do
    if [ -e "$p" ] || [ -L "$p" ]; then
      log_act "Remove system path $p"
      if [ "$DRY_RUN" -eq 0 ]; then
        if [ -w "$(dirname "$p")" ]; then
          rm -rf "$p"
        else
          sudo rm -rf "$p"
        fi
      fi
    fi
  done
fi

# 7. Reload desktop caches if running live
if [ "$DRY_RUN" -eq 0 ]; then
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
  if [ "${HELENA_SKIP_RELOAD:-0}" != "1" ] && [ "${MANGO_SKIP_RELOAD:-0}" != "1" ] && command -v makoctl >/dev/null 2>&1 && pgrep -x mako >/dev/null 2>&1; then
    makoctl reload >/dev/null 2>&1 || true
  fi
fi

# 8. Optionally remove repository directory & backup state
if [ "$DO_REMOVE_REPO" -eq 1 ]; then
  if [ -n "$REPO_DIR" ] && [ "$REPO_DIR" != "/" ] && [ "$REPO_DIR" != "$HOME" ]; then
    log_act "Remove repository directory $REPO_DIR"
    [ "$DRY_RUN" -eq 0 ] && rm -rf "$REPO_DIR"
  fi
fi

if [ "$PURGE_BACKUPS" -eq 1 ] && [ -e "$HOME/.local/state/helena" ]; then
  log_act "Remove backup state ~/.local/state/helena"
  [ "$DRY_RUN" -eq 0 ] && rm -rf "$HOME/.local/state/helena"
fi

echo
if [ "$DRY_RUN" -eq 1 ]; then
  echo "Dry-run complete — no files were modified."
else
  echo "Helena Desktop uninstall complete."
  if [ "$DO_REMOVE_REPO" -eq 0 ]; then
    echo "  - Repository kept at: $REPO_DIR"
  fi
  if [ "$PURGE_BACKUPS" -eq 0 ] && [ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ]; then
    echo "  - Backup snapshot retained at: $BACKUP_DIR"
  fi
fi
