#!/usr/bin/env python3
"""Collision containment check (owner bug reports: into a box, through the ceiling, inside a bush).
A cat starts at many random floor spots and pushes forward (sometimes jumping, which sticks it to walls and climbs them) for a few
seconds each. After every step: the body must not be inside a solid, not above the ceiling without a ceiling over it, not outside
the house bounds. Also reports how often the safety net had to pull a body back (G.contained): each of those is a hole somewhere else.
usage: containcheck.py [TRIALS]"""
import sys, pathlib, json
from chrome_path import chrome_path
from playwright.sync_api import sync_playwright
ARGS = ["--no-sandbox", "--disable-gpu-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--allow-file-access-from-files"]
ROOT = pathlib.Path(__file__).resolve().parent.parent / "index.html"
N = int(sys.argv[1]) if len(sys.argv) > 1 else 60
JS = pathlib.Path(__file__).with_suffix(".js").read_text(encoding="utf8")
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome_path(), headless=True, args=ARGS)
    pg = b.new_page(viewport={"width": 640, "height": 360}); errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)))
    pg.goto(ROOT.as_uri() + "?q=low&nolock=1"); pg.wait_for_function("window.__ready===true||window.__error", timeout=180000)
    pg.wait_for_timeout(3000)
    pg.evaluate("window.NOCONTAIN=%s" % ("true" if len(sys.argv) > 2 else "false")); r = pg.evaluate(JS, N); r["pageErrors"] = errs[:3]; r["frameErrors"] = pg.evaluate("SG.game.errors||0")
    print(json.dumps(r)); ok = not r["bad"] and not errs and r["frameErrors"] == 0 and r["maxY"] > 2.2 and r["clung"] > 0
    print("RESULT", "PASS" if ok else "FAIL")
    b.close()
