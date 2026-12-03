-- =============================================================================
--  Project/palette.lua
--
--  颜色字典：项目里所有可见颜色只在这里定义。
--
--  【这里只放颜色】
--    背景、文字、按钮常态、按钮 hover/选中、按钮文字。
--    不负责排版、不负责输入、不直接画东西。
--
--  【设置怎么接】
--    settings.lua 只保存“每个颜色项当前选了哪个 key”；
--    真正把 key 解析成 0xAARRGGBB 的工作在这里。
-- =============================================================================

local M = {}

-- 每个颜色项：
--   id      语义名（ui / settings 用）
--   label   设置界面显示名
--   default 默认 key
--   values  可选值
--
-- 所有颜色统一用 0xAARRGGBB。
M.OPTIONS = {
    {
        id = "text",
        label = "文字颜色",
        default = "black",
        values = {
            { key = "black", label = "黑色", color = 0xFF000000 },
            { key = "white", label = "白色", color = 0xFFFFFFFF },
        },
    },
    {
        id = "bg",
        label = "背景颜色",
        default = "gray",
        values = {
            { key = "white", label = "白色", color = 0xFFFFFFFF },
            { key = "gray",  label = "灰色", color = 0xFF808080 },
            { key = "black", label = "黑色", color = 0xFF000000 },
        },
    },
    {
        id = "button_bg",
        label = "按钮常态色",
        default = "slate",
        values = {
            { key = "slate",  label = "岩灰", color = 0xFF4A4A55 },
            { key = "charcoal", label = "炭黑", color = 0xFF25252C },
            { key = "sand",   label = "沙色", color = 0xFF8C7A64 },
        },
    },
    {
        id = "button_hover_bg",
        label = "按钮高亮色",
        default = "blue",
        values = {
            { key = "blue",  label = "蓝色", color = 0xFF3A6EA5 },
            { key = "teal",  label = "青色", color = 0xFF2F7F7A },
            { key = "amber", label = "琥珀", color = 0xFFB07A32 },
        },
    },
    {
        id = "button_text",
        label = "按钮文字色",
        default = "white",
        values = {
            { key = "white", label = "白色", color = 0xFFFFFFFF },
            { key = "black", label = "黑色", color = 0xFF000000 },
        },
    },
}

-- id -> option，避免每次线性查找。
local option_by_id = {}
for i = 1, #M.OPTIONS do
    option_by_id[M.OPTIONS[i].id] = M.OPTIONS[i]
end

-- 当前每个颜色项的 key 与解析后的颜色。
M.keys = {}
M.colors = {}

local function option_of(id)
    return option_by_id[id]
end

local function value_of(opt, key)
    for i = 1, #opt.values do
        if opt.values[i].key == key then
            return opt.values[i]
        end
    end
    return nil
end

--- 取某个颜色项的定义（设置界面用）。
function M.option(id)
    return option_of(id)
end

--- 某个颜色项的可选值。
function M.values(id)
    local opt = option_of(id)
    if opt == nil then
        return nil
    end
    return opt.values
end

--- 当前 key；未知 id 返回 nil。
function M.key(id)
    return M.keys[id]
end

--- 当前颜色；未知 id 返回 nil。
function M.get(id)
    return M.colors[id]
end

--- 设置一个颜色项；key 不存在时回默认值。
function M.set_key(id, key)
    local opt = option_of(id)
    if opt == nil then
        return false
    end
    local v = value_of(opt, key)
    if v == nil then
        v = value_of(opt, opt.default)
    end
    M.keys[id] = v.key
    M.colors[id] = v.color
    return true
end

--- 把某个颜色项的 key 循环移动 delta 步。
function M.cycle(id, delta)
    local opt = option_of(id)
    if opt == nil then
        return nil
    end
    local current = M.keys[id]
    local index = 1
    for i = 1, #opt.values do
        if opt.values[i].key == current then
            index = i
            break
        end
    end
    index = ((index - 1 + (delta or 1)) % #opt.values) + 1
    M.set_key(id, opt.values[index].key)
    return opt.values[index].key
end

--- 某个 key 的显示名。
function M.label(id, key)
    local opt = option_of(id)
    if opt == nil then
        return ""
    end
    local v = value_of(opt, key)
    return v and v.label or ""
end

--- 恢复到默认颜色。
function M.reset()
    for i = 1, #M.OPTIONS do
        M.set_key(M.OPTIONS[i].id, M.OPTIONS[i].default)
    end
end

--- 给 UI 层的一份快照；ui.apply_palette 消费它。
function M.snapshot()
    return {
        bg = M.colors.bg,
        text = M.colors.text,
        button_bg = M.colors.button_bg,
        button_hover_bg = M.colors.button_hover_bg,
        button_selected_bg = M.colors.button_hover_bg,
        button_text = M.colors.button_text,
        -- 选中按钮的文字保持白色，避免用户把常态文字改成黑色后选中态看不清。
        button_text_selected = 0xFFFFFFFF,
    }
end

M.reset()

return M
