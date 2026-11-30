#!/usr/bin/env bash
# wemeet-native-wrapper.sh — Wayland Compatibility Wrapper for Native /opt/wemeet
# SPDX-License-Identifier: MIT
#
# Why this is needed for native RPM/DEB `/opt/wemeet`:
#   1. `/opt/wemeet/wemeetapp.sh` forces X11 if not carefully configured, or crashes under native
#      Qt5 Wayland when opening popups/menus, while its internal `libwemeet_screencast` checks
#      `XDG_SESSION_TYPE=wayland` to enable XDG Desktop Portal + PipeWire screen sharing.
#   2. Running Qt5 UI over XWayland (`QT_QPA_PLATFORM=xcb`) while keeping `XDG_SESSION_TYPE=wayland`
#      and prioritizing system `libwayland-client.so.0` / `libpipewire-0.3.so.0` prevents symbol
#      crashes on Fedora 42+ / Arch Linux while preserving native PipeWire screen sharing.

export XDG_SESSION_TYPE=wayland
export QT_QPA_PLATFORM=xcb
export QT_AUTO_SCREEN_SCALE_FACTOR=1
export IBUS_USE_PORTAL=1

# Prefer system Wayland/PipeWire client libs ahead of outdated bundled copies in /opt/wemeet/lib
SYS_LIB="/usr/lib64"
[ -d "$SYS_LIB" ] || SYS_LIB="/usr/lib/x86_64-linux-gnu"
[ -d "$SYS_LIB" ] || SYS_LIB="/usr/lib"
export LD_LIBRARY_PATH="${SYS_LIB}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

exec /opt/wemeet/wemeetapp.sh "$@"
