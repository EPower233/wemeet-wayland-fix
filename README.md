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

[诊断说明](docs/TECHNICAL_NOTES.md)列出了已测试的范围和排查方法。
