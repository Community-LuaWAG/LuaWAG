-- =============================================================================
--  Project/main.lua
--
--  【这个文件干什么】
--  它是整个 Project 的“总入口”，只做三件事：
--    ① 把增强库与项目模块需要的路径拼出来；
--    ② 把 Project 的状态机（app.lua）加载进来；
--    ③ 把“用户词汇”钩子转交给状态机。
--
--  【为什么这里不写游戏逻辑】
--  游戏逻辑在 app.lua / story.lua；入口只负责接线。
--  这样换 UI、换故事、换状态机时，不需要动钩子装配。
-- =============================================================================

-- require 是 Lua 的模块加载函数；同一个模块名在一次运行里只会执行一次。
local resolve = require("WagLib.resolve")

-- Lua 的模块文件被 require 时，会收到“模块名”作为可变参数 ...。
-- 例如本文件被加载为 "Project.main" 时，... 就是 "Project.main"。
-- :match 是字符串方法调用（等价于 string.match(PREFIX, ...)）。
-- 模式 "^(.*)%.[^.]+$" 的含义：
--   ^(.*)     从开头捕获任意字符，尽可能多；
--   %.        一个真正的点号（%. 才是字面点，单独的 . 匹配任意字符）；
--   [^.]+$    最后一段不含点号的模块名。
-- 于是 "Project.main" 会得到 "Project"；后面靠它找 Project.ui 等兄弟模块。
local PREFIX = (...):match("^(.*)%.[^.]+$")

-- resolve.luminosa_dir() 返回 Luminosa 目录的路径。
-- .. 是字符串连接；PREFIX:gsub("%.", "/") 把点号换成斜杠。
-- 当前 Project 下是 "Project"；如果项目层改名，这里也能得到对应目录。
local ASSET_DIR = resolve.luminosa_dir() .. "/" .. PREFIX:gsub("%.", "/")

-- require 一个“由运行时路径拼出来的模块名”。
-- 这样不会把 "Project.app" 写死；把 Project 改名成别的卡带时仍然可用。
local APP = require(PREFIX .. ".app")

-- GameInit 是 WagLib.vocab 暴露的用户词汇。
-- 引擎真正调用的是 on_game_init；WagLib 的 _G 元表负责把裸全局赋值接过去。
-- 【调用时机】所有层装载完成之后、进入帧循环之前，只调用一次。
function GameInit()
    -- 把资源目录交给状态机；字体、设置都在 APP.init 里装配。
    APP.init(ASSET_DIR)
end

-- MainFrameFunc 是逻辑帧钩子（引擎槽：on_frame_main）。
-- info 是引擎给本帧的结构；本项目只用到 info.dtg（逻辑帧秒数）。
function MainFrameFunc(info)
    -- 状态机根据当前 mode 分派到菜单 / 阅读 / 设置。
    APP.update(info)
end

-- MainRenderFunc 是渲染帧钩子（引擎槽：on_render_main）。
-- 所有绘制必须发生在渲染钩子里；这里转交给状态机。
function MainRenderFunc()
    APP.draw()
end

-- PauseFrameFunc 是“引擎暂停帧”的逻辑钩子（引擎槽：on_frame_pause）。
-- 失焦、拖拽窗口等情况下引擎会走这条路径。
-- 文字冒险没有暂停菜单：这里不推进剧情，也不改变状态。
function PauseFrameFunc(info)
    -- 这个参数本版本不使用；保留签名是为了让将来能按暂停帧做动画。
    -- 不调用任何状态切换。
end

-- PauseRenderFunc 是暂停帧的渲染钩子（引擎槽：on_render_pause）。
-- 引擎暂停时可能不调用 MainRenderFunc；保持当前页面即可。
function PauseRenderFunc()
    APP.draw_pause()
end
