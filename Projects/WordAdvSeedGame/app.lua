-- =============================================================================
--  Project/app.lua
--
--  【这个文件干什么】
--  项目状态机：主菜单 / 阅读 / 暂停 / 设置。
--
--  【没有存档】
--  任何“重新开始”都从故事起点重新走；没有结点恢复，也没有书签。
--
--  【为什么状态放在 APP 表里】
--  menu / settings_screen 都通过同一张 APP 表读当前状态、写当前状态。
--  这样不会出现“菜单以为在菜单、app 以为在阅读”的两份真相。
-- =============================================================================

-- 输入模块：动作名 → 键/鼠标。
local input = require("WagLib.input")

-- 增强库：负责文字结点与打字机；没有 UI。
local wordadv = require("Lumi.WordAdvGamelib")

-- 从模块名 "Project.app" 中取出 "Project"。
local PREFIX = (...):match("^(.*)%.[^.]+$")

-- 动态加载同目录模块；避免把 "Project.xxx" 写死。
local ui = require(PREFIX .. ".ui")
local menu = require(PREFIX .. ".menu")
local settings = require(PREFIX .. ".settings")
local settings_screen = require(PREFIX .. ".settings_screen")
local story = require(PREFIX .. ".story")
local palette = require(PREFIX .. ".palette")

-- 状态机表；最后 return APP。
local APP = {}

-- 绑定动作名。
-- 表构造器 { keys = {...}, mouse = {...} } 里，keys/mouse 是字段名。
-- 同一个动作可以同时绑键盘和鼠标；查询时按 OR 合并。
local function bind_input()
    -- Z / 回车 / 鼠标左键 = 确认。
    input.bind("confirm", { keys = { "Z", "RETURN" }, mouse = { 1 } })
    -- X = 取消 / 阅读中显示全文。
    input.bind("cancel",  { keys = { "X" } })
    -- ESC 只用于设置页返回；文字冒险没有暂停菜单。
    input.bind("pause",   { keys = { "ESCAPE" } })
    -- 方向键与 WASD 都可用。
    input.bind("up",      { keys = { "UP", "W" } })
    input.bind("down",    { keys = { "DOWN", "S" } })
    input.bind("left",    { keys = { "LEFT", "A" } })
    input.bind("right",   { keys = { "RIGHT", "D" } })
end

-- 把 settings 里的颜色同步给 UI 调色板。
function APP.apply_palette()
    ui.apply_palette(palette.snapshot())
end

-- 初始化：只调用一次（GameInit）。
function APP.init(asset_dir)
    -- 初始窗口与内部渲染分辨率统一为 1920×1080（不是 DIP）。
    wag.space.set_window_size(1920, 1080)
    wag.space.set_render_size(1920, 1080)
    -- 加载标题 / 正文 / UI 字体。
    ui.load(asset_dir)
    -- 读取玩家偏好；没有文件就使用默认值。
    settings.load()
    -- 把颜色应用给 UI。
    APP.apply_palette()
    -- 装配输入动作。
    bind_input()

    -- 初始状态：主菜单，第一项选中。
    APP.mode = "menu"
    APP.menu_index = 1
    -- 阅读时的分支选择下标。
    APP.choice_index = 1
    -- 当前可用分支；终点结点为空表。
    APP.choices = {}
    -- 切换模式后，下一帧不消费输入，避免穿透。
    APP.lock_input_frame = false
    -- 设置界面的“已保存 / 失败”提示。
    APP.settings_status = ""
end

-- 退出游戏。
function APP.quit()
    -- 退出没有用户词汇别名；这是引擎原语本身。
    -- 它只是“请求退出”，真正的关闭流程由引擎处理。
    wag.engine.exit()
end

-- 从故事入口开始新游戏。
function APP.start_new_game()
    APP.mode = "playing"
    -- 进入后第一帧不消费输入，避免开始键同时触发选项。
    APP.lock_input_frame = true
    -- story.start 是 story.lua 里定义的入口结点 id。
    APP.enter_node(story.start)
end

-- 进入一个故事结点。
function APP.enter_node(id)
    -- story.nodes 是“id → 结点表”的字典。
    local node = story.nodes[id]
    if node == nil then
        -- 数据错误：记录并退回主菜单，而不是让游戏卡死。
        wag.log.warn("WAG", "结点不存在：" .. tostring(id))
        APP.mode = "menu"
        APP.lock_input_frame = true
        return
    end

    -- 记录当前结点。
    APP.node_id = id
    APP.node = node
    -- 没有 choices 时用空表，后面统一按 #choices 判断。
    APP.choices = node.choices or {}
    -- 每次进入新结点都从第一个分支开始。
    APP.choice_index = 1
    -- 让增强库开始显示这一页正文（打字机重置）。
    wordadv.reveal(node.text)
end

-- 打开设置界面；return_mode 决定返回哪里。
function APP.open_settings(return_mode)
    settings_screen.open(APP, return_mode)
end

-- 阅读界面右下角的“返回主菜单”按钮。
-- 与 draw/update 共用同一组坐标。
function APP.back_button_rect()
    return { x = 660.0, y = -500.0, w = 260.0, h = 64.0 }
end

-- 计算当前分支按钮的矩形；与 draw 共用。
local function choice_layout()
    return ui.stack(#APP.choices, 0.0, -80.0, 520.0, 60.0, 16.0)
end

-- 执行第 i 个分支。
local function activate_choice(i)
    local c = APP.choices[i]
    -- 防御：越界时不跳转。
    if c ~= nil then
        -- c.next 是 story.lua 里写好的目标结点 id。
        APP.enter_node(c.next)
    end
end

-- 阅读中、正文显示完后的分支选择。
local function update_choices()
    -- 鼠标 hover 同步键盘选中项。
    local rects = choice_layout()
    for i = 1, #rects do
        if ui.hover(rects[i].x, rects[i].y, rects[i].w, rects[i].h) then
            APP.choice_index = i
        end
    end

    -- 上 / 下循环选择。
    if input.press("up") then
        APP.choice_index = (APP.choice_index - 2) % #APP.choices + 1
    elseif input.press("down") then
        APP.choice_index = APP.choice_index % #APP.choices + 1
    end

    -- 确认当前分支。
    if input.press("confirm") then
        activate_choice(APP.choice_index)
    end
end

-- 阅读状态的逻辑更新。
function APP.update_playing(info)
    -- 右下角“返回主菜单”按钮：与正文/选项分开，随时可用。
    local back = APP.back_button_rect()
    if ui.hover(back.x, back.y, back.w, back.h) and input.press("confirm") then
        APP.mode = "menu"
        APP.menu_index = 1
        APP.lock_input_frame = true
        return
    end

    -- X 在阅读中只做“显示全文”，不是回退。
    if input.press("cancel") then
        wordadv.skip()
    end

    -- 推进打字机；info.dtg 是逻辑帧秒数。
    wordadv.update(info.dtg)

    -- 没有分支 = 终点结点；终点只通过右下角按钮回主菜单。
    if #APP.choices == 0 then
        return
    end

    -- 正文还没显示完：确认键先跳过打字机。
    if not wordadv.is_complete() then
        if input.press("confirm") then
            wordadv.skip()
        end
        return
    end

    -- 正文显示完：处理分支选择。
    update_choices()
end

-- 总更新入口；MainFrameFunc 每逻辑帧调用。
function APP.update(info)
    -- 刚切模式的那一帧不消费输入，避免同一次确认穿透到下一层。
    if APP.lock_input_frame then
        APP.lock_input_frame = false
        return
    end

    -- 按当前模式分派；文字冒险没有暂停菜单。
    if APP.mode == "menu" then
        menu.update(APP)
    elseif APP.mode == "playing" then
        APP.update_playing(info)
    elseif APP.mode == "settings" then
        settings_screen.update(APP)
    end
end

-- -----------------------------------------------------------------------------
--  绘制
-- -----------------------------------------------------------------------------

-- 阅读界面的绘制。
local function draw_game()
    -- 背景。
    ui.background()
    -- 故事标题。
    ui.center_text(ui.FONT_TITLE, story.title, 360.0, ui.palette.text)

    -- wordadv.visible() 返回“当前应显示的文本”（打字机已显示的部分）。
    local text = wordadv.visible()
    -- 正文区域：x=-640，宽 1280，第一行基线 y=250。
    ui.text(ui.FONT_BODY, text, -640.0, 250.0, 1280.0,
        ui.palette.text, ui.LAYER_TEXT)

    -- 还没显示完时给提示。
    if not wordadv.is_complete() then
        ui.center_text(ui.FONT_UI, "Z / 回车 / 左键：显示全文",
            -380.0, ui.palette.text)
    end

    -- 有分支且正文显示完：画分支按钮。
    if #APP.choices > 0 and wordadv.is_complete() then
        local rects = choice_layout()
        for i = 1, #APP.choices do
            local r = rects[i]
            ui.button(APP.choices[i].label, r.x, r.y, r.w, r.h,
                APP.choice_index == i)
        end
        ui.center_text(ui.FONT_UI,
            "方向键选择，Z / 回车 / 左键确认",
            -380.0, ui.palette.text)
    end

    -- 右下角的唯一返回入口；文字冒险没有暂停菜单。
    local back = APP.back_button_rect()
    ui.button("返回主菜单", back.x, back.y, back.w, back.h, false)
end

-- 总绘制入口；MainRenderFunc 每渲染帧调用。
function APP.draw()
    if APP.mode == "menu" then
        menu.draw(APP)
    elseif APP.mode == "playing" then
        draw_game()
    elseif APP.mode == "settings" then
        settings_screen.draw(APP)
    end
end

-- 引擎暂停帧的绘制入口：保持当前页面，不进入暂停菜单。
function APP.draw_pause()
    APP.draw()
end

-- 导出状态机；main.lua 通过它接钩子。
return APP
