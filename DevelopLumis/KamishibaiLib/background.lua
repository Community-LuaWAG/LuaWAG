-- =============================================================================
--  KamishibaiLib/background.lua
--
--  GLSL 背景的加载、切换和绘制。
--
--  【和项目解耦】
--    库不认识“远山”或“夜晚”这样的名字，只接收一张
--        key -> 相对 shader 路径
--    的映射。项目换背景时只改数据，不改库。
--
--  【切换语义】
--    每个场景至少有一个背景 key；beat 也可以给一个背景 key。
--    场景切换必然走一次 set；beat 改背景不一定换场景，这是画种允许的。
-- =============================================================================

local shader = require("Lumi.Basic.shader")
local layers = require("Lumi.KamishibaiLib.layers")

local M = {}
M.__index = M

--- 新建背景管理器。
-- @param asset_dir 项目资源目录
-- @param defs      { key = "shaders/xxx.glsl" }
function M.new(asset_dir, defs)
    local self = setmetatable({ handles = {}, active = nil }, M)
    for key, rel in pairs(defs or {}) do
        local path = asset_dir .. "/" .. rel
        self.handles[key] = shader.load("kamishibai_bg_" .. key, path)
    end
    return self
end

--- 选择当前背景。
function M:set(key)
    if key ~= nil and self.handles[key] ~= nil then
        self.active = key
    end
end

--- 画当前背景。
-- @param key   可选；给了就先看这个 key
-- @param w,h   整帧像素尺寸
-- @param time  背景自己的时间（秒）
function M:draw(key, w, h, time)
    local use = key or self.active
    local handle = use and self.handles[use] or nil
    if handle == nil then
        return
    end
    shader.draw_fullscreen(handle, w, h, { time, 0.0, 0.0, 0.0 },
        layers.background, 0.0)
end

return M
