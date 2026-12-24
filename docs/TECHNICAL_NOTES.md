# 如何判断共享在哪一步失败

1. `wemeet-doctor.sh` 先检查当前会话和客户端，再读取 ScreenCast 的 AvailableSourceTypes。Flatpak 版本还会在沙箱内重复检查。monitors 和 windows 分别表示整屏和窗口，1 表示桌面提供该选项。两者皆为 0 时停止安装。
2. 启动器为 Wayland 会话设置 `QT_QPA_PLATFORM=xcb` 和 `WEMEET_XWAYLAND=1`，让客户端使用自己的共享模块。若能打开客户端却没有系统选择器，检查用户会话中的 portal 服务和桌面后端。可以用 `journalctl --user -b -u xdg-desktop-portal.service` 查看日志。
3. 选择器出现后还要检查视频。在接收端确认四边可见、动态内容持续更新、停止后可以重新发起。授权截图、开放文档目录均不能替代 ScreenCast 流验证。

运行 `bash tests/install.sh` 可在无客户端时测试两种启动器、无可用源、重复安装以及保留原有文件。Fedora KDE 上另测试过 Flatpak 3.26.10.401 启动及模块加载，并在相同沙箱内用独立探针分别读取整屏和窗口各 24 帧。探针只验证沙箱中的视频通路，未验证会议编码器和接收端。原生包只做了模拟安装测试。
