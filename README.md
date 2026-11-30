# wemeet-wayland-fix

> **腾讯会议 (Tencent Meeting / WeMeet) 在 Linux Wayland 下的屏幕共享配置、原生包防崩包装器与 XDG Portal 权限修复工具**  
> 支持 Flatpak 版与原生 `/opt/wemeet` 版 · 附带环境体检工具 `wemeet-doctor` · 顺手修复 Flameshot Wayland 无法截图权限黑洞

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Wayland-KDE%20%7C%20GNOME%20%7C%20Hyprland%20%7C%20Sway-green.svg)](#快速使用)

---

## 解决哪些问题？

在 Fedora 42+ / Arch Linux / Ubuntu 24.04+ 等现代发行版的 **Wayland** 会话下使用腾讯会议和截图工具，常遇到三类坑：

1. **官方 RPM/DEB 包 (`/opt/wemeet`) 在新发行版 Wayland 下闪退或无法共享屏幕**：
   - `/opt/wemeet/lib` 捆绑了旧版 `libwayland-client.so` 等库，与系统新版 Mesa / PipeWire 混用时触发符号冲突崩溃；
   - 若直接强制 `XDG_SESSION_TYPE=x11`，虽然主窗口不崩了，但腾讯会议内部的 PipeWire 屏幕共享模块又会误判为纯 X11，导致共享出去的桌面一片漆黑。
2. **Flatpak 版 (`com.tencent.wemeet`) 缺省沙盒权限不全**：
   - 未放行 `xdg-run/pipewire-0` 或 `org.freedesktop.portal.Desktop` 时点共享无反应；聊天接收的文件也默认被困在沙盒目录里，无法直接保存到「下载」或「文档」。
3. **XDG Desktop Portal `PermissionStore` 静默拒绝黑洞（导致 Flameshot 永久报 `Unable to capture screen`）**：
   - 在 KDE / GNOME Wayland 下，一旦某次弹窗不小心点了「取消」，`PermissionStore` 会对空 `app_id ("")` 永久写入 `['no']`，此后不再弹窗、直接静默拒绝所有非沙盒工具截图。

---

## 快速使用

### 方案 A（最推荐）：Flatpak 版腾讯会议 + 一键权限配齐

在新内核、新 glibc 的发行版（尤其是 Fedora 43～45 / Arch）上，Flathub 上的 `com.tencent.wemeet` (`3.26+`) 运行在独立标准运行时内，原生支持 Wayland PipeWire 屏幕与单窗口共享：

```bash
# 1. 添加 Flathub 并（可选）切换中科大镜像加速主体下载
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak remote-modify flathub --url=https://mirrors.ustc.edu.cn/flathub

# 2. 安装腾讯会议
flatpak install flathub com.tencent.wemeet

# 3. 克隆本仓库并一键配齐 PipeWire、Wayland、下载目录与 Portal 权限
git clone https://github.com/EPower233/wemeet-wayland-fix.git
cd wemeet-wayland-fix
./install.sh
```

### 方案 B：已安装官方 RPM / DEB 原生包 (`/opt/wemeet`)

无需卸载重装，直接运行 `./install.sh` 即可在 `/usr/local` 下生成非侵入式兼容包装器（保持 `QT_QPA_PLATFORM=xcb` 防 Qt5 菜单闪退，同时保留 `XDG_SESSION_TYPE=wayland` 激活内置 PipeWire ScreenCast，并优先加载系统新版 Wayland/PipeWire 客户端库）：

```bash
git clone https://github.com/EPower233/wemeet-wayland-fix.git
cd wemeet-wayland-fix
./install.sh
```

### 环境自检与一键还原

```bash
# 排查 PipeWire 套接字、Portal 服务与 PermissionStore 拒绝记录
./scripts/wemeet-doctor.sh

# 卸载并还原所有覆写配置
./uninstall.sh
```

---

## 底层机制与排障笔记

关于腾讯会议原生包与 Flatpak 版的混合渲染/采集机制，以及通过 `dbus-monitor` 逆向定位 `org.freedesktop.impl.portal.PermissionStore` 截图权限黑洞的详细原理，请参阅：

- **[docs/TECHNICAL_NOTES.md](docs/TECHNICAL_NOTES.md)**

---

## 配套姊妹项目

- **[wechat-wayland-screenshare](https://github.com/EPower233/wechat-wayland-screenshare)**：微信 Linux 4.x (`xwechat`) Wayland 无感原画屏幕共享补丁
- **[linuxqq-wayland-screenshare](https://github.com/EPower233/linuxqq-wayland-screenshare)**：Linux QQ NT (`3.2+`) Wayland 无感原画屏幕共享补丁

## License

[MIT License](LICENSE)
