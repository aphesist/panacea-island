"""Record orb 3 (aphesist/orb2 3.0.x) frames as vector data for the island (QML). Usage: record.py OUTDIR [shape ...]

orb 3's rules, as the island plays them (page.html: home="38 22 -24", idle-motion off):
  rest           the idle face at the home orientation, idle motion off (still apart from a blink)
  rest>out       the turn out of home into the front-facing lively idle (idle-motion lively, what a hover shows)
  idle           the front-facing lively idle, recorded straight on from rest>out
  rest>in        the turn back home (idle-motion off again)
  <r>, <r>>in, <r>>out   each state's loop (STATE_LIFE: front-facing life), and the morphs from rest into
                 it and back to rest (the turn out and home happen inside them, as in orb 3)
  spin           the turntable, from the rest pose
  look           a hover's look at the pointer (orb 3's lookAt: out of home, facing the pointer), as a grid of
                 still poses over look yaw x pitch (LOOK_YAW x LOOK_PITCH, radians of orb's look `ly`/`lp`):
                 {grid: [nx, ny], yaw: [...], pitch: [...], f: [row-major, pitch rows from the top]}; the island
                 blends the four poses round the pointer's direction (BotOrb)

  record.py --look OUTDIR [shape ...]    adds (or redoes) only the look grid in OUTDIR's existing JSONs
"""
import json, sys, math
from pathlib import Path
from playwright.sync_api import sync_playwright
from shapely.geometry import Polygon
from shapely.validation import make_valid

HERE = Path(__file__).resolve().parent
SHAPES = ['circle', 'squircle', 'soft', 'wide', 'tall', 'bean', 'drop', 'ghost', 'triangle', 'hexagon',
          'diamond', 'cloud', 'clover', 'flower', 'star']
REACTIONS = ['listening', 'thinking', 'working', 'compute', 'speaking', 'needs', 'done', 'error', 'sleeping']
FPS = 30
LOOP = {'working': (420, 270), 'compute': (420, 270), 'speaking': (420, 270), 'thinking': (420, 270),
        'listening': (360, 220), 'sleeping': (240, 120)}     # frames recorded, shortest loop
BODY_N = 160          # orb 3 draws 160 points
LOOK_YAW = [-0.9, -0.675, -0.45, -0.225, 0.0, 0.225, 0.45, 0.675, 0.9]
LOOK_PITCH = [0.6, 0.3, 0.0, -0.3, -0.6]          # up first (row 0 looks up)

LAST = [None]
def take(page, n, dt):
    """advance n frames of dt, return the drawn frame for each step (orb skips unchanged frames: repeat the last)"""
    out = []
    for _ in range(n):
        page.evaluate("window.__frames.length = 0")
        # orb's quality governor halves the frame rate when frames come slower than ~19 ms: step at
        # 60 fps or finer so every recorded frame is a fresh pose
        k = max(1, math.ceil(dt * 60 - 1e-6))
        page.evaluate(f"for (let i = 0; i < {k}; i++) __step({dt / k})")
        fr = page.evaluate("window.__frames.length ? window.__frames[window.__frames.length-1] : null")
        if fr is not None: LAST[0] = fr
        out.append(LAST[0])
    return out

def resample(pts, n):
    L = [0.0]
    for i in range(1, len(pts) + 1):
        a, b = pts[i - 1], pts[i % len(pts)]
        L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    tot = L[-1] or 1; out = []; j = 0
    for k in range(n):
        d = tot * k / n
        while L[j + 1] < d: j += 1
        a, b = pts[j], pts[(j + 1) % len(pts)]
        seg = L[j + 1] - L[j]; t = (d - L[j]) / seg if seg > 1e-9 else 0
        out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    # start at the top-most point near the centre line, so any two bodies morph point to point
    i0 = min(range(n), key=lambda i: (abs(math.atan2(out[i][0], -out[i][1]))))
    return out[i0:] + out[:i0]

def fmt(v): return round(v, 3)

def ring_d(coords):
    c = list(coords)[:-1]
    return 'M' + 'L'.join(f'{fmt(x)} {fmt(y)}' for x, y in c) + 'Z'

def pack(fr):
    body = fr[0]
    bp = body['p'][0]
    poly = make_valid(Polygon(bp))
    b = resample(bp, BODY_N)
    eyes = {}
    for cell in fr[1:]:
        if cell['a'] < 0.01: continue
        for sp in cell['p']:
            if len(sp) < 3: continue
            g = make_valid(Polygon(sp)).intersection(poly)
            if g.is_empty: continue
            geoms = getattr(g, 'geoms', [g])
            d = ''.join(ring_d(x.exterior.coords) for x in geoms if x.geom_type == 'Polygon' and x.area > 1e-5)
            if d:
                a = round(cell['a'], 2)
                eyes[a] = eyes.get(a, '') + d
    return {'b': [fmt(v) for p in b for v in p], 'e': [[a, d] for a, d in sorted(eyes.items(), reverse=True)]}

def loop_cut(frames, min_len):
    """cut where the clip returns closest to its first frame, so it loops"""
    f0 = frames[0]['b']
    best, bi = 1e9, len(frames)
    for i in range(min_len, len(frames)):
        fb = frames[i]['b']
        d = sum(abs(x - y) for x, y in zip(f0, fb)) + 0.02 * abs(len(frames[i]['e']) - len(frames[0]['e']))
        d += 0 if frames[i]['e'] and frames[0]['e'] and len(frames[i]['e'][0][1]) == len(frames[0]['e'][0][1]) else 0.5
        if d < best: best, bi = d, i
    return frames[:bi]

def clip(page, n, dt=1 / FPS): return [pack(f) for f in take(page, n, dt)]

def nospin(page, sec):
    """orb's idle director whip-spins now and then (not within 15 s of the last): none in the next `sec`
    seconds, so a turn or a state's morph is recorded as itself; the loops keep their spins"""
    page.evaluate(f"o._lastIdleSpin = performance.now() / 1000 - 15 + {sec}")

def shift_to(ref, b):
    """the cyclic shift of body points nearest `ref` (grid poses: neighbours morph point to point)"""
    n = len(b) // 2
    best = min(range(n), key=lambda s: sum(abs(b[(2 * ((i + s) % n)) + k] - ref[2 * i + k]) for i in range(0, n, 4) for k in (0, 1)))
    return b if best == 0 else [b[(2 * ((i + best) % n)) + k] for i in range(n) for k in (0, 1)]

def align_grid(look, ref):
    """turn the whole grid's body points to start where `ref` (the front-facing idle) does: its centre pose
    faces front like it, so a blend between the grid and the clips morphs point to point (a star's arms
    stay arms); the poses keep their alignment to each other"""
    nx, ny = look['grid']; f = look['f']
    c = f[(ny // 2) * nx + nx // 2]['b']; n = len(c) // 2
    best = min(range(n), key=lambda s: sum(abs(c[2 * ((i + s) % n) + k] - ref[2 * i + k]) for i in range(n) for k in (0, 1)))
    if best:
        for fr in f: fr['b'] = [fr['b'][2 * ((i + best) % n) + k] for i in range(n) for k in (0, 1)]
    return look

def look_grid(page):
    """orb 3's look at a point (lookAt, as a hover): from the rest pose, every grid pose settled still (1.2 s
    of springs), in a snake so each pose starts from its neighbour; no blinks, no idle motion"""
    ev = page.evaluate
    r = ev("(() => { const b = o.getBoundingClientRect(); return [b.left + b.width / 2, b.top + b.height / 2, b.width]; })()")
    cx, cy, w = r; D = max(250, w * 1.65)                       # orb's own look distance (_update)
    ev("o._nextBlink = 1e12")
    poses = {}
    for j, lp in enumerate(LOOK_PITCH):
        row = list(enumerate(LOOK_YAW)); row = row if j % 2 == 0 else row[::-1]
        for i, ly in row:
            x = cx + D * math.tan(ly / 1.25); y = cy - D * math.tan(lp / 1.22)
            ev(f"o.lookAt({x}, {y})")
            take(page, 72, 1 / 60)
            poses[(j, i)] = pack(take(page, 1, 1 / 60)[0])
    ev("o.lookAt(null, null)")
    f = []
    for j in range(len(LOOK_PITCH)):
        for i in range(len(LOOK_YAW)):
            fr = poses[(j, i)]
            if f: fr['b'] = shift_to(f[-1]['b'] if i else f[-len(LOOK_YAW)]['b'], fr['b'])
            f.append(fr)
    take(page, 60, 1 / FPS)                                     # home again
    return {'grid': [len(LOOK_YAW), len(LOOK_PITCH)], 'yaw': LOOK_YAW, 'pitch': LOOK_PITCH, 'f': f}

def look_only(out, shapes):
    with sync_playwright() as p:
        br = p.chromium.launch(executable_path='/usr/bin/chromium')
        page = br.new_page(viewport={'width': 300, 'height': 300})
        page.goto((HERE / 'page.html').as_uri())
        page.wait_for_timeout(300)
        ev = page.evaluate
        for shape in shapes:
            fp = out / f'{shape}.json'
            data = json.loads(fp.read_text())
            ev(f"o.setAttribute('idle-motion','off'); o.setAttribute('reaction','idle'); o.setAttribute('shape','{shape}'); o._sig = null")
            ev("o._nextBlink = 1e12")
            take(page, 60, 1 / FPS)
            data['clips']['look'] = align_grid(look_grid(page), data['clips']['idle']['f'][0]['b'])
            fp.write_text(json.dumps(data, separators=(',', ':')))
            print(shape, 'look', len(data['clips']['look']['f']), 'poses', round(fp.stat().st_size / 1e6, 2), 'MB', flush=True)
        br.close()

def main():
    if sys.argv[1] == '--look':
        out = Path(sys.argv[2]); look_only(out, sys.argv[3:] or SHAPES); return
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    shapes = sys.argv[2:] or SHAPES
    with sync_playwright() as p:
        br = p.chromium.launch(executable_path='/usr/bin/chromium')
        page = br.new_page(viewport={'width': 300, 'height': 300})
        page.goto((HERE / 'page.html').as_uri())
        page.wait_for_timeout(300)
        dt = 1 / FPS
        ev = page.evaluate
        for shape in shapes:
            ev(f"o.setAttribute('idle-motion','off'); o.setAttribute('reaction','idle'); o.setAttribute('shape','{shape}'); o._sig = null")
            ev("o._nextBlink = 1e12")
            take(page, 60, dt)                                  # settle the shape morph, at home
            data = {'shape': shape, 'fps': FPS, 'orb': 3, 'home': [38, 22, -24], 'clips': {}}
            # the 360 turn (orb's turntable spin) from the rest pose, at 60 fps
            take(page, 10, dt)
            ev("o.spin('turntable')")
            data['clips']['spin'] = {'fps': 60, 'f': clip(page, 60, 1 / 60)}
            take(page, 40, dt)
            # rest: still at home, one blink in the middle (the player spaces the blinks out)
            ev("o._nextBlink = performance.now()/1000 + 1.0")
            data['clips']['rest'] = {'fps': FPS, 'loop': True, 'f': clip(page, 60)}
            ev("o._nextBlink = 1e12")
            # hover: turn out into the lively idle, live in it, turn home
            nospin(page, 1.2)
            ev("o.setAttribute('idle-motion','lively')")
            data['clips']['rest>out'] = {'fps': FPS, 'f': clip(page, 18)}
            ev("o._nextBlink = performance.now()/1000 + 2.5")
            frames = clip(page, 390)
            nospin(page, 2.0)
            frames += clip(page, 30)
            data['clips']['idle'] = {'fps': FPS, 'loop': True, 'f': loop_cut(frames, 270)}
            ev("o._nextBlink = 1e12")
            ev("o.setAttribute('idle-motion','off')")
            data['clips']['rest>in'] = {'fps': FPS, 'f': clip(page, 18)}
            take(page, 40, dt)
            data['clips']['look'] = align_grid(look_grid(page), data['clips']['idle']['f'][0]['b'])
            for r in REACTIONS:
                nospin(page, 1.2)
                ev(f"o.setAttribute('reaction','{r}')")
                enter = clip(page, 18)
                take(page, 20, dt)
                # orb 3's life wanders (STATE_LIFE): long loops, so the repeat isn't seen
                n, m = LOOP.get(r, (300, 180))
                frames = clip(page, n - 30)
                nospin(page, 2.0)
                frames += clip(page, 30)
                data['clips'][r] = {'fps': FPS, 'loop': True, 'f': loop_cut(frames, m)}
                data['clips'][r + '>in'] = {'fps': FPS, 'f': enter}
                ev("o.setAttribute('reaction','idle')")
                data['clips'][r + '>out'] = {'fps': FPS, 'f': clip(page, 18)}
                take(page, 40, dt)
            (out / f'{shape}.json').write_text(json.dumps(data, separators=(',', ':')))
            n = sum(len(c['f']) for c in data['clips'].values())
            print(shape, n, 'frames', round((out / f'{shape}.json').stat().st_size / 1e6, 2), 'MB', flush=True)
        br.close()

if __name__ == '__main__':
    main()
