# 腾讯会议 Wayland 共享检查与启动器

检查桌面的 ScreenCast 能力，使用腾讯会议自带的共享模块。支持原生包和 Flatpak 的 `com.tencent.wemeet`。安装器不修改 Flatpak 目录权限、全局截图授权或系统菜单文件。

## 使用

在已登录的 Wayland 图形会话中运行。需要 Xwayland、PipeWire、桌面对应的 xdg-desktop-portal 后端、gdbus 和 desktop-file-utils。Fedora 上可用 `sudo dnf install glib2 desktop-file-utils` 安装检查工具。

```sh
./scripts/wemeet-doctor.sh flatpak
./install.sh flatpak
```

原生包将两处 `flatpak` 换成 `native`。省略参数时优先检查原生包。默认路径为 `/opt/wemeet/wemeetapp.sh` 和 `/usr/share/applications/wemeetapp.desktop`，可用 `WEMEET_REAL_BIN`、`WEMEET_DESKTOP` 指定。

彻底退出腾讯会议，从菜单或 `~/.local/bin/wemeet-wayland` 启动。分别共享一次屏幕和窗口，在接收端检查画面。卸载或切换包类型前运行 `./uninstall.sh`。旧脚本改过的权限需逐项检查，此版本不会重置其他人的配置。

## KDE 下的模糊界面和接收黑屏

单屏 KDE Wayland 会话中，若腾讯会议整个界面被放大后发糊，或能看到共享提示但视频区域是黑的，可以选用兼容模式。Fedora 示例

```sh
sudo dnf install python3 libkscreen xwayland-satellite xdpyinfo xrdb procps-ng
./install.sh --compat flatpak
```

重新打开客户端后，启动器按当前显示器的缩放比例交给 Qt 绘制（固定 `QT_FONT_DPI=96` 避免重复缩放），并将 GLX 与 EGL 同时切到 Mesa 软件渲染（为 Flatpak 通过 `--env=__EGL_VENDOR_LIBRARY_FILENAMES=.../50_mesa.json` 显式传入，避免 NVIDIA EGL 在 24-bit X11 视频子窗口上返回 `EGL_BAD_CONFIG (0x3005)` 导致接收共享黑屏）。若 KDE 已开启“由 X11 应用程序自行缩放”（系统 Xwayland 分辨率与物理显示器一致），会直接复用系统 Xwayland 做 1:1 像素合成，避免独立显示视口整数取整带来的发虚；否则自动启动独立的 `xwayland-satellite` 并在退出时关闭。桌面缩放、其他 X11 应用和系统的屏幕授权保持原样。软件渲染会增加 CPU 开销，需要在实际会议中核对别人共享的画面和帧率。

已有会议进程、多个活动显示器、无法识别尺寸或专用显示服务启动失败时沿用系统显示。需要强制使用独立 `xwayland-satellite` 时可运行 `WEMEET_PRIVATE_DISPLAY=1 ~/.local/bin/wemeet-wayland`；要临时切回原生启动，完全退出客户端后运行 `WEMEET_SYSTEM_DISPLAY=1 ~/.local/bin/wemeet-wayland`。运行 `./install.sh flatpak` 可撤销兼容模式，保留常规共享启动器。

[诊断说明](docs/TECHNICAL_NOTES.md)列出了已测试的范围和排查方法。
