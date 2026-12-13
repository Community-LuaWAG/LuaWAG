# 更新说明

本文件记录 LuaWAG 各版本的变化、已知问题和计划修复项。  
`0.x` 版本仍处于预发布阶段，API 和行为可能变化；请以对应版本的说明为准。

---

## 0.3.0 — 2026-12-13

本版加入 Steamworks SDK 1.65 对接，并把引擎文档与官网展示内容分流。

### 新增 / 变更

#### Steam 独立构建

- 新增 `WAG_STEAM` 构建开关；
- Steam 构建链接 Steamworks SDK 1.65，并随包提供 `steam_api64.dll`；
- 非 Steam 构建不链接 SDK、不要求 DLL、不要求 Steam 客户端；
- 不做运行时动态加载 `steam_api64.dll` 的单 exe 双形态。

#### 初始化与回调

- `SteamAPI_RestartAppIfNecessary` / `SteamAPI_InitEx` 在窗口和 GL 设备创建之前执行；
- 开发期 `steam_appid.txt` 支持；发行包不携带该文件；
- 初始化失败时报告 Steam 返回的具体错误，无法识别时报告“未知错误”；
- `SteamAPI_RunCallbacks` 在主线程泵，正常帧、暂停帧和最小化都有 10Hz 下限；
- Steam 回调先进入 C++ 队列，Lua 通过 `wag.steam.poll()` 取事件，不直接回调进 Lua。

#### Overlay

- `GameOverlayActivated_t` 驱动显式 `steam_overlay` 暂停源；
- Overlay 关闭只释放该源，不误松其他暂停源；
- 不向 Lua 暴露完整暂停原因位图。

#### Lua API

新增最小 Steam API：

```text
wag.steam.available
wag.steam.overlay_active
wag.steam.user_id
wag.steam.user_name
wag.steam.achievement_unlock
wag.steam.achievement_is_unlocked
wag.steam.stats.set_int / get_int
wag.steam.stats.set_float / get_float
wag.steam.stats.update_avg_rate
wag.steam.stats.store
wag.steam.poll
```

统计支持 INT / FLOAT / AVGRATE 三种类型，并区分 `set` 与 `store`。

#### 文档

- 引擎侧保留通用文档，新增 Steam API 使用说明和原语表；
- “玩法类暂停”等玩法内容从引擎文档移出，交由官网展示；
- 官网增加更新日志、代码实例、增强库和作品展示入口。

### 兼容性

- 非 Steam 构建行为不变；
- Lua 脚本 API 的新增部分只在 Steam 构建中返回真实结果，非 Steam 构建返回 `false` / `nil`；
- `wag.steam.stat_set` 等旧扁平名字未保留别名。

### 验证状态

- Steam 构建初始化、Overlay、`steam_overlay` 暂停源和 480 已有成就已验证；
- 统计真实写入、FLOAT / AVGRATE、`StoreStats` 回调和持久化仍需配置了 stats 的 AppID 做端到端验证。

### 发行包

```text
LuaWAG-Luminosa-ver0.3.0-win64.zip
  SHA-256 F8DCB9E9FDA689E1D2719E9289ED3CFDFD7626793E3768015001F4CDBF429E78
  26,170,668 bytes

LuaWAG-Luminosa-ver0.3.0-steam-win64.zip
  SHA-256 4EE2D0F9164CBBE918C58BB2423F5AEB07A465ED901123814EEA67ABBC115E1F
  26,329,361 bytes
```

标准包不包含 `steam_api64.dll`。  
Steam 包包含运行库，但不包含 `steam_appid.txt`。

## 0.2.2 — 2026-12-11

本版集中在诊断日志的生命周期管理，不改变 Lua API 和游戏逻辑。  
发行包仍然只包含 `Begin` 和 `SeedGame`。

### 新增 / 变更

#### 诊断 JSONL 归档轮转

`debug/` 下三个追加型 JSONL 现在统一使用 64 MB 归档轮转：

```text
perf_log.jsonl   → perf_log.previous.jsonl
pool_log.jsonl   → pool_log.previous.jsonl
errors.jsonl     → errors.previous.jsonl
```

- 到 64 MB 后关闭当前文件；
- 删除旧的 `*.previous.jsonl`；
- 当前文件改名为 `*.previous.jsonl`；
- 新建当前文件继续写；
- 每类只保留一份上一份归档；
- 只有归档失败时才停写。

这解决了旧版 `perf_log.jsonl` 达到 64 MB 后永久停写、控制台性能页没有新曲线的问题。`pool_log` 和 `errors` 也采用同一规则，避免其余诊断日志无限增长。

#### 多显示器全屏验证

- 补充第二显示器 2560×1600 的单屏 borderless / exclusive 全屏验证；
- 窗口跨两块显示器交界时，全屏会落到窗口覆盖面积较大的显示器；
- 相关行为已写入全屏文档，不改变运行时 API。

#### 示例工程帧线整理

- `SeedGame` / `SeedGameV2` 的主世界推进、菜单状态机与回放推进移到 `MainFrameFunc`；
- `ExtFrameFunc` 只保留当前结点发布；
- 暂停帧不再推进世界，控制通道仍在 Main / Pause 中消费；
- 正常帧的玩法逻辑与操作手感不变。

### 兼容性

- Lua API 不变；
- 诊断字段和格式版本不变；
- 旧版控制台仍可读取当前文件；归档文件不会被旧控制台自动读取；
- 与蓝图控制台 0.1.1 配套使用时，控制台会提示存在归档日志。

### 发行包

```text
LuaWAG-Luminosa-ver0.2.2-win64.zip
├─ LuaWAG.exe
├─ SDL3.dll / lua51.dll / libiconv-2.dll
├─ LICENSE
├─ NOTICE.md
└─ Luminosa/
   ├─ WagLib/
   ├─ Lumi/
   ├─ Project/       ← Begin
   └─ SeedGame/
```

不包含 `DevelopProjects`、`Projects/SeedGameV2`、`Projects/KamishibaiProject` 等其他工程。

---

## 0.2.1 — 2026-12-05

本版集中在两件事：把错误现场记录补到可定位，以及把光照统计补到可观察。  
不改变正常游戏逻辑，新增的诊断字段均按可选字段处理。

### 新增

#### 错误现场与调用栈

`errors.jsonl` 增加可选的现场字段：

```text
code
hook
phase
source_line
user_file / user_line / user_source_line
stack
stack_truncated
```

- 在脚本 `pcall` 边界和碰撞回调处抓取 Lua 调用栈。
- 区分“实际抛错点”和“第一个 project 帧”，控制台可同时显示。
- 栈最多 24 帧、总 JSON 约 8 KB；超出时置 `stack_truncated=true`。
- 普通 L2、L3、L4 都尽量携带现场字段；旧记录没有这些字段仍可读取。

#### 光照统计

`perf_log.jsonl` 增加可选光照字段：

```text
light_lights
light_occluders
light_commits
light_fill_ratio
light_exposure
light_bands
light_cpu_ms
light_mask_ms
light_composite_ms
lights
lights_truncated
```

- `light_exposure`：当前全局曝光。
- `light_bands`：本帧声明的带数量。
- `lights`：约 1 Hz 的逐灯快照，最多 64 条；超出时 `lights_truncated=true`。
- `light_cpu_ms`：本帧所有 `light.commit` 的 CPU 总耗时。
- `light_mask_ms`：其中遮蔽图生成的 CPU 耗时。
- `light_composite_ms`：其中光图合成到场景的 CPU 耗时。
- 不导出 `light_pass_ms`；它由控制台按 `total - mask - composite` 推导，避免第二真相。

`session.json` 增加可选光照容量：

```json
"light": { "cap": 4096, "bands": 64, "fill_k": 32 }
```

#### 光照示例工程

- 新增 `DevelopProjects/LightPlatformer`，用于验证光照、遮挡和合成链路。

### 变更

- 光照填充率改为按帧累计；不再固定为 `0`，可以真实反映光图覆盖。
- 错误 `stack` 与 `user_*` 字段属于可选扩展；错误去重键仍为 `(level, where, sentence)`，不加入源码和栈。
- `perf_log` 继续逐帧写入，不为新字段新增独立日志文件。

### 修复

- 修复两盏以上灯叠加时后画的灯覆盖前灯的问题；光斑交叠处不再出现硬边。
- 修复 `light_fill_ratio` 始终为 `0`，以及 fill/count 统计位于初始化分支内的问题。
- 修复调用栈过长时的日志体积问题。
- 修复碰撞回调路径没有调用栈的问题。

### 兼容性

- 新增诊断字段均按可选处理；旧引擎记录没有这些字段时，控制台应显示“—”，不得伪造 `0`。
- `session.json.light` 是可选对象；旧控制台若把它判成“多出字段”，需要更新控制台校验器。
- 光照统计字段名以 `light_` 前缀为准；不要用 `perf.containers` 等旧名字代替。
- 本版不改变 Lua API 的调用方式。

### 明确不做（不是待办）

- 不做 light pass / composite 的 GPU 时间。
- 不做单灯阴影贴图占用、单灯剔除状态、单灯合成分摊。

### 当前版本限制

- `lights` 是低频快照，不是逐帧逐灯数据。
- 调用栈是 Lua 栈，不包含 native C 栈。

### 发行包

仍只包含：

```text
Luminosa/Project   启动画面
Luminosa/SeedGame  弹幕 ACT 示例
Luminosa/Lumi
Luminosa/WagLib
```

---

## 0.2.0 — 2026-11-25

### 新增

- **全屏模式**

  ```lua
  wag.space.set_fullscreen("none" | "borderless" | "exclusive")
  wag.space.get_fullscreen()
  ```

  - `borderless`：覆盖当前显示器完整边界的无边框全屏
  - `exclusive`：使用当前显示器原生模式的独占全屏
  - 进入全屏前保存窗口位置、客户区尺寸、边框和最大化状态；退出时恢复
  - 切换期间按住 `pause_source::fullscreen`

- **内部渲染目标**

  ```lua
  wag.space.set_render_size(w, h)
  wag.space.get_render_size()
  wag.space.get_frame_size()    -- 内部渲染目标尺寸
  wag.space.get_output_size()   -- 输出 / 后缓冲尺寸
  ```

  默认内部渲染目标为 `1920×1080`，不再自动跟随窗口或全屏输出。
  所有场景先画到内部目标，再通过 present 输出。

- **呈现控制**

  ```lua
  wag.space.set_present_mode("letterbox" | "stretch")
  wag.space.set_present_filter("nearest" | "linear")
  wag.space.get_present_mode()
  wag.space.get_present_filter()
  ```

  默认 `letterbox` + `linear`。

- **显示器信息**

  ```lua
  wag.space.get_display_bounds()
  wag.space.get_display_work_area()
  ```

- **输入映射**

  鼠标坐标按：

  ```text
  输出 → 内部渲染目标 → 逻辑坐标
  ```

  反算；全屏和 `render_size` 改变后输入位置仍对应画面。

- **快照**

  `wag.draw.capture_snapshot()` 改为在 present 之后捕获最终输出，而不是内部画布。

### 兼容性变化

- `get_frame_size()` 的语义从“输出 / 窗口像素尺寸”改为“内部渲染目标尺寸”。
  需要输出尺寸时使用新增的 `get_output_size()`。
- `get_viewport()` 返回的 viewport 矩形改为内部渲染目标坐标，不再是输出窗口坐标。
- 游戏应继续用逻辑坐标（`render`）做布局；不要用 `get_frame_size()` 当窗口尺寸。
- 自定义光照 shader 如需 `self_only` band mask，必须使用新增的 `u_band_space` 采样；
  `u_light_space` 仍是光照/遮蔽图覆盖空间。

### 修复

- 修复全屏时视口仍按输出尺寸计算导致的整体漂移。
- 修复 present 关闭 `GL_BLEND` 后未恢复，导致字体和半透明内容变成白块。
- 修复快照改为最终输出后，`load_from_snapshot` 仍按内部目标尺寸取图的问题。
- 修复全屏中最小化再恢复后退出全屏尺寸错误。
- 修复重复进入全屏时仍使用第一次保存的窗口状态。
- 修复 band mask 在自定义光照空间下错误使用 light space 采样。

### 多显示器

**多显示器未在真实硬件上实测。**

按当前实现：

- 窗口不在显示器边界上时，预期行为与单显示器一致。
- 全屏请求失败会返回 `false`，引擎记录 L2 并回退窗口模式，不会因此主动终止进程。
- 跨显示器选择、显示器热插拔、显示器移除后恢复到可见位置、混合 DPI 均未验证。
- 显示器被移除或重新排列后，保存的位置可能落在不可见区域；当前不做窗口位置夹取，也不承诺崩溃后的显示状态恢复。

因此多显示器目前是“未实测”，不是“已验证支持”。

### 已知限制

- `exclusive` 只使用当前显示器原生模式，不做显示模式枚举或选择。
- 不提供 vsync API。
- 不做整数倍缩放。
- 不承诺崩溃后持久化显示状态恢复。
- 示例项目里原先使用的上下箭头字形在字体中缺失；示例文案已改用中文“上箭头/下箭头”，字体本身未补字。

### 发行包

仍只包含：

```text
Luminosa/Project   启动画面
Luminosa/SeedGame  弹幕 ACT 示例
Luminosa/Lumi
Luminosa/WagLib
```

---

## 0.1.2 — 2026-11-25

### 文档与内部收口

- **窗口尺寸契约去 DIP 化**  
  引擎内部的窗口尺寸标识统一为 `get_window_size` / `dimensions` 等；  
  公开文档明确：窗口尺寸不是 DIP，`display_scale` 只作诊断，不参与几何换算。  
  本次只改命名与契约，不改变窗口数值行为。

- **`__gc` 与确定性**  
  公开文档新增：`__gc` 不在三条逻辑帧线（`ExtFrameFunc` / `MainFrameFunc` / `PauseFrameFunc`）的协议内；  
  用 `__gc` 改游戏状态会主动放弃确定性，帧线架构救不回来。

### 已知限制

- **`__gc` 抛出的错误不会产生 L1**  
  LuaJIT 不会把 finalizer 错误抛回 `lua_cpcall`，而是打印或吞掉；  
  0.1.1 已确认该行为，0.1.2 及以后不再承诺 `__gc` 错误的 L1 回执。  
  业务收尾应放在 `on_game_exit`；不要把 `__gc` 当游戏生命周期。

- **没有真正的 DPI-aware UI**  
  当前窗口尺寸与绘制表面像素相等，是因为未启用高像素密度；  
  150% 缩放下不会自动乘 1.5。窗口尺寸不是 DIP。

- **自定义光照空间下的 band mask 限制**  
  仍与 0.1.1 相同；band mask 按 render 空间生成，未映射到 light space。

### 发行包

仍只包含：

```text
Luminosa/Project   启动画面
Luminosa/SeedGame  弹幕 ACT 示例
Luminosa/Lumi
Luminosa/WagLib
```


---

## 0.1.1 — 2026-11-24

### 修复

- **进程退出时的 Lua 生命周期顺序**  
  关闭序列现在在 `on_game_exit` 之后、字体 / 音频 / SDL / 日志关闭之前调用 `script().destroy()`。  
  这样 `lua_close` 触发的 `__gc` 仍能访问仍然存在的引擎资源；`~engine` 保留幂等兜底。

- **光照链路固定 1920×1080 设计空间**  
  新增独立的光照空间：

  ```lua
  wag.light.set_space { l = -960, b = -540, w = 1920, h = 1080 }
  wag.light.get_space()
  ```

  未显式设置时，首次使用取启动后的 render；显式设置后以作者设置为准。  
  遮挡图顶点映射已改用当前 light space，不再固定按 `p / 960`、`p / 540`。

- **Release 构建的未使用变量警告**  
  `renderer.cpp` 中 `slack` 只由 `assert` 使用；`NDEBUG` 下变量与断言一起消失，Release 构建不再产生未使用变量警告。

- **公开的临时探针入口**  
  已移除公开的 `wag.draw.set_probe_shaders`。  
  `WAG_RT_SELFTEST`、`WAG_INSTANCE_SELFTEST` 等内部自检环境变量保留，用于引擎内部验收。

### 变更与兼容性

- 自定义 `light.vs` / `light.fs` 需要接收新的 `u_light_space`（`l, b, w, h`）。  
  旧 shader 仍能加载，但会继续使用自己的固定空间常量；要支持自定义 light space，必须同步更新。
- 光图 / 遮蔽图 / 带掩码的分辨率仍固定为 `960×540`；改变的是它们覆盖的世界矩形。

### 已知限制

- **自定义光照空间下的 `self_only` 带掩码**  
  `wag.light.set_space` 已经支持独立光照空间；但 band mask 仍按 render 空间生成。  
  如果项目同时使用 `self_only` 带，必须保持 light space 与 render 相同；否则带掩码会与光照采样空间不一致。  
  解除这条限制需要把 band mask 也映射到 light space，计划留给后续版本。

- **`__gc` 抛出的错误没有 L1 回执**  
  `__gc` 正常执行时仍能写日志；但如果 `__gc` 自身抛错，LuaJIT 会吞掉错误，当前不会产生 L1。  
  0.1.2 已复核：公开 LuaJIT API 无法捕获该错误；不再把“受保护 finalizer 批处理”列为后续修复。  
  业务收尾仍应放在 `on_game_exit`，不要依赖 `__gc` 的错误回执。

### 计划在 0.2.0 处理

- `end_frame` 的全屏回画 / 运行效果；
- 渲染目标绑定的完整实现；
- 引用容器数诊断；
- 其它尚未落地的渲染维度；
- 更完整的跨平台支持；
- 自定义光照空间下的 band mask 映射。

---

## 0.1.0 — 2026-11-23

### 概述

- 基于 C++20、SDL3、OpenGL 3.3 与 LuaJIT 的轻量游戏引擎；
- 固定运行时层：`WagLib`、`Lumi`、`Nosa`、`Project`；
- 游戏逻辑由 Lua 编写；C++ 侧保留窗口、输入、音频、渲染、脚本边界与帧结构；
- `Projects/` 提供 `Begin` 启动画面与 `SeedGame` 示例卡带；
- Windows 优先，当前实际验证平台为 Windows 11 x86_64。

### 已知问题

- **非默认 render 尺寸下的光照**  
  光照的灯、遮挡图和带掩码按固定 `1920×1080` 设计空间工作；默认尺寸正常，自定义 render 尺寸暂不保证。

- **退出阶段的 Lua finalizer**  
  当前仓库的示例脚本没有使用 `__gc`；带 userdata finalizer 的工程在退出阶段可能访问已经关闭的引擎资源。  
  规避方式：把需要可靠执行的收尾逻辑放在 `on_game_exit`，不要在 `__gc` 中依赖引擎服务。

- **部分渲染入口尚未实现**  
  渲染目标绑定、`end_frame` 全屏效果、引用容器数诊断等入口仍处于未完成状态。  
  不要把“调用没有报错”当作“功能已经生效”；依赖这些功能前请先确认当前实现。

- **平台限制**  
  当前只验证 Windows；非 Windows 的路径、窗口与平台层行为不承诺可用。

- **预发布 API**  
  `0.1.x` 的 Lua API、模块路径和目录约定仍可能调整；升级前请先看对应版本的更新说明。

### 建议

- 需要保存进度时，在 `on_game_exit` 中完成；
- 需要自定义世界范围时，暂时避免依赖光照链路；
- 使用 `Projects/` 中的示例卡带时，按 `Projects/README.md` 的说明切换；
- 遇到问题时附上 `engine.full.log`、是否有 `__gc`、render 尺寸和是否使用光照。
