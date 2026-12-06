# KamishibaiProject 使用与魔改

这份文档写给已经打开 `Projects/KamishibaiProject/` 的人。  
它讲这个示例怎么跑、每个文件改什么、常见改法。

先看目录：

```text
main.lua                     入口与 KamishibaiLib 接线
story.lua                    scene / beat 编排
dialogue.lua                 文案表（按 key）
characters.lua               角色位置、配色、动画参数
layout.lua                   对话框与立绘布局
Sprite.png                   占位立绘
SourceHanSansSC-Regular.otf  思源黑体
shaders/bg_dusk.glsl         黄昏远山背景
shaders/bg_night.glsl        夜景远山背景
NOTICE.md                    资源说明
TUTORIAL.md                  这份文档
```

它依赖：

```lua
require("Lumi.KamishibaiLib")
```

库源码在仓库根：

```text
Lumis/KamishibaiLib/
```

---

## 1. 先跑一遍

启动后直接进入播放，不需要输入。

```text
自动推进对话
自动切换 scene
自动循环
```

当前示例：

```text
scene 1：黄昏站台
scene 2：夜间行走
scene 3：黎明站台
```

每个 scene 内有多轮对话和立绘变化。

没有：

```text
按键
暂停菜单
分支选择
```

这是“画剧”，不是游戏。

---

## 2. 每个文件在干什么

### `main.lua`

入口。只负责：

```text
GameInit       创建 stage，加载图片 / 字体 / shader
MainFrameFunc  stage:update(info)
MainRenderFunc stage:draw()
PauseFrameFunc 不推进
PauseRenderFunc 重画当前帧
```

它不存文案，也不写场景数据。

### `story.lua`

scene 与 beat 的编排。

一个 scene：

```lua
dusk_station = {
    bg = "dusk",
    music = "theme_dusk",
    cast = { "hero", "rival" },
    beats = {
        { line = "dusk_01", speaker = "旁白" },
        { line = "dusk_02", speaker = "澪" },
        { line = "dusk_03", speaker = "岚" },
        { line = "dusk_04", speaker = "旁白", bg = "night" },
    },
}
```

规则：

```text
scene.bg   进入场景时的背景
scene.music 场景级 BGM
scene.cast  默认立绘阵容
beat.line   引用 dialogue.lua 的 key
beat.cast   可替换当前立绘
beat.bg     可以不换 scene 就换背景
```

### `dialogue.lua`

只存文本：

```lua
return {
    dusk_01 = "风从远山那边下来，\n把站台的影子吹得很长。",
}
```

不定义 scene，不定义顺序，不定义跳转。  
换行用 `\n`。

### `characters.lua`

角色定义。每个角色可以有不同的：

```text
x / y
height
z
alpha
tint
blend
float / sway
```

`x` / `y` / `height` 都是相对整帧宽高的比例。  
改位置不需要改库。

### `layout.lua`

画面布局：

```text
立绘默认高度 / 左右位置 / 地面 y
对话框宽高 / 底边 / 内边距 / 金色
文字大小比例 / 行距 / 基线 / 停留时间
```

对话框位置、大小、金色都在这里改。

### `shaders/`

两个背景：

```text
bg_dusk.glsl   黄昏
bg_night.glsl  夜景
```

它们都是程序化远山，使用 `u_time` 做缓慢变化。  
换背景时只改 shader 文件或 `story.lua` 的 `bg` key。

---

## 3. 改文案

只改 `dialogue.lua`：

```lua
dusk_01 = "新的一句话。",
```

然后在 `story.lua` 里引用：

```lua
{ line = "dusk_01", speaker = "旁白" },
```

不要在 `story.lua` 里直接写长文案。

---

## 4. 加一个场景

```lua
-- story.lua
order = { "dusk_station", "night_walk", "dawn_platform", "new_scene" },

scenes = {
    new_scene = {
        bg = "night",
        music = "theme_night",
        cast = { "hero" },
        beats = {
            { line = "new_01", speaker = "旁白" },
            { line = "new_02", speaker = "岚" },
        },
    },
}
```

同时：

```text
1. 在 dialogue.lua 加 new_01 / new_02
2. 如果需要新背景，在 main.lua 的 backgrounds 里加 key
```

scene 切换时背景会重新选择；音乐由库判断是否同曲。

---

## 5. 在场景内换背景

不换 scene：

```lua
{ line = "dusk_04", speaker = "旁白", bg = "night" },
```

这会让同一个 scene 内背景从 dusk 变成 night。  
下一个 scene 如果还是 night，仍然会在 scene 切换时重新 set。

---

## 6. 换角色 / 多立绘

在 scene 或 beat 里写 cast：

```lua
cast = { "hero", "rival" },
```

每个字符串对应 `characters.lua` 的 key。

也可以在 beat 里覆盖：

```lua
{ line = "night_02", speaker = "岚", cast = { "hero", "rival" } },
```

多个立绘共用 portrait 层，按各自 `z` 排序。

---

## 7. 改立绘外观

`characters.lua`：

```lua
tint = 0xFFFFE2C0,
alpha = 1.0,
blend = "Normal",
```

`tint` 是 ARGB。  
普通彩色图用默认顶点色；纯色剪影占位图可以考虑换绘制模式，但当前示例直接使用 `Sprite.png` 的彩色/剪影效果。

动画字段：

```lua
float = { amplitude = ..., omega = ..., phase = ... }
sway  = { amplitude = ..., omega = ..., phase = ... }
```

`t` 由 Stage 维护，每帧 +1，不是墙钟时间。

---

## 8. 改对话框

只改 `layout.lua`：

```lua
box = {
    width = 0.66,
    height = 0.21,
    bottom = -0.44,
    padding_x = 0.035,
    color = 0xFFD4AF37,
},
```

文字：

```lua
text = {
    body_scale = 1.0,
    speaker_scale = 0.72,
    line_spacing = 1.35,
    first_line_baseline = 0.58,
    speaker_baseline = 0.82,
    color = 0xFF2A1A0A,
    speaker_color = 0xFF4A2E0A,
    hold_seconds = 1.6,
},
```

`hold_seconds` 是打字完成后停留多久再进入下一 beat。

---

## 9. 音频

当前示例没有音频文件。

`Lumis/KamishibaiLib/audio.lua` 里已经写好加载 / 播放位置，但默认：

```lua
enabled = false
```

要启用：

```text
1. Projects/KamishibaiProject/audio/ 放文件
2. 取消 audio.lua 中 load/play 的注释
3. 把 enabled 设为 true
```

scene.music 只是 key；同 key 不会重播。

---

## 10. 暂停

这个项目没有暂停菜单。

引擎失焦进入暂停帧时：

```lua
PauseFrameFunc  -- 不推进
PauseRenderFunc -- stage:draw()
```

所以画面冻结在当前一帧，typewriter 不前进。

---

## 11. 常见问题

### 背景不切换

检查：

```text
story 的 bg key 是否存在于 main.lua 的 backgrounds
beat.bg 是否写在正确的 beat 上
```

库会对不存在的 key 记 warning，并保持旧背景。

### 立绘看不到

检查：

```text
characters 的 x / y 是否在画面内
anchor_y 是否为 1（脚在基准点）
height 是否过小或过大
```

### 文字被截断

检查：

```text
layout.box.width
layout.box.height
dialogue 里的换行
```

### 声音不响

检查：

```text
audio.enabled
音频文件是否存在
audio.lua 中的 load/play 是否还处于注释状态
```

---

## 12. 边界

```text
没有输入
没有暂停菜单
没有分支选择
没有存档
没有视频导出
```

这是一个画剧播放示例，不是完整游戏框架。

---

## 13. 相关文件

```text
Lumis/KamishibaiLib/TUTORIAL.md
Lumis/KamishibaiLib/init.lua
Lumis/KamishibaiLib/portrait.lua
Lumis/KamishibaiLib/dialogue.lua
Lumis/KamishibaiLib/background.lua
```
