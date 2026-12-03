-- =============================================================================
--  Project/menu.lua
--
--  【这个文件干什么】
--  主菜单的输入与绘制。
--
--  【没有“读取进度”】
--  这个 WAG 没有存档，也没有书签；主菜单只有开始 / 设置 / 退出。
--
--  【它不做什么】
--  不保存剧情，不直接改故事状态；动作通过 app 暴露的方法执行。
-- =============================================================================

-- 输入模块提供“动作名 → 键/鼠标”的查询；这里不直接认 scancode。
local input = require("WagLib.input")

-- 模块被 require 时收到模块名（如 "Project.menu"）；取出 "Project"。
-- :match 等价于 string.match；模式见 main.lua 的说明。
local PREFIX = (...):match("^(.*)%.[^.]+$")

-- 动态 require 同目录的 ui.lua，避免把 "Project.ui" 写死。
local ui = require(PREFIX .. ".ui")

-- 模块表；最后 return M。
local M = {}

-- 菜单项数组。Lua 数组下标从 1 开始；#M.ITEMS 取长度 3。
M.ITEMS = { "开始游戏", "设置", "退出游戏" }

-- 统一的按钮布局：
--   3 个按钮，水平中心 0，顶部 y=110，宽 360，高 64，间隔 22。
-- 修改这些数字就是最直接的菜单排版调参。
function M.layout()
    return ui.stack(#M.ITEMS, 0.0, 110.0, 360.0, 64.0, 22.0)
end

-- 主菜单逻辑更新。
function M.update(app)
    -- 先算一次布局；draw 用同一份数值，避免“看到的”和“点到的”不一致。
    local rects = M.layout()

    -- 鼠标 hover：指针在哪个按钮上，就把键盘选中项也移过去。
    for i = 1, #rects do
        if ui.hover(rects[i].x, rects[i].y, rects[i].w, rects[i].h) then
            app.menu_index = i
        end
    end

    -- 上移：先减 2 再取模再加 1，这样在第 1 项按上会绕到最后一项。
    -- 例：3 项、当前 1 → (1-2)%3+1 = 3。
    if input.press("up") then
        app.menu_index = (app.menu_index - 2) % #M.ITEMS + 1
    -- 下移：直接加 1 取模；当前 3 → 3%3+1 = 1。
    elseif input.press("down") then
        app.menu_index = app.menu_index % #M.ITEMS + 1
    end

    -- confirm 是 Z / 回车 / 鼠标左键的并集（见 app.lua 的 bind_input）。
    if input.press("confirm") then
        -- 记下当前项；这个局部变量后面只读，方便阅读。
        local i = app.menu_index
        if i == 1 then
            -- 开始游戏：从故事起点重新进入。
            app.start_new_game()
        elseif i == 2 then
            -- 打开设置；返回目标记成 "menu"，设置页返回时回到这里。
            app.open_settings("menu")
        else
            -- 退出游戏：只发引擎退出请求，不直接 os.exit。
            app.quit()
        end
    end
end

-- 主菜单绘制。
function M.draw(app)
    -- 铺背景；颜色来自当前设置调色板。
    ui.background()
    -- 大标题；y=330 是世界坐标，+y 向上。
    ui.center_text(ui.FONT_TITLE, "真·文字冒险", 330.0, ui.palette.text)
    -- 副标题。
    ui.center_text(ui.FONT_UI, "雨夜的门", 250.0, ui.palette.text)

    -- 与 update 使用同一套按钮矩形。
    local rects = M.layout()
    for i = 1, #rects do
        local r = rects[i]
        -- 第 i 项是否是当前选中项；传布尔值给 button 画蓝色高亮。
        ui.button(M.ITEMS[i], r.x, r.y, r.w, r.h, app.menu_index == i)
    end

    -- 底部操作提示。
    ui.center_text(ui.FONT_UI,
        "方向键选择，Z / 回车确认，鼠标左键也可以",
        -380.0, ui.palette.text)
end

-- 返回模块表。
return M
