-- =============================================================================
--  Project/console_stress/main.lua
--
--  蓝图控制台验收探针（2026-12-05）
--
--  模式由 --start-node=<mode> 选择：
--    normal      正常数据；4 秒后干净退出
--    errors      连续 L2，最后一条 L3；5 秒后干净退出
--    light       光照过载 + 错误 shader；6 秒后干净退出
--    last_words  显式 terminate（引擎遗言）；不主动退出
--    reload      正常数据但保持运行，供控制台热重载 UI 实跑
--
--  本文件只用于验收；不改引擎、不改控制台。
-- =============================================================================

local resolve = require("WagLib.resolve")
local shader = require("Lumi.Basic.shader")

local PREFIX = (...):match("^(.*)%.[^.]+$")
local ASSET_DIR = resolve.luminosa_dir() .. "/" .. PREFIX:gsub("%.", "/")

local M = {
    t = 0.0,
    mode = "normal",
    bg = nil,
    pool = 0,
    lights = 0,
    fired = {},
}

local function once(key, at, fn)
    if M.t < at or M.fired[key] then
        return
    end
    M.fired[key] = true
    fn()
end

local function setup_normal_assets()
    M.bg = shader.load("stress_bg", ASSET_DIR .. "/shaders/bg.glsl")
    wag.light.load_shader(ASSET_DIR .. "/shaders")
    wag.light.exposure(1.0)

    -- 热重载后旧光池可能仍存在；只有新建成功时才 spawn。
    local made = pcall(wag.light.occluders.new, "stress_occluder")
    if made then
        wag.light.occluders.spawn("stress_occluder", {
            x = -120.0, y = 0.0, w = 80.0, h = 260.0,
            rot = 15.0, depth = 128, transmission = 0,
        })
    end
end

local function setup_pool()
    if wag.container == nil then
        return
    end
    pcall(wag.container.set_dispatcher, nil)
    wag.container.set_dispatcher(function() end)
    wag.container.register_class(1, {})
    M.pool = wag.container.new_pool("stress_pool")
    for i = 1, 6 do
        wag.container.spawn(M.pool, {
            class = 1,
            x = i * 32.0,
            y = 0.0,
            rgba = 0xFF80C0FF,
            visible = true,
        })
    end
end

local function normal_frame()
    wag.light.band { id = "stress", from = -1000000, to = 1000000 }
    local n = (M.mode == "light" and M.t >= 3.0) and 300 or 8
    for i = 1, n do
        local a = M.t * 0.7 + (i - 1) * 0.12
        wag.light.add {
            kind = "point",
            x = math.cos(a) * 320.0,
            y = math.sin(a) * 180.0,
            radius = 220.0,
            color = 0xFF80C0FF,
            intensity = 1.2,
            layer = 0,
            reach = "below",
            depth = 0,
        }
    end
    wag.light.commit("stress")
end

function GameInit()
    M.mode = wag.argv.start_node() or "normal"
    wag.time.set_target_fps(60)
    wag.log.info("console_stress", "mode=" .. M.mode)
    if M.mode == "normal" or M.mode == "light" or M.mode == "light_crash" or
        M.mode == "reload" then
        setup_normal_assets()
        setup_pool()
    end
end

function MainFrameFunc(info)
    local dt = (type(info) == "table") and tonumber(info.dtg) or (1.0 / 60.0)
    M.t = M.t + dt

    if M.mode == "normal" or M.mode == "reload" then
        once("normal_log", 1.0, function()
            wag.log.info("console_stress", "normal phase reached 1s")
        end)
        if M.mode == "normal" then
            once("normal_exit", 4.0, function()
                wag.log.info("console_stress", "normal phase exit")
                wag.engine.exit()
            end)
        end
    elseif M.mode == "errors" then
        once("e_l2", 1.0, function()
            error("stress ordinary Lua error")
        end)
        once("e_collide", 2.0, function()
            local cb = function(_) end
            wag.collide.check(1, 2, cb)
            wag.collide.check(1, 2, cb)
        end)
        once("e_l3", 3.0, function()
            wag.fail {
                level = wag.log.level.raise,
                where = "console_stress.errors",
                got = "explicit raise",
                want = "a live L3 row",
                sentence = "stress L3 before exit",
            }
        end)
        once("e_exit", 5.0, function()
            wag.log.info("console_stress", "errors phase exit")
            wag.engine.exit()
        end)
    elseif M.mode == "light" then
        once("l_bad_shader", 2.0, function()
            wag.light.load_shader(ASSET_DIR .. "/shaders/does_not_exist")
        end)
        once("l_overload_log", 3.0, function()
            wag.log.warn("console_stress", "light overload: 300 lights")
        end)
        once("l_crash", 4.0, function()
            wag.fail {
                level = wag.log.level.raise,
                where = "console_stress.light",
                got = "light overload",
                want = "console to survive and show the row",
                sentence = "stress light failure",
            }
        end)
        once("l_exit", 6.0, function()
            wag.log.info("console_stress", "light phase exit")
            wag.engine.exit()
        end)
    elseif M.mode == "light_crash" then
        once("lc_overload", 2.0, function()
            wag.log.warn("console_stress", "light crash: 300 lights")
        end)
        once("lc_crash", 3.0, function()
            wag.fail {
                level = wag.log.level.terminate,
                where = "console_stress.light_crash",
                got = "light overload",
                want = "console to show the light crash last words",
                sentence = "stress light crash: engine last words",
            }
        end)
    elseif M.mode == "last_words" then
        once("terminate", 2.0, function()
            wag.fail {
                level = wag.log.level.terminate,
                where = "console_stress.last_words",
                got = "deliberate terminate",
                want = "console to show the engine's last words",
                sentence = "stress terminate: engine last words",
            }
        end)
    end
end

function MainRenderFunc()
    if M.bg == nil then
        return
    end
    local fw, fh = wag.space.get_frame_size()
    shader.draw_fullscreen(M.bg, fw, fh,
        { M.t, 0.0, 0.0, 0.0 }, shader.layer.background, 0.0)

    if M.mode ~= "errors" and M.mode ~= "last_words" and
        M.mode ~= "light_crash" then
        normal_frame()
    end
end

function PauseRenderFunc()
    MainRenderFunc()
end

function PauseFrameFunc(_)
    -- 控制台抢焦点时不要停掉探针。
    wag.engine.resume()
end
