-- =============================================================================
--  Project/ui.lua
--
--  【这个文件干什么】
--  项目自己的 UI 层：
--    · 纯色矩形（背景 / 按钮底）；
--    · 中文 / 英文逐字换行；
--    · 多行文本绘制；
--    · 按钮 hover 与选中状态；
--    · 纵向按钮布局。
--
--  【它不做什么】
--  不做剧情、不做状态机、不做存档。
--  WordAdvGamelib 是纯文本结点库，它不画任何东西；画面全部在这里。
-- =============================================================================

-- 字体模块：负责 TTF 加载、度量、逐字绘制。
local font = require("Lumi.Basic.font")
-- 输入模块：提供动作名（confirm / up / down …）和鼠标逻辑坐标。
local input = require("WagLib.input")
-- 项目颜色字典；所有颜色只从 palette.lua 取。
local PREFIX = (...):match("^(.*)%.[^.]+$")
local palette = require(PREFIX .. ".palette")

-- M 是本模块的表；文件最后 return M，require 的调用者拿到它。
local M = {}

-- 字体名是“逻辑名”，不是文件路径；真正的路径在 M.load 里给。
-- 三个名字分别给标题、正文、按钮/提示使用。
M.FONT_TITLE = "wag_title"
M.FONT_BODY = "wag_body"
M.FONT_UI = "wag_ui"

-- 字体像素高度。改这三个数字是最直接的 UI 调参入口。
M.TITLE_SIZE = 64
M.BODY_SIZE = 32
M.UI_SIZE = 28

-- layer 是绘制排序键；数字越大越靠后画（越靠上）。
-- 这里把背景、正文、按钮、暂停遮罩分开，避免互相盖住。
M.LAYER_BG = 0
M.LAYER_TEXT = 100
M.LAYER_BUTTON = 200
M.LAYER_OVERLAY = 1000

-- 当前生效的颜色快照；只由 apply_palette 写入。
M.palette = palette.snapshot()

-- 载入三份同字体文件、不同像素大小的字体。
-- asset_dir 是本 Project 的资源目录（main.lua 拼好后传进来）。
function M.load(asset_dir)
    -- 标题：大号，菜单 / 设置 / 暂停标题。
    font.load(M.FONT_TITLE, asset_dir .. "/SourceHanSansSC-Regular.otf", M.TITLE_SIZE)
    -- 正文：故事文本。
    font.load(M.FONT_BODY, asset_dir .. "/SourceHanSansSC-Regular.otf", M.BODY_SIZE)
    -- UI：按钮文字和提示。
    font.load(M.FONT_UI, asset_dir .. "/SourceHanSansSC-Regular.otf", M.UI_SIZE)
end

-- 设置改变颜色后，把 palette 的快照应用到 UI。
function M.apply_palette(colors)
    M.palette = colors or palette.snapshot()
end

-- -----------------------------------------------------------------------------
--  一块纯色矩形（背景 / 按钮底）
-- -----------------------------------------------------------------------------
--
--  RenderTexture 是 WagLib.vocab 提供的用户词汇，指向 wag.draw.draw_vertices。
--  image = 0 表示引擎白纹理；四个顶点各自带 color，因此能画出纯色块。
function M.rect(x, y, w, h, color, layer)
    -- 逻辑坐标原点在屏幕中心、+y 向上；x2/y2 是右上角。
    local x2 = x + w
    local y2 = y + h
    -- 四个顶点以左下 → 右下 → 右上 → 左上的顺序传。
    -- 每个顶点是一个 Lua 表：{ x=, y=, z=, u=, v=, color= }。
    -- u/v 是纹理坐标；image=0 时 0..1 足够覆盖整张白纹理。
    RenderTexture(0, layer, 0.0,
        { x = x,  y = y,  z = 0.0, u = 0.0, v = 0.0, color = color },
        { x = x2, y = y,  z = 0.0, u = 1.0, v = 0.0, color = color },
        { x = x2, y = y2, z = 0.0, u = 1.0, v = 1.0, color = color },
        { x = x,  y = y2, z = 0.0, u = 0.0, v = 1.0, color = color })
end

-- 铺满逻辑渲染区（1920×1080）的背景。
-- 这里固定 1920×1080，是因为 Project 的 render 默认就是它；
-- 如果以后改 render，背景尺寸也要跟着改，或者从 viewport 读取。
function M.background()
    M.rect(-960.0, -540.0, 1920.0, 1080.0, M.palette.bg, M.LAYER_BG)
end

-- -----------------------------------------------------------------------------
--  中文 / 英文按字符换行
-- -----------------------------------------------------------------------------
--
--  font.measure 返回当前字体的宽度；这里逐字试排。
--  对第一版足够：不做英文单词级断行、不做富文本。
--  中文 UTF-8 一个字通常 3 字节，因此必须先按 UTF-8 字符切，不能按字节切。

-- 从字符串 s 的第 i 个字节开始，返回“一个完整 UTF-8 字符”和下一个起点。
-- Lua 5.1/LuaJIT 没有内置 utf8 库，所以这里手写首字节长度判断。
local function next_char(s, i)
    -- s:byte(i) 是第 i 个字节；nil 表示已经到字符串末尾。
    local b = s:byte(i)
    if b == nil then return nil, i end
    -- 默认 ASCII 占 1 字节；根据首字节高位判断多字节长度。
    local len = 1
    if b >= 0xF0 then len = 4
    elseif b >= 0xE0 then len = 3
    elseif b >= 0xC0 then len = 2 end
    -- 返回两个值：字符子串、下一字符的起始字节。
    -- 调用方用 `ch, i = next_char(...)` 同时接住两个返回值。
    return s:sub(i, i + len - 1), i + len
end

-- 对“一段没有换行符的文本”做逐字换行。
local function wrap_line(font_name, text, max_width)
    -- out 是结果行数组；current 是当前正在拼的行。
    local out = {}
    local current = ""
    -- 从第 1 个字节开始扫描。
    local i = 1
    while i <= #text do
        -- 先声明 ch，再用多重赋值同时更新 ch 和 i。
        local ch
        ch, i = next_char(text, i)
        -- 理论上不会发生；防御性判断。
        if ch == nil then break end
        -- 把下一个字符尝试接到当前行。
        local candidate = current .. ch
        -- font.measure 返回宽度；如果字体未加载返回 nil，用 or 0.0 兜底。
        local w = font.measure(font_name, candidate, 1.0) or 0.0
        -- 如果当前行非空且超宽，就把当前行收走，新字符另起一行。
        if current ~= "" and w > max_width then
            out[#out + 1] = current
            current = ch
        else
            current = candidate
        end
    end
    -- 循环结束后，最后一行也要收走。
    if current ~= "" then
        out[#out + 1] = current
    end
    return out
end

-- 对外接口：处理显式换行符 \n，再对每段调用 wrap_line。
function M.wrap(font_name, text, max_width)
    -- lines 收集最终所有行；start 是当前段在原文里的起点。
    local lines = {}
    local start = 1
    while true do
        -- :find 的第三个参数 true 表示“纯文本查找”，不让 \n 被当模式字符。
        local nl = text:find("\n", start, true)
        local part
        if nl == nil then
            -- 没有更多换行：剩下整段就是最后一段。
            part = text:sub(start)
        else
            -- 有换行：取到换行符之前的内容。
            part = text:sub(start, nl - 1)
        end
        -- 对这一段做自动换行。
        local piece = wrap_line(font_name, part, max_width)
        -- 空段落也要保留一个空行，保证故事里的空行排版不丢。
        if #piece == 0 then
            piece[1] = ""
        end
        -- 把这一段的每一行追加到总结果。
        for i = 1, #piece do
            lines[#lines + 1] = piece[i]
        end
        -- 没有换行符 = 已经处理完最后一段。
        if nl == nil then
            break
        end
        -- 跳过 \n，处理下一段。
        start = nl + 1
    end
    return lines
end

-- 字体行高；metrics 返回表，取 line_height。
function M.line_height(font_name)
    local m = font.metrics(font_name)
    -- 如果字体没加载，m 是 nil；用 and/or 给一个安全的默认值。
    return (m and m.line_height) or 32.0
end

--- 从 top 基线向下绘制多行文本。
function M.text(font_name, text, x, top, max_width, color, layer)
    -- 先把文本拆成行。
    local lines = M.wrap(font_name, text, max_width)
    -- 行高只取一次，循环里复用。
    local lh = M.line_height(font_name)
    -- 逐行绘制；第一行在 top，之后每行向下减一个行高。
    for i = 1, #lines do
        font.draw(font_name, lines[i], x, top - (i - 1) * lh, {
            -- 颜色由调用方给；设置界面可以切黑白。
            color = color,
            -- 左对齐，x 是左边界。
            align = "left",
            -- layer 省略时使用默认正文层。
            layer = layer or M.LAYER_TEXT,
        })
    end
    -- 返回行数，方便调用方知道文本占了几行。
    return #lines
end

-- 计算一段文本的总高度（行数 × 行高）。
function M.text_height(font_name, text, max_width)
    return #M.wrap(font_name, text, max_width) * M.line_height(font_name)
end

-- 居中绘制单行文本（标题、提示等）。
function M.center_text(font_name, text, y, color, layer)
    font.draw(font_name, text, 0.0, y, {
        color = color,
        -- 以 x=0 为中心对齐。
        align = "center",
        layer = layer or M.LAYER_TEXT,
    })
end

-- -----------------------------------------------------------------------------
--  按钮
-- -----------------------------------------------------------------------------

-- 判断鼠标是否在矩形内；mouse_pos 返回两个值 x, y，用多重赋值接住。
function M.hover(x, y, w, h)
    local mx, my = input.mouse_pos()
    -- Lua 的 and 返回最后一个真值；这里四个比较都为 true 才返回 true。
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

-- 画一个按钮：底、文字、选中 / hover 两种高亮。
function M.button(label, x, y, w, h, selected)
    -- hovered 是布尔值；鼠标在按钮内就变色。
    local hovered = M.hover(x, y, w, h)
    local bg
    if selected then
        -- 键盘选中：使用高亮蓝，保证不靠鼠标也看得见。
        bg = M.palette.button_selected_bg
    elseif hovered then
        -- 鼠标悬停：用户要求的蓝色。
        bg = M.palette.button_hover_bg
    else
        -- 常态。
        bg = M.palette.button_bg
    end
    -- 先画底，再画字；字在 BUTTON+1 层，保证在底上面。
    M.rect(x, y, w, h, bg, M.LAYER_BUTTON)
    font.draw(M.FONT_UI, label, x + w * 0.5, y + h * 0.5 - M.UI_SIZE * 0.5, {
        -- 选中时用选中文字色；否则用常态按钮文字色。
        color = selected and M.palette.button_text_selected or M.palette.button_text,
        -- 水平居中。
        align = "center",
        -- 比按钮底高一层。
        layer = M.LAYER_BUTTON + 1,
    })
    -- 返回 hover 状态；调用方目前不依赖它，但保留给以后做音效/动画。
    return hovered
end

--- 给一组纵向按钮统一布局：返回每项的矩形。
function M.stack(count, center_x, top_y, width, height, gap)
    -- rects[i] = { x=, y=, w=, h= }；i 从 1 开始。
    local rects = {}
    -- Lua 的数组下标从 1 开始；这里按按钮序号生成。
    for i = 1, count do
        rects[i] = {
            -- 横向以 center_x 为中心。
            x = center_x - width * 0.5,
            -- 纵向向下排：第 i 项比第 1 项低 (i-1)*(height+gap)。
            y = top_y - (i - 1) * (height + gap),
            -- 宽高固定，方便统一调参。
            w = width,
            h = height,
        }
    end
    return rects
end

-- 返回模块表；require("Project.ui") 得到的就是 M。
return M
