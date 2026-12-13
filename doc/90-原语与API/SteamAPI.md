# Steam API

Steam 构建是**独立构建**，不是普通构建里多出来的可选路径。

```text
普通构建：不链接 SDK，不需要 steam_api64.dll，不需要 Steam 客户端
Steam 构建：链接 Steamworks SDK 1.65，随包提供 steam_api64.dll
```

不在运行时动态加载 DLL，也不做“一个 exe 同时兼容 Steam / 非 Steam”的双形态。

---

## 一、V 社要求的前置条件

以下不是 LuaWAG 自己加的限制，是 Steamworks 的启动条件。

### 1. SDK 与 AppID

- 需要 Steamworks SDK；
- 需要有效的 AppID；
- 开发期从 Steam 外启动时，需要 `steam_appid.txt`；
- `steam_appid.txt` 只写 AppID，不能带发行包；
- AppID 必须是当前登录账号有权限使用的 App。

### 2. 初始化顺序

`SteamAPI_Init` 必须在访问任何 Steam 接口之前成功。

Steam Overlay 还要求：

```text
SteamAPI_Init 必须早于 OpenGL / D3D 设备创建
```

否则 Overlay 挂不上设备创建。

LuaWAG 的顺序是：

```text
SteamAPI_RestartAppIfNecessary
→ SteamAPI_InitEx
→ 窗口
→ GL 设备
→ Lua
→ 游戏脚本
```

### 3. 回调

`SteamAPI_RunCallbacks` 需要持续调用，官方建议 >10Hz。  
回调在调用它的线程上执行；LuaWAG 固定主线程泵。

### 4. 统计配置

统计不是代码里写名字就能用。  
Steamworks 后台必须先配置并发布：

```text
API Name
INT / FLOAT / AVGRATE
Set By
Increment Only
Min / Max
Default
Aggregated
```

成就是另一套配置：API Name、名称、描述、图标。

### 5. 关闭

`SteamAPI_Shutdown` 在进程关闭时调用。  
它不保证解除 Overlay 挂接，所以不要把它当成“关 Overlay”的 API。

---

## 二、LuaWAG 提供了什么

| 能力 | 实现 |
|---|---|
| 独立 Steam 构建 | `WAG_STEAM` |
| SDK 查找 | `WAG_STEAM_SDK_ROOT` |
| 运行库部署 | 复制 `steam_api64.dll` 到 exe 同目录 |
| 初始化/关闭 | `SteamAPI_InitEx` / `SteamAPI_Shutdown` |
| 启动失败 | 具体错误或“未知错误”后退出 |
| 回调泵 | 主线程，10Hz 下限 |
| Overlay | `steam_overlay` 暂停源 |
| 事件边界 | C++ 队列，Lua `poll()` |
| 用户信息 | `user_id` / `user_name` |
| 成就 | `achievement_unlock` / `achievement_is_unlocked` |
| 统计 | INT / FLOAT / AVGRATE |
| 提交 | `stats.store()` |

非 Steam 构建也注册 `wag.steam` 表，但：

```text
available() = false
user_id() = nil
stats.set_int(...) = false
stats.get_int(...) = nil
poll() = 空表
```

---

## 三、构建

Steam 构建需要真实窗口/GL，因此要求外部依赖开启。

```cmake
-DWAG_NO_EXTERNAL_DEPS=OFF
-DWAG_STEAM=ON
-DWAG_STEAM_SDK_ROOT=<Steamworks SDK 根目录>
```

SDK 根目录需要包含：

```text
public/steam/steam_api.h
redistributable_bin/win64/steam_api64.lib
redistributable_bin/win64/steam_api64.dll
```

Windows + MinGW 示例：

```powershell
$env:PATH = 'C:\msys64\ucrt64\bin;' + $env:PATH

cmake -S . -B build/steam `
  -G Ninja `
  -DCMAKE_BUILD_TYPE=Release `
  -DCMAKE_C_COMPILER=C:/msys64/ucrt64/bin/gcc.exe `
  -DCMAKE_CXX_COMPILER=C:/msys64/ucrt64/bin/g++.exe `
  -DCMAKE_MAKE_PROGRAM=C:/msys64/ucrt64/bin/ninja.exe `
  -DCMAKE_EXE_LINKER_FLAGS="-static -static-libgcc -static-libstdc++" `
  -DWAG_NO_EXTERNAL_DEPS=OFF `
  -DWAG_STEAM=ON `
  -DWAG_STEAM_SDK_ROOT="C:/path/to/SteamworksSDK-1.65-official"

cmake --build build/steam --target LuaWAG -j 4
```

生成目录会带上版本号：

```text
build/steam/bin/LuaWAG-Luminosa-ver0.3.0/
```

确认：

```text
LuaWAG.exe
steam_api64.dll
SDL3.dll
lua51.dll
```

### 开发期 AppID

在 exe 同级、或运行时当前目录放：

```text
steam_appid.txt
```

内容：

```text
480
```

仅用于开发验证。发行包不携带。

### 非 Steam 构建

```cmake
-DWAG_STEAM=OFF
```

不查找 SDK，不链接 `steam_api64.lib`，不复制 DLL，`wag.steam` 全部不可用。

---

## 四、回调泵与 13 个钩子、12 个阶段的关系

先分清三个东西：

```text
13 个 Lua 钩子
12 个帧管线阶段
Steam 回调泵
```

它们不是同一层。

### Steam 回调泵不在 13 个钩子里

13 个钩子是：

```text
on_game_init / on_game_exit
on_frame_ext / on_frame_main / on_frame_pause
on_render_begin / on_render_main / on_render_pause / on_render_ext / on_render_end
on_event
on_focus_gain / on_focus_lose
```

Steam 没有新增第 14 个钩子。

回调泵的位置是主循环：

```text
wait_until_next_due(100ms)
→ SteamAPI_RunCallbacks
→ 处理 overlay_active，按住/松开 steam_overlay
→ 如果本帧 due，才 run_one_frame
```

`RunCallbacks` 每 100ms 至少醒一次，即使目标帧率低于 10Hz，也不提前推进世界帧。

注意：`wait_until_next_due` **不是纯 sleep**。拖拽期间，SDL 事件观察者会走：

```text
wait_events_or_timeout
→ SDL event watch（engine.cpp::expose_watch）
→ engine::tick_frame
→ drag_tick
→ run_one_frame
```

这条“拖拽补跑帧”发生在**外层 Steam 回调泵之前**。  
所以不能把“Steam 回调总在阶段 1 之前”当成对所有 `run_one_frame` 都成立的不变量。

### 和 12 个阶段的关系

`run_one_frame` 的阶段顺序是：

```text
1  帧形态 / 帧号 / 几何 / 休眠判定
2  帧率控制
3  事件消费
4  输入采样
5  Ext 逻辑
6  Main 或 Pause 逻辑
7  render begin
8  render main / pause
9  render ext / end
10 帧快照（休眠帧跳过）
11 应用待生效状态
12 present
```

对**普通主循环帧**，Steam 回调发生在阶段 1 **之前**。

因此普通帧的 Overlay 打开路径是：

```text
Overlay 打开
→ 回调泵
→ hold_pause(steam_overlay)
→ 阶段 1 读到 paused
→ 阶段 5 Ext 正常跑
→ 阶段 6 跑 Pause，不跑 Main
```

这里阶段 5/6 的结论仍然成立：  
`stage_ext_logic` 无条件跑；`stage_main_logic` 按阶段 1 定格的 `fs.mode` 二选一。

Overlay 关闭：

```text
回调泵
→ release_pause(steam_overlay)
→ 下一帧阶段 1 读到 normal（前提是没有其他暂停源）
```

### 拖拽补跑帧的例外

拖拽中，`wait_until_next_due` 可能先跑一整帧，然后才返回外层主循环：

```text
wait_until_next_due
  └─ wait_events_or_timeout
       └─ SDL event watch（expose_watch）
            └─ tick_frame → drag_tick → run_one_frame   ← 这里已经是阶段 1
→ SteamAPI_RunCallbacks
→ 处理 overlay_active
→ 外层主循环再决定要不要 run_one_frame
```

因此拖拽补跑帧：

```text
可能读到上一次 pump 的 overlay_active
刚到达的 Steam 事件要等这次 wait 返回后才处理
```

结论：

```text
Steam 回调在“普通主循环帧”之前
不等于
Steam 回调在“所有 stage 1”之前
```

这是当前实现的时序边界，不是 12 阶段重排，也不是 Steam 回调进了 Lua。

### 和 Lua 钩子的关系

Lua 不会在 Steam 回调里被调用。

Steam 事件先进入 C++ 队列。  
Lua 要在自己的钩子里主动取：

```lua
function ExtFrameFunc(info)
    for _, ev in ipairs(wag.steam.poll()) do
        -- overlay_changed / user_stats_stored / ...
    end
end
```

所以：

```text
Steam 回调 → C++ 队列 → Lua 在帧阶段里 poll
```

而不是：

```text
Steam 回调 → 直接调 Lua
```

### 生命周期

```text
SteamAPI_Init
→ boot_sequence
→ on_game_init
→ 帧循环
→ on_game_exit
→ shutdown_sequence
→ SteamAPI_Shutdown
→ 退出
```

因此 `on_game_init` 里已经可以读 `wag.steam.available()`。

---

## 五、Lua API

所有 Steam Lua API 都只能在主线程调用。  
它们都挂在：

```text
wag.steam
wag.steam.stats
```

`stats` 是 `wag.steam` 下的子表，不是另一套全局 API。

### 函数总表

| API | 作用 | 返回 |
|---|---|---|
| `available()` | Steam 是否初始化成功 | boolean |
| `overlay_active()` | Overlay 当前是否打开 | boolean |
| `user_id()` | 当前用户 SteamID64 | string / nil |
| `user_name()` | 当前用户昵称 | string / nil |
| `achievement_unlock(name)` | 标记成就待提交 | boolean |
| `achievement_is_unlocked(name)` | 读取成就状态 | `unlocked, ok` |
| `stats.set_int(name, value)` | 写 INT 统计 | boolean |
| `stats.get_int(name)` | 读 INT 统计 | integer / nil |
| `stats.set_float(name, value)` | 写 FLOAT 统计 | boolean |
| `stats.get_float(name)` | 读 FLOAT 统计 | number / nil |
| `stats.update_avg_rate(name, count, length)` | 更新 AVGRATE | boolean |
| `stats.store()` | 提交待写入的统计/成就 | boolean |
| `poll()` | 取 Steam 回调事件 | event[] |

---

### `wag.steam.available()`

```lua
local ok = wag.steam.available()
```

判断 Steam 是否已经初始化成功。

```text
true  = SteamAPI_InitEx 成功
false = 非 Steam 构建，或初始化失败
```

它不发起初始化，也不重试。  
`on_game_init` 里就可以读；Steam 初始化早于 Lua。

---

### `wag.steam.overlay_active()`

```lua
local active = wag.steam.overlay_active()
```

返回最近一次 `GameOverlayActivated_t` 的 Overlay 状态。

```text
true  = Overlay 打开
false = Overlay 关闭或从未收到事件
```

它不是“打开 Overlay”的命令，也不能用来主动关闭 Overlay。  
Overlay 打开时引擎会按住 `steam_overlay` 暂停源；这个函数只供 Lua 读取状态。

---

### `wag.steam.user_id()`

```lua
local id = wag.steam.user_id()
```

返回当前用户的 **SteamID64 十进制字符串**。

```text
"7656119..."  = 已登录
nil           = 未初始化或读取失败
```

不是 Lua number。  
SteamID64 超过 Lua number 的安全整数范围，必须按字符串处理。

---

### `wag.steam.user_name()`

```lua
local name = wag.steam.user_name()
```

返回当前用户的 Steam 昵称（persona name）。

```text
"PlayerName" = 成功
nil          = 未初始化或读取失败
```

昵称不是唯一 ID，不能拿它当账号标识。  
需要唯一标识时用 `user_id()`。

---

### `wag.steam.achievement_unlock(name)`

```lua
local accepted = wag.steam.achievement_unlock("ACH_WIN_ONE_GAME")
```

把成就标记为“本地待提交”。

```text
true  = SetAchievement 接受了这个调用
false = 未初始化、名字为空，或成就未配置/调用失败
```

重要：

```text
它不会立刻写入 Steam 后端
它不会立刻弹成就
```

必须再调用：

```lua
wag.steam.stats.store()
```

才会提交。提交结果通过 `poll()` 的 `achievement_stored` 事件返回。

`name` 必须是 Steamworks 后台配置的 API Name，不是显示名称。

---

### `wag.steam.achievement_is_unlocked(name)`

```lua
local unlocked, ok = wag.steam.achievement_is_unlocked("ACH_WIN_ONE_GAME")
```

返回两个值：

```text
unlocked = 成就是否已解锁
ok       = 这次读取是否成功
```

四种结果：

```text
true,  true  已解锁，读取成功
false, true  未解锁，读取成功
false, false 读取失败（未初始化 / 名字为空 / API 名不存在）
```

不要只判断第一个返回值；`false` 可能是“未解锁”，也可能是“读不到”。

---

### `wag.steam.stats.set_int(name, value)`

```lua
local ok = wag.steam.stats.set_int("NumGames", 1)
```

写一个 **INT（32 位有符号整数）** 统计。

```text
true  = Steam 接受了本次 SetStat
false = 未初始化、名字为空、类型不匹配或调用失败
```

约束：

- `value` 必须是 Lua integer；
- 必须落在 int32 范围内；
- 超出后台 min/max、违反 increment-only 可能被 Steam 回退；
- `true` 只代表内存里的待提交状态被接受，**不代表已保存**。

保存要调用 `stats.store()`。

---

### `wag.steam.stats.get_int(name)`

```lua
local value = wag.steam.stats.get_int("NumGames")
```

读 INT 统计。

```text
integer = 读取成功（0 也是合法值）
nil     = 读取失败
```

`nil` 不是 0。  
没配置、名字错、stats 未就绪都会返回 `nil`。

---

### `wag.steam.stats.set_float(name, value)`

```lua
local ok = wag.steam.stats.set_float("FeetTraveled", 12.5)
```

写一个 **FLOAT** 统计。

规则与 `set_int` 相同，但值必须是有限数：

```text
NaN / +Inf / -Inf 会被 Lua 侧拒绝
```

它同样只是写内存待提交状态，不自动保存。

---

### `wag.steam.stats.get_float(name)`

```lua
local value = wag.steam.stats.get_float("FeetTraveled")
```

读 FLOAT 统计。

```text
number = 读取成功
nil    = 读取失败
```

`0.0` 是合法值，不等于 `nil`。

---

### `wag.steam.stats.update_avg_rate(name, count, session_length)`

```lua
local ok = wag.steam.stats.update_avg_rate("AvgPointsPerHour", 77, 0.225)
```

更新 **AVGRATE** 统计。

参数：

```text
name           后台配置的 AVGRATE API Name
count          本次会话的计数（如得分）
session_length 本次会话时长，单位必须与后台 Window 一致
```

例如后台 `Window = 20.0` 的单位是小时，那么：

```text
session_length 也要用小时
77 / 0.225 = 342.2 points/hour
```

结果由 Steam 按滑动窗口计算。

它同样只更新内存待提交值，保存要 `stats.store()`。

---

### `wag.steam.stats.store()`

```lua
local accepted = wag.steam.stats.store()
```

提交所有待写入的统计和成就。

```text
true  = StoreStats 请求被接受
false = 未初始化，或请求未被接受
```

重要：

```text
true ≠ 已经保存成功
```

它只是“提交请求被接受”。真正结果看 `poll()`：

```lua
for _, ev in ipairs(wag.steam.poll()) do
    if ev.kind == "user_stats_stored" then
        -- ev.result == 1 表示 k_EResultOK
    elseif ev.kind == "achievement_stored" then
        -- 成就已存储，可能触发 Steam 弹窗
    end
end
```

如果结果不是 OK，可能是：

```text
API Name 未配置
类型不匹配
超出 min/max
违反 increment-only
网络/客户端问题
```

---

### `wag.steam.poll()`

```lua
local events = wag.steam.poll()
```

取走 C++ 回调队列里的所有事件，返回数组。  
每次调用都会清空队列；不要在多处同时消费。

事件：

| `kind` | 额外字段 | 含义 |
|---|---|---|
| `overlay_changed` | `active` | Overlay 开关 |
| `user_stats_received` | `result` | stats 读取回调 |
| `user_stats_stored` | `result` | stats 提交回调 |
| `achievement_stored` | `name`, `current`, `max` | 成就存储/进度 |

`result` 是 Steam 的 `EResult` 数值，`1` 通常表示 `k_EResultOK`。

建议在：

```text
ExtFrameFunc
MainFrameFunc
PauseFrameFunc
```

里主动 poll，不要期待回调直接调用 Lua。

---

### 非 Steam 构建

同一张表仍然存在，方便脚本不用写条件分支，但：

```lua
wag.steam.available()                    -- false
wag.steam.overlay_active()               -- false
wag.steam.user_id()                      -- nil
wag.steam.achievement_unlock("x")        -- false
wag.steam.stats.set_int("x", 1)          -- false
wag.steam.stats.get_int("x")             -- nil
wag.steam.stats.store()                  -- false
wag.steam.poll()                         -- {}
```

---

## 六、失败时看什么

| 现象 | 优先检查 |
|---|---|
| 启动即退出，日志有 Steam 错误 | `steam_appid.txt`、Steam 客户端、账号权限 |
| 找不到 `steam_api64.dll` | 是否把发行库放在 exe 同目录 |
| `SteamAPI_Init` 失败 | AppID 是否有效、客户端是否登录、账号是否有该 App |
| Overlay 打不开 | 是否 `steam_appid.txt` 开发启动、Steam Overlay 是否启用 |
| 统计 set 返回 false | 后台 API Name / 类型 / 约束是否配置并发布 |
| `store` 返回 true 但没生效 | 看 `poll()` 的 `user_stats_stored.result` |
| 成就没弹 | 后台成就是否配置、是否 `store()`、是否在 Overlay 可显示 |

---

## 七、当前验证状态

已验证：

```text
Steam 构建初始化
Steam 用户信息
Overlay 打开 / 关闭
steam_overlay 暂停源
480 已有成就
```

未完成端到端验证：

```text
统计写入
FLOAT / AVGRATE
StoreStats 回调
跨启动持久化
```

这些需要配置了 stats 的 AppID；480 不能代替。

---

## 八、官方来源

- [Steamworks SDK](https://partner.steamgames.com/doc/sdk)
- [Steamworks API Overview](https://partner.steamgames.com/doc/sdk/api)
- [steam_api.h](https://partner.steamgames.com/doc/api/steam_api)
- [Steam Overlay](https://partner.steamgames.com/doc/features/overlay)
- [Stats and Achievements](https://partner.steamgames.com/doc/features/achievements)
- [Stats Guide](https://partner.steamgames.com/doc/features/achievements/stats_guide)
- [ISteamUserStats](https://partner.steamgames.com/doc/api/ISteamUserStats)

---

## 相关

- [原语总表](原语总表.md)
- [钩子与帧信息](钩子与帧信息.md)
- [帧线与状态变更权](../30-时序与时间/帧线与状态变更权.md)
- [暂停与恢复](../30-时序与时间/暂停与恢复.md)
