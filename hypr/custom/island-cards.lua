-- panacea-island: while the pointer is on one of the island's centred cards (Settings, Files, Task Manager),
-- Super + drag belongs to the card (ui/PkCardFrame.qml). Off the card it moves windows as always.
-- A `hyprctl reload` restores the binds whatever happened.
local C = { off = false }
local MOVE, SIZE = "SUPER + mouse:272", "SUPER + mouse:273"
function C.hold(on)
    if on and not C.off then
        hl.unbind(MOVE); hl.unbind(SIZE); C.off = true
    elseif not on and C.off then
        hl.bind(MOVE, hl.dsp.window.drag(), { mouse = true })
        hl.bind(SIZE, hl.dsp.window.resize(), { mouse = true })
        C.off = false
    end
end
panaceaCards = C
return C
