# WordAdvGamelib

最小文字冒险结点层。它只负责：

- 给 `Lumi.Basic.node` 的结点加 `text`；
- 从 `choices` 自动生成图上的边；
- 逐字显示文本，速度可调。

它不负责：

- 背景；
- 按钮；
- 菜单；
- 暂停；
- 设置；
- 文件。

## 十分钟上手

```lua
local wordadv = require("Lumi.WordAdvGamelib")
local node = wordadv.node

local story = {
    start = "start",
    nodes = {
        start = node {
            id = "start",
            entry = true,
            text = "你站在门前。",
            choices = {
                { label = "推门", next = "door" },
                { label = "离开", next = "leave" },
            },
        },
        door = node {
            id = "door",
            text = "门开了。",
        },
        leave = node {
            id = "leave",
            text = "你离开了。",
        },
    },
}
```

规则只有三条：

1. `id` 必填，且是图上的唯一名字。
2. `text` 必填，就是正文。
3. `choices` 的每一项写 `label` 和 `next`；不写 `choices` 就是终点。

不需要写 `edges`。库会从 `choices` 生成它。

## 打字机

```lua
wordadv.set_speed(32)       -- 每秒 32 字；0 = 立即显示
wordadv.reveal(node.text)   -- 开始显示一段文本
wordadv.update(dt)          -- 每逻辑帧推进
wordadv.visible()           -- 当前应该画出来的文本
wordadv.is_complete()       -- 是否已显示完
wordadv.skip()              -- 立即显示全文
```

`dt` 来自 `MainFrameFunc(info)` 的 `info.dtg`。
