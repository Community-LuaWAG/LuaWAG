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

Steam 回调发生在阶段 1 **之前**。

因此：

```text
Overlay 打开
→ 回调泵
→ hold_pause(steam_overlay)
→ 阶段 1 读到 paused
→ 阶段 5 Ext 正常跑
→ 阶段 6 跑 Pause，不跑 Main
```

Overlay 关闭：

```text
回调泵
→ release_pause(steam_overlay)
→ 下一帧阶段 1 读到 normal（前提是没有其他暂停源）
```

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

### 状态与用户

```lua
wag.steam.available()
wag.steam.overlay_active()
wag.steam.user_id()
wag.steam.user_name()
```

### 成就

```lua
wag.steam.achievement_unlock(name)
wag.steam.achievement_is_unlocked(name) -- unlocked, ok
```

`achievement_unlock` 只标记待提交；真正提交要调用：

```lua
wag.steam.stats.store()
```

### 统计

```lua
wag.steam.stats.set_int(name, value)
wag.steam.stats.get_int(name) -- integer / nil

wag.steam.stats.set_float(name, value)
wag.steam.stats.get_float(name) -- number / nil

wag.steam.stats.update_avg_rate(name, count, session_length)
wag.steam.stats.store()
```

规则：

- `get_*` 返回 `nil` 表示读取失败；
- `store()` 返回 true 只表示提交请求被接受；
- 最终结果看 `poll()` 的 `user_stats_stored`；
- 未配置的 API Name 会失败；
- 超出 min/max、违反 increment-only 会被 Steam 回退。

### 事件

```lua
for _, ev in ipairs(wag.steam.poll()) do
    -- ev.kind
    -- ev.active
    -- ev.result
    -- ev.name
    -- ev.current
    -- ev.max
end
```

事件类型：

```text
overlay_changed
user_stats_received
user_stats_stored
achievement_stored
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
