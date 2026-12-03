-- =============================================================================
--  Project/main.lua
--
--  只做接线：
--    GameInit        → APP.init
--    MainFrameFunc   → APP.update
--    MainRenderFunc  → APP.draw
--    PauseFrameFunc  → 保持不动
--    PauseRenderFunc → APP.draw_pause
--
--  真正的关卡、物理、光照、录像都在兄弟文件里。
-- =============================================================================

local resolve = require("WagLib.resolve")

local PREFIX = (...):match("^(.*)%.[^.]+$")
local APP = require(PREFIX .. ".app")
local ASSET_DIR = resolve.luminosa_dir() .. "/" .. PREFIX:gsub("%.", "/")

function GameInit()
    APP.init(ASSET_DIR)
end

function MainFrameFunc(info)
    APP.update(info)
end

function MainRenderFunc()
    APP.draw()
end

-- 失焦时引擎会进入暂停帧；这里不改变游戏状态，也不推进计时器。
function PauseFrameFunc(info)
    -- 参数保留给将来；当前版本不用。
end

function PauseRenderFunc()
    APP.draw_pause()
end
