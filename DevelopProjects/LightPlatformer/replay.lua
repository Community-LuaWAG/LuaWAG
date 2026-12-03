-- =============================================================================
--  Project/replay.lua
--
--  单槽 rep：记录每个逻辑帧的 left / right / jump。
--
--  【不记录什么】
--    不记录灯的位置、平台是否存在、计时器剩余多少。
--    这些都由输入和关卡规则重新算出来。
--    这样 rep 很小，也不会出现“录像里平台和这次不一样”的问题。
--
--  【不是暂停录像】
--    暂停/菜单期间不推进 world，也不记录帧。
-- =============================================================================

local resolve = require("WagLib.resolve")

local GRAINS_PER_SECOND = 60

local R = {
    frames = {},
    recording = false,
    playing = false,
    index = 1,
    saved_path = nil,
    elapsed_grains = 0,
    total_grains = 0,
}

local function path()
    local root = wag.install_root or "."
    return root .. "/lightplatformer.rep"
end

local function clear_frames()
    R.frames = {}
end

function R.begin_recording()
    clear_frames()
    R.recording = true
    R.playing = false
    R.index = 1
    R.elapsed_grains = 0
    R.total_grains = 0
end

function R.record(controls, dt)
    if not R.recording then
        return
    end
    local c = controls or {}
    R.frames[#R.frames + 1] = {
        left = c.left and true or false,
        right = c.right and true or false,
        jump = c.jump and true or false,
    }
    local step = tonumber(dt) or (1.0 / GRAINS_PER_SECOND)
    R.elapsed_grains = R.elapsed_grains + step * GRAINS_PER_SECOND
end

function R.save()
    if not R.recording then
        return false, "not recording"
    end
    local p = path()
    local f, err = io.open(p, "wb")
    if f == nil then
        return false, tostring(err)
    end
    local grains = math.floor(R.elapsed_grains + 0.5)
    R.total_grains = grains
    f:write("lightplatformer-rep 1\n")
    f:write(tostring(#R.frames), "\n")
    f:write(tostring(grains), "\n")
    for i = 1, #R.frames do
        local c = R.frames[i]
        f:write(c.left and "1" or "0", " ",
                c.right and "1" or "0", " ",
                c.jump and "1" or "0", "\n")
    end
    f:close()
    R.saved_path = p
    wag.log.info("lightplatformer", string.format("rep saved frames=%d", #R.frames))
    return true
end

function R.load()
    local p = path()
    local f = io.open(p, "rb")
    if f == nil then
        return false, "no replay"
    end

    local magic = f:read("*l")
    local count = tonumber(f:read("*l"))
    local grains = tonumber(f:read("*l"))
    if magic ~= "lightplatformer-rep 1"
       or count == nil or count < 0
       or grains == nil or grains < 0 then
        f:close()
        return false, "bad header"
    end

    local frames = {}
    for i = 1, count do
        local line = f:read("*l")
        if line == nil then
            f:close()
            return false, "truncated"
        end
        local a, b, c = line:match("^([01])%s+([01])%s+([01])%s*$")
        if a == nil then
            f:close()
            return false, "bad frame " .. tostring(i)
        end
        frames[i] = { left = a == "1", right = b == "1", jump = c == "1" }
    end
    f:close()

    R.frames = frames
    R.total_grains = grains
    R.elapsed_grains = 0
    R.saved_path = p
    wag.log.info("lightplatformer", string.format("rep loaded frames=%d grains=%d",
        #frames, grains))
    return true
end

function R.begin_playback()
    if #R.frames == 0 then
        return false
    end
    R.recording = false
    R.playing = true
    R.index = 1
    return true
end

function R.next_controls()
    if not R.playing then
        return nil
    end
    local c = R.frames[R.index]
    if c == nil then
        return nil
    end
    R.index = R.index + 1
    return c
end

function R.stop()
    R.recording = false
    R.playing = false
    R.index = 1
end

function R.progress(seconds)
    if R.total_grains <= 0 then
        return 0.0
    end
    local grains = math.floor((tonumber(seconds) or 0.0) * GRAINS_PER_SECOND + 0.5)
    local pct = grains / R.total_grains * 100.0
    if pct < 0.0 then pct = 0.0 end
    if pct > 100.0 then pct = 100.0 end
    return pct
end

return R
