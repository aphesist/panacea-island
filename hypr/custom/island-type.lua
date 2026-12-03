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
local SUPER_L, SUPER_R = 133, 134
local QS = "qs -c " .. os.getenv("HOME") .. "/.config/panacea ipc call pill "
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
    M.routing, M.latched, M.endTap, M.super = false, false, false, false
    hl.dispatch(hl.dsp.submap("reset"))
    out("r 0 0")
end

-- latch: the island was opened by its shortcut (Super+H/C/Z), so typing goes to it right away
function M.arm(on, code, latch)
    if code and code > 0 then M.code = code end
    if on and not M.armed then
        local f = io.open(M.file, "w"); if f then f:close() end   -- a fresh file each time
    end
    M.armed = on and true or false
    if not M.armed then leave() end
    if M.armed and latch then M.latch() end
    return M.armed
end
function M.latch()
    if not M.armed then return false end
    if not M.routing then enter(true)
    elseif not M.latched then M.latched = true; out("r 1 1") end
    return true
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
        -- latched, the route key is a real Ctrl for the island (Ctrl+V, Ctrl+A...); a lone tap
        -- still ends the latch. Only a Ctrl route key: Caps Lock would toggle caps in there.
        local isCtrl = M.code == 37 or M.code == 105
        if down then
            if M.latched then
                M.endTap, M.other = true, false
                if isCtrl then out("k " .. code .. " 1") end
                return
            end
            local double = M.lastTapClean and (time - M.lastTapUp) < DOUBLE
            M.pressT = time
            enter(double)
            if double then M.lastTapClean = false end
        else
            if M.latched then
                if isCtrl then out("k " .. code .. " 0") end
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
    -- Super while routing: step out of the submap for as long as it's held, so every Super
    -- shortcut (Super+H/C/Z to switch tabs, Super+Up/Down...) still works; then back in
    if code == SUPER_L or code == SUPER_R then
        if down and not M.super then M.super = true; hl.dispatch(hl.dsp.submap("reset"))
        elseif not down and M.super then M.super = false; if M.routing then hl.dispatch(hl.dsp.submap("island")) end end
        return
    end
    if M.super then return end            -- a Super shortcut, not typing
    if down then M.other = true end
    if M.latched and code == ESC then
        if not down then leave() end      -- Esc ends the latch (and isn't typed)
        return
    end
    out("k " .. code .. " " .. state)
    if M.latched and not down and (code == RET or code == KPENTER) then leave() end   -- sent: done
end)

-- Super+Up/Down: with the island open and Keep focus on (armed), they scroll the island;
-- otherwise they move focus as before. Same combos as Panacea's focusUp/focusDown.
local okB, bindsData = pcall(require, "lua.binds_data")
if not okB or type(bindsData) ~= "table" then bindsData = {} end
local function scrollBind(id, default, dir)
    local combo = bindsData[id]
    if combo == nil then combo = default end
    if combo == "" then return end
    hl.unbind(combo)
    binds[#binds + 1] = hl.bind(combo, function()
        if M.armed then hl.dispatch(hl.dsp.exec_cmd(QS .. "islandScroll " .. dir))
        else hl.dispatch(hl.dsp.focus({ direction = dir })) end
    end, { repeating = true })
end
scrollBind("focusUp", "SUPER + up", "up")
scrollBind("focusDown", "SUPER + down", "down")

function M.cleanup()
    if M.routing then hl.dispatch(hl.dsp.submap("reset")) end
    if sub then sub:remove() end
    for _, b in ipairs(binds) do pcall(function() b:remove() end) end
end
if old then M.armed, M.code = old.armed, old.code end

panaceaIsland = M
return M
