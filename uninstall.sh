#!/usr/bin/env bash
# uninstall.sh — Cleanly revert wemeet-wayland-fix overrides and wrappers
# SPDX-License-Identifier: MIT

set -euo pipefail

PREFIX="${PREFIX:-/usr/local}"
BINDIR="${BINDIR:-$PREFIX/bin}"
APPDIR="${APPDIR:-$PREFIX/share/applications}"

echo "==> 正在还原腾讯会议 Wayland 配置..."

if command -v flatpak >/dev/null 2>&1 && flatpak info com.tencent.wemeet >/dev/null 2>&1; then
    flatpak override --user --reset com.tencent.wemeet 2>/dev/null || true
    echo "    已重置 Flatpak com.tencent.wemeet 用户级权限覆写。"
fi

if [ -f "$BINDIR/wemeet-wayland" ] || [ -f "$APPDIR/wemeetapp.desktop" ]; then
    sudo rm -f "$BINDIR/wemeet-wayland" "$APPDIR/wemeetapp.desktop"
    sudo update-desktop-database "$APPDIR" /usr/share/applications 2>/dev/null || true
    command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
    echo "    已移除原生版兼容包装器。"
fi

echo "==> 卸载完成！"
