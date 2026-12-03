-- =============================================================================
--  Project/settings.lua
--
--  玩家偏好，不保存剧情。
--
--  【存什么】
--    音量、文字速度、以及 palette.lua 里每个颜色项选中的 key。
--
--  【不存什么】
--    当前结点、选择、剧情状态。
--    所以删掉设置文件只会恢复默认外观，不会给玩家“回到过去”的能力。
--
--  【颜色字典在哪里】
--    真正的颜色值在 palette.lua；这里只保存“选了哪个 key”。
-- =============================================================================

local resolve = require("WagLib.resolve")
local wordadv = require("Lumi.WordAdvGamelib")

local PREFIX = (...):match("^(.*)%.[^.]+$")
local palette = require(PREFIX .. ".palette")

local M = {}

M.PATH = resolve.luminosa_dir() .. "/Project/wordadv.settings"

-- 音量档位；当前项目没有音频，数值只存起来给以后用。
M.VOLUME_STEPS = { 0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100 }

-- 文字速度档位（字/秒）。
M.SPEED_STEPS = { 18, 32, 60 }

-- 颜色项：palette id → settings 字段名。
M.COLOR_FIELDS = {
    { id = "text",            field = "text_color",       save = "text_color" },
    { id = "bg",              field = "bg_color",         save = "bg_color" },
    { id = "button_bg",       field = "button_bg",        save = "button_bg" },
    { id = "button_hover_bg", field = "button_hover_bg",  save = "button_hover_bg" },
    { id = "button_text",     field = "button_text",      save = "button_text" },
}

local function color_field(id)
    for i = 1, #M.COLOR_FIELDS do
        if M.COLOR_FIELDS[i].id == id then
            return M.COLOR_FIELDS[i]
        end
    end
    return nil
end

-- 在数字数组里找最接近 value 的下标；用于读取旧设置或容错。
local function nearest_index(list, value)
    local best = 1
    local dist = math.abs(list[1] - value)
    for i = 2, #list do
        local d = math.abs(list[i] - value)
        if d < dist then
            best = i
            dist = d
        end
    end
    return best
end

--- 默认值：坐标/音量/颜色 key。
function M.defaults()
    M.volume = 60
    M.text_speed = 32

    for i = 1, #M.COLOR_FIELDS do
        local f = M.COLOR_FIELDS[i]
        local opt = palette.option(f.id)
        M[f.field] = opt.default
    end
end

--- 颜色项的可选值（设置界面用）。
function M.option_values(id)
    return palette.values(id)
end

--- 颜色项当前 key 对应的显示名。
function M.color_label(id)
    local f = color_field(id)
    if f == nil then
        return ""
    end
    return palette.label(id, M[f.field])
end

--- 把设置里与运行时有关的部分应用出去。
function M.apply()
    wordadv.set_speed(M.text_speed)
    for i = 1, #M.COLOR_FIELDS do
        local f = M.COLOR_FIELDS[i]
        palette.set_key(f.id, M[f.field])
    end
end

--- 循环切换某个颜色项。
function M.cycle_color(id, delta)
    local f = color_field(id)
    if f == nil then
        return
    end
    palette.set_key(id, M[f.field])
    palette.cycle(id, delta)
    M[f.field] = palette.key(id)
end

-- 音量按档位前后移动，并在两端夹住。
function M.cycle_volume(delta)
    local i = nearest_index(M.VOLUME_STEPS, M.volume)
    i = math.max(1, math.min(#M.VOLUME_STEPS, i + (delta or 1)))
    M.volume = M.VOLUME_STEPS[i]
end

-- 文字速度按档位前后移动，并立即通知增强库。
function M.cycle_speed(delta)
    local i = nearest_index(M.SPEED_STEPS, M.text_speed)
    i = math.max(1, math.min(#M.SPEED_STEPS, i + (delta or 1)))
    M.text_speed = M.SPEED_STEPS[i]
    wordadv.set_speed(M.text_speed)
end

--- 读取设置文件；不存在或损坏时回默认值。
function M.load()
    M.defaults()

    local f = io.open(M.PATH, "rb")
    if f == nil then
        M.apply()
        return false
    end

    local parsed = {}
    for line in f:lines() do
        local k, v = line:match("^([%w_]+)=(.*)$")
        if k ~= nil then
            parsed[k] = v
        end
    end
    f:close()

    if parsed.volume ~= nil then
        local n = tonumber(parsed.volume)
        if n ~= nil then
            M.volume = math.max(0, math.min(100, n))
        end
    end
    if parsed.text_speed ~= nil then
        local n = tonumber(parsed.text_speed)
        if n ~= nil then
            M.text_speed = n
        end
    end

    for i = 1, #M.COLOR_FIELDS do
        local cf = M.COLOR_FIELDS[i]
        local v = parsed[cf.save]
        if v ~= nil then
            -- palette.set_key 会把非法 key 回退到默认值。
            palette.set_key(cf.id, v)
            M[cf.field] = palette.key(cf.id)
        end
    end

    -- 速度 / 音量取最接近的合法档位，而不是直接信任文件。
    M.text_speed = M.SPEED_STEPS[nearest_index(M.SPEED_STEPS, M.text_speed)]
    M.volume = M.VOLUME_STEPS[nearest_index(M.VOLUME_STEPS, M.volume)]
    M.apply()
    return true
end

--- 写盘。只写偏好，不写剧情。
function M.save()
    local f, err = io.open(M.PATH, "wb")
    if f == nil then
        return false, tostring(err)
    end

    f:write("version=2\n")
    f:write("volume=", tostring(M.volume), "\n")
    f:write("text_speed=", tostring(M.text_speed), "\n")
    for i = 1, #M.COLOR_FIELDS do
        local cf = M.COLOR_FIELDS[i]
        f:write(cf.save, "=", tostring(M[cf.field]), "\n")
    end
    f:close()
    return true
end

return M
