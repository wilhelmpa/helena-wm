#!/usr/bin/env bash
set -euo pipefail

# Launch mako using user's custom config if present, otherwise bundled Helena config.
USER_CFG="${XDG_CONFIG_HOME:-$HOME/.config}/mako/config"
if [ -f "$USER_CFG" ]; then
  exec mako "$@"
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
for cfg in \
  "/usr/share/helena/dotfiles/mako/config" \
  "/usr/local/share/helena/dotfiles/mako/config" \
  "$SCRIPT_DIR/../assets/dotfiles/mako/config"; do
  if [ -f "$cfg" ]; then
    exec mako -c "$cfg" "$@"
  fi
done

exec mako "$@"
