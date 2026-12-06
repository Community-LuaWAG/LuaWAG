-- =============================================================================
--  KamishibaiLib/audio.lua
--
--  BGM / 音效的薄封装。
--
--  【当前示例没有音频文件】
--    enabled 默认 false。真正的加载与播放调用留在注释里，等 KamishibaiProject
--    的 audio/ 目录放进文件后再启用；这样现在运行不会因为缺文件报 L3。
--
--  【BGM 的切换纪律】
--    只有场景切换才允许换 BGM；同一个 scene 内 beat 改背景、换立绘、换文字
--    都不碰音乐。scene.music 相同则继续唱，不做 restart。
-- =============================================================================

local backend = require("WagLib.audio")

local M = {}
M.enabled = false
M.current = nil

--- 设置音频目录。
function M.set_dir(dir)
    backend.set_dir(dir)
end

--- 场景切换时调用。track 相同则不重播。
function M.play_music(track)
    if track == nil or track == "" then
        return
    end
    if track == M.current then
        return
    end
    M.current = track
    if not M.enabled then
        return
    end

    backend.stop_music()
    -- 音频文件放好后取消下面两行的注释，并把 enabled 设为 true：
    -- local handle = backend.load(track .. ".ogg")
    -- backend.play_music(track .. ".ogg", { volume = 0.35, loop = true })
end

--- 音效占位。立绘“说话”时调用，目前没有音频文件。
function M.play_se(name)
    if not M.enabled then
        return
    end
    -- 音频文件放好后取消下面两行的注释：
    -- local handle = backend.load(name .. ".ogg")
    -- backend.play_se(name .. ".ogg", { volume = 0.7 })
end

return M
