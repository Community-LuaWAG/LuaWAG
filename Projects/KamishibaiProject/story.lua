-- =============================================================================
--  KamishibaiProject/story.lua
--
--  场景（结点）编排。
--
--  【结点是什么】
--    一个 scene 是一段“场景”：多轮 beat，期间可以换立绘、换背景、换文案。
--    beat 不是结点；只有 scene 之间的切换才允许换 BGM。
--
--  【背景】
--    scene.bg 是进入场景时的背景；beat.bg 可以在同一个 scene 里换背景。
--    所以“背景换了”不必然等于“结点换了”。
--
--  【文案】
--    beat.line 只是 dialogue.lua 的 key；文案不在这个文件里。
-- =============================================================================

return {
    order = { "dusk_station", "night_walk", "dawn_platform" },

    scenes = {
        dusk_station = {
            bg = "dusk",
            music = "theme_dusk",
            cast = { "hero", "rival" },
            beats = {
                { line = "dusk_01", speaker = "旁白" },
                { line = "dusk_02", speaker = "澪" },
                { line = "dusk_03", speaker = "岚" },
                -- 同一个结点里换背景：证明不是每次背景变化都换 scene。
                { line = "dusk_04", speaker = "旁白", bg = "night" },
            },
        },

        night_walk = {
            bg = "night",
            music = "theme_night",
            cast = { "hero" },
            beats = {
                { line = "night_01", speaker = "旁白" },
                { line = "night_02", speaker = "岚",
                  cast = { "hero", "rival" } },
                { line = "night_03", speaker = "旁白",
                  cast = { "hero" } },
            },
        },

        dawn_platform = {
            bg = "dusk",
            music = "theme_dusk",
            cast = { "hero", "rival" },
            beats = {
                { line = "dawn_01", speaker = "旁白" },
                { line = "dawn_02", speaker = "澪" },
                { line = "dawn_03", speaker = "旁白" },
            },
        },
    },
}
