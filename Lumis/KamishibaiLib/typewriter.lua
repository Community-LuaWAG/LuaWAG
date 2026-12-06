-- =============================================================================
--  KamishibaiLib/typewriter.lua
--
--  打字机状态。只做一件事：把全文逐字露出来。
--
--  【UTF-8】
--    中文一个字通常是 3 字节。LuaJIT 没有内置 utf8 库，所以这里自己按
--    首字节长度推进；绝不能按字节切片，否则会把一个字切成乱码。
--
--  【速度】
--    cps = characters per second。set_speed 可以随时改；0 或负数表示
--    立即显示全文。
--
--  【时间】
--    update(dt) 的 dt 是逻辑帧秒数。打字机本来就不属于“画面正弦动画”，
--    所以这里用 dt 让速度不受帧率影响；画面浮动/摇晃用的 t 由 Stage 维护。
-- =============================================================================

local M = {}
M.__index = M

local function char_len_at(s, i)
    local b = s:byte(i)
    if b == nil then
        return 0
    elseif b < 0x80 then
        return 1
    elseif b < 0xE0 then
        return 2
    elseif b < 0xF0 then
        return 3
    end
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

--- 新建一个打字机。
-- @param cps 每秒显示的字符数
function M.new(cps)
    local self = setmetatable({}, M)
    self.full = ""
    self.visible_text = ""
    self.shown = 0
    self.total = 0
    self.acc = 0.0
    self.cps = tonumber(cps) or 32
    self.finished = true
    return self
end

--- 修改速度。0 或负数 = 立即显示全文。
function M:set_speed(cps)
    self.cps = tonumber(cps) or self.cps
    if self.cps <= 0 then
        self:skip()
    end
end

--- 开始一段新文本。
function M:start(text)
    self.full = text or ""
    self.visible_text = ""
    self.shown = 0
    self.total = char_count(self.full)
    self.acc = 0.0
    self.finished = (self.total == 0 or self.cps <= 0)
    if self.finished then
        self.visible_text = self.full
        self.shown = self.total
    end
end

--- 推进打字机。dt 是逻辑帧秒数。
function M:update(dt)
    if self.finished then
        return self.visible_text
    end

    self.acc = self.acc + math.max(tonumber(dt) or 0.0, 0.0) * self.cps
    local want = math.floor(self.acc)
    if want > self.total then
        want = self.total
    end
    if want > self.shown then
        self.visible_text, self.shown = prefix_chars(self.full, want)
    end
    if self.shown >= self.total then
        self.visible_text = self.full
        self.finished = true
    end
    return self.visible_text
end

--- 立即显示全文。
function M:skip()
    self.visible_text = self.full
    self.shown = self.total
    self.acc = self.total
    self.finished = true
end

function M:visible()
    return self.visible_text
end

function M:done()
    return self.finished
end

return M
