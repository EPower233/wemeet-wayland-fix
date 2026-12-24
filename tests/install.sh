#!/usr/bin/env bash
# Run without a display, a real meeting client or an installed Flatpak runtime.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
unset APPDIR BINDIR
export HOME="$tmp" PREFIX="$tmp/prefix" XDG_DATA_HOME="$tmp/data"
export WEMEET_REAL_BIN="$tmp/client" WEMEET_DESKTOP="$tmp/wemeetapp.desktop"
export XDG_SESSION_TYPE=wayland DISPLAY=:0 WAYLAND_DISPLAY=wayland-test
export PATH="$tmp:$PATH"
cat >"$tmp/gdbus" <<'MOCK'
#!/bin/sh
echo "(<uint32 ${MASK:-3}>,)"
MOCK
cat >"$tmp/client" <<'MOCK'
#!/bin/sh
printf '%s %s %s\n' "$WEMEET_XWAYLAND" "$QT_QPA_PLATFORM" "$1"
MOCK
cat >"$tmp/flatpak" <<'MOCK'
#!/bin/sh
case "$1 $2" in
    'info --show-ref') echo com.tencent.wemeet ;;
    'info --show-location') echo "$HOME" ;;
    'run --command=gdbus') exec gdbus ;;
    'run --command=sh') exit 0 ;;
    'run --env=QT_QPA_PLATFORM=xcb') printf '%s\n' "$@" ;;
    *) exit 91 ;;
esac
MOCK
chmod +x "$tmp"/{gdbus,client,flatpak}
cat >"$WEMEET_DESKTOP" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Meeting
Exec=/not-installed %u
DESKTOP
mkdir -p "$tmp/export/share/applications"
cp "$WEMEET_DESKTOP" "$tmp/export/share/applications/com.tencent.wemeet.desktop"
if MASK=0 ./install.sh native; then exit 1; fi
[[ ! -e $PREFIX/bin/wemeet-wayland ]]
./install.sh native
[[ $("$PREFIX/bin/wemeet-wayland" 'a b') == '1 xcb a b' ]]
./uninstall.sh
./install.sh flatpak
./install.sh flatpak
"$PREFIX/bin/wemeet-wayland" 'a b' >"$tmp/args"
grep -qx -- --env=WEMEET_XWAYLAND=1 "$tmp/args"
grep -qx 'a b' "$tmp/args"
file="$XDG_DATA_HOME/applications/com.tencent.wemeet.desktop"
echo unrelated >"$file"
if ./install.sh flatpak; then exit 1; fi
./uninstall.sh
./uninstall.sh
grep -qx unrelated "$file"
[[ ! -e $PREFIX/bin/wemeet-wayland ]]
