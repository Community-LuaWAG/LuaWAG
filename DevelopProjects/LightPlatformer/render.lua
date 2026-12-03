-- =============================================================================
--  Project/render.lua
--
--  绘制层：
--    · 背景、悬崖、中间平台、开关、终点
--    · 球体自机（复用 SeedGame 的 circle / glow shader）
--    · wag.light 光源提交
--    · 菜单 / HUD / 过关文字
--
--  这里不修改世界状态。世界怎么变，由 world.lua 决定。
-- =============================================================================

local PREFIX = (...):match("^(.*)%.[^.]+$")
local font = require("Lumi.Basic.font")
local shader = require("Lumi.Basic.shader")
local levels = require(PREFIX .. ".levels")

local M = {}

M.FONT_TITLE = "lp_title"
M.FONT_UI = "lp_ui"
M.FONT_SMALL = "lp_small"

local UI_LAYER = 1000000
local HUD_LAYER = 1100000
local OVERLAY_LAYER = 1200000

-- 颜色用 0xAARRGGBB；shader 的 u_params 用 4 个 0..1 浮点。
local COLORS = {
    text = 0xFFFFFFFF,
    text_dim = 0xFFB8C4D0,
    button = { 0.18, 0.20, 0.25, 0.92 },
    button_hot = { 0.22, 0.55, 0.82, 1.0 },
    switch_off = { 0.30, 0.30, 0.34, 1.0 },
    switch_on = { 0.35, 0.95, 0.70, 1.0 },
    goal = { 1.0, 0.82, 0.36, 1.0 },
    player = { 0.62, 0.92, 1.0, 1.0 },
    glow = { 0.35, 0.78, 1.0, 0.22 },
    red_flash = { 0.80, 0.08, 0.08, 0.38 },
    overlay = { 0.02, 0.03, 0.06, 0.78 },
}

local function world_box(x, y, w, h)
    local fw, fh = wag.space.get_frame_size()
    -- x/y 是矩形左下角；y 向上。
    local sx = (x + levels.WORLD_W * 0.5) / levels.WORLD_W * fw
    local sy = (levels.WORLD_H * 0.5 - (y + h)) / levels.WORLD_H * fh
    return sx, sy, w / levels.WORLD_W * fw, h / levels.WORLD_H * fh
end

local function draw_world_box(handle, x, y, w, h, params, layer, z)
    local sx, sy, sw, sh = world_box(x, y, w, h)
    shader.draw_box(handle, sx, sy, sw, sh, params, layer, z or 0.0)
end

local function draw_glow(x, y, w, h, color, layer)
    wag.draw.set_state { blend = "Add" }
    draw_world_box(M.glow, x, y, w, h, color, layer or -3000, 0.0)
    wag.draw.reset_state("blend")
end

local function draw_rect(x, y, w, h, color, layer)
    local sx, sy, sw, sh = world_box(x, y, w, h)
    shader.draw_box(M.rect, sx, sy, sw, sh, color, layer or UI_LAYER, 0.0)
end

local function draw_button(label, x, y, w, h, hot)
    local color = hot and COLORS.button_hot or COLORS.button
    draw_rect(x, y, w, h, color, UI_LAYER)
    font.draw(M.FONT_UI, label, x + w * 0.5, y + h * 0.5 - 15.0, {
        color = COLORS.text,
        align = "center",
        layer = UI_LAYER + 1,
    })
end

function M.init(asset_dir)
    -- 背景与地形直接复用 SeedGame 的 shader。
    M.bg = shader.load("lp_bg", asset_dir .. "/shaders/bg.glsl")
    M.map = shader.load("lp_map", asset_dir .. "/shaders/map.glsl")
    M.circle = shader.load("lp_circle", asset_dir .. "/shaders/circle.glsl")
    M.glow = shader.load("lp_glow", asset_dir .. "/shaders/glow.glsl")
    M.rect = shader.load("lp_rect", asset_dir .. "/shaders/ui_rect.glsl")

    -- 光通道使用自己的 light.vs / light.fs。
    wag.light.load_shader(asset_dir .. "/shaders")

    local font_path = asset_dir .. "/江西拙楷2.0.ttf"
    font.load(M.FONT_TITLE, font_path, 64)
    font.load(M.FONT_UI, font_path, 30)
    font.load(M.FONT_SMALL, font_path, 23)
end

-- 菜单按钮的矩形；app 和 draw 共用。
function M.menu_rects()
    local rects = {}
    for i = 1, 3 do
        local y = 100.0 - (i - 1) * 92.0
        rects[i] = { x = -260.0, y = y, w = 520.0, h = 68.0 }
    end
    return rects
end

function M.draw_menu(app)
    local fw, fh = wag.space.get_frame_size()
    shader.draw_fullscreen(M.bg, fw, fh, nil, shader.layer.background, 0.0)

    font.draw(M.FONT_TITLE, "光照平台", 0.0, 330.0, {
        color = COLORS.text, align = "center", layer = UI_LAYER,
    })
    font.draw(M.FONT_UI, "踩下按钮，灯只亮五秒", 0.0, 250.0, {
        color = COLORS.text_dim, align = "center", layer = UI_LAYER,
    })

    local rects = M.menu_rects()
    local labels = { "开始游戏", "回放", "退出" }
    for i = 1, #rects do
        local r = rects[i]
        draw_button(labels[i], r.x, r.y, r.w, r.h, app.menu_index == i)
    end

    if app.menu_status ~= "" then
        font.draw(M.FONT_SMALL, app.menu_status, 0.0, -210.0, {
            color = COLORS.text_dim, align = "center", layer = UI_LAYER,
        })
    end
    font.draw(M.FONT_SMALL,
        "方向键选择，Z / 回车确认。空中只有一次跳。",
        0.0, -390.0, {
            color = COLORS.text_dim, align = "center", layer = UI_LAYER,
        })
end

local function draw_cliff(cliff)
    local h = cliff.top - cliff.bottom
    draw_world_box(M.map, cliff.x, cliff.bottom, cliff.w, h, nil, -1000, 0.0)
end

local function draw_middle(gap)
    if not gap.active then
        return
    end
    local m = gap.middle
    draw_glow(m.x - 30.0, m.top - 40.0, m.w + 60.0, 90.0,
        COLORS.glow, -3000)
    draw_world_box(M.map, m.x, m.bottom or (m.top - m.h), m.w, m.h, nil, -900, 0.0)
end

local function draw_switch(gap, app)
    local s = gap.switch
    local on = gap.timer > 0.0
    draw_rect(s.x, s.top - s.h, s.w, s.h,
        on and COLORS.switch_on or COLORS.switch_off, 10)
    if on then
        draw_glow(s.x - 18.0, s.top - 16.0, s.w + 36.0, 46.0,
            { 0.25, 0.9, 0.65, 0.20 }, -2800)
    end
    if on then
        font.draw(M.FONT_SMALL, string.format("%.1fs", gap.timer),
            s.x + s.w * 0.5, s.top + 32.0, {
            color = COLORS.text, align = "center", layer = UI_LAYER,
        })
    end
end

local function draw_goal(world)
    local g = world.level.goal
    draw_glow(g.x - 24.0, g.top - 10.0, g.w + 48.0, g.h + 50.0,
        COLORS.goal, -2800)
    draw_rect(g.x, g.top, g.w, g.h, COLORS.goal, 20)
end

local function draw_player(world)
    local p = world.player
    draw_glow(p.x - p.r * 1.7, p.y - p.r * 1.7, p.r * 3.4, p.r * 3.4,
        { 0.40, 0.88, 1.0, 0.22 }, -200)
    draw_world_box(M.circle, p.x - p.r, p.y - p.r, p.r * 2.0, p.r * 2.0,
        COLORS.player, 100, 0.0)
end

-- 把当前亮着的 gap 交给光照通道。
-- 光的参数和 world.lua 用的 gap.light 是同一份。
local function submit_lights(world)
    wag.light.band { id = "world", from = -1000000, to = 1000000 }
    for i = 1, #world.level.gaps do
        local g = world.level.gaps[i]
        if g.timer > 0.0 and g.active then
            wag.light.add {
                kind = "point",
                x = g.light.x,
                y = g.light.y,
                radius = g.light.radius,
                color = g.light.color,
                intensity = 1.15,
                layer = 0,
                reach = "below",
                depth = 0,
                softness = 2.0,
                falloff = 1.0,
            }
        end
    end
    wag.light.commit("world")
end

local function draw_hud(world, app)
    local level = world.level
    font.draw(M.FONT_SMALL,
        string.format("关卡 %d / %d  %s", world.level_index, #levels.LEVELS, level.name),
        -900.0, 500.0, {
            color = COLORS.text, align = "left", layer = UI_LAYER,
        })
    font.draw(M.FONT_SMALL,
        string.format("死亡 %d", world.deaths),
        -900.0, 465.0, {
            color = COLORS.text_dim, align = "left", layer = UI_LAYER,
        })

    local g = world.next_gap()
    if g ~= nil and g.timer > 0.0 then
        font.draw(M.FONT_SMALL, string.format("灯：%.1f 秒", g.timer),
            820.0, 500.0, {
            color = COLORS.text, align = "right", layer = UI_LAYER,
        })
    else
        font.draw(M.FONT_SMALL, "踩下按钮开灯", 820.0, 500.0, {
            color = COLORS.text_dim, align = "right", layer = UI_LAYER,
        })
    end

    local hint = "左 / 右 移动    Z / 空格 跳    ESC 菜单"
    if app.replay_mode then
        hint = string.format("回放 %.1f%%    ESC 菜单", app.replay_percent or 0.0)
    end
    font.draw(M.FONT_SMALL, hint, 0.0, -500.0, {
        color = COLORS.text_dim, align = "center", layer = UI_LAYER,
    })
end

local function draw_death_flash(world)
    if world.death_flash <= 0.0 then
        return
    end
    local alpha = math.min(0.38, world.death_flash * 0.54)
    draw_rect(-960.0, -540.0, 1920.0, 1080.0,
        { 0.8, 0.08, 0.08, alpha }, OVERLAY_LAYER)
    font.draw(M.FONT_UI, "掉下去了，重来", 0.0, -40.0, {
        color = COLORS.text, align = "center", layer = OVERLAY_LAYER + 1,
    })
end

function M.draw_game(world, app)
    local fw, fh = wag.space.get_frame_size()
    shader.draw_fullscreen(M.bg, fw, fh, nil, shader.layer.background, 0.0)

    -- 世界几何。
    for i = 1, #world.level.cliffs do
        draw_cliff(world.level.cliffs[i])
    end
    for i = 1, #world.level.gaps do
        draw_middle(world.level.gaps[i])
    end
    for i = 1, #world.level.gaps do
        draw_switch(world.level.gaps[i], app)
    end
    draw_goal(world)
    draw_player(world)

    -- 世界已经提交完毕，现在提交光；之后只画 UI。
    submit_lights(world)

    draw_hud(world, app)
    draw_death_flash(world)
end

function M.draw_level_clear(world, app)
    M.draw_game(world, app)
    draw_rect(-960.0, -540.0, 1920.0, 1080.0, COLORS.overlay, OVERLAY_LAYER)
    font.draw(M.FONT_TITLE, "过关", 0.0, 100.0, {
        color = COLORS.text, align = "center", layer = OVERLAY_LAYER + 1,
    })
    font.draw(M.FONT_UI,
        string.format("第 %d 关完成", world.level_index),
        0.0, 20.0, {
            color = COLORS.text_dim, align = "center", layer = OVERLAY_LAYER + 1,
        })
    font.draw(M.FONT_SMALL, "下一关马上开始", 0.0, -70.0, {
        color = COLORS.text_dim, align = "center", layer = OVERLAY_LAYER + 1,
    })
end

function M.draw_game_clear(world, app)
    M.draw_game(world, app)
    draw_rect(-960.0, -540.0, 1920.0, 1080.0, COLORS.overlay, OVERLAY_LAYER)
    font.draw(M.FONT_TITLE, "全部通过", 0.0, 120.0, {
        color = COLORS.text, align = "center", layer = OVERLAY_LAYER + 1,
    })
    font.draw(M.FONT_UI,
        string.format("三关完成，死亡 %d 次", world.deaths),
        0.0, 30.0, {
            color = COLORS.text_dim, align = "center", layer = OVERLAY_LAYER + 1,
        })
    if app.replay_mode then
        font.draw(M.FONT_SMALL, "回放结束", 0.0, -60.0, {
            color = COLORS.text_dim, align = "center", layer = OVERLAY_LAYER + 1,
        })
    else
        font.draw(M.FONT_SMALL, "Z / 回车 返回主菜单（rep 已保存）", 0.0, -60.0, {
            color = COLORS.text_dim, align = "center", layer = OVERLAY_LAYER + 1,
        })
    end
end

return M
