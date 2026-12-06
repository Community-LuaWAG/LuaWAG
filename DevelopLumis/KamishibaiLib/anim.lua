-- =============================================================================
--  KamishibaiLib/anim.lua
--
--  Kamishibai 用的两个正弦动画函数。
--
--  【t 的来源】
--    t 是 Stage 在 MainFrameFunc 里维护的自增帧号：每帧 +1。
--    它不是 os.clock()，也不是墙钟时间；这样暂停、拖窗、掉帧都不会让
--    动画相位跟着真实时间跳。
--
--  【参数只说明含义，不在注释里写“推荐值”】
--    调参是项目自己的事；注释只保证读代码的人知道每个参数是什么。
-- =============================================================================

local M = {}

--- 竖直浮动：y = y0 + A * sin(omega * t + phi)。
-- @param base_y     y0，未浮动时的基准 y
-- @param amplitude  A，浮动幅度
-- @param omega      omega，角频率
-- @param t          t，Stage 维护的帧号
-- @param phase      phi，相位
function M.float_y(base_y, amplitude, omega, t, phase)
    return base_y + amplitude * math.sin(omega * t + phase)
end

--- 左右摇晃：theta = theta0 + A * sin(omega * t + phi)。
-- @param base_theta theta0，未摇晃时的基准角度
-- @param amplitude  A，角度幅度
-- @param omega      omega，角频率
-- @param t          t，Stage 维护的帧号
-- @param phase      phi，相位
function M.sway(base_theta, amplitude, omega, t, phase)
    return base_theta + amplitude * math.sin(omega * t + phase)
end

return M
