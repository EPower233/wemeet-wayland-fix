#!/usr/bin/env bash
# wemeet-doctor.sh — Diagnostic tool for Tencent Meeting & XDG Portal ScreenCast/Screenshot on Wayland
# SPDX-License-Identifier: MIT

set -uo pipefail

echo "================================================================"
echo "  Wayland 腾讯会议 & XDG Portal 录屏/截图环境自检 (wemeet-doctor)"
echo "================================================================"

echo "[1] 会话环境变量："
echo "    XDG_SESSION_TYPE    = ${XDG_SESSION_TYPE:-<unset>}"
echo "    XDG_CURRENT_DESKTOP = ${XDG_CURRENT_DESKTOP:-<unset>}"
echo "    WAYLAND_DISPLAY     = ${WAYLAND_DISPLAY:-<unset>}"
echo "    DISPLAY             = ${DISPLAY:-<unset>}"

echo "[2] PipeWire & WirePlumber 服务状态："
for svc in pipewire.service pipewire-pulse.service wireplumber.service xdg-desktop-portal.service; do
    st="$(systemctl --user is-active "$svc" 2>/dev/null || echo "inactive")"
    echo "    $svc: $st"
done

PW_SOCK="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pipewire-0"
if [ -S "$PW_SOCK" ]; then
    echo "    PipeWire Socket: [OK] $PW_SOCK"
else
    echo "    PipeWire Socket: [WARN] 未找到 $PW_SOCK"
fi

echo "[3] 已安装的腾讯会议版本："
if command -v flatpak >/dev/null 2>&1 && flatpak info com.tencent.wemeet >/dev/null 2>&1; then
    ver="$(flatpak info com.tencent.wemeet | awk -F': ' '/Version:/{print $2}')"
    echo "    Flatpak 版 (推荐): com.tencent.wemeet ($ver)"
    flatpak override --user --show com.tencent.wemeet || true
fi
if [ -x /opt/wemeet/wemeetapp.sh ]; then
    echo "    原生系统包版: /opt/wemeet/wemeetapp.sh"
fi

echo "[4] XDG Portal PermissionStore 权限表检查 (排查静默拒绝黑洞)："
if command -v gdbus >/dev/null 2>&1; then
    for tbl in screenshot screencast; do
        echo -n "    table '$tbl': "
        gdbus call --session \
            --dest org.freedesktop.impl.portal.PermissionStore \
            --object-path /org/freedesktop/impl/portal/PermissionStore \
            --method org.freedesktop.impl.portal.PermissionStore.Lookup \
            "$tbl" "$tbl" 2>/dev/null || echo "(无持久化拒绝记录，正常)"
    done
fi
echo "================================================================"
