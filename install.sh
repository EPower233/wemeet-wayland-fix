#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
cd -- "$(dirname -- "$0")"

prefix=${PREFIX:-"$HOME/.local"}
bindir=${BINDIR:-"$prefix/bin"}
appdir=${APPDIR:-"${XDG_DATA_HOME:-$prefix/share}/applications"}
marker='# Installed by wemeet-wayland-fix'
client=${1:-auto}
native=${WEMEET_REAL_BIN:-/opt/wemeet/wemeetapp.sh}
launcher=$bindir/wemeet-wayland

check_owned() {
    if [[ -L $1 ]] || { [[ -e $1 ]] && ! grep -Fqx "$marker" "$1"; }; then
        echo "Refusing to replace unmanaged file: $1" >&2
        exit 1
    fi
}

if [[ $client == --remove ]]; then
    for f in "$launcher" "$appdir/com.tencent.wemeet.desktop" "$appdir/wemeetapp.desktop"; do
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
    printf 'client=%q\nnative=%q\n' "$client" "$native"
    cat <<'LAUNCH'
env_args=()
if [[ ${XDG_SESSION_TYPE:-} == wayland ]]; then
    if [[ -z ${DISPLAY:-} ]]; then
        echo "Tencent Meeting needs an Xwayland display for its Qt interface." >&2
        exit 1
    fi
    if [[ $client == flatpak ]]; then
        env_args=(--env=QT_QPA_PLATFORM=xcb --env=WEMEET_XWAYLAND=1 --env=XDG_SESSION_TYPE=wayland)
    else
        export QT_QPA_PLATFORM=xcb WEMEET_XWAYLAND=1
    fi
fi
if [[ $client == flatpak ]]; then
    exec flatpak run "${env_args[@]}" com.tencent.wemeet "$@"
fi
exec "$native" "$@"
LAUNCH
} >"$stage/launcher"
cp "$vendor" "$stage/$name"
chmod u+w "$stage/$name"
desktop-file-edit --set-key=Exec --set-value="\"${launcher//%/%%}\" %u" "$stage/$name"
printf '\n%s\n' "$marker" >>"$stage/$name"
desktop-file-validate "$stage/$name"

mkdir -p "$bindir" "$appdir"
install -m755 "$stage/launcher" "$launcher"
install -m644 "$stage/$name" "$appdir/$name"
printf 'Installed %s for %s. Quit Tencent Meeting and relaunch from the menu.\n' "$launcher" "$client"
