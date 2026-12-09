#!/usr/bin/env python3
"""Extract a vivid, WCAG-legible dominant colour from album art (file:// or https://).
Uses ffmpeg to decode any image format to 32x32 raw RGB24 with zero extra Python deps.
"""
import colorsys
import subprocess
import sys
import urllib.parse
import urllib.request


def read_rgb32(src):
    if src.startswith("file://"):
        path = urllib.parse.unquote(src[7:])
        return subprocess.check_output(
            ["ffmpeg", "-v", "error", "-i", path, "-frames:v", "1",
             "-vf", "scale=32:32", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
            timeout=6,
        )
    if src.startswith("http://") or src.startswith("https://"):
        req = urllib.request.Request(src, headers={"User-Agent": "Panacea/1.0"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            data = resp.read(2 * 1024 * 1024)
        p = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", "pipe:0", "-frames:v", "1",
             "-vf", "scale=32:32", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
            input=data, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=6,
        )
        return p.stdout if p.returncode == 0 else b""
    return subprocess.check_output(
        ["ffmpeg", "-v", "error", "-i", src, "-frames:v", "1",
         "-vf", "scale=32:32", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        timeout=6,
    )


def lum(rgb):
    def f(x):
        return x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(rgb[0]) + 0.7152 * f(rgb[1]) + 0.0722 * f(rgb[2])


def extract(src):
    raw = read_rgb32(src)
    if len(raw) < 30:
        return ""
    W, R, G, B = [0.0] * 12, [0.0] * 12, [0.0] * 12, [0.0] * 12
    for j in range(0, len(raw) - 2, 3):
        rf, gf, bf = raw[j] / 255.0, raw[j + 1] / 255.0, raw[j + 2] / 255.0
        mx, mn = max(rf, gf, bf), min(rf, gf, bf)
        if mx < 0.14:
            continue
        sat = (mx - mn) / mx
        dl = mx - mn
        h = 0.0
        if dl > 0:
            if mx == rf:
                h = ((gf - bf) / dl + 6.0) % 6.0
            elif mx == gf:
                h = (bf - rf) / dl + 2.0
            else:
                h = (rf - gf) / dl + 4.0
        bn = int(h * 2.0) % 12
        w = sat * sat * mx + 0.001
        W[bn] += w
        R[bn] += rf * w
        G[bn] += gf * w
        B[bn] += bf * w
    best = max(range(12), key=lambda i: W[i])
    if W[best] <= 0.02:
        return ""
    rc, gc, bc = R[best] / W[best], G[best] / W[best], B[best] / W[best]
    hh, ll, ss = colorsys.rgb_to_hls(rc, gc, bc)
    ss = min(0.90, max(ss, 0.62))
    ll = max(ll, 0.42)
    rgb = colorsys.hls_to_rgb(hh, ll, ss)
    for _ in range(80):
        if lum(rgb) >= 0.16:
            break
        ll = min(0.84, ll + 0.015)
        ss = min(0.90, ss + 0.01)
        rgb = colorsys.hls_to_rgb(hh, ll, ss)
    return "#{:02x}{:02x}{:02x}".format(*(int(round(max(0.0, min(1.0, x)) * 255)) for x in rgb))


if __name__ == "__main__":
    if len(sys.argv) < 2 or not sys.argv[1].strip():
        sys.exit(0)
    try:
        out = extract(sys.argv[1].strip())
        if out:
            print(out)
    except Exception:
        pass
