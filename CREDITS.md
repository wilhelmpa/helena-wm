# Credits & Upstream Acknowledgments

**Helena Desktop** builds directly upon the work of brilliant open-source Wayland, compositor, and design projects. Full attribution and heartfelt thanks go to their authors and maintainers:

## Wayland Compositor Foundation
- **[MangoWM](https://github.com/mangowm/mango)** (`0.19.13`, GPL-3.0) — The `compositor/` Wayland compositor in Helena (`helena-wm` & `helena-msg`) is forked directly from MangoWM. We owe immense gratitude to DreamMaoMao and the MangoWM contributors for building a remarkably fast, clean, `scenefx`-powered compositor. Helena builds our work-area overview, bar-edge minimize animations, and desktop shell directly into this integrated fork.
- **[dwl](https://codeberg.org/dwl/dwl)** — Upstream tiling compositor roots behind MangoWM.
- **[wlroots](https://gitlab.freedesktop.org/wlroots/wlroots)** & **[scenefx](https://github.com/wlrfx/scenefx)** — Core Wayland protocol infrastructure and GPU-accelerated Kawase blur / shadow rendering.

## Desktop Shell & Ecosystem
- **[calloop](https://github.com/Smithay/calloop)** & **[smithay-client-toolkit](https://github.com/Smithay/client-toolkit)** — Rust Wayland event loop and layer-shell bindings powering `helena-shell-rs`.
- **[tiny-skia](https://github.com/RazrFalcon/tiny-skia)**, **[cosmic-text](https://github.com/pop-os/cosmic-text)**, & **[resvg](https://github.com/RazrFalcon/resvg)** — Fast CPU rasterization, typography shaping, and SVG rendering.

## Themes & Icon Artwork
- **[Colloid GTK Theme](https://github.com/vinceliuice/Colloid-gtk-theme)** & **[Colloid Icon Theme](https://github.com/vinceliuice/Colloid-icon-theme)** (GPL-3.0) by **Vince Liu (`vinceliuice`)**.
- **[Ubuntu Yaru Icon Theme](https://github.com/ubuntu/yaru)** (CC BY-SA 4.0) by **Canonical Ltd. / Ubuntu Yaru Team**.

For complete license details and modification notes, see [`LICENSE`](LICENSE) and [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
