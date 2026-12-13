# Steam API

Steam 构建是**独立构建**，不是普通构建里突然多出来的可选路径。

```text
普通构建：不链接 SDK，不需要 steam_api64.dll，不需要 Steam 客户端
Steam 构建：链接 Steamworks SDK 1.65，随包提供 steam_api64.dll
```

不在运行时动态加载 DLL，也不做“一个 exe 同时兼容 Steam / 非 Steam”的双形态。

## 构建

```cmake
-DWAG_NO_EXTERNAL_DEPS=OFF
-DWAG_STEAM=ON
-DWAG_STEAM_SDK_ROOT=<Steamworks SDK 根目录>
```

SDK 根目录需要包含：

```text
public/steam/
redistributable_bin/win64/
```

Steam 构建会把 `steam_api64.dll` 复制到 exe 同目录。

## AppID 与启动顺序

Steam 初始化必须在窗口和 OpenGL 设备创建之前：

```text
SteamAPI_RestartAppIfNecessary
→ SteamAPI_InitEx
→ 窗口
→ GL 设备
→ Lua
→ 游戏脚本
```

开发期从 Steam 外启动时，在 exe 同级放：

```text
steam_appid.txt
```

文件只写 AppID，例如：

```text
480
```

即使用 SpaceWar 做本地验证。

规则：

- `steam_appid.txt` 只用于开发；
- 发行包不携带它；
- 从 Steam 启动时由 Steam 提供 AppID；
- 初始化失败直接报错退出，不进入“半可用”状态；
- Steam 返回了错误文本就使用错误文本；没有可识别原因时报“未知错误”。

## 回调

回调泵在主循环里：

```text
平台事件
→ SteamAPI_RunCallbacks
→ C++ 事件队列
→ 帧阶段
→ Lua
```

约束：

- 主线程调用；
- 正常帧、暂停帧和最小化都保持 10Hz 下限；
- 回调不直接调用 Lua；
- 回调不直接推进游戏世界；
- Overlay 只作为一个显式暂停源。

## Lua API

### 状态与用户

```lua
wag.steam.available()       -- boolean
wag.steam.overlay_active()  -- boolean
wag.steam.user_id()         -- string / nil
wag.steam.user_name()       -- string / nil
```

### 成就

```lua
wag.steam.achievement_unlock(name)          -- boolean
wag.steam.achievement_is_unlocked(name)     -- unlocked, ok
```

`achievement_unlock` 只把成就标记为待提交；真正提交要调用：

```lua
wag.steam.stats.store()
```

### 统计

统计按类型分开：

```lua
wag.steam.stats.set_int(name, value)
wag.steam.stats.get_int(name)               -- integer / nil

wag.steam.stats.set_float(name, value)
wag.steam.stats.get_float(name)             -- number / nil

wag.steam.stats.update_avg_rate(name, count, session_length)
wag.steam.stats.store()
```

注意：

- `get_*` 返回 `nil` 表示读取失败，不表示统计值就是 `nil`；
- `store()` 返回 true 只表示提交请求被接受；
- 最终结果要看 `wag.steam.poll()` 里的 `user_stats_stored` / `achievement_stored` 事件。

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

## 后台配置

统计不是“代码里写个名字就能用”。

Steamworks App Admin 的 Stats Configuration 页面必须先配置：

```text
API Name
INT / FLOAT / AVGRATE
Set By
Increment Only
Min / Max
Default
Aggregated
```

然后发布配置。

成就同样需要在后台配置 API Name、名称、描述和图标。

未配置的名字会返回 false，或由 `StoreStats` 以 `k_EResultInvalidParam` 拒绝。

## 当前验证状态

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

## 相关

- [原语总表](原语总表.md)
- [钩子与帧信息](钩子与帧信息.md)
- [常见症状速查](../01-常见症状速查.md)
