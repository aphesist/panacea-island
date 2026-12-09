# Panacea design system

**Numbers live in `SYSTEM.md` (the design law: inset 10, radii 32 / 22 / 12, content edge 20, lead axis 28, text column 56, gap 8,
icon ladder 16 / 20 / 24 / 28); this file describes the kit's components and how to use them. Where a number here ever differs, SYSTEM.md wins.**

The island's look in one place. Tokens live in `PkTheme.qml`; the shell holds one instance as
`sys.pk` (wired by portal-patch.py, which copies every `Pk*` file next to shell.qml). Every page
builds from the `Pk*` components in this folder. If a page needs something the kit doesn't have,
add it to the kit; don't hand-roll it in the page.

The feel: Nothing OS and Apple, not Android. Black, quiet, typographic, a few big confident
shapes; no chrome, no outlines, no icons in circles.

## Principles

- No strokes, no divider lines. Surfaces are told apart by tone and space only.
- One inset, concentric corners, G2 corners (see "Corners and insets" below): every surface sits
  `inset` (10) from the edge of what holds it, and its radius is the holder's minus that inset.
  Pills (buttons, chips, switches, search) are `height / 2`.
- On is white. A tile, switch or primary button that is on/active turns solid `on` (#f4f4f4)
  with black ink; off is a grey veil (`surface`) with white ink. Never show state by colour alone.
- Icons are Fluent UI System Icons (see "Icons"), bare: outline (Regular) when off or idle; when
  active, glyphs with an enclosed area fill and line glyphs get a thicker stroke (the X rule), with a
  bold label. No circle, square or badge behind an icon unless the shape means something (album
  art, an app icon). Brand marks (Discord...) stay as they are.
- One red. `accent` (#d71921) only as a dot (unread, recording, live), for errors and for the
  destructive button. `accentText` (#ff7a7f) is the red for text on black (commands, code).
- Numbers that matter are dot-matrix (`DotText`): the clock, battery, counters.
- Type is JetBrains Mono; hierarchy comes from weight and colour (fg / soft / muted / faint),
  not from big size jumps.
- Panacea's own island tabs (house glyph "Home", the Claude logo, the Zen logo) stay exactly as
  they are; the top-right of every tab page is the settings gear.

## Tokens (`sys.pk`)

- Corners and insets: `inset` 10, `rIsland` 32, `rSurface` 22 (= rIsland − inset), `rControl` 12
  (= `rNested(rSurface)`, rNested(r) = max(6, r − inset)), `rSmall` (old name, = rControl), `rNested(r)`, `concentric(outer, inset)`,
  `smooth` 0.6 (corner smoothing).
- Colour: `fg`, `soft` .7, `muted` .45, `faint` .28 (text); `on` / `onInk` / `onSub` (white state);
  surfaces and states (see "Colour" below); `track` .14, `dotOff` .14, `scrim`, `accent`, `accentText`.
- Side rule: `contentInset` 20 (island side -> content = 2 x inset), `side` (= inset 10, the same edge inside a page or a
  surface, which already sit at the inset), `textCol` 56, `rowText` 36 (content edge -> text column),
  `pillPad(h, icon)` = round(h / 2 - icon / 2) (a compact pill's lead / trail padding: the icon centre on the cap centre).
  See "The side rule".
- Spacing: `s1`..`s5` = 4 / 8 / 12 / 16 / 20; `pad` = `inset` 10 (page inset), `gap` 8
  (= round(0.75 × inset), between cards), `groupGap` 16 (between groups); rows `rowH` 44, `rowH2` 52.
- Type: `tCaption` 11, `tLabel` 12, `tBody` 13, `tEmph` 14, `tTitle` 20, `tDisplay` 42.
- Icons: `iXs` 14, `iSm` 16, `iMd` 20, `iLg` 24, `iXl` 28 (Fluent masters 16 / 20 / 24 / 28, SYSTEM.md 1.7 and O4); fonts `iconReg` / `iconFilled` (Fluent),
  `iconBold` / `iconFill` (Phosphor, brand marks only).
- Motion: `dFast` 120 (hover, press, colour), `dBase` 200 (state), `dSlow` 320; shapes use
  `PkMorph` with `sys.animMs` (below). All of it follows Reduce motion (`still`).

## Colour

The island is black (OLED): a page sits straight on `bg`, and greys are only veils of white over
it. **No colour literals in screens: every page, kit component and patcher-written QML uses these
PkTheme tokens** (`sys.pk.<token>`, or the page's `t`). A screen that needs a grey the kit lacks gets
a new semantic token here, never its own `Qt.rgba(1, 1, 1, …)` or `"#1…"`. Functional colours stay
as they are: bot colours and orbs, brand logos (Claude #d97757, Discord green), image masks, the
light approval card.

| Token | Value | Use |
|---|---|---|
| `bg` | #000000 | the page itself; fades at a list's edge fade to it |
| `surface` | white .06 (#0f0f0f on black) | a card, tile, field, chip, composer box |
| `surfaceLow` | white .035 | a large work area: editor, a detail pane, calculator fn keys |
| `surfaceHover` | white .08 | a surface under the pointer, or a field with focus |
| `surfaceSolid` | #0f0f0f | `surface` made opaque: a fade over a card, a solid backing |
| `hover` | white .05 | a bare row or icon button under the pointer |
| `hoverPill` | white .10 | the island's tab strip under the pointer (tabs, gear, power, bell): `hover` doesn't read on pure black there (owner, build 6); `PkHoverWash { tone: pk.hoverPill }` |
| `selected` | white .10 | the selected tab / row / nav item, an open pop-up button, the island's tab pills |
| `pressed` | white .14 | not used for presses any more (a press shows no grey, see "Hover vs selected") |
| `control` / `controlHover` | white .09 / .12 | a filled secondary button, key, badge or icon backing |
| `bubble` | white .09 | your own message in a chat |
| `raised` | #121212 | anything floating over content: menus, popovers, the @ / / pickers, tooltips |
| `divider` | white .07 | the rare hairline: menu separators, chart grid |
| `stroke` | white .14 | a surface's hairline outline (`PkSquircle { outlined: true }`): black fill + stroke, Grok-like; on trial in the Claude composer |
| `selection` | white .25 | selected text |
| `track`, `dotOff` | white .14 | empty part of sliders, switches, bars; off dots |
| `scrim` | black .55 | code, logs and charts sunk into a card |
| `fg` / `soft` / `muted` / `faint` | white 1 / .7 / .45 / .28 | text and icons (also scrollbar thumbs: `faint`, pressed `muted`) |

On a surface, a nested control adds its own veil (a code box in a card reads as .12). Never put a
pill on a pill.

**Hover vs selected** (BUILD-SPEC, owner final): HOVER = the subtle wash (`hover`, G2: `PkHoverWash`,
a pill / round for buttons and chips, rControl for rows) + the icon's outline gets heavier (PkIcon
`active`, never filled) + the text turns white. SELECTED = the filled icon (PkIcon `filled`) + a bold
label (a list's chosen item also gets the thick check), and **no** pill or wash. A full (white) fill is
never a hover effect. Everything clickable has a hover. Pressed adds nothing (owner, build 5): no grey veil, no
dimming, no darker white pill; at most a 0.97 shrink (buttons, icon buttons, keys).
Tiles keep their own state fill: a Home tile is white when on, and takes the wash on hover. Main navigation (the island's tab strip, Home's quick actions, the settings
sidebar) never dims an icon: they are always `fg`, state is outline vs filled. Check marks are
always the thick one (PkIcon draws "check" bold). One icon per feature: `PkFeatures.js`
(`Feat.icon("updates")`), used by the page tab, Home, the launcher and the settings groups.

## One structure for every island visual (owner's rule, 2026-12-08)

Any preview or illustration of the island (Settings pages, onboarding, docs) is exactly two layers: **the user's own
wallpaper** (`PsScreen`) and **the island itself** (`PsIsle`: notch with its curved shoulders, or the floating
style, whichever is selected). No extra grey or black boxes, no flat stand-in shapes. Notifications, motion
presets and every other island-shaped preview follow the selected style and the real corner shapes.

## How curves and edges must feel (owner's rule, 2026-12-08)

Everything rounded is **drawn** with `PkSquircle` (G2, smoothing .6), never with a bare `Rectangle { radius }`
(Settings pages, previews, cards, tiles, outlines, selection rings alike; a plain Rectangle is only for
things under ~8 px such as bars and dots). A surface inside another one has a radius that **fits** it:
container radius minus the inset between them (`concentric`, `rNested`), so the gap looks even round the
corner; pills are `height / 2` and sit in the same family. Hairlines are `t.stroke`, fills are the theme
tokens (`surface`, `selected`, `hover`, `control`), never loose `veil(0.xx)` alphas. Outlines are the
squircle's own (`outlined: true`) so stroke and fill share one curve.

## Corners and insets

1. One inset everywhere: **10 px** (`inset`) between any container's edge and the surfaces inside
   it: the island's sides and bottom around every page (the shell lays pages out 10 px in; tab
   pages start below the tab strip at 55), the chat's composer and boxes, the Bots stage, Settings
   (the detached island), cards inside a sheet. A page never adds its own side padding on top.
2. Concentric: a surface's radius is its container's minus the inset. The island is `rIsland`
   (32), so a card, tile, box or composer directly in it is `rSurface` = 32 − 10 = **22**.
3. Nested: a control one inset inside a surface (previews, tiles, art) is `rNested(r)` = max(6, r − 10):
   **12** inside a 22 surface (`rControl`). Anything at another inset (rows 6 in a `PkSection` or
   a menu: `concentric(rSurface, 6)` = 16): `concentric(outer, inset)` (min 6). Always holder radius − the actual inset.
4. Pills stay pills: buttons, chips, fields, switches, search are `height / 2`.
5. Gap between tiles/cards in a grid: `gap` = round(0.75 × inset) = **8**: visibly less than the
   edge inset, so a grid reads as one block inside the island. Between groups: `groupGap` 16.
6. The Zen bar: idle it is the collapsed pill (field invisible, 5 px in, corner pillH / 2); hovered,
   its field (a capsule) sits one inset from the sides and bottom and the island's corner follows it
   concentrically (field radius + 10; the open island is 32).
7. Continuous corners, one shape everywhere. The corner is Figma's / Apple's corner smoothing 60%
   (figma-squircle: edge, Bezier, 36 degree arc of radius r, Bezier, edge; starts `(1 + s) r` = 1.6 r from
   the vertex; checked against the figma-squircle package, max deviation 0.5 px at r 100). `PkSquircle`
   draws it (a drop-in for a filled `Rectangle`: `radius`, `topLeftRadius`.., `color`, `outlined`, children
   inside); `PkSquircleClip` clips content to it. The island, the split cover, the detached panel and the
   activity glow use the same corner (`PkSquircle.js`). On a short side a corner first loses smoothing,
   then radius, so `radius: height / 2` is still an exact capsule.
   - Every surface (card, tile, row wash, menu, field box, key, preview, popover) is a PkSquircle with a
     token radius, never a `Rectangle { radius }`. Stay `Rectangle`: pills (radius = height / 2), true
     circles (dots, avatars, knobs, orbs), 1-4 px bars and tracks, transparent holders.
   - App icons (`PkAppIcon.frag`, tile placeholders): the same corner at radius 22.37 % of the tile (the
     macOS icon grid); the shader measures the distance to that exact curve. Placeholder tiles use
     `width * 0.2237`; the Launchpad's tiles use it too. EXCEPTION: `PkAppTile` (the notification icon) stays
     concentric with its holder (r22 in the r32 card at the 10 inset, a circle in the pill): concentric beats
     the icon grid whenever an icon sits one inset inside a rounded surface. `PkShape.glsl` (the charging light's mask) draws the island's corner with the same
     curve (`figCorner`); Panacea's own views get PkSquircle through `bin/screens/mod_zcorners.py`.
   A surface that sits one inset inside a G2 container (the chat's composer in the island) sets
   `outerInset: inset` (10): its corners are then the exact parallel curve 10 px inside the
   container's corner of radius r + 10, so the gap stays 10 all round the corner (a plain G2
   corner of the smaller radius starts earlier along the edge than the container's, and the gap
   swells there). An `outlined` hairline lies on the fill's own curve, half its width inside. Below r ≈ 8 G2 is invisible: dots, bars, small
   chips and pills stay plain `Rectangle`s (cheaper), as does anything that animates its height
   every frame inside a list.

## The side rule

One content column for every island state (SYSTEM.md 1.3 and 2). Nothing hugs the island side.

- **Content edge = island side + inset 10 + 10 = 20** (`contentInset`), mirrored: content ends on w - 20. Titles, section
  labels, page subtitles, toggles, trailing text, line numbers all sit inside it. A 20 icon box spans 18..38 (its visible
  edge ~20).
- **Lead axis = 28** (inset + 36 / 2): the centre line of a 36 tile and of a 20 icon box. **Rows**: the icon at the axis, the
  text column at **56** (`textCol`; after a 56 art: 76). Rows without an icon start their text on 20. A 36 tile (a
  notification's app icon) sits at the 10 inset and its text at 56 (10 + 36 + 10).
- **Section labels and subtitles** sit on 20, never indented to the text column.
- **Headers**: the back caret or a leading icon on the axis, the title on 56 after one (else on 20), the subtitle under
  the title; the trailing control (toggle, icon button) on the title line, its glyph ending on w - 20.
- **Surfaces** (tiles, cards, fields, wells, menus, the hover wash of a flush row) reach out to the 10 inset and pad 10
  inside, so their own content lands back on 20. A flush row's wash is `rSurface` (22); rows inside a `PkSection` card are
  6 in (`rowInset`) with `concentric(22, 6)` = 16 and keep the same columns.
- **White main-action pills** (Pair, Update all, Allow once, Open, Save...): concentric with the island's corner,
  `d = R - h / 2` from the right and bottom edges (30 in R32: 17; 26 in a compact pill: 6). Cancel / secondary actions are
  text buttons (`PkTextButton`) on the content edge x = 20.
- **Compact pills** (the collapsed island's states: toasts, prompts, mpv, the split halves, Bots): the lead icon (20 in a 22
  slot) is centred on the end cap's centre (x = h / 2): `pillPad(h, icon)` = round(h / 2 - icon / 2); trailing text ends
  on W - 16, trailing round elements centre on W - h / 2. Once the pill grows into a card or page, the 20 rule applies.

Built once in the kit: pages sit at the 10 inset (the shell), so inside a page the content edge is
`pk.side` (10). `PkRow` (fixed icon column, `leadX` / `textX`; it finds a `pkShift` on its parent to
know it is inside a card), `PkHeader` (icon / caret column, trailing control on the title line,
`trailPad`), `PkSection` / `PkFlatSection` (caption and note on the edge, the card at the inset),
`PkField` / `PkSearch` (span to the inset; text on 20, magnifier on the axis, search text on 56), `PkTile`
(icon and text at its 10 padding), `PkNotifCard` (text on 56), `SetCard` (10 padding). A page never
adds a side margin of its own beyond `pk.side` for bare content (a caption, a status line).

## Morphing

Anything that changes shape (the island, a panel, a card growing out of a row, a pill) follows
three rules, so its corners match its edges on every frame and it never moves in steps.

1. One spring for the whole shape. Width, height, x/y and every corner radius are bound to a
   `PkMorph` each, all with the same `ms` and `bounce` (the Motion tab: `sys.animMs`,
   `sys.animBounce`, `still: sys.noMotion`). Never mix curves or durations on one shape.
2. No `Behavior` on geometry. A `NumberAnimation` restarts from zero speed when its target
   changes mid-flight (it stalls, then jumps); Qt's `SpringAnimation` ticks every 16 ms, so on
   this 120 Hz screen it moves every other frame (a stutter). `PkMorph` integrates on every
   frame and keeps its speed when the target changes.
3. Content follows the animated shape, never its target. Either lay children out on the shape's
   current size, or, if they keep a fixed (final) width, fade them by the room the shape already
   has: `room = clamp((shape.width - content.width - 4) / 24)`, `opacity: room * room`. Parts
   that exist in one state only (a strip of tabs on hover) do the same with the height. A radius
   that depends on the size is derived (`Math.min(r, height / 2)`), never animated on its own.

```qml
Rectangle {
    id: card
    PkMorph { id: mw; to: open ? 330 : 190; ms: sys.animMs; bounce: sys.animBounce; still: sys.noMotion }
    PkMorph { id: mh; to: open ? 72 : 38;   ms: sys.animMs; bounce: sys.animBounce; still: sys.noMotion }
    PkMorph { id: mr; to: open ? 26 : 19;   ms: sys.animMs; bounce: sys.animBounce; still: sys.noMotion }
    width: mw.value; height: mh.value; radius: mr.value
    clip: true
    Row { id: extra; anchors.horizontalCenter: parent.horizontalCenter
          readonly property real room: Math.max(0, Math.min(1, (card.height - 38) / 34))
                                     * Math.max(0, Math.min(1, (card.width - implicitWidth - 4) / 24))
          opacity: room * room }
}
```

Colour and opacity changes (hover, press, selection) are not morphs: they stay short tweens (`dFast`).

## Icons

Fluent UI System Icons (Microsoft, MIT): two fonts, Regular and Filled, in `fonts/fluent/` (installed
to `~/.local/share/fonts/fluent/`, loaded by file in PkTheme), plus a few drawn glyphs. `PkIcons.js`
holds the mapping (built by `tools/gen-icons.py` from `tools/panacea-icons.json`, the approved set,
and `tools/extra.py`, every other name in use): `icons[key]` = the codepoints at the 20 and 24 px
masters, whether the glyph fills or thickens when active, and the drawn paths (the custom home, the
battery's solid pill, the thickened line glyphs). `byPhosphor` maps the Phosphor names the pages
used before ("caret-right", "wifi-high"...), so both work.

- `PkIcon { name; size; color; filled; active }`. Masters: 20 for size <= 20, 24 above.
  Sizes by context: 16 inline, 18 toolbar, 20 rows and round buttons, 24 tiles, 30 power tiles.
- State: off = Regular in `soft` (or `muted`). `active` = HOVER: a heavier outline, never filled:
  line glyphs (power, wifi, chevrons, x, check, plus, search, send...) use their bold drawing (the
  Wi-Fi tile's hover), every other glyph is its own Regular outline (PathText) filled and stroked in
  the same colour, `heavy` (0.6 px at <= 20, 0.7 above) wider each side. `filled` = SELECTED / on:
  the Filled glyph (line glyphs: the bold drawing); make the label bold too.
  The "+" (`plus`) is too thin at rest in Fluent Regular (a lone 1 px cross beside outlined icons):
  at rest it draws its bold drawing's fill (1.5 px), so it weighs what its neighbours weigh; on hover /
  selected the full bold drawing plus 0.5 px. Every "+" (vault, Editor, chat composer, Calculator...)
  gets it from PkIcon.
- Drawn glyphs are `Shape` paths tinted with `color` (no image effect pass).
- Brand marks: see "Brand marks" below. Apple / Linux / Windows and the calculator's ÷ / % have no
  Fluent glyph and stay Phosphor (`PkIconsPh.js`). Any other unknown name draws nothing and is
  logged once.

## Brand marks

The real logos (Simple Icons, CC0; `tools/brands/LICENSE`, trademarks of their owners), never drawn
approximations, monochrome, tinted with `color` (full white in the main navigation strips). Baked by
`tools/bake-brands.py` (skia-pathops + fontTools: true boolean / offset ops, no masks, no runtime
strokes) into `PkBrands.js`: one filled path per mark x state x size (18 / 20 / 24). `PkIcon` draws
them by name: `discord`, `telegram`, `spotify`, `github`, `youtube`, `firefox`, `mullvad`, `claude`,
`zen`, `bots` (also `discord-logo`, `telegram-logo`, `boopis`...).

- Glyph only, no disc (Telegram, Spotify, GitHub, YouTube: the glyph knocked out of its disc).
- Idle = the **outside**-stroke outline (ring = stroke(S, 2w) - S at Fluent Regular's weight: 1.25 /
  1.3 / 1.5 px), so the inside keeps the whole drawing and close strokes never touch. Discord: the
  outlined face with solid eyes. Line-like / solid marks (Claude, Zen, Firefox, Spotify, the Mullvad
  mole, cleaned of sub-pixel crumbs) are the logo a touch thinner.
- Hover (`active`) = a heavier outline (1.35 w; thin marks: half the thinning).
- Selected (`filled`) = the clean solid logo with its own inner details (Telegram's fold, Discord's
  eyes, GitHub's tail), at the outline's footprint: no stroke added, no filled footprint blob.
- Claude and Zen selected are clearly heavier (owner, build 6; Home's filled house is the reference): Claude =
  the spark with much thicker rays (+0.38 px a side at 20) and a filled centre, Zen = the rings swollen bold
  (+0.3 px a side); both fitted to the idle footprint (`BOLD_ON` in the script).
- GitHub: option A of `--gh A|B|C` (owner, build 6; /tmp/pk/build5/gh-options.png): idle / hover = one merged
  outlined silhouette, the tail included (the gap under the tail closed first); selected = the full solid logo.
- Bots: the island's Bots tab is the animated `BotOrb` (the last bot you were on, its swap animation,
  the red needs-you dot), never a static mark; the page tab uses `BotsGlyph`. The baked `bots` mark (the
  bot's face as the orb draws it, a rounded square with two upright
  eyes, treated like Discord: idle = the face outlined + solid eyes, selected = the solid face with the
  eyes knocked out) is kept for places that need a mark.

Re-run the script (it writes `PkBrands.js`; `--svg DIR` also writes SVGs to look at) when a logo or
a weight changes.

## Choices

The segmented control (a capsule sliding in a track: a pill in a pill) is gone. Every choice is one
of two controls:

- `PkMenuSelect`: the macOS pop-up button. The value as plain text + an up/down chevron (12 px,
  muted), 30 high, the hover wash on the button: a press adds nothing. A click, Space / Enter / up / down
  opens the menu (`PkMenuPanel`, below) **over the button**, the current item lying on it. In the menu:
  up / down, Enter, Esc, type-ahead; a press outside only closes it. Fade + scale .97 -> 1 in
  120 ms. `options` ([`"A"`] or [{ id, text }]), `value`, `picked(id)`; `actions` ([{ id, text }],
  under a divider, e.g. "Choose folder…") -> `action(id)`; `label` (a muted word before the value:
  "Sort  Date"). Also for tabs that switch a view (Task manager, Settings group pages, Updates).
- Every pop-up menu is `PkMenuPanel` (BUILD-SPEC "POP-UP MENUS", owner build 8): `raised`, G2, rows
  (`PkMenuRow`, 30-32 h, r8) 6 in so their content sits on the menu's 12 padding; the current item =
  the thick check (16, in a 22 px lead column) + a bold label, **no** pill; the hover pill (`hoverPill`:
  `hover` doesn't read on the raised grey) only under the pointer or the keys; a press adds nothing;
  `danger` rows in `accentText`. Placement, once for all: inside the island (the outermost clipping
  ancestor, or `bounds`), 10 from its edges; a menu that would open within ~18 px of an island corner
  snaps into it, 10 from both edges, r = the island's corner r - 10 (22) on the parallel curve
  (`outerInset`), concentric with the island's corner; elsewhere r = `rSurface`. `PkMenu` is the
  context (right-click) menu on it: `items` [{ id, text, icon, checked, danger, enabled, hint } or
  { separator: true }], `popup(item, x, y)`, `triggered(id)`, `closed()`. `PkEditMenu` (text fields)
  is a Qt `Menu` drawn the same way.
- `PkPictureChoice`: when the options can be shown (macOS Appearance): previews 88 x 56 r8 with
  the label under them; idle 55 %, hover 80 %, chosen 100 % with a bold white label and a filled
  check, pressed .97, no ring. Options carry a `source` (image), a `swatch` (a window mock in
  that colour, `ink` for its lines) or an `icon` (glyph form: outline -> filled). Arrow keys move it.

## Components

- `PkText`: text in a role: `body`, `emph`, `label`, `caption`, `sub`, `title`, `soft`.
- `PkIcon`: a Fluent icon by name (see "Icons"); `size`, `color`, `filled`, `active`.
- `PkSquircle`: a filled G2 rounded rectangle (see Corners); `PkSquircleClip`: clips its children to one.
- `PkCard`: a surface (`rSurface`, `surface`). `interactive` gives hover/press and `clicked()`.
- `PkTile`: a control tile: icon top-left, title and state bottom-left; white when `on`.
  `toggled()` on click, `opened()` on right-click or press-and-hold (its page).
- `PkVSlider`: a tall pill slider (volume, brightness): white fill from the bottom, icon inside;
  `moved(v)`, `iconClicked()` (mute).
- `PkSlider`: a thin horizontal slider with a white knob; `moved(v)`.
- `PkToggle`: a switch; white track when on. `toggled(on)`.
- `PkButton`: `kind` primary (white; one per screen), secondary (veil), ghost (text), danger (red,
  only to confirm something destructive). `text`, `icon` or `image`, `small`.
- `PkTextButton`: a text button: label and/or icon, no fill and no veil: white ink, the active
  icon and the wash on hover (`washTone: hoverPill` on a raised surface); a press adds nothing. The secondary action beside the one white primary,
  or any action inside a surface (no pill in a pill). `danger` = red ink.
- `PkIconButton`: a bare white icon, no veil: hover / `selected` fill it, pressed shrinks it; `dot` adds the red dot.
- `PkMenuSelect`, `PkPictureChoice`: choices (see "Choices"); `PkMenu`: a context menu; `PkMenuPanel` the
  menu surface both use, `PkMenuRow` a menu row.
- `PkSegmented`: removed (owner); use `PkMenuSelect` or `PkPictureChoice` (see "Choices").
- `PkChip`: a bare filter word (no capsule); `selected` = bold white with a filled icon.
- `PkSearch`: a search pill with clear; `text`, `placeholder`, `accepted()`.
- `PkHeader`: back chevron or `icon` in the icon column, title (+ `dirty` dot) on 56 after one, subtitle,
  actions on the right (children) on the title line (side rule).
- `PkSection`: caption, a card holding rows (children), an optional note under it. No visible rows =
  no card (only the caption): an empty card is a stray grey bar.
- `PkFlatSection`: the same without the card: caption and rows straight on black (Files, Task
  manager, lists; pages that are content on black).
- `PkRow`: icon (optional), title, sub, `value`, `caret`, trailing children; `hot` (selected: bold
  title, filled white icon, no wash),
  `danger`, `dim`; `clicked()`.
- `PkDotBar`: a row of dots for a level (battery, earbuds); `low` turns the lit dots red.
- `PkMorph`: the shape spring (see Morphing).
- `PkNotifCard`: every notification card: app tile, "App · time" (red dot when urgent), title,
  up to `lines` of body; `clicked()`, `closed()` (x on hover). The island's toast copies its order.
- `PkAppTile`: a notification's app icon, concentric with its holder (card R32: a 36 px tile r22 (a circle) at the 10
  inset; floating card d 14; pill: a 22 px circle at the 8 inset), the image clipped to it; `kind` "claude" = the real
  Claude logo (Claude Code, other sessions), "critter" = the island chat's own pixel Claude.
  `PkNotif.js` names the sender: never "Panacea" ("Panacea Claude" = "Claude", the critter).
- `PkCritter`: the pixel Claude (island chat only), integer cells: 2 px in a pill, 3 in a card; no disc;
  `wave`, `armUp` (it asks).
- The collapsed island's compact pills (`bin/IslandPill.qml`, portal-patch v117), on the side rule
  (`pillPad`): a toast is a pill (22 px icon, app name bold, what it says, "now") that grows into its card
  on hover; an approval a pill with the red dot and the countdown that opens its card on a click;
  "Allowed once" with the thick check for 1.5 s after Allow; the island chat's Claude asking (critter arm
  up + red dot, kept until hovered) and at work (critter waving, its step in a shimmer, elapsed time).
- `PkHoverWash`: the hover wash behind anything clickable (`hovered`, `radius`; `pressed` is accepted and
  shows the same wash: no grey press). The island's tab strip uses it on hover, never on the current tab.
- The island's toast stack (`bin/NotifStack.qml`): waiting toasts peek under the card as up to two
  black layers as translated copies of the card's outline (inset 8n, 8n lower, radius R - 8n), receding by opacity
  (.78 / .45), the second masked by the first; "Show N more" opens them as r22 blocks (SYSTEM.md 3.7).
- `PkToastLine`: a collapsed-island status toast: bare icon, caption over a name, trailing children;
  `bad` turns icon and caption red. `PkRing`: a level ring (track, white arc, red when `low`).
  Used by `IslandToasts.qml` (Bluetooth, Wi-Fi, charger); approvals use `PkButton`.
- `PkScrollFade` (build 10): the scroll fade, standard on **everything that scrolls** (lists, grids,
  pages, the chat threads, menus with a scroll). The content itself fades out over 20 px (`len`,
  16-24) at an edge, only where there is more to scroll to (top once scrolled down, bottom while more
  is below; 160 ms tween when an edge is reached), as an alpha mask, so it works on black, on a card
  and on a raised menu alike. It is the Flickable's own layer effect, so it costs nothing while the
  list fits (no layer):
  `layer.enabled: list.contentHeight > list.height + 1` + `layer.effect: PkScrollFade { flick: list }`
  on the ListView / GridView / Flickable (a ScrollView: the same two as `Binding`s on its
  `contentItem`); `horizontal: true` for a sideways strip. The layer clips like `clip: true`. Never
  paint gradient rectangles in `bg` over a list's edge any more.
- `PkVoiceWave`: the voice wave (dictation): rounded `muted` bars scrolling right to left from the
  mic's level above the noise floor (scripts/custom/mic-level.py), dots for silence, both ends
  fading out; `listening`, `busy` (a ripple while transcribing). Fills its size.

Settings: `SettingsPanel.qml` is the frame (search, groups, sub-pages in a pop-up). The pages keep
Panacea's `Set*` building blocks, which `ui/settings/Set*.qml` redraw with the kit (same API; the
originals stay as `.pristine`). New settings pages use those blocks, or Pk components directly.

## Building a page

```qml
Item {
    id: page
    property var sys
    readonly property var t: sys.pk
    implicitHeight: col.implicitHeight
    Column {
        id: col
        width: parent.width; spacing: page.t.groupGap
        PkHeader { sys: page.sys; width: parent.width; title: "Logs"; back: true; onBackClicked: page.sys.page = "main" }
        PkSearch { sys: page.sys; width: parent.width }
        PkSection { sys: page.sys; width: parent.width; title: "Today"
            PkRow { sys: page.sys; width: parent.width; icon: "warning"; title: "..."; caret: true }
        }
    }
}
```

Lists that change live are ListModels updated row by row; nothing rebuilds on a poll.
Kit files never declare inline `component`s: Quickshell then fails with "X is not a type" in
the files that use them. A helper is its own `Pk*.qml` file.
A page never sets its own fonts, colours or radii: it takes them from `sys.pk`.

## Credits

Icons: [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) (Microsoft, MIT;
`fonts/fluent/LICENSE`); brand marks: [Simple Icons](https://simpleicons.org) (CC0; `tools/brands/LICENSE`;
the marks are trademarks of their owners), baked by `tools/bake-brands.py`; Apple / Linux / Windows glyphs:
[Phosphor](https://phosphoricons.com) (MIT; `fonts/phosphor/LICENSE`).

## Hover (2026-12-07, overrides any earlier hover wording above)
Hover is ONLY the pill behind the control (PkHoverWash). No heavier icon, no fill, no scale or nudge.

## Icon weight (2026-12-07)
Every Fluent glyph, outline or filled, is drawn as its own shape widened by size*0.017 (the dense gauge 0.005), the same way in both states (nothing moves on selection). Claude = the official spark, stroked heavier when selected; Zen = its about-logo.svg rings (graduated), heavier when selected. Both are drawn in PkIcon, not baked.

## Motion, glow, glass, app tiles (2026-12-08)
- Motion: ui/PkMotion.qml, Apple smooth / snappy / bouncy; bin/motion-patch.py applies it to every screen except the lock screen's.
- Glow (IslandGlow + shaders/PkGlow.frag): follows the island's own outline (48 points), short reach, fades in down the left notch curve and out up the right.
- Charging: PkCharge + shaders/PkCharge.frag. Scroll fade: shaders/PkEdgeBlur.frag (glass).
- App icons: bin/app-icons.py gives every app one G2 tile (--undo reverts).

## Scroll fades (owner, 2026-12-08)

Like Apple's: content runs **under** things whenever it can - titles, floating buttons, a composer's own
toolbar - so the space stays yours, and dissolves there in a smooth progressive blur (`PkScrollFade`,
`headLen` for a header). No black band that content stops at, no visible blur line, and keep the top fade
short against an edge. Never under the island's tabs.
