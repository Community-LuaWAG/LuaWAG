# WordAdvSeedGame 使用与魔改

这份文档写给已经打开 `WordAdvSeedGame/` 的人。  
它讲这个示例的每个文件、代码层面的玩法，以及常见的改法。

先看目录：

```text
main.lua                 入口与引擎钩子接线
app.lua                  状态机：主菜单 / 阅读 / 设置
menu.lua                 主菜单
story.lua                故事数据
ui.lua                   背景、文字、按钮、换行
palette.lua              颜色字典
settings.lua             偏好读写
settings_screen.lua      设置界面
NOTICE.md                资源说明
SourceHanSansSC-Regular.otf  字体
Tutorial.md              这份文档
```

`pause.lua` 已经从项目里删掉。文字冒险没有暂停菜单。

它依赖的增强库源码在仓库根的 `Lumis/WordAdvGamelib/`；运行时通过 `require("Lumi.WordAdvGamelib")` 加载。

---

## 1. 先玩一遍

启动后是主菜单：

```text
上 / 下        选择
Z / 回车 / 左键 确认
```

进入阅读后：

```text
Z / 回车 / 左键   第一次：显示全文；正文完整后：确认选项
X                 阅读中立即显示全文
方向键            选择分支
右下角按钮        返回主菜单
```

设置在菜单里进入。设置页：

```text
上 / 下            选项
左 / 右            调整值
Z / 回车 / 左键    调整或确认
X / ESC            返回
```

引擎失焦时仍会走暂停帧，但画面停在当前页面。  
不会弹出暂停菜单，也不会推进剧情。

---

## 2. 每个文件在干什么

### `main.lua`

入口。负责把引擎钩子接到状态机：

```text
GameInit         → APP.init
MainFrameFunc    → APP.update
MainRenderFunc   → APP.draw
PauseFrameFunc   → 不改变状态
PauseRenderFunc  → APP.draw_pause
```

它不存故事，也不做界面。

### `app.lua`

项目状态机。当前模式只有：

```text
menu
playing
settings
```

它负责：

- 从菜单开始游戏
- 切换结点
- 推进打字机
- 显示分支
- 处理右下角“返回主菜单”
- 打开设置
- 在引擎暂停帧里保持当前画面

阅读页的返回按钮坐标：

```lua
APP.back_button_rect()
```

改位置时，`update_playing` 和 `draw_game` 会同时读到这一处。

### `menu.lua`

主菜单。只做三件事：

```text
开始游戏
设置
退出游戏
```

改菜单项就改：

```lua
M.ITEMS = { "开始游戏", "设置", "退出游戏" }
```

布局在：

```lua
M.layout()
```

### `story.lua`

故事数据。一个结点就是一张表：

```lua
rain_door = node {
    id = "rain_door",
    entry = true,
    text = [[雨从傍晚开始下。]],
    choices = {
        { label = "按门铃", next = "front_hall" },
        { label = "绕到后门", next = "back_door" },
    },
},
```

`choices` 的 `next` 指向另一个结点的 `id`。  
不写 `choices` 就是终点。

### `ui.lua`

项目自己的 UI 层：

- 纯色矩形
- 中文/英文逐字换行
- 多行文本
- 按钮 hover 与选中
- 纵向按钮布局

按钮颜色从 `palette.lua` 取，不在这里硬编码。

### `palette.lua`

颜色字典。所有可见颜色在这里定义：

```text
text              文字颜色
bg                背景颜色
button_bg         按钮常态色
button_hover_bg   鼠标悬停时的蓝色
button_text       按钮文字色
```

每个颜色项还有自己的可选值。设置页调整颜色时，只保存“选了哪个 key”，真正的颜色值仍以这里为准。

### `settings.lua`

偏好读写。保存：

```text
音量
文字速度
文字颜色
背景颜色
按钮常态色
按钮高亮色
按钮文字色
```

它不保存当前结点，不保存选择，也不做剧情存档。  
删掉 `wordadv.settings` 只会恢复默认外观和设置。

### `settings_screen.lua`

设置界面。九项：

```text
音量
文字速度
文字颜色
背景颜色
按钮常态色
按钮高亮色
按钮文字色
保存设置
返回
```

修改某项后立即应用；按“保存设置”才写入偏好文件。

### `NOTICE.md` 和字体

`NOTICE.md` 说明这个示例的资源来源与授权边界。  
`SourceHanSansSC-Regular.otf` 是界面字体，加载入口在 `ui.lua`。

---

## 3. 代码层面的玩法

阅读一个结点时，`app.lua` 会做：

```lua
wordadv.reveal(node.text)
```

每逻辑帧推进：

```lua
wordadv.update(info.dtg)
```

渲染时取：

```lua
wordadv.visible()
```

正文显示完以后，`APP.choices` 里的每一项都会画成一个按钮。  
确认某个分支时：

```lua
APP.enter_node(APP.choices[i].next)
```

终点结点没有 `choices`，正文显示完后只留下右下角“返回主菜单”。

---

## 4. 常见的魔改

### 改故事

直接编辑 `story.lua`。

加一个结点：

```lua
new_node = node {
    id = "new_node",
    text = [[这里是一段新的正文。]],
},
```

把它接进现有分支：

```lua
choices = {
    { label = "去新结点", next = "new_node" },
},
```

### 改标题和副标题

主菜单：

```lua
-- menu.lua
ui.center_text(ui.FONT_TITLE, "真·文字冒险", 330.0, ui.palette.text)
ui.center_text(ui.FONT_UI, "雨夜的门", 250.0, ui.palette.text)
```

阅读页标题来自：

```lua
-- story.lua
title = "雨夜的门",
```

### 改按钮文案

菜单按钮在 `menu.lua`：

```lua
M.ITEMS = { "开始游戏", "设置", "退出游戏" }
```

分支按钮来自 `story.lua` 每个 `choice.label`。

### 改颜色

优先改 `palette.lua` 的默认值。  
游戏内也可以从设置页调整：

```text
设置 → 文字颜色 / 背景颜色 / 按钮常态色 / 按钮高亮色 / 按钮文字色
```

悬停蓝色由 `button_hover_bg` 控制。  
按钮选中也使用同一项高亮色。

### 改窗口和内部渲染尺寸

在 `app.lua` 的 `APP.init`：

```lua
wag.space.set_window_size(1920, 1080)
wag.space.set_render_size(1920, 1080)
```

两边一起改，画面和内部画布保持一致。

### 改字号和排版

在 `ui.lua`：

```lua
M.TITLE_SIZE = 64
M.BODY_SIZE = 32
M.UI_SIZE = 28
```

正文宽度在 `app.lua` 的 `draw_game`：

```lua
ui.text(ui.FONT_BODY, text, -640.0, 250.0, 1280.0, ...)
```

### 改右下角按钮

位置在：

```lua
APP.back_button_rect()
```

返回主菜单的逻辑在 `APP.update_playing` 开头。  
改坐标时，绘制和点击会一起变。

### 改菜单布局

在 `menu.lua`：

```lua
function M.layout()
    return ui.stack(#M.ITEMS, 0.0, 110.0, 360.0, 64.0, 22.0)
end
```

五个参数分别是：数量、中心 x、顶部 y、宽、高、间隔。

### 改设置项

设置项在 `settings_screen.lua` 的 `M.ITEMS`。  
颜色选项在 `palette.lua` 的 `M.OPTIONS`。  
两边顺序要保持一致。

---

## 5. 边界

这个示例负责：

```text
主菜单
阅读页
分支按钮
打字机
界面配色
偏好设置
```

### 这些没做，但你可以自己接

```text
音乐播放
背景图
自动播放文字
```

它们属于项目层，接进来的方式也很直接：

- 音乐：用 `WagLib.audio` 播放环境音/音效；
- 背景图：把 `ui.background()` 的纯色块换成图片绘制；
- 自动播放文字：项目层自己计时，在 `wordadv.is_complete()` 后推进下一段。

这三样不会改变 WordAdv 的结点格式，也不会把库撑大。

### 这些绝对不做，也不建议塞进这个示例

```text
剧情存档 / 读档
历史记录 / backlog
章节选择
语音
立绘系统
```

这些是 TextAdv 的东西。  
TextAdv 是另一个增强库，适合单独做存档格式、历史记录、章节管理和角色立绘。  
WordAdvSeedGame 保持当前范围：菜单、阅读、分支、设置、配色。

不要在这个示例上补存档，也不要把它改造成 TextAdv。  
需要存档、历史、章节、语音或立绘时，另建 TextAdv 库，让 WordAdv 继续做它的小而清楚的那一层。

---

## 6. 推荐阅读顺序

```text
story.lua
→ app.lua 的 enter_node / update_playing
→ ui.lua 的 button
→ palette.lua
→ settings.lua / settings_screen.lua
```

先改一行正文，再改一个分支，再改一个颜色。  
每次只动一处，画面就很容易对上。
