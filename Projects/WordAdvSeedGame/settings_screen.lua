-- =============================================================================
--  Project/settings_screen.lua
--
--  设置界面的输入与绘制。
--
--  设置只改偏好：音量、文字速度、颜色字典里的颜色项。
--  不保存剧情、不保存当前结点。
-- =============================================================================

local input = require("WagLib.input")
local PREFIX = (...):match("^(.*)%.[^.]+$")
local ui = require(PREFIX .. ".ui")
local settings = require(PREFIX .. ".settings")

local M = {}

-- 颜色项在菜单里的顺序；显示名与可选值都来自 palette.lua。
M.COLOR_ITEMS = { "text", "bg", "button_bg", "button_hover_bg", "button_text" }

M.ITEMS = {
    "音量",
    "文字速度",
    "文字颜色",
    "背景颜色",
    "按钮常态色",
    "按钮高亮色",
    "按钮文字色",
    "保存设置",
    "返回",
}

-- 从主菜单进入设置。
function M.open(app, return_mode)
    app.mode = "settings"
    app.settings_return = return_mode or "menu"
    app.settings_index = 1
    app.settings_status = ""
    app.lock_input_frame = true
end

-- 九个按钮的纵向布局。
function M.layout()
    return ui.stack(#M.ITEMS, 0.0, 235.0, 520.0, 56.0, 10.0)
end

-- 第 i 项显示什么。
local function value_label(i)
    if i == 1 then
        return string.format("音量：%d%%", settings.volume)
    elseif i == 2 then
        return string.format("文字速度：%d 字/秒", settings.text_speed)
    elseif i >= 3 and i <= 7 then
        local id = M.COLOR_ITEMS[i - 2]
        local label = settings.color_label(id)
        -- 颜色项缺少定义时不要让设置页崩。
        if settings.option_values(id) == nil then
            return "颜色项未定义"
        end
        return M.ITEMS[i] .. "：" .. label
    elseif i == 8 then
        return "保存设置"
    else
        return "返回"
    end
end

-- 调整设置后立即应用。
local function apply_visuals(app)
    settings.apply()
    app.apply_palette()
end

function M.update(app)
    -- ESC / X 返回上一层；设置不会暂停剧情。
    if input.press("pause") or input.press("cancel") then
        app.mode = app.settings_return or "menu"
        app.lock_input_frame = true
        return
    end

    -- 鼠标 hover 同步键盘选中项。
    local rects = M.layout()
    for i = 1, #rects do
        if ui.hover(rects[i].x, rects[i].y, rects[i].w, rects[i].h) then
            app.settings_index = i
        end
    end

    if input.press("up") then
        app.settings_index = (app.settings_index - 2) % #M.ITEMS + 1
    elseif input.press("down") then
        app.settings_index = app.settings_index % #M.ITEMS + 1
    end

    local i = app.settings_index
    local changed = false

    -- 左右键调整前七项。
    if input.press("left") or input.press("right") then
        local delta = input.press("right") and 1 or -1
        if i == 1 then
            settings.cycle_volume(delta)
            changed = true
        elseif i == 2 then
            settings.cycle_speed(delta)
            changed = true
        elseif i >= 3 and i <= 7 then
            settings.cycle_color(M.COLOR_ITEMS[i - 2], delta)
            changed = true
        end
    end

    -- Z / 回车 / 左键确认。
    if input.press("confirm") then
        if i == 1 then
            settings.cycle_volume(1)
            changed = true
        elseif i == 2 then
            settings.cycle_speed(1)
            changed = true
        elseif i >= 3 and i <= 7 then
            settings.cycle_color(M.COLOR_ITEMS[i - 2], 1)
            changed = true
        elseif i == 8 then
            local ok, err = settings.save()
            app.settings_status = ok and "设置已保存"
                or ("保存失败：" .. tostring(err))
        else
            app.mode = app.settings_return or "menu"
            app.lock_input_frame = true
            return
        end
    end

    if changed then
        apply_visuals(app)
    end
end

function M.draw(app)
    ui.background()
    ui.center_text(ui.FONT_TITLE, "设置", 380.0, ui.palette.text)

    local rects = M.layout()
    for i = 1, #rects do
        local r = rects[i]
        ui.button(value_label(i), r.x, r.y, r.w, r.h,
            app.settings_index == i)
    end

    if app.settings_status ~= "" then
        ui.center_text(ui.FONT_UI, app.settings_status, -390.0, ui.palette.text)
    end
    ui.center_text(ui.FONT_UI,
        "方向键选择，左右调整，Z / 回车确认，X / ESC 返回",
        -450.0, ui.palette.text)
end

return M
