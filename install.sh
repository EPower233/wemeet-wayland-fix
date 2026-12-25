#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
cd -- "$(dirname -- "$0")"

prefix=${PREFIX:-"$HOME/.local"}
bindir=${BINDIR:-"$prefix/bin"}
appdir=${APPDIR:-"${XDG_DATA_HOME:-$prefix/share}/applications"}
marker='# Installed by wemeet-wayland-fix'
compat=no
if [[ ${1:-} == --compat ]]; then
    compat=yes
    shift
fi
if (( $# > 1 )); then
    echo 'Usage: ./install.sh [--compat] [auto|flatpak|native]' >&2
    exit 2
fi
client=${1:-auto}
native=${WEMEET_REAL_BIN:-/opt/wemeet/wemeetapp.sh}
launcher=$bindir/wemeet-wayland
helper=$bindir/wemeet-display

check_owned() {
    if [[ -L $1 ]] || { [[ -e $1 ]] && ! grep -Fqx "$marker" "$1"; }; then
        echo "Refusing to replace unmanaged file: $1" >&2
        exit 1
    fi
}

if [[ $client == --remove ]]; then
    for f in "$launcher" "$helper" "$appdir/com.tencent.wemeet.desktop" "$appdir/wemeetapp.desktop"; do
        if [[ -f $f && ! -L $f ]] && grep -Fqx "$marker" "$f"; then
            rm -- "$f"
        fi
    done
    exit 0
fi
if [[ $client == auto ]]; then
    if [[ -x "$native" ]]; then client=native; else client=flatpak; fi
fi
./scripts/wemeet-doctor.sh "$client"
if [[ $client == flatpak ]]; then
    name=com.tencent.wemeet.desktop
    vendor=$(flatpak info --show-location com.tencent.wemeet)/export/share/applications/$name
    other=$appdir/wemeetapp.desktop
else
    name=wemeetapp.desktop
    vendor=${WEMEET_DESKTOP:-/usr/share/applications/$name}
    other=$appdir/com.tencent.wemeet.desktop
fi
check_owned "$launcher"
check_owned "$appdir/$name"
if [[ $compat == yes ]]; then
    check_owned "$helper"
    for tool in python3 kscreen-doctor xdpyinfo xrdb pgrep Xwayland; do
        command -v "$tool" >/dev/null || { echo "Missing: $tool" >&2; exit 1; }
    done
    if ! command -v xwayland-satellite >/dev/null && [[ ! -x $HOME/.local/bin/xwayland-satellite ]]; then
        echo 'Install xwayland-satellite or omit --compat.' >&2
        exit 1
    fi
fi
if [[ -f $other ]] && grep -Fqx "$marker" "$other"; then
    echo 'Uninstall the previous launcher before switching packages.' >&2
    exit 1
fi
if [[ ! -f $vendor || $launcher != /* ]]; then
    echo "Expected a desktop file at $vendor and an absolute launcher path." >&2
    exit 1
fi

stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
{
    printf '%s\n' '#!/usr/bin/env bash' "$marker" 'set -eu'
    printf 'client=%q\nnative=%q\ncompat=%q\nhelper=%q\n' "$client" "$native" "$compat" "$helper"
    cat <<'LAUNCH'
env_args=()
prefix=()
if [[ ${XDG_SESSION_TYPE:-} == wayland ]]; then
    if [[ -z ${DISPLAY:-} ]]; then
        echo "Tencent Meeting needs an Xwayland display for its Qt interface." >&2
        exit 1
    fi
    if [[ $compat == yes && ${WEMEET_SYSTEM_DISPLAY:-0} != 1 && -n ${WAYLAND_DISPLAY:-} && -x $helper ]] &&
       command -v python3 >/dev/null && ! pgrep -u "$UID" -x wemeetapp >/dev/null; then
        prefix=(python3 "$helper")
    fi
    if [[ $client == flatpak ]]; then
        env_args=(--env=QT_QPA_PLATFORM=xcb --env=WEMEET_XWAYLAND=1 --env=XDG_SESSION_TYPE=wayland)
    else
        export QT_QPA_PLATFORM=xcb WEMEET_XWAYLAND=1
    fi
fi
if [[ $client == flatpak ]]; then
    exec "${prefix[@]}" flatpak run "${env_args[@]}" com.tencent.wemeet "$@"
fi
exec "${prefix[@]}" "$native" "$@"
LAUNCH
} >"$stage/launcher"
cp "$vendor" "$stage/$name"
chmod u+w "$stage/$name"
desktop-file-edit --set-key=Exec --set-value="\"${launcher//%/%%}\" %u" "$stage/$name"
printf '\n%s\n' "$marker" >>"$stage/$name"
desktop-file-validate "$stage/$name"

mkdir -p "$bindir" "$appdir"
if [[ $compat == yes ]]; then
    install -m755 scripts/wemeet-display.py "$helper"
elif [[ -f $helper && ! -L $helper ]] && grep -Fqx "$marker" "$helper"; then
    rm -- "$helper"
fi
install -m755 "$stage/launcher" "$launcher"
install -m644 "$stage/$name" "$appdir/$name"
printf 'Installed %s for %s. Quit Tencent Meeting and relaunch from the menu.\n' "$launcher" "$client"
