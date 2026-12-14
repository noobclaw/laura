#!/usr/bin/env python3
"""One picture per area from a fixed room camera (for before/after comparisons), plus draw calls there.
usage: areashots.py OUTDIR TAG [path/to/index.html]"""
import sys, json, pathlib
from chrome_path import chrome_path
from playwright.sync_api import sync_playwright
ARGS = ["--no-sandbox", "--disable-gpu-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--allow-file-access-from-files"]
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); tag = sys.argv[2]
root = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else pathlib.Path(__file__).resolve().parent.parent / "index.html"
AREAS = {
    "living": [0, -2.15, 0, -6.6], "nursery": [7, -2.15, 7, -6.6],
    "kitchen": [-7, -2.15, -7, -6.6], "foyer": [-7, 2.15, -7, 6.6],
    "laundry": [0, 2.15, 0, 6.6], "garage": [7, 2.15, 7, 6.6],
    "gallery": [-9.85, 0, 7, 0],
}
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome_path(), headless=True, args=ARGS)
    pg = b.new_page(viewport={"width": 960, "height": 540}); logs = []
    pg.on("pageerror", lambda e: logs.append("pageerror: " + str(e)))
    pg.goto(root.as_uri() + "?shot=room&nolock=1"); pg.wait_for_function("window.__ready===true || window.__error", timeout=240000)
    res = {"err": pg.evaluate("window.__error||null")}
    for n, a in AREAS.items():
        x0, z0, x1, z1 = a
        pg.evaluate("(function(v){var w=SG.WS,G=SG.game;G.cam.free={p:new THREE.Vector3(v[0]*w,v[1]*w,v[2]*w),t:new THREE.Vector3(v[3]*w,v[4]*w,v[5]*w),fov:72};})", [x0, 1.28, z0, x1, 1.02, z1])
        pg.evaluate("new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>requestAnimationFrame(r))))")
        pg.screenshot(path=str(out / ("%s_%s.png" % (n, tag)))); res[n] = pg.evaluate("SG.post.sceneCalls")
    res["errors"] = logs[:5]; print(json.dumps(res)); b.close()
