# 如何判断共享在哪一步失败

1. `wemeet-doctor.sh` 先检查当前会话和客户端，再读取 ScreenCast 的 AvailableSourceTypes。Flatpak 版本还会在沙箱内重复检查。monitors 和 windows 分别表示整屏和窗口，1 表示桌面提供该选项。两者皆为 0 时停止安装。
2. 启动器为 Wayland 会话设置 `QT_QPA_PLATFORM=xcb` 和 `WEMEET_XWAYLAND=1`，让客户端使用自己的共享模块。若能打开客户端却没有系统选择器，检查用户会话中的 portal 服务和桌面后端。可以用 `journalctl --user -b -u xdg-desktop-portal.service` 查看日志。
3. 选择器出现后还要检查视频。在接收端确认四边可见、动态内容持续更新、停止后可以重新发起。授权截图、开放文档目录均不能替代 ScreenCast 流验证。

运行 `bash tests/install.sh` 可在无客户端时测试两种启动器、无可用源、重复安装以及保留原有文件。Fedora KDE 上另测试过 Flatpak 3.26.10.401 启动及模块加载，并在相同沙箱内用独立探针分别读取整屏和窗口各 24 帧。探针只验证沙箱中的视频通路，未验证会议编码器和接收端。原生包只做了模拟安装测试。

## 接收与绘制

共享选择器负责发出本机画面。接收他人共享时，如果已有共享提示但画面全黑，先确认同一场会议的其他接收端正常，再用相同共享源对比默认启动和 `--compat`。分别记录静止文字是否清楚、窗口缩放后是否恢复、动态内容能否连续更新。若两种方式均失败，还需要检查客户端版本、连接和会议内的接收统计。

兼容模式会按 KDE 报告的缩放设置 Qt（并固定 `QT_FONT_DPI=96`），同时将 GLX 与 EGL 切到 Mesa 软件渲染（Flatpak 侧需显式传入 `--env=__EGL_VENDOR_LIBRARY_FILENAMES=.../50_mesa.json`，因为 `flatpak run` 会过滤宿主环境变量中的该项；未切 EGL 时，NVIDIA 驱动下 `libxcast.so` 的 `EGLCore::create_window_surface` 会在 24-bit X11 窗口上报错 `EGL_BAD_CONFIG 0x3005` 导致接收共享黑屏）。若系统 Xwayland 已暴露完整物理分辨率（如 KDE 启用 `XwaylandClientsScale=true`），直接复用系统显示以实现 1:1 像素合成，避免 `wp_viewport` 整数逻辑尺寸取整带来的微幅拉伸；否则基于 [xwayland-satellite](https://github.com/Supreeeme/xwayland-satellite) 启动禁用 Glamor 的专用实例，将 Xft DPI 设为 96，要求独立显示器的物理尺寸与 KDE 输出一致。主桌面的 DISPLAY 和 DPI 保持不变。

在隔离的 KDE Wayland 会话中，Flatpak 登录页在 100%、125%、150% 下均能显示。125% 时客户端绘制 471×836 像素，桌面布局约 377×669。另用沙箱内的 FFmpeg 解码 60 帧合成 H.264 视频，在 GLX 子窗口逐帧绘制并读取像素。测试不经过腾讯会议的媒体服务器、内部解码器或真实会议。
