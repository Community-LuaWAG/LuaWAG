-- =============================================================================
--  KamishibaiLib/portrait.lua
--
--  一个立绘的绘制与两个动画。
--
--  【坐标】
--    character.x / character.y 是相对整帧宽高的比例；这样换分辨率不会
--    把人物甩出画面。每个角色可以给不同的 x / y，库不写死左右位置。
--
--  【动画】
--    竖直浮动和摇晃都调用 anim.lua，t 用 Stage 维护的帧号。
--
--  【颜色 / 透明度 / 混合】
--    tint 是 ARGB；alpha 与 tint 的 A 相乘。
--    blend 交给 draw.set_state，画完立刻 reset，避免粘住后面的绘制。
--    color_mode 也是绘制状态：普通彩图用 Mul；纯色剪影占位图用 Alphablend，
--    否则黑色像素乘任何 tint 仍然是黑色。
--
--  【旋转】
--    draw_vertices 是唯一能逐顶点给颜色和任意四点的入口；这里用
--    RenderTexture（WagLib 的用户词汇）传四个顶点。
-- =============================================================================

local anim = require("Lumi.KamishibaiLib.anim")
local layers = require("Lumi.KamishibaiLib.layers")

local M = {}

local function number_or(value, fallback)
    local n = tonumber(value)
    if n == nil then
        return fallback
    end
    return n
end

local function color_with_alpha(color, alpha)
    local c = number_or(color, 0xFFFFFFFF)
    local a = number_or(alpha, 1.0)
    if a < 0.0 then a = 0.0 end
    if a > 1.0 then a = 1.0 end
    local base_a = math.floor(c / 0x1000000) % 256
    local rgb = c % 0x1000000
    return math.floor(base_a * a + 0.5) * 0x1000000 + rgb
end

local function rotate_point(x, y, angle)
    local c = math.cos(angle)
    local s = math.sin(angle)
    return x * c - y * s, x * s + y * c
end

--- 新建一个立绘实例。
-- @param def      characters.lua 里的角色定义
-- @param image    { handle=, width=, height= }
-- @param override 可选的本次 beat 覆盖项
function M.new(def, image, override)
    local src = def or {}
    local out = {}
    for k, v in pairs(src) do
        out[k] = v
    end
    for k, v in pairs(override or {}) do
        out[k] = v
    end

    out.image = image
    out.x = number_or(out.x, 0.0)
    out.y = number_or(out.y, 0.0)
    out.height = number_or(out.height, 0.8)
    out.anchor_x = number_or(out.anchor_x, 0.5)
    out.anchor_y = number_or(out.anchor_y, 1.0)
    out.z = number_or(out.z, 0.0)
    out.alpha = number_or(out.alpha, 1.0)
    out.tint = number_or(out.tint, 0xFFFFFFFF)
    out.theta = number_or(out.theta, 0.0)
    out.visible = (out.visible ~= false)
    return out
end

--- 画一个立绘。
-- @param actor  M.new 返回的表
-- @param fw,fh  当前整帧像素尺寸
-- @param frame  Stage 维护的帧号
function M.draw(actor, fw, fh, frame)
    if actor == nil or actor.image == nil or not actor.visible then
        return
    end

    local image = actor.image
    local h = fh * actor.height
    local w = h * (image.width / image.height)
    local px = fw * actor.x
    local py = fh * actor.y

    local float = actor.float
    if float ~= nil then
        py = anim.float_y(py,
            number_or(float.amplitude, 0.0) * fh,
            number_or(float.omega, 0.0),
            frame,
            number_or(float.phase, 0.0))
    end

    local sway = actor.sway
    local theta = actor.theta
    if sway ~= nil then
        theta = anim.sway(theta,
            number_or(sway.amplitude, 0.0),
            number_or(sway.omega, 0.0),
            frame,
            number_or(sway.phase, 0.0))
    end

    local ax = actor.anchor_x
    local ay = actor.anchor_y
    -- 以锚点为原点：anchor_y = 1 时锚在底边，图像向上展开。
    -- top = ay*h，bottom = (ay-1)*h；不能写成 (1-ay)*h。
    local corners = {
        { -ax * w,          ay * h },
        { (1.0 - ax) * w,   ay * h },
        { (1.0 - ax) * w,   (ay - 1.0) * h },
        { -ax * w,          (ay - 1.0) * h },
    }

    local color = color_with_alpha(actor.tint, actor.alpha)
    local u0, v0 = 0.0, 0.0
    local u1, v1 = image.width, image.height
    local uvs = {
        { u0, v0 },
        { u1, v0 },
        { u1, v1 },
        { u0, v1 },
    }

    local v = {}
    for i = 1, 4 do
        local dx, dy = rotate_point(corners[i][1], corners[i][2], theta)
        v[i] = {
            x = px + dx,
            y = py + dy,
            z = 0.0,
            u = uvs[i][1],
            v = uvs[i][2],
            color = color,
        }
    end

    local state = {}
    if actor.blend ~= nil then
        state.blend = actor.blend
    end
    if actor.color_mode ~= nil then
        state.vertex_color = actor.color_mode
    end
    if next(state) ~= nil then
        wag.draw.set_state(state)
    end

    RenderTexture(image.handle, layers.portrait, actor.z, v[1], v[2], v[3], v[4])

    if next(state) ~= nil then
        wag.draw.reset_state()
    end
end

return M
