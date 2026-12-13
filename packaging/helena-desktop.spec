%global debug_package %{nil}

Name:           helena-desktop
Version:        0.19.13
Release:        1%{?dist}
Summary:        Unified Wayland Desktop Environment (Helena WM + Rust Shell)

License:        GPL-3.0-or-later
URL:            https://github.com/wilhelmpa/helena-wm
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja-build
BuildRequires:  gcc
BuildRequires:  pkgconf-pkg-config
BuildRequires:  wlroots-devel
BuildRequires:  scenefx-devel
BuildRequires:  wayland-devel
BuildRequires:  wayland-protocols-devel
BuildRequires:  libxkbcommon-devel
BuildRequires:  libinput-devel
BuildRequires:  pixman-devel
BuildRequires:  libdrm-devel
BuildRequires:  pcre2-devel
BuildRequires:  cjson-devel
BuildRequires:  pango-devel
BuildRequires:  cairo-devel
BuildRequires:  libxcb-devel
BuildRequires:  xcb-util-wm-devel
BuildRequires:  libglvnd-devel
BuildRequires:  libX11-devel
BuildRequires:  cargo
BuildRequires:  rust

Requires:       swaybg
Requires:       mako
Requires:       swayidle
Requires:       wireplumber
Requires:       grim
Requires:       wl-clipboard
Requires:       wf-recorder
Requires:       ddcutil
Requires:       playerctl
Requires:       NetworkManager
Requires:       python3
Requires:       python3-gobject
Requires:       ImageMagick
Requires:       xdg-utils
Requires:       gtk3
Requires:       gtk4

%description
Helena Desktop is a lightweight, unified Wayland desktop environment combining
an integrated MangoWM fork (helena-wm, helena-msg, helena-nag) and a native
Rust desktop shell (helena-shell-rs) with zero-copy themes, icons, portals,
wallpapers, and session management in a single package.

%prep
%setup -q

%build
meson setup compositor/build compositor \
  --prefix=%{_prefix} \
  --sysconfdir=%{_sysconfdir} \
  --buildtype=release
ninja -C compositor/build %{?_smp_mflags}

pushd shell
cargo build --release
popd

%install
DESTDIR=%{buildroot} ninja -C compositor/build install

install -Dm0755 shell/target/release/helena-shell-rs %{buildroot}%{_bindir}/helena-shell-rs
install -Dm0755 scripts/helena-shell %{buildroot}%{_bindir}/helena-shell
install -Dm0755 session/helena-session %{buildroot}%{_bindir}/helena-session

install -Dm0644 session/helena.desktop %{buildroot}%{_datadir}/wayland-sessions/helena.desktop
sed -i 's|^Exec=.*|Exec=%{_bindir}/helena-session|' %{buildroot}%{_datadir}/wayland-sessions/helena.desktop

mkdir -p \
  %{buildroot}%{_datadir}/helena/scripts \
  %{buildroot}%{_datadir}/helena/defaults \
  %{buildroot}%{_datadir}/helena/wallpapers \
  %{buildroot}%{_datadir}/helena/dotfiles \
  %{buildroot}%{_datadir}/helena/xdg-config/ghostty \
  %{buildroot}%{_datadir}/helena/xdg-data/icons \
  %{buildroot}%{_datadir}/helena/xdg-data/themes \
  %{buildroot}%{_datadir}/icons/Colloid-Nord-Yaru-Blue \
  %{buildroot}%{_datadir}/themes/Colloid-Grey-Dark-Nord

cp -aT scripts %{buildroot}%{_datadir}/helena/scripts
cp -aT session/defaults %{buildroot}%{_datadir}/helena/defaults
cp -aT assets/wallpapers %{buildroot}%{_datadir}/helena/wallpapers
cp -aT assets/dotfiles %{buildroot}%{_datadir}/helena/dotfiles
cp -aT assets/dotfiles/ghostty %{buildroot}%{_datadir}/helena/xdg-config/ghostty
cp -aT assets/dotfiles/icons %{buildroot}%{_datadir}/helena/xdg-data/icons
cp -aT assets/dotfiles/themes %{buildroot}%{_datadir}/helena/xdg-data/themes
cp -aT assets/dotfiles/icons/Colloid-Nord-Yaru-Blue %{buildroot}%{_datadir}/icons/Colloid-Nord-Yaru-Blue
cp -aT assets/dotfiles/themes/Colloid-Grey-Dark-Nord %{buildroot}%{_datadir}/themes/Colloid-Grey-Dark-Nord

%files
%license LICENSE
%doc README.md CREDITS.md THIRD_PARTY_LICENSES.md
%{_bindir}/helena-wm
%{_bindir}/helena-msg
%{_bindir}/helena-nag
%{_bindir}/helena-shell-rs
%{_bindir}/helena-shell
%{_bindir}/helena-session
%{_datadir}/wayland-sessions/helena.desktop
%{_datadir}/xdg-desktop-portal/helena-portals.conf
%{_prefix}/lib/systemd/user/helena-session.target
%config(noreplace) %{_sysconfdir}/helena/config.conf
%config(noreplace) %{_sysconfdir}/helena/config.toml
%{_mandir}/man1/helena-*.1*
%{_datadir}/helena
%{_datadir}/icons/Colloid-Nord-Yaru-Blue
%{_datadir}/themes/Colloid-Grey-Dark-Nord

%changelog
* Sun Dec 13 2026 Helena Desktop Maintainers <helena@example.org> - 0.19.13-1
- Unified single-package build of helena-wm, helena-shell-rs, icons, themes, and zero-copy session defaults
