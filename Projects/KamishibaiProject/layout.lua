-- =============================================================================
--  KamishibaiProject/layout.lua
--
--  画面布局。所有位置都用“相对整帧宽高的比例”，不写死像素常数。
--
--  【立绘】
--    characters.lua 里的每个角色可以覆盖 x / y / height；这里给默认值。
--    多个立绘的左右位置因此可以不同，库不假设“左一个右一个”。
--
--  【对话框】
--    宽、高、底边、内边距都在这里；改位置只改这一张表。
-- =============================================================================

return {
    portrait = {
        height = 0.86,
        left_x = -0.30,
        right_x = 0.30,
        ground_y = -0.43,
    },

    box = {
        width = 0.66,
        height = 0.21,
        bottom = -0.44,
        padding_x = 0.035,
        color = 0xFFD4AF37,  -- ARGB：金色
    },

    text = {
        body_scale = 1.0,
        speaker_scale = 0.72,
        line_spacing = 1.35,
        first_line_baseline = 0.58,
        speaker_baseline = 0.82,
        color = 0xFF2A1A0A,       -- 深棕，压在金底上
        speaker_color = 0xFF4A2E0A,
        hold_seconds = 1.6,
    },
}
