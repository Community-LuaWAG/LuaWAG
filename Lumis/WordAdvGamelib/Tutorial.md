# WordAdvGamelib 使用与魔改

这份文档是给已经打开 `WordAdvGamelib/` 的人看的。  
它只讲这个库本身：每个文件干什么、怎么在代码里“玩”它、怎么改它。

先把它当成一组零件：

```text
README.md   对外说明
init.lua    库本体的全部实现
Tutorial.md 这份文档
```

---

## 1. 这个库到底管什么

它管两件事：

```text
1. 给普通 node 加上 text / choices 两个字段
2. 维护一段“逐字显示”的文本状态
```

它不画背景，不画按钮，不做菜单，也不碰文件。

这些事交给项目层。完整例子在仓库根的 `Projects/WordAdvSeedGame/`。

---

## 2. 先把一个故事写出来

最小结构：

```lua
local wordadv = require("Lumi.WordAdvGamelib")
local node = wordadv.node

local story = {
    start = "start",
    nodes = {
        start = node {
            id = "start",
            text = "你站在门前。",
            choices = {
                { label = "推门", next = "door" },
                { label = "离开", next = "leave" },
            },
        },

        door = node {
            id = "door",
            text = "门开了。里面没有灯。",
            choices = {
                { label = "走进去", next = "inside" },
                { label = "退回去", next = "leave" },
            },
        },

        inside = node {
            id = "inside",
            text = "你听见自己的脚步。",
        },

        leave = node {
            id = "leave",
            text = "你转身走进雨里。",
        },
    },
}
```

这里能写的字段只有几个：

| 字段 | 用途 |
|---|---|
| `id` | 结点在图上的名字，必须有 |
| `text` | 正文，必须是非空字符串 |
| `choices` | 分支数组，每项写 `label` 和 `next` |
| `entry` | 可选，入口标记 |
| `terminal` | 可选；不写 `choices` 时库会自动补上 |
| `kind` | 可选，给检查器分类用 |

`edges` 不要自己写。库会根据 `choices[].next` 生成它。

---

## 3. 打字机怎么“玩”

库把文本状态放在一个共享对象里。你只调用几个函数：

```lua
wordadv.set_speed(32)       -- 每秒 32 个字；0 表示立刻显示
wordadv.reveal(node.text)   -- 开始显示一段文本
wordadv.update(dt)          -- 每个逻辑帧推进一次
wordadv.visible()           -- 当前应该画出来的部分
wordadv.is_complete()       -- 是否已经显示完
wordadv.skip()              -- 立即显示全文
```

一个最小的阅读循环长这样：

```lua
local current = story.nodes[story.start]
wordadv.reveal(current.text)

function MainFrameFunc(info)
    wordadv.update(info.dtg)

    if wordadv.is_complete() then
        -- 这里可以让玩家选 current.choices
    end
end

function MainRenderFunc()
    -- 具体用哪个字体、画在什么位置，由项目层决定。
    font.draw("body", wordadv.visible(), 0.0, 250.0, {
        align = "left",
    })
end
```

`dt` 用逻辑帧的秒数。对 `MainFrameFunc(info)` 来说就是：

```lua
info.dtg
```

`set_speed(0)` 适合调试：文本会立刻全部出现。

---

## 4. 在代码里切换结点

库不替你保存“当前在哪个结点”。这个状态留在项目层，通常一张表就够了：

```lua
local current = story.nodes[story.start]

local function goto_node(id)
    local n = story.nodes[id]
    if n == nil then
        return
    end
    current = n
    wordadv.reveal(n.text)
end
```

选分支时：

```lua
local function choose(index)
    local c = current.choices[index]
    if c ~= nil then
        goto_node(c.next)
    end
end
```

终点结点没有 `choices`。正文显示完后，项目层给一个返回按钮或结束画面即可。

---

## 5. `init.lua` 里的几个区域

`init.lua` 是按职责分段写的，改的时候按段找：

```text
UTF-8 工具
  按字符处理文本，避免把一个汉字切成两半

reveal 状态
  full / visible / shown / total / acc / cps / done

set_speed / reveal / update / skip
  “显示到哪”这一层

node
  给 node 表补 text / choices，并生成 edges
```

想知道某个行为在哪里发生，从这里翻：

| 想改什么 | 看哪里 |
|---|---|
| 默认速度 | `DEFAULT_CPS` |
| 打字机推进规则 | `update` |
| 缺字/空文本处理 | `node` |
| 分支到边的生成 | `node` 里的 `edges` 段 |
| UTF-8 切分 | 文件顶部的 `char_len_at` |

---

## 6. 改故事时最常用的几种魔改

### 加一个结点

在 `story.nodes` 里加一项：

```lua
new_node = node {
    id = "new_node",
    text = "这里是一段新的正文。",
},
```

然后让某个 `choices` 的 `next` 指向它。

### 加一个分支

```lua
choices = {
    { label = "往左", next = "left" },
    { label = "往右", next = "right" },
},
```

`label` 是按钮上显示的文字。换文案只改这里。

### 做终点

不写 `choices`：

```lua
ending = node {
    id = "ending",
    text = "故事停在这里。",
},
```

库会把它标成终点。

### 调打字速度

运行时：

```lua
wordadv.set_speed(60)
```

改默认值：

```lua
local DEFAULT_CPS = 60
```

### 换字体和排版

库不处理字体。字体加载、字号、换行、对齐都在项目层：

```lua
font.load("body", "SourceHanSansSC-Regular.otf", 32)
font.draw("body", wordadv.visible(), x, baseline, {
    align = "left",
})
```

### 换 UI 外观

库没有按钮颜色、背景色、窗口尺寸。  
这些属于 `Projects/WordAdvSeedGame/`，或者你自己的项目层。

---

## 7. 边界

这个库负责：

```text
结点数据
分支关系
打字机状态
```

它不负责：

```text
背景和按钮
窗口尺寸
字体加载
设置菜单
暂停菜单
```

### 这些没做，但项目层可以自己接

```text
音乐播放
背景图
自动播放文字
```

它们都是项目层的事情。  
音乐可以接 `WagLib.audio`，背景图可以用图片/绘制层铺在文字后面，自动播放可以用项目自己的计时器推进。  
这些功能加进来，WordAdv 的结点结构和打字机不用改。

### 这些绝对不做，也不建议塞进 WordAdv

```text
剧情存档 / 读档
历史记录 / backlog
章节选择
语音
立绘系统
```

这些会把 WordAdv 推成 TextAdv。  
TextAdv 是另一个增强库的方向，适合单独设计数据结构、UI 和存档格式。  
当前这份教程不建议把存档、历史、章节、语音、立绘塞进 WordAdv 或 WordAdvSeedGame。

WordAdv 保持小而清楚：结点、分支、打字机。  
需要更多东西时，新建 TextAdv，不要把 WordAdv 拖成半个引擎。

---

## 8. 一句话上手

```text
先写 story.nodes
→ 用 wordadv.node 登记结点
→ reveal 一段 text
→ 每帧 update
→ 把 visible 画出来
→ choices 决定下一个结点
```

先把一条单线故事跑通，再补分支，再补 UI。  
WordAdvSeedGame 就是把这条线接到菜单、阅读页和设置页上的完整例子。
