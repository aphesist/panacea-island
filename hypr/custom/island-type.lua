-- Typing into the island without taking focus from the app below
-- (Home > Quick actions > Keep focus, while the island is open).
--
-- Hold the route key (Left Ctrl by default, Settings > Island) and type: the keys go to
-- the island, not the app. Double-tap it to latch (keep typing without holding); Esc,
-- Enter or another tap ends the latch. Let go and you're typing in the app again.
--
-- How: while you route, Hyprland is in the "island" submap, whose catch-all bind keeps
-- every key from the app. Hyprland's key event (it comes before binds) writes each key
-- to a small file in /run/user/1000; the shell's KeyRelay reads it and types it into the
-- island as real key presses (layout, Shift, dead keys and all).
--
-- The shell arms this when the island opens with Keep focus on, and disarms it when it
-- closes:   hyprctl eval 'panaceaIsland.arm(true, 37)'   /   'panaceaIsland.arm(false)'
-- Disarmed (the default), it does nothing at all.
-- Way out, should anything go wrong: SUPER + SHIFT + Escape in the submap.

-- loaded again in a running session (hyprctl eval): drop the old listener and binds first,
-- keeping whether it was armed
local old = rawget(_G, "panaceaIsland")
if old and old.cleanup then old.cleanup() end

local M = {
    armed = false, code = 37,            -- 37: Left Ctrl's xkb keycode
    routing = false, latched = false,
    other = false,                       -- another key pressed since the route key went down
    pressT = 0, lastTapUp = -1000, lastTapClean = false, endTap = false,
    file = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/panacea-island-keys",
}
local ESC, RET, KPENTER = 9, 36, 104
local TAP, DOUBLE = 250, 320            -- ms: a tap is shorter than TAP; two within DOUBLE latch

local function out(line)
    local f = io.open(M.file, "a")
    if f then f:write(line, "\n"); f:close() end
end

local function enter(latch)
    M.routing, M.latched, M.other, M.endTap = true, latch, false, false
    hl.dispatch(hl.dsp.submap("island"))
    out("r 1 " .. (latch and 1 or 0))
end

local function leave()
    if not M.routing then return end
    M.routing, M.latched, M.endTap = false, false, false
    hl.dispatch(hl.dsp.submap("reset"))
    out("r 0 0")
end

function M.arm(on, code)
    if code and code > 0 then M.code = code end
    if on and not M.armed then
        local f = io.open(M.file, "w"); if f then f:close() end   -- a fresh file each time
    end
    M.armed = on and true or false
    if not M.armed then leave() end
    return M.armed
end

local binds = {}
hl.define_submap("island", function()
    -- keys go to the island (via the event below), not the app; ignore_mods: with any
    -- modifier held too (a catch-all matches only bare keys otherwise, so Ctrl+T reached the app)
    binds[#binds + 1] = hl.bind("catchall", function() end, { ignore_mods = true })
    binds[#binds + 1] = hl.bind("SUPER + SHIFT + Escape", function() M.arm(false) end)
end)

local sub = hl.on("input.keyboard.key", function(code, time, state)
    if not M.armed then return end
    local down = state == 1
    if code == M.code then
        if down then
            if M.latched then M.endTap, M.other = true, false; return end   -- a tap ends the latch
            local double = M.lastTapClean and (time - M.lastTapUp) < DOUBLE
            M.pressT = time
            enter(double)
            if double then M.lastTapClean = false end
        else
            if M.latched then
                if M.endTap and not M.other then leave() end
                M.endTap = false
                return
            end
            M.lastTapClean = not M.other and (time - M.pressT) < TAP
            M.lastTapUp = time
            leave()
        end
        return
    end
    if not M.routing then return end
    if down then M.other = true end
    if M.latched and code == ESC then
        if not down then leave() end      -- Esc ends the latch (and isn't typed)
        return
    end
    out("k " .. code .. " " .. state)
    if M.latched and not down and (code == RET or code == KPENTER) then leave() end   -- sent: done
end)

function M.cleanup()
    if M.routing then hl.dispatch(hl.dsp.submap("reset")) end
    if sub then sub:remove() end
    for _, b in ipairs(binds) do pcall(function() b:remove() end) end
end
if old then M.armed, M.code = old.armed, old.code end

panaceaIsland = M
return M
