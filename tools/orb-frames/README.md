# orb-frames

Records the boopis bot faces ([orb 3](https://github.com/aphesist/orb2), aphesist/orb2 main, 3.0.x, MIT,
`orb-avatar.js`) as vector frames for the island (`OrbStore.qml`, `BotOrb.qml`). orb runs in headless Chromium
with a virtual clock (stepped at 60 fps, so orb's quality governor never halves the frame rate); every canvas
fill is captured, eyes are clipped to the body, and each body shape is saved as one JSON (160 body points).

orb 3's rules, as recorded (`page.html`: `home="38 22 -24"`, `idle-motion="off"`):

| clip | what it is |
|---|---|
| `rest` | the idle face at the home orientation, still apart from a blink (a bot at rest) |
| `rest>out` / `rest>in` | the 0.4 s turn out of home into the front-facing lively idle, and back |
| `idle` | the front-facing lively idle (`idle-motion="lively"`: what a hover shows) |
| `<r>` | each state's loop (listening thinking working compute speaking needs done error sleeping): its front-facing life (orb 3's `STATE_LIFE`) |
| `<r>>in` / `<r>>out` | from rest into the state (turn and face together) and back to rest |
| `spin` | the turntable, from the rest pose (bot changes) |
| `look` | a hover's look at the pointer (orb 3's `lookAt`): 9 x 5 still poses over look yaw x pitch, which `BotOrb` blends round the pointer's direction |

The JSON has `"orb": 3`; `BotOrb` plays data without a `rest` clip (older orb2 recordings: front-on, 80 points,
`<r>>in`/`<r>>out` from and to `idle`) the old way.

    uv run --with playwright --with shapely --with numpy python record.py OUT [shape ...]
    uv run --with numpy python smooth.py OUT/*.json      # keep point order continuous, close loop seams
    uv run --with playwright --with shapely --with numpy python record.py --look OUT [shape ...]   # only (re)do the look grids, in place
    tar -C OUT -cf - . | xz -9e > ../../data/orbs.tar.xz

Uses the system Chromium (`/usr/bin/chromium`). All 15 shapes take about 35 minutes.
