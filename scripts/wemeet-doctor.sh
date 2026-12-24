#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

app=com.tencent.wemeet
native=${WEMEET_REAL_BIN:-/opt/wemeet/wemeetapp.sh}
mode=${1:-auto}
if [[ $mode == auto ]]; then
    if [[ -x "$native" ]]; then mode=native; else mode=flatpak; fi
fi
case $mode in
    native) [[ -x "$native" ]] || { echo "Missing executable: $native" >&2; exit 1; } ;;
    flatpak) flatpak info --show-ref "$app" ;;
    *) echo 'Usage: wemeet-doctor.sh [native|flatpak]' >&2; exit 2 ;;
esac

printf 'Client %s, session %s, desktop %s\n' "$mode" "${XDG_SESSION_TYPE:-unset}" "${XDG_CURRENT_DESKTOP:-unset}"
if [[ ${XDG_SESSION_TYPE:-} != wayland || -z ${WAYLAND_DISPLAY:-} || -z ${DISPLAY:-} ]]; then
    echo 'Run this check from a Wayland session with Xwayland available.' >&2
    exit 1
fi

# Query the actual ScreenCast interface from both sides of the sandbox.
check_portal() {
    local result
    result=$("$@" call --session --timeout 8 \
        --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop \
        --method org.freedesktop.DBus.Properties.Get org.freedesktop.portal.ScreenCast AvailableSourceTypes)
    if [[ ! $result =~ uint32[[:space:]]+([0-9]+) ]]; then
        echo "Unexpected ScreenCast reply: $result" >&2
        exit 1
    fi
    local mask=${BASH_REMATCH[1]}
    printf 'ScreenCast monitors=%d windows=%d\n' "$((mask & 1))" "$(((mask >> 1) & 1))"
    ((mask & 3)) || { echo 'The portal has no usable screen or window source.' >&2; exit 1; }
}
check_portal gdbus
if [[ $mode == flatpak ]]; then
    # DISPLAY must be evaluated inside the sandbox.
    # shellcheck disable=SC2016
    flatpak run --command=sh "$app" -ec 'test -n "$DISPLAY" && command -v wemeetapp >/dev/null'
    printf 'Flatpak '
    check_portal flatpak run --command=gdbus "$app"
fi
echo 'Portal detection passed. Verify video by sharing a screen and a window in a meeting.'
