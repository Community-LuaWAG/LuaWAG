-- =============================================================================
--  KamishibaiLib/init.lua
--
--  Kamishibai（画剧 / MAD 式动画）的播放核心。
--
--  【名词】
--    scene = 结点。一个 scene 里有多轮 beat（对话、立绘、背景变化）。
--    beat  = 一次“换台词 / 换立绘 / 可能换背景”的最小播放单位。
--    dialogue.lua = 文案表，只按 key 保存文本，不参与结点管理。
--
--  【不处理输入】
--    Kamishibai 的成品是动画，不是游戏。本库不 require WagLib.input，
--    也不安装任何按键回调；播放靠 typewriter + hold timer 自动推进。
--
--  【不暂停】
--    库没有 pause 状态；引擎因为失焦进入暂停帧时，Project 仍调用 draw，
--    画面保持当前一帧，时间和 typewriter 不推进。
--
--  【层】
--    见 layers.lua：背景 < 立绘 < 对话框 < 对话框文字。
--
--  【t】
--    Stage.frame 在 update() 里每帧 +1。立绘的浮动/摇晃使用这个 t；
--    typewriter 使用逻辑帧秒数 dtg，因为它不是画面正弦动画。
-- =============================================================================

local font = require("Lumi.Basic.font")
local typewriter = require("Lumi.KamishibaiLib.typewriter")
local portrait = require("Lumi.KamishibaiLib.portrait")
local dialogue = require("Lumi.KamishibaiLib.dialogue")
local background = require("Lumi.KamishibaiLib.background")
local audio = require("Lumi.KamishibaiLib.audio")
local layers = require("Lumi.KamishibaiLib.layers")

local M = {}
M.layers = layers

local Stage = {}
Stage.__index = Stage

local function require_table(value, where)
    if type(value) ~= "table" then
        error(where .. " 必须是表，got " .. type(value), 2)
    end
    return value
end

local function load_images(asset_dir, defs)
    local out = {}
    for key, spec in pairs(defs or {}) do
        local name = spec.name or ("kamishibai_" .. key)
        local path = asset_dir .. "/" .. spec.file
        local handle = wag.image.load_from_file(name, path)
        local w, h = wag.image.size(handle)
        out[key] = { handle = handle, width = w, height = h }
    end
    return out
end

local function make_actor(stage, entry, index)
    local id = entry
    local override = nil
    if type(entry) == "table" then
        id = entry.id
        override = entry
    end
    local def = stage.characters[id]
    if def == nil then
        error("KamishibaiLib: 未定义角色 " .. tostring(id), 2)
    end
    local image = stage.images[def.image]
    if image == nil then
        error("KamishibaiLib: 角色 " .. tostring(id) ..
              " 引用了未加载的 image " .. tostring(def.image), 2)
    end
    local actor = portrait.new(def, image, override)
    if actor.z == 0 then
        actor.z = index * 10
    end
    return actor
end

--- 新建一个播放器。
--
-- @param config {
--   asset_dir = "...",
--   story = { order = {...}, scenes = {...} },
--   dialogue = { key = "文本" },
--   characters = { id = {...} },
--   images = { key = { name=, file= } },
--   backgrounds = { key = "shaders/..." },
--   layout = layout.lua,
--   font = { name=, file=, size= },
--   text_speed = 每秒字符数,
--   loop = 是否循环,
-- }
function M.new(config)
    require_table(config, "KamishibaiLib.new 的 config")
    local self = setmetatable({}, Stage)
    self.asset_dir = config.asset_dir
    self.story = require_table(config.story, "story")
    self.dialogue = require_table(config.dialogue, "dialogue")
    self.characters = require_table(config.characters, "characters")
    self.layout = require_table(config.layout, "layout")
    self.loop = (config.loop ~= false)
    self.font_name = config.font.name

    if not font.load(config.font.name, self.asset_dir .. "/" .. config.font.file,
                    config.font.size) then
        error("KamishibaiLib: 字体加载失败：" .. tostring(config.font.file), 2)
    end

    self.images = load_images(self.asset_dir, config.images)
    self.background = background.new(self.asset_dir, config.backgrounds)
    audio.set_dir(self.asset_dir .. "/audio")

    self.typewriter = typewriter.new(config.text_speed or 30)
    self.frame = 0
    self.elapsed = 0.0
    self.finished = false
    self.scene_index = 0
    self.beat_index = 0
    self.actors = {}
    self.scene = nil
    self.beat = nil
    self.current_bg = nil
    self.speaker = ""
    self.beat_age = 0.0

    self:_enter_scene(1)
    return self
end

function Stage:_set_cast(cast)
    local list = {}
    for i = 1, #(cast or {}) do
        list[#list + 1] = make_actor(self, cast[i], i)
    end
    table.sort(list, function(a, b) return (a.z or 0) < (b.z or 0) end)
    self.actors = list
end

function Stage:_enter_scene(index)
    if index > #self.story.order then
        if self.loop then
            index = 1
        else
            self.finished = true
            return
        end
    end

    local scene_id = self.story.order[index]
    local scene = self.story.scenes[scene_id]
    if scene == nil then
        error("KamishibaiLib: story.order 引用了不存在的场景 " ..
              tostring(scene_id), 2)
    end

    self.scene_index = index
    self.scene = scene
    self.beat_index = 0

    -- 结点切换：背景必然重新选择；音乐由 audio.lua 判断是否真的换曲。
    if self.background:set(scene.bg) then
        self.current_bg = scene.bg
    end
    audio.play_music(scene.music)
    self:_set_cast(scene.cast)
    self:_enter_beat(1)
end

function Stage:_enter_beat(index)
    local beat = self.scene.beats and self.scene.beats[index] or nil
    if beat == nil then
        self:_advance()
        return
    end

    self.beat_index = index
    self.beat = beat
    self.beat_age = 0.0

    -- beat 可以换背景而**不**换结点；这是画种允许的。
    if beat.bg ~= nil and self.background:set(beat.bg) then
        self.current_bg = beat.bg
    end

    -- cast 一旦在 beat 给出，就替换当前阵容；不写则沿用 scene.cast。
    if beat.cast ~= nil then
        self:_set_cast(beat.cast)
    end

    local line = self.dialogue[beat.line]
    if line == nil then
        line = "（缺少文案：" .. tostring(beat.line) .. "）"
    end
    self.speaker = beat.speaker or ""

    -- 立绘“说话”的音效占位；当前没有音频文件，play_se 是 no-op。
    audio.play_se("voice/" .. tostring(beat.line))

    self.typewriter:start(line)
end

function Stage:_advance()
    if self.scene.beats and self.beat_index < #self.scene.beats then
        self:_enter_beat(self.beat_index + 1)
    else
        self:_enter_scene(self.scene_index + 1)
    end
end

--- 逻辑帧更新。
-- @param info 引擎帧信息；只用 info.dtg
function Stage:update(info)
    self.frame = self.frame + 1
    local dt = 0.0
    if info ~= nil and info.dtg ~= nil then
        dt = math.max(tonumber(info.dtg) or 0.0, 0.0)
    end
    self.elapsed = self.elapsed + dt

    if self.finished then
        return
    end

    self.typewriter:update(dt)
    if self.typewriter:done() then
        self.beat_age = self.beat_age + dt
        local hold = (self.layout.text and self.layout.text.hold_seconds) or 1.5
        if self.beat_age >= hold then
            self:_advance()
        end
    end
end

--- 渲染帧绘制。主渲染和暂停渲染都调用它。
function Stage:draw()
    local fw, fh = wag.space.get_frame_size()

    self.background:draw(self.current_bg, fw, fh, self.elapsed)

    for i = 1, #self.actors do
        portrait.draw(self.actors[i], fw, fh, self.frame)
    end

    dialogue.draw(self.typewriter:visible(), self.speaker, self.layout,
        fw, fh, self.font_name)
end

return M
