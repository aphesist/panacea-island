# Panacea design system (SYSTEM.md)

One authoritative spec for the island shell: every number has a formula from `PkTheme.qml` tokens, or is marked
**[chosen]** (a decision made here, not derivable) or **[live]** (what the code does today). Where the live code
breaks the system it is listed in section 9 with the fix. Supersedes `DESIGN.md` wherever they differ (DESIGN.md
still says inset 12, side rule 24, radii 26/14/8, gap 9: all stale).

Reference renders (real kit, real wallpaper, owner's "notch" style, measurement lines on top): `~/Pictures/design-system/`
`compact-pill.png`, `card-action.png`, `stack.png`, `osd.png`, `persistent-activities.png`, `media.png`, each also as `*-floating.png` for the floating style (section 8), `icon-centring.png`, and the owner's reference video as a contact sheet, `ref-video.png` (frames from `~/Downloads/WhatsApp Video 2026-12-08 at 07.56.50.mp4`, an iPhone screen recording: measurements in 4.1 and 6.0).
Harness: `~/.cache/panacea-design/system/` (`SA..SP.qml`, `r.sh`; `SCALE=4 ./r.sh SA.qml out.png`).
Colour code in the renders: cyan = cap/corner centre axis, magenta = 10 inset / corner circles, yellow = content/element edges, green = column / baseline.

Research basis. Apple HIG Live Activities (fetched): compact leading/trailing 62.33 x 36.67 pt (430 pt phone) and
52.33 x 36.67 (393 pt); minimal 36.67-45 x 36.67; expanded 408 or 371 wide, 84-160 high; limited width 28 x 28;
"concentric margins, content snug, never poking into the rounded shape"; logos without a container; text medium
weight or heavier; animations at most 2 s; keep a layout stable when expanding (animate existing elements to new
positions, don't remove and re-add); one interactive element preferred; up to three activities (one attached
compact, others minimal, detached). **Alcove** (tryalcove.com): the site only lists "fluid transitions, instant
notifications, live activities, swipe gestures, customizable HUDs, lock-screen widgets"; layout, spring and
changelog details are not public (changelog page is empty, MacStories review is paywalled). Everything below that
borrows from Alcove (media layout, hover-expand, swipe) is therefore **[chosen]** from the Apple/Alcove
grammar, not measured from Alcove.

---------------------------------------------------------------------------------------------------------------

## 1. Foundations

### 1.1 Units and the scale
- Pixel snap unit **2 px** (island widths are `evenUp`: `round(v/2)*2`, so the centred island never lands on a half pixel).
- Spacing scale (`PkTheme`): `s1 4, s2 8, s3 12, s4 16, s5 20`. `gap` = round(0.75 x inset) = **8** (between cards/tiles in a grid, between stack layers, island-to-mark). `groupGap` **16**.
- Two structural constants everything else derives from: **inset = 10** (island edge -> surface, surface -> nested control) and **pill height h = 38** (`pillH`; floating style `floatH` 40, all formulas take `h` as a parameter).
- Control heights **[chosen] ladder: 26 / 30 / 34 / 38 / 44 (row)**. 26 = control inside a 38 pill (h - 12), 30 = action inside a card / text button, 34 = standalone button / search, 38 = field / pill, 44 = list row (52 with subtitle).

### 1.2 Radii and the concentric rule (the ONE rule)
Tokens: `rIsland` **32** (cfg `islandRadius`), `rSurface` = rIsland - inset = **22**, `rControl` = rSurface - inset = **12**, `rNested(r)` = max(6, r - 10), `concentric(R, d)` = max(6, R - d). G2 corners: `PkSquircle`, smoothing **0.6** (Figma 60 %; arc 36 deg, curve starts 1.6 r from the vertex; on a short side smoothing drops first, then radius, so `r = h/2` is an exact capsule). Below r = 6 G2 is invisible: use a plain `Rectangle` (dots, bars, 3 px threads).

**Rule.** A child whose edge is `d` px from its holder's edge, at a holder corner of radius `R`, has corner radius `r = max(6, R - d)`.
- If `r < h_child / 2`: a rounded square, radius `r` (art 56 at d 10 in R32 -> r 22; a 36 tile at d 10 in an R22 card -> r 12).
- If `R - d >= h_child / 2` the child is a **capsule or circle** (`r = h/2`). A capsule only stays concentric when it sits at **`d = R - h/2`** from both edges that meet at that corner (its end cap then shares the corner's centre). Never place a capsule at the generic inset and call it concentric.
  - Action pill h 30 in the island corner R32 -> **d = 17** right and bottom (`card-action.png`: the cyan cap circle and the magenta corner circle coincide).
  - Control h 26 in a compact pill (R = h/2 = 19) -> d = **6**, which is plain vertical centring; the same is true of a 26 ring, a 26 art circle.
  - Icon slot 22 in the pill cap -> d = 8; a 24 round button in an R22 card -> d = 10 exactly (`R - 12`).
- Pill/capsule holders: `R = H/2`, so everything on the cap shares the cap centre at **x = H/2 from the pill end** (38 pill: 19).
- Floating island (all four corners rounded): the first item in a top corner follows the same rule (36 circle -> d = 14). In the notch style the top corners are flat (square, joined to the screen edge by 12 px concave shoulders `notchFlare`), so the rule applies only to the two bottom corners.
- Things stacked *behind* a card (notification stack) are translated copies, not nested; see 3.7.

### 1.3 Insets and columns inside the island (card / expanded / page)
| Name | Value | Formula |
|---|---|---|
| surface inset (island edge -> tile, field, white pill zone, wash) | 10 | `inset` |
| content edge (text-only content, section labels, a 20 icon's visible edge) | 20 | `contentInset = 2 x inset` |
| lead axis (centre line of tile / icon column) | 28 | `inset + 36/2`; a 36 tile spans 10..46, a 20 icon box spans 18..38 (its Fluent ink starts ~2 px inside, optical edge 20) |
| text column after a 36 tile | 56 | `inset + 36 + inset`; after a 56 art: **76** (`inset + art + inset`) |
| page surface inset (a page sits `inset` in) | 10 | `pad = side` |
| row inset inside a `PkSection` / menu | 6 | **[chosen]**, hard-coded today (add token `rowInset`); row wash r = `concentric(22, 6)` = 16 |
Bottom padding of a card without actions = 10; with an action row = `R - h_action/2` (17) because the pill is concentric (3.3).

### 1.4 Strokes
- Hairline outline (`stroke` white .14, 1 px) on fields (`PkField` 1 px border). Divider `divider` white .06, 1 px, rare (menu separators, 6 in from each side).
- Ring: **3 px**, round caps, track `track` (white .12), arc `on` (#f4f4f4), red `accent` when low. Progress/slider track: **4** (in-card progress, `PkSlider`), **6** (OSD).
- Focus ring (`PkFocusRing`): 2 px `fg`, 5 px outside the control, same G2 radius (offset path).
- Scrollbar (`SetScroll`): 3 px thread, 5 on hover, `rgba(1,1,1,.22)`, 10 px clear of both ends, hidden when idle (420 ms fade).
- Icon weight: `size x 0.017` px added each side (both outline and filled; selecting never moves the glyph).

### 1.5 Colour (tokens; no loose alphas)
White `fg` #fff, `on` #f4f4f4 (switch on, the one main action; ink `onInk` #0a0a0a, `onSub` black .5), greys as white alpha: `soft` .70, `muted` .45, `faint` .28, `track` .12. Surfaces: `surface` .04, `surfaceLow` .025, `surfaceHover` .12, `selected` .08, `control` .065, `controlHover` .12, `hover` .12, `hoverPill` .12, `bubble` .07, `raised` #121212, `stroke` .14, `divider` .06, `selection` .25, `scrim` black .55. **One red + one privacy gold**: `accent` #d71921 (dots, recording, errors, destructive fills; graphic only) and `accentText` #ff7a7f (red that is text or a glyph on black).
**`privacy`** (owner-approved, 2026-12-08) = **`#FF9F0A`**: the in-use orange-gold Apple uses for the microphone and calls. Source: measured on the owner's reference video (`ref-video.png`): median of 403 fully saturated glyph pixels over 20 frames = `#FC9D0D` (max `#FFA21D`), snapped to Apple's system orange (dark) `#FF9F0A` (compression shifts the video a few levels). **Use: the live microphone / call wave in the side marks (section 6) and nothing else.** Always drawn bare with the halo below. Contrast: on black 10.2:1; on white 2.0:1 (alone it fails 3:1 on very light wallpapers, hence the halo). **Mark halo** (all side marks, red dot included): a soft black shadow, offset 0, `shadowOpacity` .6, blur .55 (about 6 px, MultiEffect); on a light wallpaper (sampled luma under the mark > 0.6) `shadowOpacity` .8, blur .35. Rendered over black / grey / white / warm in `persistent-activities.png`.
Contrast on black (computed): fg 21:1, soft 10.0:1, `muted` **4.4:1** (below AA 4.5: captions that are not the point only), `faint` 2.3:1 (disabled/placeholder only), `accent` 4.05:1 (graphics need 3:1: OK; never for text), `accentText` 8.3:1, `onInk` on `on` 17:1.
Rules: red dot = recording (and "needs you" badge); error = `accentText` glyph + text; state is never colour alone (shape/fill/weight changes too); selected = filled glyph + bold label, no pill; hover = the wash pill only (no icon change, no scale); white pill = the ONE main action per surface; no grey pill inside a grey pill.

### 1.6 Typography
Font `JetBrainsMono Nerd Font` (monospace: advance = 0.6 em, line box = 1.319 em, ascent 1.0195, descent 0.2996, cap height 0.73, x-height 0.55; measured). Centre a single-line text by its **line box** (`anchors.verticalCenter`): caps and digits then sit 0.005 em above true centre (0.06 px at 12 px), lowercase mass sits ~0.08 em low (1 px at 12): do not nudge, it is within tolerance.
| Role | px | weight | colour | line box |
|---|---|---|---|---|
| caption / trailing meta / time | 11 (`tCaption`) | 400, `tnum` | muted | 14.5 |
| label (pill label, button, menu row, body in card) | 12 (`tLabel`) | pill label Bold 700; button DemiBold 600; body 400 | fg / soft | 15.8 (card body `lineHeight 1.1`) |
| body | 13 (`tBody`) | 400 | fg | 17.1 |
| emphasis (card title) | 14 (`tEmph`) | Bold | fg | 18.5 |
| title | 20 (`tTitle`; 16 with a subtitle) | Bold | fg | 26.4 |
| display (clock digits) | 42 | dot-matrix `DotText` | fg | |
| ring numeral | **9** (only off-scale size; fits `3 digits` in a 20 inner circle: 3 x 5.4 = 16.2) | DemiBold | fg / accentText | |
Numbers that change use `tnum`/mono (timers, counts, %): a digit change never shifts layout. Pill: label 12 Bold fg, detail 12 regular soft, trailing meta 11 muted, **trailing value that is the state** (OSD %, battery %) 12 Bold fg. Card: caption 11 muted, title 14 Bold, body 12 soft, max 3 lines (2 in a stack), column spacing 2, first line box top = tile top = 10.

### 1.7 Icons
Fluent UI System Icons (Regular outline = idle; Filled = selected/on) via `PkIcon`; Phosphor only for brand marks; brand marks and logos full white. **Status icons with no selected state (toasts, OSD, headers) are always Filled; interactive icons are outline -> filled when selected.** Hover never changes the glyph. Token ladder `iXs 14, iSm 16, iMd 20, iLg 24, iXl 28`.
| Context | size | box | alignment |
|---|---|---|---|
| lead / trail icon in a pill (38) | **20** `iMd` | 22 slot | box centre on the cap centre (x = 19 / W - 19, y = 19) |
| row lead, header, OSD | 20 | 20 box at lead axis (centre x 28) | |
| tile glyph (Home tile) | 24 `iLg` | | on the lead axis |
| carets, small x | 14 `iXs` | | |
| media controls | 20 filled in a 36 target | | centre on the row axis |
**Optical centring (verified, `icon-centring.png`).** The 24 audited Fluent glyphs (headphones, wifi, bolt, battery-warning, speaker, sun, moon, mic, keyboard, mouse, check, bluetooth, folder, lock, warning, download, controller, phone, watch, screencast, video, shield) have their ink bounding box centred on their 20 box to within +-1 px (worst: battery-warning +0.8 px right because of its nub, warning triangle 1 px high, which is right since the mass is low). So the rule is **geometric: centre the 20 box on the axis, no per-glyph nudges**; the earlier misalignment came from the `pillPad` +3 offset and from mixed 18/20/22 slot sizes, not from the glyphs. Centre on the ink bounding box if a new glyph is >1 px off.

---------------------------------------------------------------------------------------------------------------

## 2. The island: size classes

Notch style (owner): flush to the top edge, top corners 0, concave shoulders `flare` 12, bottom corners R. Floating style: all four corners R, `floatH` 40, `floatGap` 10 from the top. Black `#000`, never a grey body.

| Class | W | H | R (bottom) | Notes |
|---|---|---|---|---|
| idle | `max(content + 28 (+140 with mascot), collapsedW 260)` even | 38 | 19 = H/2 | clock/media/weather; content centred |
| compact pill (state toast, prompt, working) | content, **240..440** even | 38 | 19 | section 2.1 |
| OSD pill | **256** (= 38 + 150 + 12 + 40 + 16) | 38 | 19 | section 3.3 |
| minimal | none: side marks instead (12 dot / 18 x 14 wave, no container) | | | section 6 |
| card (toast card, approval, media) | **440** | content, min 56, media 155 | **32** = `rIsland` | top corners 0 (notch) |
| expanded panel | `panelW` **540** (page width 520 = 540 - 2 x 10) | `expandedH` 620 (content may be shorter) | 32 | |
| editor / Zen bar / settings | 0.52 x screen (max 980) / 0.4 x screen (max 720) / `settingsW` | | 32 (settings: all four corners 32, detached) | |
Apple comparison: compact 52-62 x 36.7 wide-side, expanded 371-408 x 84-160. Ours: compact 240-440 x 38 (we have no camera to wrap, so one body, not two halves), expanded card 440 x 56-155.
Height of a card = `inset + max(36, text block) + [8 + action 30 + (R - 15)] or [inset]`; with a field add `8 + 36 (+22 hint)`; a nested surface adds `8 + its height`. (Live shell adds a stale `+24`, deviation D8.)

### 2.1 Compact pill anatomy (h = 38; `compact-pill.png`)
Axis: leading cap centre **x = 19** (= h/2), trailing cap centre **x = W - 19**, vertical centre **y = 19**.
- **Leading slot**: 22 px, box x 8..30, centred on x = 19. Icon 20 (box 9..29) or round image 22 (tile/art; concentric d = 8) or 26 round art (d = 6, x 6..32). Edge to icon box = `h/2 - size/2` = **9** (20), 8 (22), 6 (26). `pillPad(h, size)` must return exactly this (no +3).
- **Label x = 19 + slot/2 + 8**: 38 for a 22 slot (= h), 40 for a 26. Label 12 Bold fg, then 6, then detail 12 soft (elides first, right; label elides only when detail is gone; label max 220).
- **Trailing cap element** (ring 26, waveform 18 x 14, badge, small icon): centred on **x = W - 19**; ring 26 spans W-32..W-6 (d = 6, concentric with the cap). Gap from the preceding text = **12** (`s3`).
- **Trailing text** (no round body to be concentric with: "now", timer, count): right edge at **W - 16** (`s4`) **[chosen: optical, verified in render]**; the white action pill (26) ends at **W - 6** (d = (38-26)/2).
- **Width** = label x + label + 6 + detail + 12 + trailing slot (26 or text) + its edge; min 240, max 440; pads left-packed, trailing right-anchored, rounded up to even.
- Attention badge (red dot "needs you", Claude asking/approval): 8 px `accent` with a 2 px black ring, centred on the lead circle's NE point at 45 deg (for a 22 circle: centre (18.8, 3.2) from the lead box top-left).
- Text: vertically centred by line box on y = 19.
- Truncation: detail elides right; never wraps; trailing never truncates; the island widens first (to 440), then detail elides.

### 2.2 Minimal
Apple's minimal (a 36.7-45 circle for a second activity) does not exist here: persistent activities are **bare floating marks beside the island** (section 6), not a container. The floating split twin (a 38/40 black circle born from the pill, `twinGap` 8) remains a *state* container for a second live state (media / voice), not an indicator.

### 2.3 Card / expanded
- Tile 36 at (10, 10), concentric (circle: `R - 10 = 22 >= 18`); text column x = **56**, width `W - 56 - 20`; ✕ (hover only): 24 circle at (W - 34, 10), `hoverPill` wash, icon 12/14; right content edge `W - 20`.
- Rows of actions: one white pill (30), secondary text button(s) on the **content edge x = 20**, vertically centred on the pill centre y = `H - 32`; gap from text block to action row 8.
- A nested surface (approval command, stack list item, field): x = 10, width `W - 20`, radius `rSurface` 22 (or `concentric(22, 6)` for rows in it), padding `side` 10 -> its text lands on x = 20.
- Pages: a page sits at x = 10; content edge inside = `side`; header/rows per 3.8.

---------------------------------------------------------------------------------------------------------------

## 3. Components

### 3.1 Action pill / buttons
| Kind | Height | Where | Look |
|---|---|---|---|
| white action pill (the ONE main action) | **30** in a card, **26** in a compact pill, 34 standalone | concentric: `d = R_holder - h/2` from the right and bottom edges (card R32: 17; pill R19: 6) | fill `on`, ink `onInk`, 12 DemiBold, side padding **14** (label + 28), icon 14-16 + 6 gap |
| secondary (text button) | 30 | content edge x = 20 (left of the primary), vertically on the pill's centre line | no fill; ink `soft`, hover wash `hover` (pill, radius h/2) + `fg`; danger ink `accentText` |
| filled secondary | 34/30 | inside a page | `control` -> `controlHover` |
| danger | 34 | | `accent` fill, white ink |
Hover on the white pill: darker `on` x 1.05; press: scale **0.97**, 120 ms; disabled opacity 0.4. Icon in a button: 16 (`iSm`; 14 in small / pill buttons).
**The one placement rule**: the pill's end cap is concentric with the holder's corner: `d = R - h/2`. Derived values: 30 in R32 -> 17; 26 in R19 -> 6; 34 in R32 -> 15; 44 in R32 -> 10 (the only height for which d = inset). A left text action aligns to the content edge 20, not to the pill.

### 3.2 Rings and progress
Ring: 26 (cap element) / 28 live, stroke 3, track `track`, arc `on`, red `accent` when low (battery <= 20, signal <= 25), numeral 9 DemiBold centred, `accentText` when low. Placement: centre x = W - 19 (trailing cap), y = 19, d = 6 from the end. Fill animation 900 ms along the spring spline, 0 -> level when `active` turns on, from the old fill on level change; no number animation but the value text counts with the fill (charger). Linear progress: 4 px, radius 2, `track` + `fg`, on the 20 edges; time labels 11 muted `tnum` 4 px under the track (elapsed left, remaining right with a minus).

### 3.3 Sliders / OSD
OSD pill (volume, mic, brightness): lead icon 20 filled on the cap centre; **track 150 x 6**, radius 3, `track` + fill `on` (muted: fill `faint`, icon `muted`, value "-"), starting at **x = 38** (the label column), y = 19; value text box 40 wide, right-aligned, right edge **W - 16**, 12 Bold `tnum`; gap track -> value 12; W = **256**; shown 1700 ms (`osdTimer`), fill animates with the spring (120 ms `dFast`). Night light: lead moon 20, text 12 Bold "Night light on/off" on x = 38. Glyph follows level: speaker 0/1/2 waves (0, <= 0.5, > 0.5), sun-low <= 0.5 else sun-full, mic / mic-slash. `PkSlider` (page): track 4, knob 18 `fg`, hit height 22, knob scale on press `dFast`. `PkVSlider`: 64 x 180, R22 (`rSurface`), white fill from the bottom with ink inside (`onInk`), 44 touch zone.

### 3.4 Tiles
Home tile `PkTile`: 139 x 86, R22, `surface` -> `surfaceHover`; on = `on` fill, `onInk` ink; icon 24 at (10, 14); caret 13 at right 12 (D14); title 12, sub 11 at x = 10 (`side`). App tile (`PkAppTile`): 36 circle at the inset in a card (concentric), 22 circle in a pill (d = 8), 56 r22 for media art, never the 22.37 % app-icon grid when it sits one inset inside a rounded holder. Claude tile: `#d97757` + white mark at 64 % of the tile. Critter: integer cells 2 px (pill) / 3 px (card).

### 3.5 Rows and lists
`PkRow` 44 (52 with a subtitle), radius `rSurface` (flush) or `concentric(22, shift)` inside a section; icon 20 at the lead axis (box x 18, centre 28), text x = 56, trailing right edge `W - 20`, trailing spacing 10, caret 14; title 12/13, sub 11 muted, selected = Bold + filled icon. `PkSection`: caption 11 muted at x = 10, card R22 `surface`, rows 6 in (r16), groups 16 apart. `PkField` 38 capsule, `surface` + 1 px `stroke`, text 13 at x = 10 + 8; `PkSearch` 34 capsule, icon 16 at x = 10, text at 10 + 36, clear x 13 at right 3.

### 3.6 Menus
Panel `raised` #121212, R22 (or `concentric(cornerR, 10)` snapped into an island corner, 10 from both edges), padding **6**, row **30**, separator 9 (line 1 px, 6 in), row wash `hoverPill` r = `concentric(22, 6)` = 16, check 16 (thick) in a 22 lead column, icon 16, text 12 (selected Bold), hint 11 muted right. Content must land on 10 from the panel edge (6 pad + **4** row edge; live 6 + 6 = 12, D17). Open: fade 120 ms + scale 0.97 -> 1 along the spring; close 90 ms. Opens inside the island, 10 from its edges.

### 3.7 Stacks (`stack.png`)
Waiting notifications peek under the card as **translated copies** of its outline: layer n (1..2): inset **8n** each side, **8n** lower (step = `gap`), radius **R - 8n** (24, 16), black at **.78 / .45**, layer 2 masked by layer 1 so alphas don't pile up; at most two layers whatever the count (the count is "+N" in the pill and "Show N more" in the card). The peek is a crescent 8 thick at the centre, tapering to 0 at the corner start (the layers are behind, not inside, so the concentric rule does not apply). Opened list: items are R22 `surface` blocks at x = 10, 52 high, 6 apart; text lands on 20; actions row as 3.1.

### 3.8 Toggles, chips, scrollbars, fades
Toggle 46 x 28, pad 3, knob 22 (off 20: light-on-dark reads bigger), on = `on` fill + `onInk` knob, off = `track` fill + `muted` knob; knob spring k 380 / c 23, stretches with speed, leans on press (180 ms OutCubic); drag works. Chip 30, icon 14. Scroll fade (`PkScrollFade`): 36 px ramp + 9 px blur at the edge, 160 ms tween when an edge is reached, content runs under headers (`headLen`); only when `contentHeight > height + 1`. Header (`PkHeader`): 32 (40 with sub), title 20 (16 with sub) Bold, back button at x = side - 7.

---------------------------------------------------------------------------------------------------------------

## 4. Motion

Principle: **one spring per shape, content follows the shape, nothing blinks.**
- **Shape spring** (`PkMotion`, SwiftUI-equivalent, perceptual duration 0.5 s): `omega0 = 2pi/0.5 = 12.57`, stiffness **157.9**, damping `2 x zeta x omega0` with zeta = 1 - bounce: **snappy (default) bounce .15, zeta .85, damping 21.4**; smooth bounce 0 (zeta 1, damping 25.1); bouncy bounce .3 (zeta .7, damping 17.6). Settle window **625 ms** (`PkMotion.ms`; the Bezier spline has 10 pieces). Width, height, x/y and all four corner radii are `PkMorph`s with the same `ms`/`bounce`; a radius that depends on size is derived (`min(R, h/2)`), never animated separately. Floating style: height x1.15 (719 ms), split gap x1.3 (813 ms), width squash `+4 x min(1, |v|/2600)` px.
- **Content during a morph.** Compact content opacity = `room^2`, `room = clamp((W - content.implicitW + 30)/30) x clamp((h + 16 - hostH)/16)` (visible only once the shape is big enough, symmetric on the way out). Card content: `clamp((H - pillH - 10)/30)`. Idle content: opacity + blur (`blur = 1 - opacity`, `blurMax 20`). **Rule [chosen]**: every enter/exit = opacity (+ the same blur ramp, no scale on text; icons/art scale 0.8 -> 1 on the island spring; the charging bolt pops 0.2 -> 1 in 700 ms), stagger lead 0 / label +40 / trailing +80 ms, never overlapping an element moving to a new position (animate that one, cross-fade the rest: Apple).
- **Timings** (kit, follow Reduce motion): `dFast` **120** (hover, press, colour, small fades), `dBase` **200** (state), `dSlow` **320** (tab slides); shell `animFast` = 0.52 x animMs = **325** (pill visibility fades; D25 two "fast"s). Press = scale **0.97**, 120 ms; hover wash colour 120 ms; menu open 120 / close 90; ring fill 900; segmented-like slides 320 on the spring.
- **Hover / pointer**: pointer on the island expands it (`expandTimer` 0 ms) only if re-armed; re-arm **450 ms** after the pointer left; collapse **180 ms** after leaving (restarted while morphing: the compositor can send a spurious leave mid-morph); a toast under the pointer extends by 1200 ms per check. Click on a compact pill opens its card/page. **Swipe [chosen, new]**: horizontal swipe on a card/pill dismisses (to the side, 200 ms, the stack steps forward on the spring), on media = previous/next track.
- **Toast lifetimes [live]**: notification 5000 ms (critical sticky), approval until expiry, question until seen, "allowed" 1500, OSD 1700, Wi-Fi/Bluetooth 2500, charger 2300 (low battery 3500), critical battery sticky up to 60 s.
- **Reduce motion** (`sys.noMotion`): all durations 0, springs replaced by instant set, pops/pulses/blink/waves static (dot at opacity 1, waveform bars flat at mid height), liquid light static at its level, ring at its value, content swaps instant. State changes stay visible by shape/fill.
- **Charger plug-in [live]**: pill, liquid light fills to the battery level (`PkCharge`, green while charging, red when low), bolt springs in 0.2 -> 1 over 700 ms, % counts up with the fill; shown 2300 ms.
- **Unplug [new, chosen]**: no toast exists today. Pill (240 x 38): lead `plugs` (plug_disconnected) filled 20 cross-fades from the bolt in 120 ms, label "Unplugged" 12 Bold, detail "On battery" soft, trailing **%** 12 Bold fg tnum; the light **drains** from level to 0 in 600 ms along the no-overshoot curve (`PkMotion.soft`), no pop; red only if <= 20 %; 2300 ms.
- **Low battery 15 % [live + spec]**: lead `battery-warning` filled `accentText` pops 0.2 -> 1 (700 ms), label "Low battery" `accentText` Bold, trailing "15%" `accentText` 12 Bold, red liquid fills to 15 % of the pill width, one red island glow (2200 ms); shown 3500 ms; once per discharge. **Critical 5 %**: same grammar with label "Battery 5%", the white action pill 26 "Saver" at W - 6, sticky (<= 60 s) until Saver / click / charger; no looping animation anywhere in it.

### 4.1 Tab / page swap (measured from the owner's reference video, `ref-video.png` B and C)
What the video shows (30 fps frames, 33 ms apart; X's profile tabs on an iPhone, the swap takes **5-6 frames, 170-200 ms to 95 %**, decelerating, **no overshoot, no scale, no blur, no fade of the content**). The effect is made by **occlusion and translation**, not by crossfading:
1. **Tab strip.** The selected tab = filled icon + bold label (+ caret); unselected = icon only. On a change, in parallel:
   - the **old label slides left, behind a hard clip edge at its icon's right edge**: letters vanish from the left ("Posts" -> "osts" -> "sts" -> "ts" -> gone); the text is not scaled and not faded;
   - the **new label slides out from behind its own icon**, rightwards, through the same kind of edge: its right end shows first ("plies" -> "eplies" -> "Replies");
   - the tab widths change (old: icon + 8 + label -> icon; new: icon -> icon + 8 + label), so the icons travel with the layout; the outline <-> filled glyph swap happens during the same 170 ms;
   - ~~the sliding underline~~ **removed per owner 2026-12-08** (the reference video had one; the island's strip does not get it). The selected tab is marked by its filled icon + label only.
2. **Page.** A horizontal pager: the old page translates out by `-(W + 8)` and the new page in from `+(W + 8)` (direction = order of the tabs: a tab to the right moves content left), **8 px (`gap`) of black between the pages** (6-8 in the video), both pages clipped to the page rectangle with a hard edge, same spring, pure x translation.
3. **Spring [chosen from the measurement]**: perceptual duration **0.25 s**, bounce **0** (critically damped): `omega0 = 2pi/0.25 = 25.1`, stiffness **631**, damping **50.3**; 95 % at 0.19 s, settled (1 %) at ~0.26 s. One spring for the strip and pager. This is faster than the 0.5 s island shape spring on purpose: a swap is a gesture, a morph is a state change.
4. Interruptible: a second tap retargets the springs with the current velocity (nothing restarts from rest). Hover wash behind a tab (`hoverPill`) is independent of the swap. Reduce motion: instant (page replaced, no slide).
5. **Inside the island**: the island's tab strip (Home / Claude / Zen ...) uses 1; the page body is pager-clipped to the island body (inset 10, R `rControl`), while the island's own height/width follow the shape spring (4.0) concurrently; incoming page content fades in only by the `room` rule if the shape is still growing.
Live (v135): tab click -> label clip + slide (no underline: removed per owner 2026-12-08), pager with the old page leaving (grabbed image), 260 ms curve; a page change that does not come from a tab click is instant.

---------------------------------------------------------------------------------------------------------------

## 5. State grammar

**Compact pill** `[lead cap 22 slot] [label 12 Bold] 6 [detail 12 soft] ... [trail: ring 26 | meta 11 muted | value 12 Bold | action pill 26 | waveform]`.
**Card** `[tile 36 @10,10] [caption 11 muted . title 14 Bold . body 12 soft @56] [x @W-34]`, `[secondary @20] ... [white pill 30 @ d17]`, optional nested surface between.
**Expanded** adds a second row grammar (rows 44/52, lead axis 28, text 56, trailing W - 20).
A state exists in all three sizes when it has more to say; the compact pill is the same information, the card adds detail and actions, positions of identical elements never change between them (Apple: expand predictably).

| State | Compact pill | Card |
|---|---|---|
| Wi-Fi connected / weak / lost | `wifi-high|medium|low` filled 20 (level glyph), SSID Bold, "Connected" / "Weak signal" soft; lost: `wifi-slash` + "Disconnected" `accentText`; **no ring** (the glyph shows signal) | n/a |
| Bluetooth | device icon, name Bold, "Connected" / "Low battery" (`accentText`) soft, **ring 26 on the trailing cap** (battery %, red <= 20); disconnected: `bluetooth-slash` red text, no ring | n/a |
| Charger / low / critical | section 4; bolt or `battery-warning` lead, label, % trailing | |
| Notification | `PkAppTile` 22 circle, app Bold, "sender . text" soft, "now" 11 muted at W - 16 (stack: "+N") | tile 36, "App . now" / title / 3 lines, ✕ on hover, actions |
| Approval | tile + red badge, "wants to run ...", countdown 11 muted tnum | nested command surface R22, Deny (text) + "Allow once" (white 30 @ d17) |
| Volume / mic / brightness / night | section 3.3 | |
| **Media / Spotify controller** (Alcove grammar, **[chosen]**) | art **26 circle** on the leading cap (d 6, label x = 40), title 12 Bold, artist 12 soft (elide), 4-bar waveform 18 x 14 (bars 3 wide, gap 2, heights .55/1/.7/.4 x 14, live from cava, paused = flat) centred on W - 19; click toggles card, scroll = volume | `media.png`: art **56** r22 at (10, 10); title 14 Bold at (76, 19), artist . album 12 soft at (76, 39); waveform 5 bars 3 w / gap 3 / 20 h right edge W - 20, centred on the art's centre y; track 4 at y = 78 on the 20 edges (knob 12 appears on hover, drag scrubs); times 11 muted tnum at y = 86; controls row y 109..145 (36): prev / next 20 filled at centre +-56, **play/pause = the one white 36 circle** (`on`, `onInk` 20 icon); total H = 10 + 56 + 12 + 4 + 4 + 15 + 8 + 36 + 10 = 155 |
Media cross-fade on track change: art cross-fades 200 ms with a 0.96 -> 1 settle, title/artist slide-fade 12 px with the +40 ms stagger; progress resets without animating backwards.

---------------------------------------------------------------------------------------------------------------

## 6. Persistent activities and readability across states

Owner decision (2026-12-08, replaces the black side bubbles/tabs): **no container.** A running activity is shown by a **bare mark floating on the wallpaper beside the island**: a **red dot** for recording, a **golden live audio wave** for the microphone or a call. The marks are their own objects, not part of any state's content, so no state's `visible:` chain can hide them: they stay for as long as the activity runs, through every island state.

### 6.0 Reference video, reconciled (`ref-video.png` A and D)
The iOS clip shows a 36 x 37 black circle beside the island holding a 12.5 px red dot (gap 8, dot centred, breathing 84-100 % over ~1.7 s) and an orange mic glyph on the island's leading cap. We keep from it: the **side position, the 8 px gap, the slot of one pill height centred on the top band, the dot at 0.34 of that height (12 of 38), the breathing, the orange-gold as the mic colour, and "marks never move or blink when the screen behind changes"**. We drop: the black circle (owner: it did not belong) and the mic glyph inside the island (a live wave beside the island instead).

### 6.1 What gets a mark
| Mark | Means | Look |
|---|---|---|
| **red dot**, right of the island | screen recording, screen sharing, camera in use [chosen: all "your screen / camera is being captured"], dictation recording | disc 12, `accent`, breathing (6.3) |
| **gold wave**, left of the island | microphone in use, call (voice) | 4 bars 3 wide, gap 2, radius 1.5, 18 x 14, `privacy`, **live**: heights follow the mic level (`MicCavaSource` bands), min 3 max 14, attack 90 ms, release 180 ms; silence or muted = flat 3 px dots at `privacy` alpha .6; Reduce motion = flat |
Fixed sides (dot right, wave left, as in the video's recording-on-the-right): nothing swaps places. At most one of each; several microphone users or several captures merge into one mark. Everything else (file copy, timer, media, island chat working, VPN) **has no side mark**: it lives in the island's own idle content or compact pill (its state), so the sides stay reserved for privacy-relevant activity.

### 6.2 Where a mark sits (the formula)
Every mark has an invisible **slot** of one pill height `h` (38 notch / 40 floating) and a mark centred in it. The slot touches the island's visible edge at the distance
**`g = flare + gap`** from it: notch **12 + 8 = 20**, floating **0 + 8 = 8** (`gap` = 8, `flare` = `notchFlare` 12 or 0; the flare is the black concave shoulder, so the 8 px gap is measured from where the black really ends).
- Mark centre **x = island edge +- (g + h/2)**: notch **39**, floating **28** from the edge (right mark outward from the right edge, wave outward from the left edge).
- Mark centre **y = island top + h/2** (the top band, whatever the island's height): notch 19 from the screen top, floating `floatGap` + 20 = 30.
- Slot = hit/hover target (h x h); the visible mark is 12 or 18 x 14 inside it.
| State | Behaviour |
|---|---|
| idle, compact pill, OSD, toast | marks level with the pill, same offset from its edge; pill content untouched |
| card / expanded / page | marks stay level with the **top band** (y = h/2), not the card's centre; they ride the island's **animated edge** (x bound to the morphing width, same spring) |
| notification showing (pill or card) | no interaction: the notification is inside the island, the marks outside it |
| Settings open (island detached, 4 corners R32) | same formula with the detached island's edge |
| screen too narrow (`edge + g + h > screenW - gap`) | clamp the mark centre to `screenW - gap - h/2` (never off screen, may overlap nothing but wallpaper) |
Renders: `persistent-activities.png` and `-floating.png` (idle, compact pill, card, plus a legibility strip over black / grey / white / warm).

### 6.3 Colour rules
- **Red dot = recording/capture only** (the one red). It **breathes 84 % <-> 100 % brightness (opacity .84 <-> 1), 1.7 s period, ease-in-out with ~0.25 s holds** (measured from the video; today .25 <-> 1 in 620 ms is a flash). Paused recording = static dot at `muted` + no breathing (today amber `colWarn`, D21). Reduce motion = static.
- **Gold wave = `privacy` `#FF9F0A`, microphone / call only.** No other use of that colour.
- Both marks always carry the halo (1.5). Nothing else in the island is orange.

### 6.4 Transition (never blinks out)
- **Appear**: the mark glides out of the island's edge: it starts 12 px toward the island (at x = final -+ 12 on the island side), scale 0.4, opacity 0, and settles on the **island shape spring** (4.0); opacity ramps with `dBase` 200 ms (soft curve, no overshoot); the wave's bars grow from 3 px with a +40 ms stagger. **Disappear**: reverse, opacity first (200 ms), then the glide back into the edge; nothing pops.
- **State changes**: the mark does not animate on its own; only its x follows the island's edge (bound to the same `PkMorph` width), so during a morph it travels with the edge on the same spring; y never changes. A state's own `visible` chain must never reference a mark.
- **Hover** a mark: scale 1.15 on `dFast` and its timer (`0:42`, 12 Bold `tnum`, soft shadow) fades in on its outer side; **click** opens that activity's card (recording: Pause / Stop, never stops on one click; microphone: app + Mute). Right-click: none.
- Merge: a second source for the same mark changes nothing visually; the mark ends only when the last source ends, then the disappear animation runs.
- Not in the video (so specified here, not measured): appear/disappear, merge, hover.

### 6.5 Readability
- Sizes: dot 12, wave 18 x 14 (bar >= 3 wide). Contrast: halo makes the dot and gold wave legible on any wallpaper; unaided: dot 4.05:1 on black, gold 10.2:1 on black, 2.0:1 on white (the reason for the halo, and for the stronger halo on light wallpapers).
- Never truncated: no text in a mark (the timer appears only on hover and is measured, not elided).
- Never collide with content: marks are outside the island rectangle by `g`, so no state's content can overlap them; the island stays centred (marks do not shift it).
- State text contrast unchanged: label 21:1, detail 10:1, meta (`muted`) 4.4:1 for 11 px meta only.

---------------------------------------------------------------------------------------------------------------

## 7. "Little things" checklist
Marks persist (6) . counts and values update in place (digits `tnum`, no re-layout, no re-pop) . timers tick monospaced, 1 s, aligned right . nothing jumps: a state change animates existing elements to new positions on the same spring . content cross-fades (opacity + blur) during morphs, never pops . hover/press feedback within 120 ms, same wash everywhere, press = 0.97 . one white action per surface, secondary = text . icons centred on the cap axis, labels start at `19 + slot/2 + 8` . trailing and leading are mirrors . red appears only for recording/urgent/error . a question stays until seen, an approval shows its countdown . the island never covers its own marks . sticky states have an exit (Saver, ✕, click) . every toast has a lifetime (4) and hover extends it . Reduce motion still shows every state change . no "Panacea" text in any notification . every curve is `PkSquircle` with a concentric radius . numerals in rings are 9 px max and never red text on red fill.

---------------------------------------------------------------------------------------------------------------

## 8. Two styles: notch and floating

`cfg.islandStyle`: **notch** (attached to the top edge, top corners 0, 12 px concave shoulders `notchFlare`) or **floating** (a detached capsule `floatGap` 10 below the top edge, **all four corners rounded**, no flare). Every formula in sections 1-6 takes `h` (pill height), `R_pill = min(h/2, 32)`, `R_card = rIsland` 32, `flare`; only the values below differ. Renders: `*-floating.png`.
| | notch | floating | Why / formula |
|---|---|---|---|
| pill height `h` | 38 (`pillH`) | **40** (`floatH`) | all cap numbers derive from `h` |
| top offset | 0 (flush) | **`floatGap` 10** (the settings preview `PsIsle` draws 8: D31) | |
| corners | top 0, bottom R | **all four R** | `floatR = min(H/2, 32)`: a morphing height changes the radius, derived, not animated separately |
| pill R | 19 | **20** | `h/2` |
| cap centre `x` | 19 | **20** | `h/2` |
| lead icon 20: edge pad | 9 | **10** | `h/2 - 10` |
| lead slot 22 / art 26: d | 8 / 6 | **9 / 7** | `h/2 - 11`, `(h - 26)/2` |
| ring 26, white action pill 26: d from the end | 6 | **7** | `(h - 26)/2` = `R - 13` |
| label x (22 slot) | 38 | **39** | `h/2 + 11 + 8` (art 26: 40 / 41) |
| trailing text edge | W - 16 | W - 16 | token `s4`, unchanged |
| compact W | 240..440 | 240..440 | |
| OSD W | **256** | **258** | `labelX + 150 + 12 + 40 + 16`, rounded to even |
| idle W | >= 260 | >= 260 | |
| card W / R | 440 / bottom 32, top 0 | 440 / **32 all four** | |
| card min H | 56 | **64** (= 2R, so the top and bottom arcs never collide) | |
| **tile 36 (circle) at the top-left** | d = 10 (flat top: the rule applies to the bottom corners only) | **d = 14** | strict concentric: `R - 36/2` (tile centre = corner centre (32, 32)) |
| text column | **56** = 10 + 36 + 10 | **60** = 14 + 36 + 10 | `tileD + 46` |
| close x (24 circle, hover) at the top-right | d = 10 | **d = 20** (`R - 12`: its centre = the corner centre) | |
| card top padding | 10 | **14** | `tileD`; card H = `tileD + max(36, text) + bottom` |
| bottom inset with the action pill | 17 | **17** | the bottom corners are R32 in both: `R - 30/2` |
| content edge / surface inset | 20 / 10 | 20 / 10 | rows and nested surfaces are not at a corner |
| media art 56 | r22 at d 10 | r22 at d 10 | a rounded square is concentric at **any** d (`r = R - d`); only capsules/circles need `d = R - h/2` |
| stack layers | inset 8n, down 8n, R - 8n, top corners square (hidden) | same offsets and radii, **top corners rounded R - 8n** (a square corner would poke out of the card's round corner: seen in the first render) | `gap` 8 |
| persistent marks | slot at `g = 12 + 8 = 20`, centre 39 from the edge, y = 19 | `g = 0 + 8 = 8`, centre **28** from the edge, y = `floatGap + 20` = 30 | `g = flare + gap`, centre = `g + h/2` |
| morph | one spring, corners top 0 <-> bottom R | one spring; height x1.15, split gap x1.3, width squash `+4 x min(1, |v|/2600)` px | 4.0 |
| settings / panel open | notch detaches: all four R32 (as floating) | same | |
**Concentricising a card's top corners (floating)**: any capsule/circle child that touches a top corner uses `d = R - h_child/2` exactly like the bottom action pill (tile 36: 14, close 24: 20); rounded squares use `r = R - d`; text and rows are not corner children. In the notch the same elements sit at the 10 inset because the top corners are flat.
Both styles share: type, colours, strokes, icon sizes, stack, OSD grammar, motion, marks formula (with their own `flare`, `h`).

---------------------------------------------------------------------------------------------------------------

## 9. Deviations (live code vs this system)

| # | Where | Today | Fix | Status |
|---|---|---|---|---|
| D1 | `PkTheme.pillPad` | `h/2 - icon/2 + 3`: icon centre 3 px inside the cap centre (22, not 19) | `round(h/2 - icon/2)`; lead centre = 19 | Fixed 2026-12-08: `pillPad` = `round(h/2 - icon/2)`. BotsPill, IslandHalf, MpvBar moved to new `sidePad` (the old +3), layout unchanged. |
| D2 | `PkToastLine` (BT, Wi-Fi) | centred RowLayout, caption-over-name two lines, 24 icon, ring 36 away, island = content + 48 | pill grammar 2.1 (PillRow in the harness): lead on cap, label+detail one line, ring on W - 19 | Fixed 2026-12-08 for the compact pill: `PkToastLine` rewritten (fills the pill, icon on the cap, name Bold + detail soft, ring on W - 19); island width = `IslandToasts.btWidth/wifiWidth` (240..440). |
| D3 | `PkRing` | 28 px; ring floats (owner screenshot: ring 36 px from the text, 14 from the end) | 26, centre W - 19 | Fixed 2026-12-08: 26 px, centre W - 19 (placed by `PkToastLine`). |
| D4 | Wi-Fi toast | signal ring next to a signal glyph | remove the ring | Fixed 2026-12-08: no ring on Wi-Fi; detail shows Weak signal at quality <= 33. |
| D5 | `IslandToasts` charger/OSD/night rows | `anchors.centerIn` rows, 22/12/11 spacings, 14 DemiBold text, width = content + 32/48 | OSD W = 256 on the axis grid; text 12 Bold | Fixed 2026-12-08: charger = pill grammar (bolt on the cap, label x 38, % at W - 16, 12 Bold, W 240); OSD and night light on the axis grid, `osdWidth` 256 / 258, shell no longer adds 32. |
| D6 | `IslandPill` | lead via `pillPad` (+3), `allowed` check icon 18, trailing text at `pillPad(h,22)` = 11 from the end, label at icon + 8 | slot 22, icon 20, label x = 38, trailing text W - 16 | Fixed 2026-12-08: slot 22, icon 20, label x 38, trailing at W - 16, allowed check 20. |
| D7 | critical battery pill | label 14 DemiBold "5% battery", lead at `pillPad` | 12 Bold "Battery 5%"; Saver already 26 at d = 6 (compliant) | Fixed 2026-12-08: 12 Bold "Battery 5%" on x 38, icon via `pillPad`. Label colour `accentText` (reading "same grammar" as the 15 % pill); Saver unchanged. |
| D8 | shell toast card height | `toastCapsule.implicitHeight + 24` (stale inset 12) while margins are `inset` 10 | `implicitHeight + 2 x inset` | Fixed 2026-12-08: `implicitHeight + 2 x inset` (portal-patch v133). |
| D9 | shell card actions | `toastCapsule` margins = 10 on all sides, so the white pill sits 10 from corner edges (owner "white pill edge") | pill at `R - h/2` = 17 right + bottom | Fixed 2026-12-08: pill at d 17 right + bottom (Layout margins `rIsland - 15 - inset`), secondary text on x 20, card spacing 8 (portal-patch v133). |
| D10 | `NotifStack` | scaled 0.94/0.88, peek 8 / 7, radii x0.94/0.88, black .66/.36 | translated copies: inset 8n, down 8n, radius R - 8n, .78/.45 | Fixed 2026-12-08: `NotifStack` = translated copies (inset `gap` x n, n x 8 lower, radius R - 8n, .78 / .45), stack height card + 16 (portal-patch v134 syncs the file). |
| D11 | `PkNotifCard` | text spacing 3, tile y 10 / text y 10, ✕ = icon button 13 at margin 8 | spacing 2; ✕ 24 circle at the 10 inset (concentric in R22) | Fixed 2026-12-08: spacing 2, text column 56 (right edge W - 20), 24 circle at the 10 inset (`hoverPill`, icon 14), height `max(36, text) + 2 x inset` (min 56). The shell's own toast card keeps its PkIconButton close (not in this row). |
| D12 | `PkButton` | 34 / small 28; icons 14 / 16 | 34 / 30 (26 inside pills); icons on ladder | Fixed 2026-12-08: 34 / small 30 / new `pill` 26; side padding 14; icon `iSm` 16 (14 small / pill); label 12 DemiBold. No caller uses `pill` yet. |
| D13 | `PkChip` 32, `PkSegmented` 32 | off the height ladder (and a pill-in-pill) | 30; segmented removed per owner | Fixed 2026-12-08: `PkChip` 30; `PkSegmented.qml` deleted (it had no users; `PkMenuSelect` / `PkPictureChoice` are the spec'd controls). A stale copy stays in `~/.config/panacea/` (unused, harmless). |
| D14 | icon sizes | 16 (menu, search, buttons), 13 (caret, x), 12, 17 token | map to 14 / 17 (or Fluent masters, O4) | Fixed 2026-12-08 for the kit and views: `iSm` 16, `iXl` 28, carets / small x 13 -> 14 (PkTile, PkSearch, Home, Discord, BotCard, PsIsland), toolbar 18 -> 20 (PkImageViewer, BotChatBox, MusicWidget). Open: `chat-patch.py` strays (`iXs - 1`, `iXs + 1`, `iXs - 3` = 13 / 15 / 11), logos at 30 (AiLogo), PsAi 18, PsInput 22 (not icons / preview). |
| D15 | `PkToggle` | raw `veil(0.1)` / `veil(0.5)` | `track` / `muted` tokens | Fixed 2026-12-08: off fill `track`, off knob `muted`. |
| D16 | `PkMenuPanel`/`Row` | pad 6 + edge 6 = content 12 from panel edge; "12 padding" comment | edge 4 so content lands on 10 | Fixed 2026-12-08: row edge 4 (pad 6 + 4 = 10); wash radius stays `concentric(22, rowInset)` = 16; `PkMenuPanel.textX` follows. |
| D17 | `PkSection`, menu | hard-coded 6 row inset | token `rowInset` | Fixed 2026-12-08: token `rowInset` 6 in `PkTheme`, used by `PkSection` and `PkMenuPanel`. |
| D18 | `PkAppTile` pill | circle 22 at `pillPad` (11) | d = `h/2 - 11` (8 notch, 9 floating) | Fixed 2026-12-08: via D1 + D6, the 22 circle sits at x = 8 (9 floating). |
| D19 | `IslandPill` badge | dot 9 + 2 ring at (w - 6, -2) improvised | 8 + 2 ring at the 45 deg point of the lead circle | Fixed 2026-12-08: 8 px `accent` + 2 px black ring (12 total), centred on the lead circle's NE point. |
| D20 | comments in `PkAppTile`, shell, `PkNotifCard`, DESIGN.md | r26, r14, 12 inset, 8 inset, 24 side rule, gap 9 | rewrite to this document | Fixed 2026-12-08: DESIGN.md rewritten to inset 10 / content edge 20 / axis 28 / rowText 36 / concentric pills (and points to this file); headers of PkTheme, PkAppTile, PkRow, PkSection, PkField, PkSearch, PkHeader, the shell's toast-card patch comments. |
| D21 | recording dot (`nothingCapsule`, shell.qml ~7494, 7915) | exists only inside the idle clock pill (7 px; 8 px vertical); hidden by `visible: !btToastActive && !wifiToastActive && !acToastActive && !recPickActive && !voxActive && !osdActive && !toastActive && !zenBarShown && !mpvShown && !botsPillShown && !chatPillShown && !expanded`: vanishes in every other state; blinks .25 <-> 1 in 620 ms (ignores Reduce motion); paused colour `colWarn` amber (second colour) | side marks, section 6 | Open: no side marks live (section 6 not built); this row and D23 / D24 wait for the marks. |
| D22 | recording state source | `record.sh status` polled every **15 s** when idle (1 s when recording): an externally started recording shows late | subscribe/inotify on the status file, or poll 2 s | Fixed 2026-12-08: poll 2 s idle (1 s recording), portal-patch v134 (no inotify: the state file is deleted on stop and a killed recorder leaves it behind, so a poll is the robust source). |
| D23 | dictation (`voxActive`) | `voxState.length > 0 && !expanded && voxTo !== "chat"`: indicator gone while the island is expanded or routed to chat; its pill hides the clock and any rec dot; dot 7 px | gold wave mark + keep the voice wave only in its own pill | Open: waits for the section 6 marks. |
| D24 | mic / camera / call / screen share | no mic or camera indicator at all; Discord call only as a split half (`splitActs`, floating style and both halves occupied) | side marks (dot + wave), section 6 | Open: waits for the section 6 marks. |
| D25 | durations | kit `dFast` 120 vs shell `animFast` 325 | one name each: `dFast` 120 (colour), `animFast` -> `dMorphFade` 325 | Fixed 2026-12-08: shell `animFast` -> `dMorphFade` (portal-patch v133); `animFast` kept as an alias only for Panacea's own views (BatteryDetails, Launchpad, ControlsView). |
| D26 | charger light | green liquid (`PkCharge`): second accent colour | owner decision O5 | Fixed (owner decision: charger = accent). |
| D27 | minimal / twin | exists only in floating style (split); notch style has none | not needed: marks (6) | Not needed (owner: marks, section 6). |
| D28 | `PkRing`, `PkToastLine` type | 9 / 11 / 14 mixed roles | roles in 1.6 | Fixed 2026-12-08: ring numeral 9 DemiBold, pill type 12 Bold / 12 soft / 11 muted via the rewritten `PkToastLine`. |
| D29 | `PkCritter` pill | 2 px cells fixed, no token | token for 2/3 px | Fixed 2026-12-08: tokens `critterPill` 2 / `critterCard` 3 in `PkTheme` (PkAppTile, IslandPill); `PkLabMark`'s own px ladder left as is. |
| D31 | `PsIsle` (settings previews) | floating gap 8, round `h/2`, flare 9 (notch) | `floatGap` 10, flare 12, `floatH` 40 | Fixed 2026-12-08: `PsIsle` defaults floating gap 10, notch flare 12, h 40 floating / 38 notch; callers that pass their own scaled sizes (PsAi, PsLook, PsNotifDemo, PsIsland tiles) unchanged. |
| D32 | live floating card | tile and close button at the 10 inset (not concentric in round top corners) | tile d 14, close d 20, text col 60 | Fixed 2026-12-08 (portal-patch v134): floating card tile at d 14, text column 60, close box centred where a 24 circle at d 20 sits (it is still `PkIconButton`, 28 box); notch close centred at 22 (spec 2.3). Needs a human look on the real floating island. |
| D30 | page / tab swap (shell.qml ~8227) | only the new page slides 24 px + fades 240 ms, the old page vanishes instantly; tab strip has no label clip, no sliding underline | spec 4.1 | Fixed 2026-12-08 (portal-patch v134): label clip + slide, old page leaves (grabbed to an image on a tab click) with 8 px gap, one 260 ms critically damped curve (`PkMotion.swap`). Page swaps NOT started from a tab click (keys, gestures, code) switch instantly (no old page to slide). Needs a human look. Update v135 (owner 2026-12-08): the sliding underline was removed again; label clip and page slide stay. |

Count: **32** (D1-D32). Status 2026-12-08 (batches A and B): fixed D1-D20, D22, D25, D26, D28-D32; D27 not needed; open: D21, D23, D24 (wait for the section 6 marks).

---------------------------------------------------------------------------------------------------------------

## 10. Owner decisions
**Resolved by the owner**: persistent activities are bare floating marks (red dot = recording, `privacy` gold wave = mic/call), no black bubbles or tabs (replaces the earlier O1 colour and O2 placement questions); gold = `#FF9F0A`, measured from the reference video.
**Resolved 2026-12-08 (round 2):**
- **O3 Album art**: Apple / Alcove squircle (not the circle). The live wave and the media accents (progress fill, wave bars, glow) take the **album's dominant colour** (like both), clamped for contrast on black (>= 3:1 for graphics), fallback = system accent.
- **O4 Icon sizes**: snap to Fluent masters 16 / 20 / 24 / 28 (+12): `iSm` 17 -> 16, `iXl` 30 -> 28, strays 13 -> 14.
- **O5 System accent**: the owner wants colour so screens pop. New **user-chosen accent** token (default: an iris / indigo, exact value picked from a preview), editable in Settings like macOS (accent colour + text-highlight colour, applied system-wide). Red `#d71921` stays the *semantic* colour only (recording, errors, destructive, low battery). The charging liquid: the owner liked the green; keep green as the charging status colour unless the accent preview shows something better.
- **O6 Camera / screen sharing**: camera in use = the same dot as recording but its own colour (default green, configurable; can be turned off, the owner's laptop has a hardware camera LED so theirs is off). **Full-screen sharing** = a faint glowing stroke around the monitor's border (thin, soft, not showy) instead of / besides the dot; window-only sharing keeps the dot.
**Resolved 2026-12-08 (round 3):** accent = **Iris `#6C63FF`** (4.87:1 on black). It must stay **low-key, X/Twitter-level monochrome**: the system is black/white/grey, the accent is rare. Settings > Appearance gets a **Colour** setting with three levels:
- **Monochrome**: no accent anywhere (white as before; charging liquid white).
- **Subtle** (default): accent only on a few small signals: toggle ON fill, the focused-field ring, text selection/highlight, links, the selected-tab indicator, unread/count badges, charging liquid. Sliders, OSD bars, progress, checkmarks, icons stay white/grey.
- **Full**: everything in `accent-options.png` (sliders, OSD, progress, checkmarks, selected glyphs, and the active workspace pill of the top-left desktop dots).
- Accent swatches red/orange/green are nudged off the semantic values (recording `accent` red, `privacy` gold, camera green) so a chosen accent never equals a status colour.
Media: album-colour wave/progress approved (dark covers: keep hue, raise lightness AND saturation). Camera dot default green `#30D158` (configurable, can be off). Screen-share border glow approved (default accent, red selectable). Charging liquid = accent (Iris) in Subtle/Full.
**Resolved 2026-12-08 (round 4):**
- Swatch rows (accent and highlight) are ordered as a hue gradient (red -> orange -> yellow -> green -> teal -> blue -> iris -> violet -> pink), vivid colours, no text labels (only the selected name shows); the FIRST (leftmost) swatch is a **custom hue** (rainbow/conic swatch opening a hue picker), in both rows.
- **Rule: visual options.** Wherever a setting chooses between looks or behaviours, show it visually instead of with text-only segments: option tiles, each holding a small live miniature of that choice (e.g. the Colour level tile shows a mini toggle + link + bar in that level), plus, where it helps, a preview at the top of the section that animates to the chosen option. Applies system-wide, Settings first (existing `PsTiles` is the base). Text-only segmented controls only for options with no visual difference (units, languages).
- **Rule: one hero visualizer.** Every section-top preview in Settings uses the SAME screen frame as the Island page (`PsScreen`: wallpaper screen at rSurface, the real island in the chosen style at the top, a window inset below, cropped at the bottom edge = "half a screen"). Section heroes differ only in what the window/island show (e.g. Appearance: the window is a mini Settings page with every accent touchpoint). No other hero shapes.
**Resolved 2026-12-08 (round 5, AI):**
- **Rule: animated marks vs logos.** The ANIMATED lab marks (`PkLabMark`: Claude critter, Grok orb, the animated Gemini/ChatGPT/Copilot marks) appear ONLY in: notifications, the animated "thinking" bubble, and approval cards. EVERYWHERE ELSE a lab is shown by its STATIC official logo (`PkModel.js` marks; Claude = the Claude/Anthropic logo, not the critter): model selector, chat message logos, Settings > AI cards and rows, onboarding, error cards, switch lines.
- **Model-specific UI speaks as the active lab** (owner 2026-12-08): approval cards, offline/error cards, the thinking bubble, notifications and the working pill name the active lab ("Grok wants to run a command", "Gemini can't be reached") with its animated mark where allowed. Generic "AI" only where no model is involved (the tab, the empty placeholder).
- Model selector (composer) and chat: logos GREYED (monochrome). Settings / onboarding cards: the lab's official logo IN ITS OFFICIAL COLOURS (owner 2026-12-08; monochrome brands stay white).
- AI page answers: model lists fetched from each lab's own CLI/API (no hard-coded list); default model = dropdown; "Every model can" = a switch per ability, PC actions ask first by default; same lab with account + key: account first, key as fallback; "Connect an AI" shows whenever no AI is signed in; sign-in cards in 2 columns (no orphan gap).
**Resolved 2026-12-09 (round 6, cards & repass):**
- **Rule: card surfaces.** Every card or group surface is either **pure black `#000000` with a `t.stroke` hairline (`outlined: true`)** (Settings groups, Sound mixer cards, CaptureToast frame, AI/Boopis/Spotify cards) OR **strokeless `t.surface` fill** (HomeView tiles and compact action pills like `Mix`) — never a filled grey (`t.surface`) with a stroke border.

### Resolved 2026-12-09: the Panacea AI orb vs lab marks
- The stippled Panacea orb (`PkAiOrb`) shows on the empty chat screen and for generic labs with no mark of their own (OpenRouter, Kimi, GLM, Qwen, ...). Claude, Grok, Gemini, ChatGPT and Copilot keep their own animated marks in notifications, the thinking bubble and approval cards.
- Settings > AI "Panacea orb for every model" (`aiOrbOnly` in island-prefs.json): the orb replaces every lab's mark in those spots.

