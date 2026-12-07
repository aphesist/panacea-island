#!/usr/bin/env python3
# Builds ui/PkIcons.js (Fluent) from the approved mapping + extras for every Phosphor name in use.
# Usage: python3 gen-icons.py ../PkIcons.js
import json, re, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra import EXTRA, BRANDS, KEEP
HERE = os.path.dirname(os.path.abspath(__file__))
A = HERE + '/svg'                 # custom/ (home, battery), bold/ (the 14 approved thick glyphs)
SV = HERE + '/svg/fluent'         # Fluent Filled SVGs for the other thickened glyphs
R = json.load(open(f'{HERE}/FluentSystemIcons-Regular.json')); F = json.load(open(f'{HERE}/FluentSystemIcons-Filled.json'))
fin = json.load(open(f'{HERE}/panacea-icons.json'))['icons']   # the approved set (keys, phosphor names, fill/thicken)

def svgdata(path, extra_sw=None):
    t = open(path).read()
    vb = float(re.search(r'viewBox="0 0 ([\d.]+) [\d.]+"', t).group(1))
    ds = re.findall(r'<path[^>]*\sd="([^"]+)"', t)
    for m in re.finditer(r'<rect([^>]*)/>', t):
        a = dict(re.findall(r'(\w+)="([^"]+)"', m.group(1)))
        x, y, w, h = (float(a[k]) for k in ('x', 'y', 'width', 'height')); r = float(a.get('rx', 0))
        ds.append(f'M{x+r} {y}H{x+w-r}A{r} {r} 0 0 1 {x+w} {y+r}V{y+h-r}A{r} {r} 0 0 1 {x+w-r} {y+h}H{x+r}A{r} {r} 0 0 1 {x} {y+h-r}V{y+r}A{r} {r} 0 0 1 {x+r} {y}Z')
    root = re.search(r'<svg([^>]*)>', t).group(1)
    pth = re.search(r'<path([^>]*)/?>', t); pa = pth.group(1) if pth else ''
    sw = re.search(r'stroke-width="([\d.]+)"', root + pa)
    stroked = 'stroke="currentColor"' in root + pa
    fillnone = 'fill="none"' in root and 'fill="currentColor"' not in pa
    o = {'vb': vb, 'd': ' '.join(ds), 'fill': not fillnone}
    if stroked and sw: o['sw'] = float(sw.group(1))
    if extra_sw: o['sw'] = extra_sw; o['fill'] = True
    return o

def cps(glyph, fglyph=None):
    r, f = {}, {}
    for s in (20, 24):
        rc = R.get(f'ic_fluent_{glyph}_{s}_regular'); fc = F.get(f'ic_fluent_{fglyph or glyph}_{s}_filled')
        if rc: r[s] = rc
        if fc: f[s] = fc
    for d in (r, f):
        if 24 not in d and 20 in d: d[24] = d[20]
        if 20 not in d and 24 in d: d[20] = d[24]
    return r, f

icons, by = {}, {}
for key, e in fin.items():
    if e['phosphor'] in BRANDS: continue          # brand marks stay as they are (Phosphor)
    o = {'a': e['active']}
    if e['kind'] == 'svg':
        o['svg'] = svgdata(f"{A}/{e['regular']}"); o['svgF'] = svgdata(f"{A}/{e['filled']}")
    else:
        o['r'], o['f'] = cps(e['glyph'], e.get('filledGlyph'))
        if e.get('filledSvg'): o['svgF'] = svgdata(f"{A}/{e['filledSvg']}")
        if e.get('bold'): o['bold'] = {s: svgdata(f"{A}/{e['bold'][str(s)]}") for s in (20, 24)}
        o['g'] = e['glyph']
    icons[key] = o; by[e['phosphor']] = key
glyphKey = {v.get('g'): k for k, v in icons.items() if v.get('g')}
EXTRA_SW = {20: 0.3, 24: 0.35}
miss = []
for ph, (g, act) in EXTRA.items():
    if ph in by: continue
    if g in glyphKey: by[ph] = glyphKey[g]; continue
    r, f = cps(g)
    if not r or not f: miss.append(ph); continue
    o = {'a': act, 'r': r, 'f': f, 'g': g}
    if act == 'thicken':
        b = {}
        for s in (20, 24):
            p = f'{SV}/{g}_{s}_filled.svg'
            if not os.path.exists(p): p = f'{SV}/{g}_{20 if s == 24 else 24}_filled.svg'
            if os.path.exists(p): b[s] = svgdata(p, EXTRA_SW[s])
        if len(b) == 2: o['bold'] = b
    icons[g] = o; glyphKey[g] = g; by[ph] = g
out = sys.argv[1]
with open(out, 'w') as fh:
    fh.write('.pragma library\n')
    fh.write('// Panacea kit icons: Fluent UI System Icons (Microsoft, MIT; fonts/fluent/), built by ui/tools/gen-icons.py.\n')
    fh.write('// icons[key] = { a: "fill"|"thicken", r/f: {20, 24: codepoint in the Regular/Filled font},\n')
    fh.write('//   bold: {20, 24: {vb, d, sw}} (thickened active form), svg / svgF: {vb, d, fill, sw} (drawn glyphs: home, battery) }\n')
    fh.write('// byPhosphor: the Phosphor names the shell used before -> keys. Brand marks stay Phosphor (PkIconsPh.js).\n')
    fh.write('var icons = ' + json.dumps(icons, separators=(',', ':')) + ';\n')
    fh.write('var byPhosphor = ' + json.dumps(by, separators=(',', ':'), sort_keys=True) + ';\n')
    fh.write('var keep = ' + json.dumps(sorted(BRANDS | KEEP)) + ';\n')
    fh.write('var warned = ({});\n')
    fh.write('function warnOnce(n, ph) { if (warned[n]) return; warned[n] = true;\n'
             '    console.warn("PkIcon: no Fluent icon for \\"" + n + "\\"" + (ph ? " (Phosphor used)" : " (nothing drawn)")); }\n')
print(len(icons), 'icons;', len(by), 'phosphor names mapped; missing:', miss)
