-- =============================================================================
--  Project/levels.lua
--
--  三张单屏关卡的数据。
--
--  【单屏】
--    每张关卡都在 1920×1080 的逻辑空间里，没有滚动相机。
--    所有坐标使用“屏幕中心为原点、y 向上”的世界坐标。
--
--  【关卡结构】
--    每张关卡由 3~4 个悬崖组成。
--    相邻悬崖之间有一个 gap：
--      · gap.middle   中间的小平台
--      · gap.light    照亮这个 gap 的点光
--      · gap.switch   位于左侧悬崖上的定时按钮
--
--  【为什么灯和按钮放在 gap 上】
--    一个 gap 就是一次“开灯 → 中间平台出现 → 跳过去”的完整动作。
--    渲染层把 gap.light 交给 wag.light，逻辑层用同一份 gap.light
--    判断中间平台是否真的被照到。两边只有一个数据来源。
-- =============================================================================

local M = {}

M.WORLD_W = 1920.0
M.WORLD_H = 1080.0
M.BOTTOM = -540.0
M.DEATH_Y = -650.0

M.PLAYER_R = 24.0
M.GRAVITY = -2400.0
M.MOVE_SPEED = 360.0
M.JUMP_SPEED = 820.0

-- 按钮被踩下后，灯保持亮着的时间。
-- 5 秒是玩法核心，不在关卡里各自改。
M.SWITCH_SECONDS = 5.0

-- 灯的视觉颜色（0xAARRGGBB）。
-- 同一关的 gap 也可以有不同颜色，方便玩家区分“这是哪一段桥”。
M.LIGHT_CYAN = 0xFF8FE8FF
M.LIGHT_AMBER = 0xFFFFC46B
M.LIGHT_MAGENTA = 0xFFFF8FE0

local function make_level(name, cliff_defs, gap_defs)
    local level = {
        name = name,
        cliffs = {},
        gaps = {},
    }

    for i = 1, #cliff_defs do
        local c = cliff_defs[i]
        level.cliffs[i] = {
            x = c.x,
            w = c.w,
            top = c.top,
            bottom = M.BOTTOM,
        }
    end

    for i = 1, #gap_defs do
        local g = gap_defs[i]
        local from = level.cliffs[g.from]
        local to = level.cliffs[g.to]
        local mid_x = (from.x + from.w + to.x) * 0.5
        local mid_w = g.middle_w
        local switch_w = g.switch_w

        level.gaps[i] = {
            from = g.from,
            to = g.to,

            -- 中间平台：只有被灯照到时才参与碰撞。
            middle = {
                x = mid_x - mid_w * 0.5,
                top = from.top,
                w = mid_w,
                h = 26.0,
            },

            -- 光：圆心在 gap 中间、略高于平台。
            -- radius 覆盖整块 middle，保证“灯亮 = 平台出现”不是两套判定。
            light = {
                x = mid_x,
                y = from.top + 150.0,
                radius = g.radius,
                color = g.color,
            },

            -- 按钮在左侧悬崖靠近 gap 的位置。
            switch = {
                x = from.x + from.w - switch_w - 16.0,
                top = from.top,
                w = switch_w,
                h = 14.0,
            },

            -- 运行时状态；world.load_level 会重置这些字段。
            timer = 0.0,
            active = false,
            switch_was_on = false,
        }
    end

    local first = level.cliffs[1]
    local last = level.cliffs[#level.cliffs]
    level.spawn = {
        x = first.x + first.w * 0.32,
        top = first.top,
    }
    level.goal = {
        x = last.x + last.w - 64.0,
        top = last.top,
        w = 36.0,
        h = 72.0,
    }

    return level
end

-- 第一关：三个悬崖，两段桥。
-- 悬崖宽、gap 宽，先让玩家熟悉“踩按钮 → 灯亮 → 中间平台出现”。
M.LEVELS = {
    make_level(
        "一、亮处才有路",
        {
            { x = -870.0, w = 340.0, top = 80.0 },
            { x = -170.0, w = 340.0, top = 80.0 },
            { x =  530.0, w = 340.0, top = 80.0 },
        },
        {
            { from = 1, to = 2, middle_w = 160.0, switch_w = 64.0,
              radius = 320.0, color = M.LIGHT_CYAN },
            { from = 2, to = 3, middle_w = 160.0, switch_w = 64.0,
              radius = 320.0, color = M.LIGHT_CYAN },
        }
    ),

    -- 第二关：四个悬崖，三段桥。
    -- 中间平台更窄，灯换成暖色。
    make_level(
        "二、四段悬崖",
        {
            { x = -900.0, w = 210.0, top = 80.0 },
            { x = -370.0, w = 210.0, top = 80.0 },
            { x =  160.0, w = 210.0, top = 80.0 },
            { x =  690.0, w = 210.0, top = 80.0 },
        },
        {
            { from = 1, to = 2, middle_w = 120.0, switch_w = 60.0,
              radius = 320.0, color = M.LIGHT_AMBER },
            { from = 2, to = 3, middle_w = 120.0, switch_w = 60.0,
              radius = 320.0, color = M.LIGHT_AMBER },
            { from = 3, to = 4, middle_w = 120.0, switch_w = 60.0,
              radius = 320.0, color = M.LIGHT_AMBER },
        }
    ),

    -- 第三关：四个悬崖，桥更窄，节奏更紧。
    -- 这一关主要考验“灯亮后不要犹豫”。
    make_level(
        "三、窄桥与长跃",
        {
            { x = -900.0, w = 200.0, top = 80.0 },
            { x = -370.0, w = 200.0, top = 80.0 },
            { x =  160.0, w = 200.0, top = 80.0 },
            { x =  690.0, w = 200.0, top = 80.0 },
        },
        {
            { from = 1, to = 2, middle_w = 100.0, switch_w = 56.0,
              radius = 320.0, color = M.LIGHT_MAGENTA },
            { from = 2, to = 3, middle_w = 100.0, switch_w = 56.0,
              radius = 320.0, color = M.LIGHT_MAGENTA },
            { from = 3, to = 4, middle_w = 100.0, switch_w = 56.0,
              radius = 320.0, color = M.LIGHT_MAGENTA },
        }
    ),
}

--- 点是否在灯的圆形范围内。
-- 这是逻辑层唯一的“光是否照到”判定；渲染层用同一份 light 数据交给 wag.light。
function M.point_lit(light, x, y)
    local dx = x - light.x
    local dy = y - light.y
    return dx * dx + dy * dy <= light.radius * light.radius
end

--- 中间平台是否被灯完整覆盖。
-- 这里检查平台中心和左右上角；任何一角跑出灯光，平台就不算被照到。
function M.middle_lit(gap)
    local m = gap.middle
    local l = gap.light
    local y = m.top
    return M.point_lit(l, m.x, y)
        and M.point_lit(l, m.x + m.w, y)
        and M.point_lit(l, m.x + m.w * 0.5, y)
end

return M
