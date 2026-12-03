# Lumis

这里放 LuaWAG 的**公开增强库源码**。

每个子目录是一份库：

```text
Lumis/
  WordAdvGamelib/
```

它和 `Projects/` 的分工很简单：

```text
Lumis/      增强库源码
Projects/   游戏 / 示例项目源码
```

---

## 运行时的模块名

库在源码树里的目录名是：

```text
Lumis/<库名>/
```

运行时仍然按 Lumi 层的模块名使用：

```lua
require("Lumi.<库名>")
```

当前这份库：

```lua
require("Lumi.WordAdvGamelib")
```

打包或本地部署时，把 `Lumis/<库名>/` 放到运行时的：

```text
Luminosa/Lumi/<库名>/
```

源码目录和运行时目录分开，方便在仓库里直接读、改、测试；运行包仍然保持原来的模块路径。

---

## 当前库

### WordAdvGamelib

最小文字冒险结点库。

- `init.lua`：库本体
- `README.md`：简要说明
- `Tutorial.md`：文件说明、代码玩法、魔改方法

它只负责：

```text
text / choices 结点
逐个字符显示文本
```

画面、菜单、设置、颜色等由 `Projects/` 下的项目层负责。  
完整示例在：

```text
Projects/WordAdvSeedGame/
```

---

## 边界

`Lumis/` 只放库，不放某个具体游戏的故事、菜单、设置和美术资源。

需要存档、历史、章节、语音、立绘时，另建 TextAdv 方向的库；WordAdvGamelib 保持小而清楚的那一层。
