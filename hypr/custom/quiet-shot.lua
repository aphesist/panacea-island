-- Quiet screenshot: Ctrl+Print takes a region like Print does, and the app you're in notices
-- nothing: no keyboard focus lost, and no pointer leaving either
-- (~/.config/panacea/scripts/custom/quiet-shot.sh).
--
-- The frozen frame is drawn on a layer the pointer passes straight through, so the pointer
-- stays on the app the whole time. The region comes from here instead: while you pick it,
-- Hyprland is in the "shot" submap, whose mouse binds take the clicks (binds never move
-- focus, and the app doesn't get them). The press is written to $RUN/panacea-shot-drag (the
-- shell draws the box from it to the live cursor), the result to $RUN/panacea-shot-sel,
-- which the script waits on. Drag a box; a click takes that screen; right-click or Esc cancels.
local HOME = os.getenv("HOME")
local RUN = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local SEL, DRAG = RUN .. "/panacea-shot-sel", RUN .. "/panacea-shot-drag"
local shot = HOME .. "/.config/panacea/scripts/custom/quiet-shot.sh"

local old = rawget(_G, "panaceaShot")
if old and old.cleanup then old.cleanup() end

local Q = { from = nil, binds = {} }
local function write(path, s)
    local f = io.open(path .. ".tmp", "w")
    if f then f:write(s, "\n"); f:close(); os.rename(path .. ".tmp", path) end
end
local function cursor()
    local p = hl.get_cursor_pos()
    if not p then return 0, 0 end
    return p.x, p.y
end
local function finish(result)
    Q.from = nil
    write(DRAG, "")
    write(SEL, result)
end
local function r(v) return math.floor(v + 0.5) end

local function add(b) Q.binds[#Q.binds + 1] = b end
do   -- id "quietShot" in lua/binds_data.lua (the Shortcuts page); "" = off
    local okB, bd = pcall(require, "lua.binds_data")
    local combo = (okB and type(bd) == "table" and bd.quietShot ~= nil) and bd.quietShot or "CTRL + Print"
    if combo ~= "" then add(hl.bind(combo, hl.dsp.exec_cmd(shot), { description = "Screenshot without taking focus" })) end
end
hl.define_submap("shot", function()
    add(hl.bind("mouse:272", function()
        local x, y = cursor()
        Q.from = { x, y }
        write(DRAG, string.format("%.2f %.2f", x, y))
    end))
    add(hl.bind("mouse:272", function()
        if not Q.from then return end
        local x, y = cursor()
        local ax, ay = Q.from[1], Q.from[2]
        local w, h = math.abs(x - ax), math.abs(y - ay)
        if w < 4 or h < 4 then                      -- a click: the screen under the pointer
            local m = hl.get_monitor_at_cursor()
            if not m then return finish("cancel") end
            local mw, mh = m.width / m.scale, m.height / m.scale
            if m.transform % 2 == 1 then mw, mh = mh, mw end
            return finish(string.format("%d,%d %dx%d", m.x, m.y, r(mw), r(mh)))
        end
        finish(string.format("%d,%d %dx%d", r(math.min(x, ax)), r(math.min(y, ay)), r(w), r(h)))
    end, { release = true }))
    add(hl.bind("mouse:273", function() finish("cancel") end))
    add(hl.bind("Escape", function() finish("cancel") end))
    add(hl.bind("SUPER + SHIFT + Escape", hl.dsp.submap("reset")))
end)

function Q.cleanup()
    for _, b in ipairs(Q.binds) do pcall(function() b:remove() end) end
end
panaceaShot = Q
return Q
