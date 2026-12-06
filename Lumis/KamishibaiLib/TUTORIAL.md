# KamishibaiLib 使用与魔改

这份文档写给已经打开 `Lumis/KamishibaiLib/` 的人。  
它讲这个库本身：每个文件负责什么、怎么接进项目、怎么改。

先看目录：

```text
init.lua       播放核心：scene / beat / 层 / 生命周期
layers.lua     固定层级常量
anim.lua       竖直浮动与左右摇晃
typewriter.lua UTF-8 打字机
portrait.lua   立绘绘制、旋转、透明度、染色
dialogue.lua   金色对话框与文字
background.lua GLSL 背景加载与切换
audio.lua      BGM / 音效占位
NOTICE.md      资源与许可说明
TUTORIAL.md    这份文档
```

完整示例在仓库根：

```text
Projects/KamishibaiProject/
```

---

## 1. 它管什么

Kamishibai 是“画剧”，成品是动画，不是游戏。

这个库负责：

```text
scene / beat 播放
背景切换
立绘位置、层级、动画
金色对话框与打字机
BGM 的场景级切换
```

它不负责：

```text
输入
暂停菜单
存档
资源导入
音频文件本身
```

因此：

```text
没有按键绑定
没有暂停状态
没有选择分支
```

---

## 2. 最小接入

项目入口只需要接四个钩子：

```lua
local kamishibai = require("Lumi.KamishibaiLib")

local stage = nil

function GameInit()
    stage = kamishibai.new {
        asset_dir = ASSET_DIR,
        story = story,
        dialogue = dialogue,
        characters = characters,
        layout = layout,
        images = {
            sprite = {
                name = "kamishibai_sprite",
                file = "Sprite.png",
            },
        },
        backgrounds = {
            dusk = "shaders/bg_dusk.glsl",
            night = "shaders/bg_night.glsl",
        },
        font = {
            name = "kamishibai_story",
            file = "SourceHanSansSC-Regular.otf",
            size = 44,
        },
        text_speed = 30,
        loop = true,
    }
end

function MainFrameFunc(info)
    stage:update(info)
end

function MainRenderFunc()
    stage:draw()
end

function PauseFrameFunc(info)
    -- 不推进 typewriter
end

function PauseRenderFunc()
    stage:draw()
end
```

`stage:update(info)` 每逻辑帧调用一次。  
`stage:draw()` 在主渲染和暂停渲染都可以调用。

---

## 3. 数据模型

### scene

一个 scene 就是一个“结点/场景”：

```lua
dusk_station = {
    bg = "dusk",
    music = "theme_dusk",
    cast = { "hero", "rival" },
    beats = {
        { line = "dusk_01", speaker = "旁白" },
        { line = "dusk_02", speaker = "澪" },
    },
}
```

scene 切换时：

```text
背景重新选择
BGM 交给 audio.lua 判断是否换曲
默认 cast 重新建立
```

### beat

beat 是 scene 内的最小播放单位：

```lua
{ line = "dusk_01", speaker = "旁白" }
```

beat 可以：

```text
换台词
换立绘
换背景（bg = "night"）
```

beat 不改 BGM。  
BGM 只在 scene 切换时考虑。

### dialogue

`dialogue.lua` 是按 key 保存的文案表：

```lua
return {
    dusk_01 = "风从远山那边下来。",
    dusk_02 = "你迟到了。",
}
```

它不定义 scene，不定义顺序，也不定义跳转。  
`story.lua` 的 `beat.line` 引用这些 key。

---

## 4. 层

固定层：

```text
背景      -10000
fx        -9000
立绘       0
对话框     100000
对话框文字 100001
```

多个立绘共用 `portrait` 层，靠角色自己的 `z` 排序。

不需要改 `layers.lua`，除非你要插入新的中间层。

---

## 5. 立绘

角色定义在项目的 `characters.lua`：

```lua
hero = {
    image = "sprite",
    x = -0.30,
    y = -0.43,
    height = 0.86,
    anchor_x = 0.5,
    anchor_y = 1.0,
    z = 10,
    alpha = 1.0,
    tint = 0xFFFFE2C0,
    blend = "Normal",
    float = { amplitude = ..., omega = ..., phase = ... },
    sway = { amplitude = ..., omega = ..., phase = ... },
}
```

坐标是相对整帧宽高的比例：

```text
x = -0.30 → 画面左侧
x =  0.30 → 画面右侧
y = -0.43 → 靠下
height = 0.86 → 立绘高度占整帧比例
```

锚点：

```text
anchor_x / anchor_y 是 0..1
anchor_y = 1 表示锚在脚底，图像向上展开
```

动画：

```lua
anim.float_y(base_y, amplitude, omega, t, phase)
anim.sway(base_theta, amplitude, omega, t, phase)
```

`t` 是 `Stage.frame`，每逻辑帧 +1；不是墙钟时间。

---

## 6. 打字机

```lua
typewriter.new(cps)      -- 每秒字符数
tw:start(text)           -- 开始一段
tw:update(dt)            -- 逻辑帧推进
tw:visible()             -- 当前应显示的部分
tw:done()                -- 是否完成
tw:skip()                -- 立即显示全文
```

UTF-8 按字符推进，不按字节切中文。

Stage 在 `typewriter:done()` 后等待 `layout.text.hold_seconds`，再进入下一个 beat。

---

## 7. 背景

背景路径由项目提供：

```lua
backgrounds = {
    dusk = "shaders/bg_dusk.glsl",
    night = "shaders/bg_night.glsl",
}
```

库只认 key 和相对路径，不认识“黄昏”“夜晚”。

`background:set(key)`：

```text
key 有效 → 切换 active
key 不存在 → 保持旧背景
            → 同一个错误 key 只记一条 warning
```

Stage 维护 `current_bg`，绘制时只使用这个值，避免 `scene.bg` 与 `active` 两份真相。

---

## 8. 音频

`audio.lua` 默认：

```lua
M.enabled = false
```

当前示例没有音频文件，所以不会因为缺文件报错。

要启用时：

```text
1. 把音频放进项目 audio/
2. 取消 audio.lua 里 load / play 的注释
3. 把 enabled 设为 true
```

BGM 只在 scene 切换时调用；同曲不会重播。

立绘“说话”的音效入口：

```lua
audio.play_se("voice/" .. line_id)
```

目前是空实现。

---

## 9. 暂停

库没有暂停状态。

项目在引擎暂停帧里继续调用 `stage:draw()`：

```lua
function PauseRenderFunc()
    stage:draw()
end
```

逻辑帧已经停住，所以画面冻结在当前一帧；typewriter 不推进。

---

## 10. 常见改法

### 改对话速度

```lua
text_speed = 30
```

### 改对话框位置

只改项目的 `layout.lua`，不要改 `dialogue.lua`。

### 改立绘大小 / 位置

改 `characters.lua` 的 `x` / `y` / `height`，或单独角色的覆盖项。

### 加背景

```text
1. 放 shaders/xxx.glsl
2. 在 backgrounds 映射里加 key
3. story 的 scene.bg / beat.bg 使用这个 key
```

### 加角色

```text
1. characters.lua 加定义
2. story 的 cast 引用 id
3. 如果换图，在 images 里加 image 定义
```

---

## 11. 边界

```text
不处理输入
不提供暂停菜单
不处理存档
不管理音频文件本身
不提供分支选择
```

这些属于项目层。

---

## 12. 相关文件

```text
Projects/KamishibaiProject/TUTORIAL.md
Projects/KamishibaiProject/main.lua
Projects/KamishibaiProject/story.lua
Projects/KamishibaiProject/dialogue.lua
Projects/KamishibaiProject/characters.lua
Projects/KamishibaiProject/layout.lua
```
