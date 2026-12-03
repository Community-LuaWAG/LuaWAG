-- =============================================================================
--  WordAdvGamelib/init.lua
--
--  最小「真·文字冒险」增强库。
--
--  这个库只做两件事：
--    1. 在 Lumi.Basic.node 的纯图上，允许每个结点携带 text / choices；
--    2. 提供逐字显示的文本状态（速度可调）。
--
--  它不画背景、不画按钮、不做菜单、不碰文件。
--  UI 与项目状态都属于 Project；库只负责“文字结点”这一层。
-- =============================================================================

local graph = require("Lumi.Basic.node")

local M = {}

local DEFAULT_CPS = 32

local function fail(where, got, want)
    wag.fail {
        level = wag.log.level.raise,
        where = where,
        got = got,
        want = want,
    }
end

-- -----------------------------------------------------------------------------
--  UTF-8：按字符而不是按字节推进
-- -----------------------------------------------------------------------------
--
-- LuaJIT 没有内置 utf8 库；中文一个字通常 3 字节。
-- 打字机必须把“下一个字”当作一个整体，不能把 UTF-8 字节切断。

local function char_len_at(s, i)
    local b = s:byte(i)
    if b == nil then return 0 end
    if b < 0x80 then return 1 end
    if b < 0xE0 then return 2 end
    if b < 0xF0 then return 3 end
    return 4
end

local function char_count(s)
    local n = 0
    local i = 1
    while i <= #s do
        i = i + math.max(char_len_at(s, i), 1)
        n = n + 1
    end
    return n
end

local function prefix_chars(s, count)
    local i = 1
    local n = 0
    while i <= #s and n < count do
        i = i + math.max(char_len_at(s, i), 1)
        n = n + 1
    end
    return s:sub(1, i - 1), n
end

-- -----------------------------------------------------------------------------
--  文本状态
-- -----------------------------------------------------------------------------

local reveal = {
    full = "",
    visible = "",
    shown = 0,
    total = 0,
    acc = 0.0,
    cps = DEFAULT_CPS,
    done = true,
}

--- 设置每秒显示多少个字符。
-- 0 或负数 = 立即显示全文。
function M.set_speed(cps)
    local n = tonumber(cps)
    if n == nil then
        fail("WordAdvGamelib.set_speed 的参数", type(cps), "数字（字符/秒）")
    end
    reveal.cps = n
    if n <= 0 then
        M.skip()
    end
end

function M.get_speed()
    return reveal.cps
end

--- 开始显示一段文本（立即重置进度）。
function M.reveal(text)
    if type(text) ~= "string" then
        fail("WordAdvGamelib.reveal 的 text", type(text), "字符串")
    end
    reveal.full = text
    reveal.visible = ""
    reveal.shown = 0
    reveal.total = char_count(text)
    reveal.acc = 0.0
    reveal.done = (reveal.total == 0 or reveal.cps <= 0)
    if reveal.done then
        reveal.visible = text
        reveal.shown = reveal.total
    end
end

--- 推进打字机。dt 是逻辑帧的秒数（info.dtg）。
function M.update(dt)
    if reveal.done then
        return reveal.visible
    end

    reveal.acc = reveal.acc + math.max(tonumber(dt) or 0.0, 0.0) * reveal.cps
    local want = math.floor(reveal.acc)
    if want > reveal.total then
        want = reveal.total
    end
    if want > reveal.shown then
        reveal.visible, reveal.shown = prefix_chars(reveal.full, want)
    end
    if reveal.shown >= reveal.total then
        reveal.visible = reveal.full
        reveal.done = true
    end
    return reveal.visible
end

--- 立即显示全文（确认键第一次按下时用）。
function M.skip()
    reveal.visible = reveal.full
    reveal.shown = reveal.total
    reveal.acc = reveal.total
    reveal.done = true
end

function M.visible()
    return reveal.visible
end

function M.full_text()
    return reveal.full
end

function M.is_complete()
    return reveal.done
end

-- -----------------------------------------------------------------------------
--  结点扩展
-- -----------------------------------------------------------------------------
--
--  作者只写：
--      wag.node {
--          id = "start",
--          text = "正文",
--          choices = {
--              { label = "推门", next = "door" },
--              { label = "离开", next = "leave" },
--          },
--      }
--
--  库会把 choices 的 next 汇总成 Lumi.node 需要的 edges。
--  这样“按钮文案”和“图上的边”仍然只有一个作者来源。
--
--  纯文本终点：不写 choices 即可；库会把 terminal 补成 true。

--- 登记一个带文本的结点。
function M.node(spec)
    if type(spec) ~= "table" then
        fail("WordAdvGamelib.node 的参数", type(spec), "表")
    end
    if type(spec.text) ~= "string" or spec.text == "" then
        fail("WordAdvGamelib.node 的 text", tostring(spec.text), "非空字符串")
    end
    if spec.edges ~= nil then
        fail("WordAdvGamelib.node 的 edges", "已给出",
             "不要写 edges；请用 choices，库会生成边")
    end

    local choices = spec.choices
    local edges = {}
    if choices ~= nil then
        if type(choices) ~= "table" then
            fail("WordAdvGamelib.node 的 choices", type(choices), "数组")
        end
        for i = 1, #choices do
            local c = choices[i]
            if type(c) ~= "table" then
                fail("WordAdvGamelib.node 的第 " .. i .. " 个 choice",
                     type(c), "表 { label=..., next=... }")
            end
            if type(c.label) ~= "string" or c.label == "" then
                fail("WordAdvGamelib.node 的第 " .. i .. " 个 choice.label",
                     tostring(c.label), "非空字符串")
            end
            if type(c.next) ~= "string" or c.next == "" then
                fail("WordAdvGamelib.node 的第 " .. i .. " 个 choice.next",
                     tostring(c.next), "目标结点 id")
            end
            edges[#edges + 1] = c.next
        end
    end

    if #edges > 0 then
        spec.edges = edges
    elseif spec.terminal == nil then
        spec.terminal = true
    end

    spec.kind = spec.kind or "wag"
    return graph.node(spec)
end

return M
