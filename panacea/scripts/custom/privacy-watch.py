#!/usr/bin/env python3
"""Event-driven PipeWire privacy state emitter for Panacea's persistent island marks.

Prints one JSON line on startup and whenever mic capture, camera capture, or screen-share
state changes:
  {"mic": bool, "micApps": [...], "cam": bool, "share": bool, "shareFull": bool}
"""
import json
import os
import re
import selectors
import signal
import subprocess
import sys
import time

MIC_EXCLUDE = ("cava", "quickshell", "speech-dispatcher", "pipewire", "wireplumber")
SHARE_HINT = re.compile(r"xdg-desktop-portal-hyprland|xdph|screencast|screen[-_]?capture|hyprland-share")


def probe():
    """Query pw-dump once and summarize running mic, camera, and screen-share nodes."""
    try:
        raw = subprocess.check_output(["pw-dump"], text=True, stderr=subprocess.DEVNULL, timeout=4)
        nodes = json.loads(raw)
    except Exception:
        return {"mic": False, "micApps": [], "cam": False, "share": False, "shareFull": False}

    mic_apps = []
    seen_apps = set()
    cam = False
    share = False
    share_full = False

    for n in nodes:
        if n.get("type") != "PipeWire:Interface:Node":
            continue
        info = n.get("info") or {}
        if info.get("state") != "running":
            continue
        props = info.get("props") or {}
        mc = str(props.get("media.class") or "")
        app_raw = str(props.get("application.name") or props.get("node.name") or "").strip()
        app = app_raw.lower()
        node = str(props.get("node.name") or "").lower()
        media = str(props.get("media.name") or "").lower()
        desc = str(props.get("node.description") or "").lower()
        combo = f"{app} {node} {media} {desc}"

        if mc == "Stream/Input/Audio":
            if not any(ex in combo for ex in MIC_EXCLUDE):
                label = app_raw or "Mic"
                if label not in seen_apps:
                    seen_apps.add(label)
                    mic_apps.append(label)
        elif "Video" in mc and SHARE_HINT.search(combo):
            share = True
            if "window" not in media and "window" not in desc:
                share_full = True
        elif mc == "Video/Source" and (node.startswith("libcamera") or node.startswith("v4l2")) and not SHARE_HINT.search(combo):
            cam = True

    return {
        "mic": len(mic_apps) > 0,
        "micApps": mic_apps,
        "cam": cam,
        "share": share,
        "shareFull": share_full,
    }


def main():
    last = probe()
    print(json.dumps(last, separators=(",", ":")), flush=True)

    cmd = (["stdbuf", "-oL"] if os.path.exists("/usr/bin/stdbuf") else []) + ["pw-mon", "-N", "-a", "-p"]
    try:
        mon = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)
    except Exception:
        while True:
            time.sleep(2.0)
            cur = probe()
            if cur != last:
                last = cur
                print(json.dumps(cur, separators=(",", ":")), flush=True)
        return

    def stop(*_a):
        try:
            mon.terminate()
        except Exception:
            pass
        sys.exit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    sel = selectors.DefaultSelector()
    sel.register(mon.stdout, selectors.EVENT_READ)
    try:
        sel.register(sys.stdin, selectors.EVENT_READ)
    except Exception:
        pass

    node_ids = set()
    block = []
    boot_until = time.monotonic() + 0.5
    id_re = re.compile(r"^\s*id:\s*(\d+)", re.M)

    def handle_block(lines):
        if not lines:
            return False
        txt = "\n".join(lines)
        m = id_re.search(txt)
        if not m:
            return False
        oid = m.group(1)
        head = lines[0].strip()
        if "type: PipeWire:Interface:Node" in txt:
            node_ids.add(oid)
            return time.monotonic() >= boot_until or head.startswith("changed:")
        if head.startswith("changed:") and oid in node_ids and "state:" in txt:
            return True
        if head.startswith("removed:") and oid in node_ids:
            node_ids.discard(oid)
            return True
        return False

    dirty_at = None
    try:
        while True:
            timeout = max(0.05, 0.25 - (time.monotonic() - dirty_at)) if dirty_at is not None else 5.0
            events = sel.select(timeout=timeout)
            for key, _ in events:
                if key.fileobj is sys.stdin:
                    data = sys.stdin.read(64)
                    if not data:
                        return
                elif key.fileobj is mon.stdout:
                    line = mon.stdout.readline()
                    if not line:
                        return
                    if line == "\n":
                        if block and handle_block(block) and dirty_at is None:
                            dirty_at = time.monotonic()
                        block = []
                    else:
                        block.append(line.rstrip("\n"))
            if dirty_at is not None and (time.monotonic() - dirty_at) >= 0.20:
                dirty_at = None
                cur = probe()
                if cur != last:
                    last = cur
                    print(json.dumps(cur, separators=(",", ":")), flush=True)
            elif mon.poll() is not None:
                return
    finally:
        sel.close()
        try:
            mon.terminate()
            mon.wait(timeout=1)
        except Exception:
            pass


if __name__ == "__main__":
    main()
