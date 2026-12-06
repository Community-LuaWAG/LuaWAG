# Lumis CHANGELOG

这里记录 `Lumis/` 下公开增强库的变化。

`Lumis/` 是增强库源码区。它和根目录 `CHANGELOG.md` 分工不同：

```text
根 CHANGELOG       框架、运行时、发行包组成
Lumis CHANGELOG    增强库本身的 API 与行为变化
```

每个库不再单独维护一份 `CHANGELOG.md`，统一记在这里。

---

## 发行边界

发行包始终只包含：

```text
Luminosa/Project    Begin 启动画面
Luminosa/SeedGame   SeedGame 示例
```

`Lumis/` 下的增强库**不进入发行包**。  
它们进入源码仓库，方便阅读、使用和自行放进项目；这不代表发行包会带上它们。

`Luminosa/Lumi/Basic` 属于框架自带的运行库，和 `Lumis/` 源码区是两回事。

---

## 2026-12-06

### 新增

- **KamishibaiLib**
  - 画剧（MAD）增强库：scene / beat 播放、自动推进、循环。
  - 固定层级：背景 → 立绘 → 对话框 → 对话框文字；多立绘用 `z` 排序。
  - GLSL 背景按 key 加载与切换；支持 scene 级和 beat 级背景变化。
  - 立绘支持位置、锚点、高度、透明度、tint、混合模式，以及竖直浮动和左右摇晃。
  - UTF-8 打字机与可调速度；音频入口预留但默认关闭。
  - 不处理输入，不提供暂停菜单。
  - 新增 `NOTICE.md` 与 `TUTORIAL.md`。
  - 源码位置：`Lumis/KamishibaiLib/`。
  - 当前状态：公开源码，不进入发行包。

---

## 2026-12-03

### 新增

- **WordAdvGamelib**
  - 文字冒险的结点层：`text` / `choices`，从 `choices` 生成图上的边。
  - UTF-8 逐字打字机：`set_speed` / `reveal` / `update` / `visible` / `is_complete` / `skip`。
  - 新增 `README.md` 与 `Tutorial.md`。
  - 源码位置：`Lumis/WordAdvGamelib/`。
  - 当前状态：公开源码，不进入发行包。
