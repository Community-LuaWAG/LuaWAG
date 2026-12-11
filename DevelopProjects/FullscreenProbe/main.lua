-- =============================================================================
--  Project/fullscreen_probe/main.lua
--
--  全屏探针：自动走一遍 borderless -> none -> exclusive -> none -> exit。
--  窗口由测试脚本先移动到目标显示器；探针只记录当前输出/显示器边界。
-- =============================================================================

local resolve = require("WagLib.resolve")
local shader = require("Lumi.Basic.shader")

local PREFIX = (...):match("^(.*)%.[^.]+$")
local ASSET_DIR = resolve.luminosa_dir() .. "/" .. PREFIX:gsub("%.", "/")

local M = {
    t = 0.0,
    desired = nil,
    last_mode = nil,
    bg = nil,
}

local STEP_SECONDS = 5.0
local TOTAL_SECONDS = 60.0
local CYCLE = { "none", "borderless", "none", "exclusive" }

local function describe(tag)
    local out_w, out_h = wag.space.get_output_size()
    local bounds = wag.space.get_display_bounds()
    local work = wag.space.get_display_work_area()
    local req_w, req_h = wag.space.get_window_size()
    req_w = tonumber(req_w) or -1
    req_h = tonumber(req_h) or -1
    wag.log.info("fullscreen_probe", string.format(
        "%s mode=%s output=%dx%d request=%dx%d bounds=%d,%d,%d,%d work=%d,%d,%d,%d",
        tag,
        tostring(wag.space.get_fullscreen()),
        out_w, out_h, req_w, req_h,
        bounds.x, bounds.y, bounds.w, bounds.h,
        work.x, work.y, work.w, work.h))
end

function GameInit()
    M.bg = shader.load("fullscreen_probe_bg", ASSET_DIR .. "/shaders/bg.glsl")
    wag.space.set_window_size(960, 540)
    M.last_mode = wag.space.get_fullscreen()
    describe("init")
end

local function desired_mode()
    if M.t >= TOTAL_SECONDS - 2.0 then
        return "none"
    end
    local index = math.floor(M.t / STEP_SECONDS) % #CYCLE + 1
    return CYCLE[index]
end

function MainFrameFunc(info)
    local dt = (type(info) == "table") and tonumber(info.dtg) or (1.0 / 60.0)
    M.t = M.t + dt

    local mode = wag.space.get_fullscreen()
    if mode ~= M.last_mode then
        M.last_mode = mode
        describe("mode_changed")
    end

    local requested = desired_mode()
    if requested ~= M.desired then
        M.desired = requested
        wag.log.info("fullscreen_probe", string.format(
            "request_%s (current=%s)", requested, tostring(mode)))
        local ok, err = pcall(wag.space.set_fullscreen, requested)
        if not ok then
            wag.log.warn("fullscreen_probe", "set_fullscreen failed: " .. tostring(err))
        end
    end

    if M.t >= TOTAL_SECONDS then
        wag.log.info("fullscreen_probe", "sequence_done")
        wag.engine.exit()
    end
end

local function draw()
    if M.bg == nil then
        return
    end
    local fw, fh = wag.space.get_frame_size()
    shader.draw_fullscreen(M.bg, fw, fh, { M.t, 0.0, 0.0, 0.0 },
        shader.layer.background, 0.0)
end

function MainRenderFunc()
    draw()
end

function PauseRenderFunc()
    draw()
end
