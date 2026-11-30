#!/usr/bin/env bash
# install.sh — Installer & Configurator for wemeet-wayland-fix
# SPDX-License-Identifier: MIT

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PREFIX:-/usr/local}"
BINDIR="${BINDIR:-$PREFIX/bin}"
APPDIR="${APPDIR:-$PREFIX/share/applications}"

echo "================================================================"
echo "  腾讯会议 (WeMeet) Wayland 屏幕共享与 Portal 权限一键修复程序"
echo "================================================================"

FOUND_ANY=0

# 1. Configure Flatpak Tencent Meeting (com.tencent.wemeet)
if command -v flatpak >/dev/null 2>&1 && flatpak info com.tencent.wemeet >/dev/null 2>&1; then
    FOUND_ANY=1
    echo "==> [1/3] 检测到 Flatpak 版腾讯会议 (com.tencent.wemeet)，配置 Wayland / PipeWire 与目录权限..."
    flatpak override --user \
        --socket=wayland \
        --socket=x11 \
        --socket=pulseaudio \
        --filesystem=xdg-run/pipewire-0 \
        --filesystem=xdg-download \
        --filesystem=xdg-documents \
        --talk-name=org.freedesktop.portal.Desktop \
        com.tencent.wemeet
    echo "    [OK] Flatpak 版腾讯会议权限覆写完成。"
fi

# 2. Configure Native RPM/DEB Tencent Meeting (/opt/wemeet)
if [ -x /opt/wemeet/wemeetapp.sh ]; then
    FOUND_ANY=1
    echo "==> [2/3] 检测到原生包版腾讯会议 (/opt/wemeet)，安装非侵入式 Wayland 兼容启动器..."
    sudo mkdir -p "$BINDIR" "$APPDIR"
    sudo install -m 0755 "$REPO_DIR/wrappers/wemeet-native-wrapper.sh" "$BINDIR/wemeet-wayland"

    if [ -f /usr/share/applications/wemeetapp.desktop ]; then
        TMP_DESK="$(mktemp)"
        sed "s|^Exec=.*|Exec=$BINDIR/wemeet-wayland %u|" /usr/share/applications/wemeetapp.desktop > "$TMP_DESK"
        sudo install -m 0644 "$TMP_DESK" "$APPDIR/wemeetapp.desktop"
        rm -f "$TMP_DESK"
    fi
    sudo update-desktop-database "$APPDIR" /usr/share/applications 2>/dev/null || true
    command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
    echo "    [OK] 原生包版腾讯会议兼容启动器已安装至 $BINDIR/wemeet-wayland。"
fi

if [ "$FOUND_ANY" -eq 0 ]; then
    echo "[提示] 当前系统尚未安装腾讯会议。"
    echo "在现代发行版 (Fedora 42+ / Arch / Ubuntu 24.04+) Wayland 下，强烈推荐安装 Flathub 官方版本："
    echo "  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo"
    echo "  # 国内镜像加速（可选）：sudo flatpak remote-modify flathub --url=https://mirrors.ustc.edu.cn/flathub"
    echo "  flatpak install flathub com.tencent.wemeet"
    echo "安装完成后重新运行 ./install.sh 即可自动配齐全部权限。"
fi

# 3. Repair XDG Portal PermissionStore silent-deny blackhole (fixes Flameshot & Portal ScreenCast)
echo "==> [3/3] 修复 XDG Desktop Portal 截图与录屏静默拒绝权限记录 (含 Flameshot 修复)..."
if command -v flatpak >/dev/null 2>&1; then
    flatpak permission-set screenshot screenshot "" yes 2>/dev/null || true
    flatpak permission-set screenshot screenshot "com.tencent.wemeet" yes 2>/dev/null || true
elif command -v gdbus >/dev/null 2>&1; then
    gdbus call --session \
        --dest org.freedesktop.impl.portal.PermissionStore \
        --object-path /org/freedesktop/impl/portal/PermissionStore \
        --method org.freedesktop.impl.portal.PermissionStore.SetPermission \
        "screenshot" true "screenshot" "" "['yes']" >/dev/null 2>&1 || true
fi
echo "    [OK] Portal PermissionStore 权限表已修复。"

echo ""
echo "全部完成！可随时运行 ./scripts/wemeet-doctor.sh 检查环境健康状态。"
