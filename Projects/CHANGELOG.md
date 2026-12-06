# Projects CHANGELOG

这里记录 `Projects/` 下公开项目与示例的变化。

根目录 `CHANGELOG.md` 负责框架、运行时和发行包；这个文件只负责项目与示例。

每个项目不再单独维护一份 `CHANGELOG.md`，统一记在这里。

---

## 发行边界

发行包始终只包含：

```text
Luminosa/Project    Begin 启动画面
Luminosa/SeedGame   SeedGame 示例
```

`Projects/` 下的其他示例项目**不进入发行包**。  
它们作为源码示例存在，方便阅读、运行和改造；这不代表发行包会带上它们。

---

## 2026-12-06

### 新增

- **KamishibaiProject**
  - 画剧示例：三个 scene、多轮对话、立绘切换和背景变化。
  - 文案单独放在 `dialogue.lua`，按 key 引用；不参与 scene 管理。
  - `story.lua` 以 scene 为结点，beat 内可以单独换背景而不换 scene。
  - 黄昏 / 夜景两个程序化远山 GLSL 背景。
  - 角色位置、颜色、浮动与摇晃参数在 `characters.lua`；布局在 `layout.lua`。
  - 配套库：`Lumis/KamishibaiLib/`。
  - 新增 `NOTICE.md` 与 `TUTORIAL.md`。
  - 当前状态：公开源码示例，不进入发行包。

---

## 2026-12-03

### 新增

- **WordAdvSeedGame**
  - 文字冒险示例：主菜单、阅读页、分支按钮、设置页。
  - 阅读页右下角新增“返回主菜单”按钮。
  - 删除暂停菜单；引擎失焦时保持当前页面，不改变剧情状态。
  - 新增 `palette.lua` 颜色字典：文字、背景、按钮常态、按钮高亮、按钮文字。
  - 设置页可调整上述颜色，并保存到偏好文件。
  - 配套库：`Lumis/WordAdvGamelib/`。
  - 当前状态：公开源码示例，不进入发行包。
