-- =============================================================================
--  Project/seedgame/game.lua
--
--  单屏平台/弹幕玩法：玩家、地图、BOSS、子弹、踩头、动态目标帧率。
--  主菜单、暂停菜单与结点切换在 menu.lua / main.lua。
-- =============================================================================

local PREFIX = (...):match("^(.*)%.[^.]+$")

local input = require("WagLib.input")
local audio = require("WagLib.audio")
local font = require("Lumi.Basic.font")
local shader = require("Lumi.Basic.shader")

local S = require(PREFIX .. ".state")
local replay = require(PREFIX .. ".replay")
local M = S.M
local WORLD_W, WORLD_H = S.WORLD_W, S.WORLD_H
local GRAVITY, MOVE_SPEED, JUMP_SPEED = S.GRAVITY, S.MOVE_SPEED, S.JUMP_SPEED
local GROUND = S.GROUND
local BULLET_CAP = S.BULLET_CAP

-- 把 {r,g,b,a}（0..1）转成引擎的 ARGB u32。
local function to_argb(color)
    local r = math.floor(math.max(0.0, math.min(1.0, color[1] or 1.0)) * 255.0 + 0.5)
    local g = math.floor(math.max(0.0, math.min(1.0, color[2] or 1.0)) * 255.0 + 0.5)
    local b = math.floor(math.max(0.0, math.min(1.0, color[3] or 1.0)) * 255.0 + 0.5)
    local a = math.floor(math.max(0.0, math.min(1.0, color[4] or 1.0)) * 255.0 + 0.5)
    return a * 0x1000000 + r * 0x10000 + g * 0x100 + b
end

-- 把世界坐标圆绘制成屏幕矩形。
-- 现在 circle.glsl 读逐顶点色；BOSS/玩家也走同一套顶点色。
local function draw_circle(handle, layer, x, y, r, color)
    local sx, sy, sw, sh = S.world_box(x, y, r * 2.0, r * 2.0)
    local c = to_argb(color)
    wag.draw.set_state { shader = handle }
    RenderTexture(0, layer, 0.0,
        { x = sx,      y = sy,      z = 0.0, u = 0.0, v = 0.0, color = c },
        { x = sx + sw, y = sy,      z = 0.0, u = 1.0, v = 0.0, color = c },
        { x = sx + sw, y = sy + sh, z = 0.0, u = 1.0, v = 1.0, color = c },
        { x = sx,      y = sy + sh, z = 0.0, u = 0.0, v = 1.0, color = c })
    wag.draw.set_state { shader = 0 }
end

-- -----------------------------------------------------------------------------
--  子弹批量绘制
--
--  draw_mesh 是三角形列表：一个四边形必须给 6 个顶点（两个三角形），
--  不是 4 个。这里每批最多 1024 颗子弹 → 6144 个顶点，一次 draw_mesh。
--
--  draw_mesh 不接受自定义 shader；它走引擎内建管线，内建管线本身就用
--  逐顶点色。因此子弹用一张白色圆图 + 顶点色，不再使用 circle shader。
--
--  【坐标空间】内建管线按**逻辑世界坐标**解释顶点；不是像素坐标。
--  所以这里直接用 b.x / b.y / b.r，不能再套 S.world_box()。
--  BOSS/玩家的 draw_circle 走自定义 shader，才使用像素坐标。
-- -----------------------------------------------------------------------------
local BULLET_BATCH = 1024
local BULLET_LAYER = 100
local bullet_vertices = {}

-- 两种 BOSS 弹幕的原色：radial 橙色，aimed 紫色。
-- draw_mesh 走内建管线，颜色来自逐顶点色；circle.png 只是白色圆遮罩。
local RADIAL_COLOR = { 1.0, 0.55, 0.25, 1.0 }   -- 橙
local AIMED_COLOR  = { 0.75, 0.55, 1.0, 1.0 }   -- 紫

local function bullet_vertex(index)
    local v = bullet_vertices[index]
    if v == nil then
        v = { x = 0.0, y = 0.0, z = 0.0, u = 0.0, v = 0.0, color = 0xFFFFFFFF }
        bullet_vertices[index] = v
    end
    return v
end

local function draw_bullet_mesh()
    local n_bullets = #M.bullets
    if n_bullets == 0 then
        return
    end

    wag.draw.set_state { shader = 0 }
    -- draw_mesh 的 u/v 是**纹理像素**，不是 0..1；必须用图片尺寸。
    local iw = M.bullet_image_w or 1.0
    local ih = M.bullet_image_h or 1.0
    local first = 1
    while first <= n_bullets do
        local count = math.min(BULLET_BATCH, n_bullets - first + 1)
        local slot = 1
        for k = 0, count - 1 do
            local b = M.bullets[first + k]
            -- 世界坐标：原点在中心，y 向上。四边形的上边是 y+r，下边是 y-r。
            local sx = b.x - b.r
            local sy = b.y + b.r
            local sw = b.r * 2.0
            local sh = b.r * 2.0
            local c = b.color_argb

            local v1 = bullet_vertex(slot)
            v1.x, v1.y, v1.z, v1.u, v1.v, v1.color = sx, sy, 0.0, 0.0, 0.0, c
            local v2 = bullet_vertex(slot + 1)
            v2.x, v2.y, v2.z, v2.u, v2.v, v2.color = sx + sw, sy, 0.0, iw, 0.0, c
            local v3 = bullet_vertex(slot + 2)
            v3.x, v3.y, v3.z, v3.u, v3.v, v3.color = sx + sw, sy - sh, 0.0, iw, ih, c
            -- 第二三角形：TL,BR,BL。
            local v4 = bullet_vertex(slot + 3)
            v4.x, v4.y, v4.z, v4.u, v4.v, v4.color = sx, sy, 0.0, 0.0, 0.0, c
            local v5 = bullet_vertex(slot + 4)
            v5.x, v5.y, v5.z, v5.u, v5.v, v5.color = sx + sw, sy - sh, 0.0, iw, ih, c
            local v6 = bullet_vertex(slot + 5)
            v6.x, v6.y, v6.z, v6.u, v6.v, v6.color = sx, sy - sh, 0.0, 0.0, ih, c

            -- 两个三角形：TL,TR,BR 和 TL,BR,BL。
            slot = slot + 6
        end

        wag.draw.draw_mesh(M.bullet_image, BULLET_LAYER, 0.0,
            unpack(bullet_vertices, 1, slot - 1))
        first = first + count
    end
end

-- 绘制叠加混合的光晕。
local function draw_glow(x, y, r, color)
    local sx, sy, sw, sh = S.world_box(x, y, r * 2.0, r * 2.0)
    wag.draw.set_state { blend = "Add" }
    shader.draw_box(M.glow, sx, sy, sw, sh, color, -3500, 0.0)
    wag.draw.reset_state("blend")
end

-- 清空子弹。子弹现在只有 Lua 数据，不再有碰撞代理。
local function clear_bullets()
    M.bullets = {}
end

-- 玩家重生：重置位置、无敌时间和弹幕。
local function respawn_player(reason)
    local p = M.player
    p.x, p.y = -880.0, 100.0
    p.vx, p.vy = 0.0, 0.0
    M.invuln = 2
    clear_bullets()
    M.deaths = M.deaths + 1
    wag.log.info("seedgame", string.format("respawn reason=%s deaths=%d", reason, M.deaths))
    if reason == "pit" or reason == "bullet" then
        audio.play_se("se_cancel00.wav", { volume = 0.5 })
    end
end

-- 创建一份 BOSS 数据。
local function make_boss(home_x, home_y, r, color, kind)
    return {
        x = home_x, y = home_y,
        home_x = home_x, home_y = home_y,
        r = r, color = color, kind = kind,
        active = true,
        respawn = 0.0,
        fire = 0.8,
        phase = 0.0,
    }
end

-- 创建两个 BOSS。碰撞不再需要容器代理。
local function setup_bosses()
    M.bosses = {
        make_boss(380.0, 120.0, 66.0, { 1.0, 0.55, 0.28, 1.0 }, "radial"),
        make_boss(-420.0, 250.0, 54.0, { 0.70, 0.45, 1.0, 1.0 }, "aimed"),
    }
end

-- 重置整局状态，开始新一局。
local function restart_game()
    M.player.x, M.player.y = -880.0, 300.0
    M.player.vx, M.player.vy = 0.0, 0.0
    M.score = 0
    M.deaths = 0
    M.time = 0.0
    M.score_timer = 0.0
    M.fps = 0.0
    M.fps_frames = 0
    M.fps_window_start = os.time()
    M.target_fps = 60
    wag.time.set_target_fps(60)
    M.invuln = 0.0
    clear_bullets()
    setup_bosses()
    wag.log.info("seedgame", "restart")
end

-- 更新玩家输入、重力、落地与掉坑。
local function update_player(dt, controls)
    local p = M.player
    local c = controls or {}
    local dir = 0.0
    if c.left then dir = dir - 1.0 end
    if c.right then dir = dir + 1.0 end
    p.vx = dir * MOVE_SPEED

    if c.jump then
        p.vy = JUMP_SPEED
        audio.play_se("se_ch02.wav", { volume = 0.35 })
    end

    p.x = p.x + p.vx * dt
    p.vx = 0.0

    local min_x = -WORLD_W * 0.5 + p.r
    local max_x = WORLD_W * 0.5 - p.r
    if p.x < min_x then p.x = min_x end
    if p.x > max_x then p.x = max_x end

    local old_bottom = p.y - p.r
    p.vy = p.vy + GRAVITY * dt
    p.y = p.y + p.vy * dt

    local max_y = WORLD_H * 0.5 - p.r
    if p.y > max_y then
        p.y = max_y
        if p.vy > 0.0 then p.vy = 0.0 end
    end

    if p.vy <= 0.0 then
        for i = 1, #GROUND do
            local g = GROUND[i]
            if p.x >= g.x1 and p.x <= g.x2 then
                local new_bottom = p.y - p.r
                if old_bottom >= g.top and new_bottom <= g.top then
                    p.y = g.top + p.r
                    p.vy = 0.0
                    break
                end
            end
        end
    end

    if p.y < -700.0 then
        respawn_player("pit")
    end
end

-- 生成一颗子弹。只创建 Lua 表，不创建碰撞容器。
-- 颜色在这里一次转成 ARGB，绘制时直接塞进逐顶点色。
local function spawn_bullet(x, y, vx, vy, r, color, owner)
    if #M.bullets >= BULLET_CAP then
        return
    end
    local b = {
        x = x, y = y, vx = vx, vy = vy,
        r = r, color = color, color_argb = to_argb(color),
        owner = owner,
    }
    M.bullets[#M.bullets + 1] = b
end

-- 按 BOSS 类型发射弹幕。
--
-- 【调参位置】
--   radial_count / aimed_count：每次开火的子弹数。
--   循环里的 260 / 300：子弹速度。
--   10.0 / 9.0：子弹半径。
--   下一次开火间隔在 update_bosses 的 b.fire = ... 一行。
--   每颗子弹的移动、边界、碰撞在 update_bullets。
--
-- 注意：发射数 × 开火频率 = 每秒生成量；真正占 CPU 的是“同时存活数”。
local RADIAL_COUNT = 24
local AIMED_HALF_COUNT = 8
local RADIAL_SPEED = 260.0
local AIMED_SPEED = 300.0

local function fire_boss(b)
    local p = M.player
    if b.kind == "radial" then
        for i = 1, RADIAL_COUNT do
            local a = b.phase + i * (math.pi * 2.0 / RADIAL_COUNT)
            spawn_bullet(b.x, b.y,
                math.cos(a) * RADIAL_SPEED, math.sin(a) * RADIAL_SPEED,
                10.0, RADIAL_COLOR, b)
        end
    else
        local base = math.atan2(p.y - b.y, p.x - b.x)
        for i = -AIMED_HALF_COUNT, AIMED_HALF_COUNT do
            local a = base + i * 0.18
            spawn_bullet(b.x, b.y,
                math.cos(a) * AIMED_SPEED, math.sin(a) * AIMED_SPEED,
                9.0, AIMED_COLOR, b)
        end
    end
end

-- 更新 BOSS 移动、开火、踩头与重生。
local function update_bosses(dt)
    local p = M.player
    for i = 1, #M.bosses do
        local b = M.bosses[i]
        if not b.active then
            b.respawn = b.respawn - dt
            if b.respawn <= 0.0 then
                b.active = true
                b.x, b.y = b.home_x, b.home_y
                b.phase = 0.0
                b.fire = 0.3
                wag.log.info("seedgame", "boss respawn")
            end
        else
            b.phase = b.phase + dt
            if b.kind == "radial" then
                b.y = b.home_y + math.sin(b.phase * 1.6) * 26.0
            else
                b.x = b.home_x + math.sin(b.phase * 0.9) * 150.0
                b.y = b.home_y + math.cos(b.phase * 1.3) * 20.0
            end

            b.fire = b.fire - dt
            if b.fire <= 0.0 then
                fire_boss(b)
                b.fire = (b.kind == "radial") and 1.15 or 0.9
            end

            local dx = p.x - b.x
            local dy = p.y - b.y
            local rr = p.r + b.r
            if dx * dx + dy * dy < rr * rr then
                if p.vy < 0.0 and p.y > b.y + b.r * 0.15 then
                    b.active = false
                    b.respawn = 7.0--BOSS重生间隔
                    M.score = M.score + 100
                    p.vy = 760.0
                    audio.play_se("se_bonus.wav", { volume = 0.55 })
                    wag.log.info("seedgame", "boss stomped")
                end
            end
        end
    end
end

-- 更新子弹位置并处理子弹碰撞。
--
-- 子弹不再有碰撞代理：
--   子弹 × BOSS：直接对 2 个 BOSS 做圆距离判断
--   子弹 × 玩家：沿用原来的 Lua 距离判断
-- 每帧只遍历一次 M.bullets，不做 object.step / wag.collide.check。
local function update_bullets(dt)
    local p = M.player
    for i = #M.bullets, 1, -1 do
        local b = M.bullets[i]
        b.x = b.x + b.vx * dt
        b.y = b.y + b.vy * dt

        local remove = b.dead or
            b.x < -1200.0 or b.x > 1200.0 or
            b.y < -800.0 or b.y > 800.0

        -- 子弹对 BOSS：只和发射者之外的 BOSS 判圆。
        if not remove then
            for j = 1, #M.bosses do
                local boss = M.bosses[j]
                if boss.active and boss ~= b.owner then
                    local dx = boss.x - b.x
                    local dy = boss.y - b.y
                    local rr = boss.r + b.r
                    if dx * dx + dy * dy < rr * rr then
                        b.dead = true
                        remove = true
                        break
                    end
                end
            end
        end

        if not remove then
            local dx = p.x - b.x
            local dy = p.y - b.y
            local rr = p.r + b.r
            if M.invuln <= 0.0 and dx * dx + dy * dy < rr * rr then
                respawn_player("bullet")
                return
            end
        end

        if remove then
            table.remove(M.bullets, i)
        end
    end
end

-- 绘制所有 BOSS 与子弹。
local function draw_bosses_and_bullets()
    for i = 1, #M.bosses do
        local b = M.bosses[i]
        if b.active then
            draw_glow(b.x, b.y, b.r * 2.2, { b.color[1], b.color[2], b.color[3], 0.22 })
            draw_circle(M.circle, 150, b.x, b.y, b.r, b.color)
        end
    end
    -- 所有子弹一次/几次 draw_mesh，而不是每颗一次 draw_circle。
    draw_bullet_mesh()
end

-- 按最近 BOSS 的距离计算目标帧率。
local function desired_target_fps()
    local p = M.player
    local nearest = 1e30
    for i = 1, #M.bosses do
        local b = M.bosses[i]
        if b.active then
            local dx = p.x - b.x
            local dy = p.y - b.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < nearest then nearest = d end
        end
    end
    if nearest >= 450.0 then
        return 60
    end
    local step = math.floor(nearest / 75.0)
    if step > 5 then step = 5 end
    return 30 + step * 5
end

-- 需要时应用新的目标帧率。
local function update_target_fps()
    local want = desired_target_fps()
    if want ~= M.target_fps then
        M.target_fps = want
        wag.time.set_target_fps(want)
        wag.log.info("seedgame", string.format("target fps -> %d", want))
    end
end

local game = {}

-- 开始一局；record=false 时进入回放。
function game.start(record)
    restart_game()
    if record == false then
        replay.stop()
    else
        replay.begin_recording()
    end
end

-- 清空游戏对象并停止回放。
function game.clear()
    replay.stop()
    M.bullets = {}
    M.bosses = {}
    M.pause_pending = false
    M.pause_image = nil
    M.fps = 60.0
    M.fps_frames = 0
    M.fps_window_start = os.time()
    M.target_fps = 60
    wag.time.set_target_fps(60)
end

-- 推进一帧玩法。
function game.update(dt, controls)
    replay.record(controls, dt)
    M.time = M.time + dt
    M.score_timer = M.score_timer + dt
    while M.score_timer >= 1.0 do
        M.score = M.score + 10
        M.score_timer = M.score_timer - 1.0
    end
    if M.invuln > 0.0 then
        M.invuln = M.invuln - dt
    end
    update_player(dt, controls)
    update_bosses(dt)
    update_bullets(dt)
    update_target_fps()

    -- 逻辑帧率 = 每秒实际执行了多少次 game.update。
    -- target_fps 只是“声明想跑多少”，不能拿来当实际值：
    --   · 渲染/逻辑跟不上时，实际帧数会低于 target
    --   · BOSS 主动减速时，target 本身会降低
    -- 这里用一秒钟的窗口统计实际帧数；窗口结束后才刷新 HUD。
    M.fps_frames = (M.fps_frames or 0) + 1
    local now = os.time()
    local started = M.fps_window_start or now
    local elapsed = now - started
    if elapsed >= 1 then
        M.fps = M.fps_frames / elapsed
        M.fps_frames = 0
        M.fps_window_start = now
    end
end

-- 绘制一帧游戏画面与 HUD。
function game.draw()
    local fw, fh = S.frame_size()
    if not M.logged_frame then
        M.logged_frame = true
        wag.log.info("seedgame", string.format("frame=%dx%d player=(%.1f,%.1f)",
            fw, fh, M.player.x, M.player.y))
    end

    shader.draw_fullscreen(M.bg, fw, fh, nil, -10000, 0.0)
    for i = 1, #GROUND do
        local g = GROUND[i]
        local cx = (g.x1 + g.x2) * 0.5
        local cy = (g.top + (-620.0)) * 0.5
        local sx, sy, sw, sh = S.world_box(cx, cy, g.x2 - g.x1, g.top - (-620.0))
        shader.draw_box(M.map, sx, sy, sw, sh, nil, -5000, 0.0)
    end

    draw_bosses_and_bullets()

    local p = M.player
    if M.invuln <= 0.0 or (math.floor(M.time * 16.0) % 2 == 0) then
        draw_glow(p.x, p.y, 150.0, { 0.25, 0.65, 1.0, 0.30 })
        draw_circle(M.circle, 200, p.x, p.y, p.r, { 0.55, 0.92, 1.0, 1.0 })
    end

    local hud = string.format("分数 %06d    死亡 %d", M.score, M.deaths)
    font.draw(S.UI_FONT, hud, -900.0, 500.0,
        { color = 0xFFFFFFFF, layer = S.UI_LAYER })
    if M.mode == "replay" or M.mode == "replay_pause" then
        local hud_w = font.measure(S.UI_FONT, hud)
        font.draw(S.UI_FONT, string.format("当前播放进度：%.1f%%", replay.progress(M.time)),
            -900.0 + hud_w + 24.0, 500.0,
            { color = 0xFFFFD080, layer = S.UI_LAYER })
    end
    -- 右下角：当前子弹数放在“BOSS正在减速时间”的左边。
    -- BOSS 文本即使不显示，也要按它的宽度留出占位，避免子弹数左右跳动。
    local slowdown_text = "BOSS正在减速时间"
    local slowdown_w = font.measure(S.UI_FONT, slowdown_text) or 0.0
    local bullet_count_right = 740.0 - slowdown_w - 24.0
    font.draw(S.UI_FONT, string.format("当前子弹数：%d", #M.bullets),
        bullet_count_right, -500.0,
        { color = 0xFFFFFFFF, align = "right", layer = S.UI_LAYER })

    if M.target_fps < 60 then
        font.draw(S.UI_FONT, slowdown_text,
            740.0, -500.0, { color = 0xFFFFB870, align = "right", layer = S.UI_LAYER })
    end
    font.draw(S.UI_FONT, string.format("逻辑帧率 %.1f", M.fps),
        900.0, -500.0, { color = 0xFF9FE0A0, align = "right", layer = S.UI_LAYER })
    font.draw(S.UI_FONT, "←/→ 移动   Z 跳跃   Esc 暂停",
        -900.0, -500.0, { color = 0xFFB8C8D8, layer = S.UI_LAYER })
end

-- 保存当前这局的单槽 rep。
function game.save_replay()
    local ok, err = replay.save()
    if ok then
        M.last_replay_saved = true
        return true
    end
    M.last_replay_saved = false
    wag.log.warn("seedgame", "save replay failed: " .. tostring(err))
    return false
end

return game





