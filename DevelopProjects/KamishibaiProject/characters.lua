-- =============================================================================
--  KamishibaiProject/characters.lua
--
--  立绘角色定义。坐标是相对整帧宽高的比例；x / y 可以每个角色不同。
--
--  【动画字段】
--    float.amplitude / omega / phase：竖直浮动参数。
--    sway.amplitude / omega / phase：左右摇晃参数。
--    t 由 Stage 维护，不在这个文件里给。
--
--  【外观】
--    tint 是 ARGB；alpha 乘到 tint 的 A 上；blend 交给绘制状态。
--    color_mode 是可选的顶点色模式；彩色图用默认 Mul 即可。
--    这些字段不抽成函数，按角色直接写。
-- =============================================================================

return {
    hero = {
        image = "sprite",
        x = -0.30,
        y = -0.43,
        height = 0.86,
        anchor_x = 0.5,
        anchor_y = 1.0,
        z = 10,
        alpha = 1.0,
        tint = 0xFFFFE2C0,
        blend = "Normal",
        float = { amplitude = 0.010, omega = 0.045, phase = 0.0 },
        sway = { amplitude = 0.018, omega = 0.035, phase = 1.1 },
    },

    rival = {
        image = "sprite",
        x = 0.30,
        y = -0.43,
        height = 0.86,
        anchor_x = 0.5,
        anchor_y = 1.0,
        z = 20,
        alpha = 1.0,
        tint = 0xFFC0D8FF,
        blend = "Normal",
        float = { amplitude = 0.012, omega = 0.038, phase = 2.0 },
        sway = { amplitude = 0.014, omega = 0.042, phase = 0.3 },
    },
}
