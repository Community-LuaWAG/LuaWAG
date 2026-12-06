-- =============================================================================
--  KamishibaiLib/dialogue.lua
--
--  金色对话框 + 对话框文字。
--
--  【层】
--    对话框：layers.dialogue
--    文字  ：layers.text（更高）
--    ⇒ 文字永远在框上，框永远在立绘上；立绘的层在 portrait.lua。
--
--  【坐标】
--    layout.box 用相对整帧宽高的比例描述：宽、高、底边、内边距。
--    项目可以整体改框的位置，不需要改这个文件。
--
--  【文字】
--    font.draw 的 y 是基线，世界坐标 y 向上；这里按 layout.text 的比例
--    算第一行基线和行距。换行由文案里的 \n 明确给出。
-- =============================================================================

local font = require("Lumi.Basic.font")
local layers = require("Lumi.KamishibaiLib.layers")

local M = {}

local function split_lines(text)
    local out = {}
    if text == nil or text == "" then
        return out
    end
    local start = 1
    while true do
        local at = string.find(text, "\n", start, true)
        if at == nil then
            out[#out + 1] = string.sub(text, start)
            break
        end
        out[#out + 1] = string.sub(text, start, at - 1)
        start = at + 1
    end
    return out
end

local function box_vertices(left, bottom, w, h, color)
    local top = bottom + h
    return {
        { x = left,     y = top,    z = 0.0, u = 0.0, v = 0.0, color = color },
        { x = left + w, y = top,    z = 0.0, u = 1.0, v = 0.0, color = color },
        { x = left + w, y = bottom, z = 0.0, u = 1.0, v = 1.0, color = color },
        { x = left,     y = bottom, z = 0.0, u = 0.0, v = 1.0, color = color },
    }
end

--- 画对话框和文字。
-- @param text      当前应显示的文字（打字机已经切好的部分）
-- @param speaker   说话者名字；空字符串则不画名字
-- @param layout    layout.lua
-- @param fw,fh     当前整帧像素尺寸
-- @param font_name 已载入的字体名
function M.draw(text, speaker, layout, fw, fh, font_name)
    local box = layout.box
    local box_w = fw * box.width
    local box_h = fh * box.height
    local box_bottom = fh * box.bottom
    local left = -box_w * 0.5
    local v = box_vertices(left, box_bottom, box_w, box_h, box.color)
    RenderTexture(0, layers.dialogue, 0.0, v[1], v[2], v[3], v[4])

    local pad_x = fw * box.padding_x
    local tx = left + pad_x

    local metrics = font.metrics(font_name)
    local body_scale = layout.text.body_scale or 1.0
    local speaker_scale = layout.text.speaker_scale or 0.75
    local line_height = (metrics and metrics.line_height or 48.0)
        * body_scale * (layout.text.line_spacing or 1.35)

    if speaker ~= nil and speaker ~= "" then
        font.draw(font_name, speaker, tx,
            box_bottom + box_h * layout.text.speaker_baseline, {
                color = layout.text.speaker_color,
                align = "left",
                scale = speaker_scale,
                layer = layers.text,
                z = 0.0,
            })
    end

    local lines = split_lines(text)
    local baseline = box_bottom + box_h * layout.text.first_line_baseline
    for i = 1, #lines do
        font.draw(font_name, lines[i], tx, baseline - (i - 1) * line_height, {
            color = layout.text.color,
            align = "left",
            scale = body_scale,
            layer = layers.text,
            z = 0.0,
        })
    end
end

return M
