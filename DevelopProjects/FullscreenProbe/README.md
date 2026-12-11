# FullscreenProbe

全屏切换探针，用于验证多显示器下的单屏全屏。

自动序列：

```text
3s   borderless
7s   none
10s  exclusive
14s  none
18s  退出
```

窗口需要由外部测试脚本先移到目标显示器；探针只记录 `get_output_size()`、`get_display_bounds()`、`get_window_size()` 和每帧的 `get_fullscreen()`。

运行时查看 `engine.log` 中的 `fullscreen_probe` 行：

```text
init mode=none output=1920x1080 ...
request_borderless (current=none)
mode_changed mode=borderless output=2560x1600 ...
request_none (current=borderless)
mode_changed mode=none output=938x484 ...
request_exclusive (current=none)
mode_changed mode=exclusive output=2560x1600 ...
```

验收点：

- borderless / exclusive 的输出尺寸等于目标显示器边界；
- 退出全屏后恢复窗口尺寸与位置；
- 不跨显示器；
- 窗口位置由测试脚本控制，不写进 Project。
