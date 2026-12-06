-- =============================================================================
--  KamishibaiProject/main.lua
--
--  项目入口。只负责接线：把 Project 的数据交给 KamishibaiLib。
--
--  【没有输入】
--    Kamishibai 是动画，不是游戏；这里不会 require WagLib.input。
--
--  【没有暂停】
--    PauseFrameFunc 不推进播放状态；PauseRenderFunc 只把当前一帧重画出来，
--    避免引擎失焦时露出默认哨兵色。
-- =============================================================================

local resolve = require("WagLib.resolve")
local kamishibai = require("Lumi.KamishibaiLib")

local PREFIX = (...):match("^(.*)%.[^.]+$")
local ASSET_DIR = resolve.luminosa_dir() .. "/" .. PREFIX:gsub("%.", "/")

local story = require(PREFIX .. ".story")
local dialogue = require(PREFIX .. ".dialogue")
local characters = require(PREFIX .. ".characters")
local layout = require(PREFIX .. ".layout")

local M = {
    stage = nil,
}

function GameInit()
    -- 内部渲染尺寸是 1920×1080；布局用的是相对比例，换窗口不会漂。
    wag.space.set_window_size(1920, 1080)
    wag.space.set_render_size(1920, 1080)

    M.stage = kamishibai.new {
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
        text_speed = 30,  -- 每秒显示多少字
        loop = true,
    }
end

function MainFrameFunc(info)
    if M.stage ~= nil then
        M.stage:update(info)
    end
end

function MainRenderFunc()
    if M.stage ~= nil then
        M.stage:draw()
    end
end

function PauseFrameFunc(info)
    -- 动画没有暂停菜单；暂停帧不推进 typewriter，也不改 Stage.frame。
end

function PauseRenderFunc()
    if M.stage ~= nil then
        M.stage:draw()
    end
end
