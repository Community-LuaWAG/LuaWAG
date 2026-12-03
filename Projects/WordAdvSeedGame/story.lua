-- =============================================================================
--  Project/story.lua
--
--  这就是「结构化文本」的全部写法。
--
--  一个结点 = 一张表：
--      id      必填，结点名
--      text    必填，正文
--      choices 可选，按钮列表；每项是 { label=按钮文字, next=目标结点 }
--      entry   可选，true = 从主菜单进入的起点
--
--  不需要写 edges。WordAdvGamelib 会从 choices 的 next 自动生成图上的边。
--  不写 choices 的结点就是终点。
--
--  按钮画在哪里、文字多宽、颜色是什么，都属于 UI，
--  作者在这里只需要关心“写什么”和“通向哪里”。
-- =============================================================================

local wordadv = require("Lumi.WordAdvGamelib")

local node = wordadv.node

local story = {
    start = "rain_door",
    title = "雨夜的门",
}

story.nodes = {
    rain_door = node {
        id = "rain_door",
        entry = true,
        text = [[雨从傍晚开始下，到现在也没有停。

你站在一栋没有门牌的房子前。口袋里只有一张写着地址的纸条，纸已经被雨水泡软。

门铃就在手边。]],
        choices = {
            { label = "按门铃", next = "front_hall" },
            { label = "绕到后门", next = "back_door" },
        },
    },

    front_hall = node {
        id = "front_hall",
        text = [[门自己开了一条缝。

屋里没有开灯，只有走廊尽头透出一点暖黄。墙上的挂钟停在三点十七分。

左侧是书房，右侧是通向厨房的窄门。]],
        choices = {
            { label = "走进书房", next = "study" },
            { label = "从原路离开", next = "leave" },
        },
    },

    back_door = node {
        id = "back_door",
        text = [[后门没有锁。

你穿过一间堆满旧报纸的储藏室，报纸上的日期全是同一天。

前方有两条路：一条通向书房，一条通向厨房。]],
        choices = {
            { label = "走向书房", next = "study" },
            { label = "从后门离开", next = "leave" },
        },
    },

    study = node {
        id = "study",
        text = [[书桌上摊着一本没有写完的日记。

最后一页只有一句话：

「如果你读到这里，说明我又把门打开了。」

旁边放着一盒火柴。]],
        choices = {
            { label = "合上日记", next = "ending_read" },
            { label = "烧掉日记", next = "ending_burn" },
        },
    },

    leave = node {
        id = "leave",
        text = [[你退回雨里，没有回头。

第二天，那栋房子不在了。地址还在，门牌不见了。

你不知道自己错过了什么，但你知道自己还活着。]],
    },

    ending_read = node {
        id = "ending_read",
        text = [[你合上日记。

雨声忽然停了。走廊尽头的灯亮起来，像有人终于回来。

你没有看见那个人。你只听见他很轻地说了一句：

「谢谢。」]],
    },

    ending_burn = node {
        id = "ending_burn",
        text = [[火从纸页的边缘开始。

你看着最后一句话卷曲、发黑，最后变成灰。

门在你身后关上。这一次，没有雨声。]],
    },
}

return story
