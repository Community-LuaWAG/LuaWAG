-- =============================================================================
--  Project/app.lua
--
--  状态机与输入：
--    menu      主菜单
--    play      正在玩
--    levelclear 过关停顿
--    gameclear 三关完成
--    replay    回放
--
--  规则在 world.lua；画面在 render.lua；这里只负责把两边接起来。
-- =============================================================================

local PREFIX = (...):match("^(.*)%.[^.]+$")
local input = require("WagLib.input")

local world = require(PREFIX .. ".world")
local render = require(PREFIX .. ".render")
local replay = require(PREFIX .. ".replay")
local levels = require(PREFIX .. ".levels")

local APP = {
    mode = "menu",
    menu_index = 1,
    menu_status = "",
    clear_timer = 0.0,
    replay_mode = false,
    replay_percent = 0.0,
    lock_input_frame = false,
}

local function bind_input()
    input.bind("lp_left", { keys = { "LEFT", "A" } })
    input.bind("lp_right", { keys = { "RIGHT", "D" } })
    input.bind("lp_jump", { keys = { "Z", "SPACE" } })
    input.bind("lp_confirm", { keys = { "Z", "RETURN" } })
    input.bind("lp_up", { keys = { "UP", "W" } })
    input.bind("lp_down", { keys = { "DOWN", "S" } })
    input.bind("lp_cancel", { keys = { "ESCAPE" } })
end

local function read_controls()
    return {
        left = input.down("lp_left"),
        right = input.down("lp_right"),
        jump = input.press("lp_jump"),
    }
end

local function start_game()
    replay.begin_recording()
    world.reset_run()
    APP.mode = "play"
    APP.menu_status = ""
    APP.replay_mode = false
    APP.replay_percent = 0.0
    APP.lock_input_frame = true
    wag.log.info("lightplatformer", "start run")
end

local function start_replay()
    local ok, err = replay.load()
    if not ok then
        APP.menu_status = "没有可用的 rep：" .. tostring(err)
        return
    end
    world.reset_run()
    if not replay.begin_playback() then
        APP.menu_status = "rep 是空的"
        return
    end
    APP.mode = "replay"
    APP.replay_mode = true
    APP.replay_percent = 0.0
    APP.lock_input_frame = true
    wag.log.info("lightplatformer", "replay start")
end

local function return_menu(save_rep)
    if save_rep and APP.mode == "play" then
        replay.save()
    end
    replay.stop()
    APP.mode = "menu"
    APP.menu_index = 1
    APP.menu_status = ""
    APP.replay_mode = false
    APP.replay_percent = 0.0
    APP.lock_input_frame = true
end

local function finish_level()
    if world.level_index < #levels.LEVELS then
        world.load_level(world.level_index + 1, true)
        APP.mode = APP.replay_mode and "replay" or "play"
        APP.lock_input_frame = true
    else
        if not APP.replay_mode then
            replay.save()
        end
        replay.stop()
        APP.mode = "gameclear"
        APP.lock_input_frame = true
    end
end

function APP.init(asset_dir)
    wag.space.set_window_size(1920, 1080)
    wag.space.set_render_size(1920, 1080)

    render.init(asset_dir)
    bind_input()

    world.reset_run()
    replay.stop()

    APP.mode = "menu"
    APP.menu_index = 1
    APP.menu_status = ""
    APP.clear_timer = 0.0
    APP.replay_mode = false
    APP.replay_percent = 0.0
    APP.lock_input_frame = false
end

function APP.update(info)
    local dt = info.dtg

    if APP.lock_input_frame then
        APP.lock_input_frame = false
        return
    end

    if APP.mode == "menu" then
        if input.press("lp_up") then
            APP.menu_index = (APP.menu_index - 2) % 3 + 1
        elseif input.press("lp_down") then
            APP.menu_index = APP.menu_index % 3 + 1
        elseif input.press("lp_confirm") then
            if APP.menu_index == 1 then
                start_game()
            elseif APP.menu_index == 2 then
                start_replay()
            else
                wag.engine.exit()
            end
        end
        return
    end

    if APP.mode == "play" then
        if input.press("lp_cancel") then
            return_menu(true)
            return
        end

        local controls = read_controls()
        replay.record(controls, dt)
        world.update(dt, controls)

        if world.status == "clear" then
            APP.mode = "levelclear"
            APP.clear_timer = 1.15
            APP.lock_input_frame = true
        end
        return
    end

    if APP.mode == "levelclear" then
        APP.clear_timer = APP.clear_timer - dt
        if APP.clear_timer <= 0.0 then
            finish_level()
        end
        return
    end

    if APP.mode == "gameclear" then
        if input.press("lp_confirm") then
            return_menu(false)
        end
        return
    end

    if APP.mode == "replay" then
        if input.press("lp_cancel") then
            return_menu(false)
            return
        end

        local controls = replay.next_controls()
        if controls == nil then
            return_menu(false)
            return
        end

        world.update(dt, controls)
        APP.replay_percent = replay.progress(world.time)

        if world.status == "clear" then
            APP.mode = "levelclear"
            APP.clear_timer = 1.15
            APP.lock_input_frame = true
        end
    end
end

function APP.draw()
    if APP.mode == "menu" then
        render.draw_menu(APP)
    elseif APP.mode == "play" or APP.mode == "replay" then
        render.draw_game(world, APP)
    elseif APP.mode == "levelclear" then
        render.draw_level_clear(world, APP)
    elseif APP.mode == "gameclear" then
        render.draw_game_clear(world, APP)
    end
end

-- 引擎失焦时只保持当前画面，不打开暂停菜单。
function APP.draw_pause()
    APP.draw()
end

return APP
