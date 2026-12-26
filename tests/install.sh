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
# The compatibility mode must keep the desktop display unchanged. Use fake
# clients and a real pair of temporary Unix sockets, never a real compositor.
cat >"$tmp/kscreen-doctor" <<'MOCK'
#!/bin/sh
echo '{"outputs":[{"enabled":true,"scale":1.25,"size":{"width":2400,"height":1350}},{"enabled":false}]}'
MOCK
cat >"$tmp/xdpyinfo" <<'MOCK'
#!/bin/sh
if [ "$DISPLAY" = :0 ]; then
    [ -n "${SYS_SIZE:-}" ] || exit 3
    printf '  dimensions:    %s pixels\n' "$SYS_SIZE"
    exit 0
fi
printf '  dimensions:    %s pixels\n' "${SIZE:-2400x1350}"
MOCK
cat >"$tmp/xrdb" <<'MOCK'
#!/bin/sh
test "$DISPLAY" != :0 && grep -qx 'Xft.dpi: 96'
MOCK
cat >"$tmp/xwayland-satellite" <<'MOCK'
#!/bin/sh
exec python3 -c 'import signal; signal.pause()'
MOCK
cat >"$tmp/pgrep" <<'MOCK'
#!/bin/sh
test "${RUNNING:-no}" = yes
MOCK
cat >"$tmp/client" <<'MOCK'
#!/bin/sh
printf '%s %s %s %s %s %s %s\n' "$DISPLAY" "$QT_SCALE_FACTOR" "${QT_FONT_DPI:-}" "${LIBGL_ALWAYS_SOFTWARE:-}" "$WEMEET_XWAYLAND" "$WAYLAND_DISPLAY" "$1"
exit "${CLIENT_RC:-0}"
MOCK
ln -s "$tmp/xwayland-satellite" "$tmp/Xwayland"
chmod +x "$tmp"/{kscreen-doctor,xdpyinfo,xrdb,pgrep,xwayland-satellite}
unset QT_SCALE_FACTOR QT_FONT_DPI LIBGL_ALWAYS_SOFTWARE WEMEET_SYSTEM_DISPLAY WEMEET_PRIVATE_DISPLAY SYS_SIZE
./uninstall.sh
./install.sh --compat native
run=$PREFIX/bin/wemeet-wayland
result=$(CLIENT_RC=18 "$run" "a b") && exit 1 || [[ $? == 18 ]]
[[ $result == :*" 1.25 96 1 1 wayland-test a b" ]]
number=${result%% *}
[[ $number != :0 && ! -e /tmp/.X11-unix/X${number#:} ]]
# When KDE already exposes native physical pixels on :0 (XwaylandClientsScale=true),
# reuse :0 directly with QT_FONT_DPI=96 and software GLX to avoid viewport rounding.
sys_res=$(SYS_SIZE=2400x1350 "$run" "a b")
[[ $sys_res == ":0 1.25 96 1 1 wayland-test a b" ]]
# WEMEET_PRIVATE_DISPLAY=1 forces the private xwayland-satellite path even then.
priv_res=$(SYS_SIZE=2400x1350 WEMEET_PRIVATE_DISPLAY=1 "$run" "a b")
[[ $priv_res == :*" 1.25 96 1 1 wayland-test a b" && ${priv_res%% *} != :0 ]]
for opt in RUNNING=yes WEMEET_SYSTEM_DISPLAY=1 SIZE=1600x900; do
    [[ $(env "$opt" "$run" "a b") == ":0    1 wayland-test a b" ]]
done
./install.sh native
[[ ! -e $PREFIX/bin/wemeet-display ]]
./uninstall.sh
./install.sh --compat flatpak
"$run" 'a b' >"$tmp/args"
grep -qx -- --env=WEMEET_XWAYLAND=1 "$tmp/args"
grep -qx -- "--env=__EGL_VENDOR_LIBRARY_FILENAMES=/usr/lib/$(uname -m)-linux-gnu/GL/default/share/glvnd/egl_vendor.d/50_mesa.json" "$tmp/args"
grep -qx 'a b' "$tmp/args"
SYS_SIZE=2400x1350 "$run" 'a b' >"$tmp/sys_args"
grep -qx -- --env=WEMEET_XWAYLAND=1 "$tmp/sys_args"
grep -qx -- "--env=__EGL_VENDOR_LIBRARY_FILENAMES=/usr/lib/$(uname -m)-linux-gnu/GL/default/share/glvnd/egl_vendor.d/50_mesa.json" "$tmp/sys_args"
grep -qx 'a b' "$tmp/sys_args"
file="$XDG_DATA_HOME/applications/com.tencent.wemeet.desktop"
echo unrelated >"$file"
if ./install.sh flatpak; then exit 1; fi
./uninstall.sh
./uninstall.sh
grep -qx unrelated "$file"
[[ ! -e $PREFIX/bin/wemeet-wayland && ! -e $PREFIX/bin/wemeet-display ]]
