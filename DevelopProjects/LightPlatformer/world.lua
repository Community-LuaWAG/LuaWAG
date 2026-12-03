-- =============================================================================
--  Project/world.lua
--
--  单屏平台跳跃的全部规则：
--    · 玩家是一颗圆球，只有“落地时”能跳一次
--    · 悬崖之间原本跳不过去
--    · 踩下当前悬崖的定时按钮，灯亮 5 秒
--    · 灯照到 gap.middle 时，中间小平台才参与碰撞
--    · 灯灭时平台消失；站在上面的人会直接掉下去
--
--  这个文件不画东西，也不读输入；它只接收 controls 和 dt。
--  输入、录像、菜单都在外层。
-- =============================================================================

local PREFIX = (...):match("^(.*)%.[^.]+$")
local levels = require(PREFIX .. ".levels")

local W = {}

-- 当前关卡序号，从 1 开始。
W.level_index = 1
W.level = nil
W.status = "playing"       -- playing / clear
W.time = 0.0
W.level_time = 0.0
W.deaths = 0
W.death_flash = 0.0
W.last_death = ""

-- 玩家状态；load_level 会重置它。
W.player = {
    x = 0.0,
    y = 0.0,
    vx = 0.0,
    vy = 0.0,
    r = levels.PLAYER_R,
    grounded = true,
}

local function reset_player()
    local s = W.level.spawn
    W.player.x = s.x
    W.player.y = s.top + W.player.r
    W.player.vx = 0.0
    W.player.vy = 0.0
    W.player.grounded = true
end

--- 载入一张关卡；关卡里的 gap 运行时状态会被重置。
-- keep_deaths 由死亡/重开决定，载入关卡本身不偷偷清死亡数。
function W.load_level(index, keep_deaths)
    W.level_index = index
    W.level = levels.LEVELS[index]

    for i = 1, #W.level.gaps do
        local g = W.level.gaps[i]
        g.timer = 0.0
        g.active = false
        g.switch_was_on = false
    end

    W.status = "playing"
    W.level_time = 0.0
    W.death_flash = 0.0
    reset_player()

    if not keep_deaths then
        W.deaths = 0
    end
end

--- 开始一整局。
function W.reset_run()
    W.deaths = 0
    W.time = 0.0
    W.load_level(1, true)
end

--- 当前关卡的下一段 gap；没有时返回 nil。
function W.next_gap()
    for i = 1, #W.level.gaps do
        local g = W.level.gaps[i]
        if g.timer > 0.0 or g.switch_was_on then
            return g
        end
    end
    return W.level.gaps[1]
end

--- 玩家是否踩在某个按钮上。
local function standing_on_switch(p, gap)
    local s = gap.switch
    local bottom = p.y - p.r
    return p.grounded
        and p.x + p.r > s.x
        and p.x - p.r < s.x + s.w
        and bottom <= s.top + 2.0
        and bottom >= s.top - 2.0
end

--- 玩家圆底是否落到一块矩形平台的上表面。
local function landing_on(p, old_bottom, new_bottom, top, x, w)
    if p.vy > 0.0 then
        return false
    end
    if old_bottom < top - 0.01 then
        return false
    end
    if new_bottom > top then
        return false
    end
    if p.x + p.r <= x or p.x - p.r >= x + w then
        return false
    end
    return true
end

--- 一次死亡：重置当前关卡，保留死亡计数。
local function die(reason)
    W.deaths = W.deaths + 1
    W.last_death = reason
    W.load_level(W.level_index, true)
    W.death_flash = 0.7
end

--- 推进一帧。
-- controls: { left=bool, right=bool, jump=bool }
function W.update(dt, controls)
    if W.status ~= "playing" then
        return
    end

    local c = controls or {}
    local p = W.player

    W.time = W.time + dt
    W.level_time = W.level_time + dt
    if W.death_flash > 0.0 then
        W.death_flash = math.max(0.0, W.death_flash - dt)
    end

    -- 先让计时器归零，再让平台参与物理。
    -- 这样“灯刚好灭”的那一帧，平台已经不在了，玩家会开始下坠。
    for i = 1, #W.level.gaps do
        local g = W.level.gaps[i]
        if g.timer > 0.0 then
            g.timer = math.max(0.0, g.timer - dt)
        end
    end

    -- 只有落地时才能起跳。一次起跳后 grounded=false，
    -- 空中再按跳跃键不会再生效。
    if c.jump and p.grounded then
        p.vy = levels.JUMP_SPEED
        p.grounded = false
    end

    local dir = 0.0
    if c.left then dir = dir - 1.0 end
    if c.right then dir = dir + 1.0 end
    p.x = p.x + dir * levels.MOVE_SPEED * dt

    local half = levels.WORLD_W * 0.5
    if p.x < -half + p.r then p.x = -half + p.r end
    if p.x > half - p.r then p.x = half - p.r end

    local old_bottom = p.y - p.r
    p.vy = p.vy + levels.GRAVITY * dt
    p.y = p.y + p.vy * dt
    local new_bottom = p.y - p.r
    p.grounded = false

    -- 悬崖始终是实体。
    for i = 1, #W.level.cliffs do
        local cliff = W.level.cliffs[i]
        if landing_on(p, old_bottom, new_bottom, cliff.top, cliff.x, cliff.w) then
            p.y = cliff.top + p.r
            p.vy = 0.0
            p.grounded = true
            break
        end
    end

    -- 中间平台只在“计时器还没归零 + 确实被灯照到”时才存在。
    if not p.grounded then
        for i = 1, #W.level.gaps do
            local g = W.level.gaps[i]
            g.active = g.timer > 0.0 and levels.middle_lit(g)
            if g.active then
                local m = g.middle
                if landing_on(p, old_bottom, new_bottom, m.top, m.x, m.w) then
                    p.y = m.top + p.r
                    p.vy = 0.0
                    p.grounded = true
                    break
                end
            end
        end
    else
        -- 站在悬崖上时也要更新 active，供画光和画平台使用。
        for i = 1, #W.level.gaps do
            local g = W.level.gaps[i]
            g.active = g.timer > 0.0 and levels.middle_lit(g)
        end
    end

    -- 按钮：只有“从外面踩上来”的那一帧触发。
    -- 站在按钮上不会无限刷新 5 秒；要等灯灭、脚离开、再踩一次。
    for i = 1, #W.level.gaps do
        local g = W.level.gaps[i]
        local on = standing_on_switch(p, g)
        if on and not g.switch_was_on then
            g.timer = levels.SWITCH_SECONDS
            g.active = levels.middle_lit(g)
        end
        g.switch_was_on = on
    end

    if p.y < levels.DEATH_Y then
        die("fall")
        return
    end

    -- 终点只承认最后一层悬崖上的抵达。
    local goal = W.level.goal
    local last = W.level.cliffs[#W.level.cliffs]
    local bottom = p.y - p.r
    if p.grounded and last ~= nil
       and p.x + p.r > goal.x and p.x - p.r < goal.x + goal.w
       and bottom <= last.top + 2.0 and bottom >= last.top - 2.0 then
        W.status = "clear"
    end
end

return W
