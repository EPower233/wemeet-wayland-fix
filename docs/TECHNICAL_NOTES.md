# 腾讯会议 Wayland 兼容机制与 Portal `PermissionStore` 深入解析

本文档整理了在 Fedora KDE Plasma 6 (Wayland) 等现代 Linux 桌面环境下调试腾讯会议 (`wemeet`) 及 XDG Desktop Portal 截图/录屏子系统的技术细节。

---

## 1. 腾讯会议 Linux 版的屏幕采集架构

与仅支持 X11 WebRTC 的微信 `4.x` 不同，新版腾讯会议 Linux 客户端（`3.19+` 至 `3.26+`）内部已经集成了基于 **XDG Desktop Portal (`org.freedesktop.portal.ScreenCast`) + PipeWire** 的原生采集通路，但它的 UI 框架仍基于 **Qt5**：

1. **UI 层 (`QT_QPA_PLATFORM`) 与采集层 (`XDG_SESSION_TYPE`) 的解耦**：
   - 腾讯会议的 Qt5 界面使用大量自定义无边框弹窗、悬浮控制条和系统托盘菜单。若直接在纯 Wayland (`QT_QPA_PLATFORM=wayland`) 下跑旧版自带 Qt5，极易因为子表面定位（Subsurface Positioning）或自带 `libwayland-client.so` 与系统 Mesa驱动 ABI 不匹配而闪退。
   - 但如果粗暴地将环境变量改成 `XDG_SESSION_TYPE=x11`，腾讯会议的录屏模块就会放弃调用 Portal `ScreenCast`，退回调用 `XShmGetImage` 抓 XWayland 根窗口——在 Wayland 下只能抓到全黑桌面。
   - **正确组合**：在原生包 `/opt/wemeet` 下同时设置 **`XDG_SESSION_TYPE=wayland`**（欺骗/通知录屏模块启用 PipeWire Portal）与 **`QT_QPA_PLATFORM=xcb`**（让 Qt5 窗口稳定跑在 XWayland 上），并通过 `LD_LIBRARY_PATH` 让系统自带的 `libwayland-client.so.0` 优先于 `/opt/wemeet/lib` 中的陈旧副本。

2. **为什么在新发行版上更推荐 Flatpak 版 (`com.tencent.wemeet`)？**
   - Flatpak 版运行在稳定的 Freedesktop Runtime 内，彻底隔离了宿主系统滚动升级（如 Fedora 45 / Arch 新版 glibc、OpenSSL、Mesa）带来的动态库 ABI 断裂；
   - 只需通过 `flatpak override` 明确授予 `--socket=wayland`、`--filesystem=xdg-run/pipewire-0`、`--talk-name=org.freedesktop.portal.Desktop` 以及常用的 `--filesystem=xdg-download` / `xdg-documents`，即可获得开箱即用的稳定屏幕共享与文件收发体验。
   - *注*：`com.tencent.wemeet` 采用 Flatpak `extra-data` 机制在安装时直接从腾讯官方 CDN (`updatecdn.meeting.qq.com`) 拉取本体压缩包。若处于移动热点或弱网环境，建议在终端执行 `flatpak install flathub com.tencent.wemeet` 以便观察实时进度，避免图形化软件中心（如 KDE Discover）在后台反复重试跑满流量。

---

## 2. XDG Desktop Portal `PermissionStore`「静默拒绝黑洞」剖析（Flameshot 无法截图根因）

在 Wayland 桌面上排查 Flameshot (`14.0+`) 报错 `Unable to capture screen` 时，常规日志往往没有任何有效报错信息。通过挂载会话总线监听 `dbus-monitor --session` 抓包，可以完整还原这条隐藏的拒绝链路：

```mermaid
sequenceDiagram
    participant App as Flameshot (非沙盒原生进程, app_id="")
    participant Portal as xdg-desktop-portal
    participant Store as org.freedesktop.impl.portal.PermissionStore
    participant Backend as xdg-desktop-portal-kde / -gnome

    App->>Portal: org.freedesktop.portal.Screenshot.Screenshot()
    Portal->>Store: Lookup(table="screenshot", id="screenshot")
    Store-->>Portal: 返回 {'': ['no']} (之前某次误点取消被永久写入!)
    Note over Portal: 发现 app_id="" 已被显式标记为 'no'，不调用 Backend 弹窗，直接返回 response=2!
    Portal-->>App: Response(code=2, results={})
    App->>App: 报错 "Unable to capture screen"
```

### 根因细节
1. 当通过 RPM / Pacman / APT 直接安装的原生截图软件（如 `flameshot`）请求 `org.freedesktop.portal.Screenshot` 时，由于进程不在 Flatpak/Snap 沙盒内，Portal 识别到的调用方 `app_id` 是**空字符串 `""`**。
2. 第一次调用时，KDE / GNOME 会弹出一个「允许应用截取屏幕吗？」的授权框。如果用户当时随手按了 `Esc` 或点了「取消/拒绝」，`xdg-desktop-portal` 会调用 `org.freedesktop.impl.portal.PermissionStore.SetPermission`，在 `screenshot` 表的 `""` 键下永久写入 `['no']`！
3. 最要命的是：**系统设置界面里几乎找不到针对空 `app_id ("")` 的权限开关**，导致此后所有非沙盒截图工具每次调用都会在 `Portal -> PermissionStore` 这一步被毫秒级静默拦截，连授权弹窗都再也不会出现。

### 修复命令原理
直接将 `PermissionStore` 中 `screenshot` 表下 `""` 的值覆写为 `yes` 即可秒级恢复，无需清空用户配置：

```bash
flatpak permission-set screenshot screenshot "" yes
```
（在未安装 `flatpak` 的机器上，本项目的 `install.sh` 会自动回退使用 `gdbus call` 直接调用 `org.freedesktop.impl.portal.PermissionStore.SetPermission` 完成同等修复。）
