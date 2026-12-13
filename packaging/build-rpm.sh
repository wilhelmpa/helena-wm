#!/usr/bin/env bash
set -euo pipefail

# Build a self-contained Fedora/RHEL RPM package into dist/.
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
VERSION="0.19.13"
PKG_NAME="helena-desktop"

if ! command -v rpmbuild >/dev/null 2>&1; then
  echo "rpmbuild not found. Install it with: sudo dnf install -y rpm-build" >&2
  exit 1
fi

TOPDIR="$(mktemp -d)"
trap 'rm -rf "$TOPDIR"' EXIT
mkdir -p "$TOPDIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$REPO_DIR/dist"

echo "==> Packing source tarball ${PKG_NAME}-${VERSION}.tar.gz ..."
tar \
  --exclude='.git' \
  --exclude='compositor/build' \
  --exclude='shell/target' \
  --exclude='dist' \
  --transform="s,^\.,${PKG_NAME}-${VERSION}," \
  -C "$REPO_DIR" \
  -czf "$TOPDIR/SOURCES/${PKG_NAME}-${VERSION}.tar.gz" .

cp "$REPO_DIR/packaging/helena-desktop.spec" "$TOPDIR/SPECS/"

export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
echo "==> Running rpmbuild -bb ..."
rpmbuild \
  --define "_topdir $TOPDIR" \
  -bb "$TOPDIR/SPECS/helena-desktop.spec"

RPM_OUT="$(find "$TOPDIR/RPMS" -name '*.rpm' -type f | head -n 1)"
if [ -z "$RPM_OUT" ]; then
  echo "Error: No RPM file produced." >&2
  exit 1
fi

DEST="$REPO_DIR/dist/$(basename "$RPM_OUT")"
cp -a "$RPM_OUT" "$DEST"
echo ""
echo "Built RPM: $DEST"
rpm -qip "$DEST"
