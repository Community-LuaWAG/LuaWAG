-- =============================================================================
--  Project/perf_fourier/main.lua
--
--  性能测试卡带：容器数量随时间做“三个正弦叠加”的傅里叶式波动。
--  目的：让 perf_log.containers 呈现可重复的正常波动，观察曲线与帧耗时。
--
--  容器本身 visible=false：本测试只关心容器数量/批量写回成本，
--  不需要图片、字体或着色器；这也避免把测试变成渲染器测试。
-- =============================================================================

local object = require("Lumi.Basic.object")

local CLASS = 9001
local TAU = math.pi * 2.0
local MAX_SPAWN_PER_FRAME = 24
local MAX_KILL_PER_FRAME = 24

local M = {
    time = 0.0,
    alive = 0,
    handles = {},
    last_log_second = -1,
}

-- 三个正弦的叠加：基础 300，振幅 120 / 70 / 35，周期 13 / 5.3 / 2.7 秒。
-- 最小值约 75、最大值约 525，远离池容量 32767。
local function target_count(t)
    return 300.0
        + 120.0 * math.sin(TAU * t / 13.0)
        + 70.0 * math.sin(TAU * t / 5.3 + 1.2)
        + 35.0 * math.sin(TAU * t / 2.7 + 2.1)
end

local function spawn_one()
    local b = object.new(CLASS, {
        x = 0.0,
        y = 0.0,
        rot = 0.0,
        visible = false,
    })
    M.handles[#M.handles + 1] = b.handle
    M.alive = M.alive + 1
end

-- 交换删除，避免 table.remove 在 500 个对象上反复搬数组。
local function kill_one()
    local i = #M.handles
    if i == 0 then
        return
    end

    local h = M.handles[i]
    M.handles[i] = nil
    object.kill(h)
    M.alive = M.alive - 1
end

local function adjust_count()
    local target = math.floor(target_count(M.time) + 0.5)

    if target > M.alive then
        local n = math.min(target - M.alive, MAX_SPAWN_PER_FRAME)
        for _ = 1, n do
            spawn_one()
        end
    elseif target < M.alive then
        local n = math.min(M.alive - target, MAX_KILL_PER_FRAME)
        for _ = 1, n do
            kill_one()
        end
    end
end

-- 每对象只做一个很轻的写入，确保 object.step 的批量路径真实执行；
-- 容器不可见，所以这里不产生 draw call。
object.register(CLASS, {
    frame = function(b, dt)
        b.rot = (b.rot or 0.0) + dt
    end,
})

function GameInit()
    wag.time.set_target_fps(60)

    -- 初始直接对齐目标，避免启动阶段从 0 慢慢爬。
    local initial = math.floor(target_count(0.0) + 0.5)
    for _ = 1, initial do
        spawn_one()
    end

    wag.log.info("perf_fourier",
        string.format("start containers=%d target=%d", M.alive, initial))
end

function MainFrameFunc(info)
    local dt = (type(info) == "table") and tonumber(info.dtg) or (1.0 / 60.0)
    M.time = M.time + dt

    adjust_count()
    object.step(dt)

    local second = math.floor(M.time)
    if second ~= M.last_log_second and second % 2 == 0 then
        M.last_log_second = second
        wag.log.info("perf_fourier",
            string.format("t=%.1f alive=%d target=%.1f",
                M.time, M.alive, target_count(M.time)))
    end
end

function MainRenderFunc(_)
    -- 容器不可见；这里不画任何东西，测试只观察 containers / frame_ms。
end

-- 性能测试需要持续跑：引擎因窗口失焦自动暂停时，立刻恢复。
-- 这是测试卡带的行为，不进入正式工程。
function PauseFrameFunc(_)
    wag.engine.resume()
end
