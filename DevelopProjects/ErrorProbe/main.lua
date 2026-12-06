-- =============================================================================
--  Project/error_probe/main.lua
--
--  实机错误流探针：先连续制造多种 L2，最后制造一条 L3（raise）。
--  用于验证控制台在引擎仍运行时就能读到 errors.jsonl，而不是等进程结束。
-- =============================================================================

local input = require("WagLib.input")

local M = {
    t = 0.0,
    fired = {},
}

local function once(key, at, fn)
    if M.t < at or M.fired[key] then
        return
    end
    M.fired[key] = true
    fn()
end

function GameInit()
    wag.time.set_target_fps(60)
    wag.log.info("error_probe", "started")
end

function MainFrameFunc(info)
    local dt = (type(info) == "table") and tonumber(info.dtg) or (1.0 / 60.0)
    M.t = M.t + dt

    -- 1s：普通脚本异常 → hook 捕获 → L2（script_error）
    once("l2_error", 1.0, function()
        error("L2-A ordinary Lua error from error_probe")
    end)

    -- 2s：同一帧重复声明碰撞组对 → 引擎 fail_script → L2
    once("l2_collide", 2.0, function()
        local cb = function(_) end
        wag.collide.check(1, 2, cb)
        wag.collide.check(1, 2, cb)
    end)

    -- 3s：input.bind 未知按键名 → Lua 异常 → L2
    once("l2_input", 3.0, function()
        input.bind("probe_bad_key", { keys = { "NO_SUCH_KEY" } })
    end)

    -- 4s：register_class 的 class id 越界 → fail_script → L2
    once("l2_register", 4.0, function()
        wag.container.register_class(70001, {})
    end)

    -- 5s：碰撞组号越界 → luaL_error → L2
    once("l2_group", 5.0, function()
        wag.collide.check(999, 2, function(_) end)
    end)

    -- 8s：最后一条 L3（raise）；不终止进程，控制台应能在运行中读到
    once("l3_raise", 8.0, function()
        wag.fail{
            level = wag.log.level.raise,
            where = "error_probe.l3",
            got = "raise requested",
            want = "a live L3 row",
            sentence = "L3-FINAL explicit raise from error_probe",
        }
    end)
end

function MainRenderFunc(_)
    -- 无渲染；探针只写错误流。
end

function PauseFrameFunc(_)
    -- 实机测试时控制台会抢焦点；失焦暂停不应阻止探针继续。
    wag.engine.resume()
end
