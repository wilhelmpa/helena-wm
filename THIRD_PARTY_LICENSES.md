# Third-Party Licenses & Attributions

Helena Desktop is licensed under the **[GNU General Public License v3.0 (GPL-3.0)](LICENSE)**. Third-party components integrated into or installed alongside Helena follow their respective upstream open-source licenses:

## 1. MangoWM Compositor (`GPL-3.0`)
- **Upstream:** [mangowm/mango](https://github.com/mangowm/mango) (tag `0.19.13`)
- **License:** GNU General Public License v3.0 ([GPL-3.0](LICENSE))
- **Path:** [`compositor/`](compositor/) (`compositor/LICENSE` preserved)
- **Modifications:** Renamed binaries/session endpoints (`helena-wm`, `helena-msg`, `helena-nag`), default user config directory (`~/.config/helena/`), `HELENA_INSTANCE_SIGNATURE` IPC environment handling, bar-edge-aware minimize animations (`minimize_direction`), and work-area-fitted 3×3 workspace overview layout.

## 2. Colloid GTK Theme (`GPL-3.0`)
- **Upstream:** [vinceliuice/Colloid-gtk-theme](https://github.com/vinceliuice/Colloid-gtk-theme)
- **Author / Copyright:** Vince Liu (`vinceliuice`)
- **License:** GNU General Public License v3.0 ([GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.html))
- **Paths:** `assets/dotfiles/themes/Colloid-Grey-Dark-Nord`, `assets/dotfiles/gtk-4.0/colloid-grey-nord`
- **Modifications:** Configured as the `Colloid-Grey-Dark-Nord` variant paired with Helena's dynamic wallpaper color tokens (`helena-wallpaper-colors.css`).

## 3. Colloid Icon Theme (`GPL-3.0`)
- **Upstream:** [vinceliuice/Colloid-icon-theme](https://github.com/vinceliuice/Colloid-icon-theme)
- **Author / Copyright:** Vince Liu (`vinceliuice`)
- **License:** GNU General Public License v3.0 ([GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.html))
- **Usage:** `install.sh` optionally installs the upstream `Colloid-Nord` base icon theme into `~/.local/share/icons/Colloid-Nord*`; `assets/dotfiles/icons/Colloid-Nord-Yaru-Blue/index.theme` derives from `Colloid-Nord`.

## 4. Ubuntu Yaru Icon Theme (`CC BY-SA 4.0`)
- **Upstream:** [ubuntu/yaru](https://github.com/ubuntu/yaru)
- **Author / Copyright:** Canonical Ltd. / Ubuntu Yaru Team
- **License:** Creative Commons Attribution-ShareAlike 4.0 International ([CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)) for icon assets (`*.svg` / `*.png`)
- **Path:** `assets/dotfiles/icons/Colloid-Nord-Yaru-Blue` (`places` folders & matching file-manager icons)
- **Modifications:** Combined Yaru Blue Dark `places` icons with `Colloid-Nord` inheritance, adapted a matching file-manager icon, and added optional runtime folder-tab accent tinting in `helena-shell-rs`. All adapted Yaru derivatives remain shared under CC BY-SA 4.0 terms.
