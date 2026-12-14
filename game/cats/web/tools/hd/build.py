"""Offline level compiler. Run with the temporary source directory as cwd."""

from model_data import models, np, json, Path
from PIL import Image, ImageDraw
import io, base64, gzip, math, random

out = Path(__file__).resolve().parents[2] / "src/render/unity_scenes"
ken = json.loads(Path("ken.json").read_text())


def enc(b):
    return base64.b64encode(b).decode()


def rgb(c):
    return np.array(list(bytes.fromhex(c)))


def unit(n):
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def load(name):
    if name in ken:
        size, pal, n, data = ken[name]
        data = base64.b64decode(data)
        i = np.frombuffer(data, "<u2", offset=n * 7)
        v = np.frombuffer(data, "<u2", count=n * 3).reshape(-1, 3)[i] / 65535 * size
        colors = np.array([rgb("%06x" % k) for k in pal])[
            np.frombuffer(data, "u1", count=n, offset=n * 6)[i]
        ]
        a, b, c = v.reshape(-1, 3, 3).transpose(1, 0, 2)
        return [
            (
                v,
                np.repeat(unit(np.cross(b - a, c - a)), 3, 0),
                np.zeros((len(v), 2)),
                np.arange(len(v)),
                colors,
                None,
            )
        ]
    parts = []
    for o, vs, idx in models["Demo_Block"][4:6] if name == "shops" else models[name]:
        used, i = np.unique(idx, return_inverse=True)
        v = vs[used].astype(float)
        col = v[:, 8:11] * 255
        parts.append((v[:, :3], v[:, 3:6], v[:, 6:8], i.ravel(), col, o["tex"]))
    return parts


def pattern(name):
    im = Image.new("RGB", (1024, 1024), "white")
    d = ImageDraw.Draw(im)
    rng = random.Random(3)
    if name in ["oak", "cobble", "paver", "check", "mint"]:
        step = {"oak": 128, "cobble": 128, "paver": 256, "check": 256, "mint": 128}[
            name
        ]
        w = {"oak": 512, "cobble": 256}.get(name, step)
        for j in range(0, 1024, step):
            for k in range(-w, 1024, w):
                x = k + (j // step % 2 * w // 2 if w != step else 0)
                if name == "check":
                    color = ("#fff4dc", "#df4142")[(j // step + k // step) % 2]
                else:
                    color = tuple(
                        (
                            rgb(
                                dict(
                                    oak="efbd88",
                                    mint="81e4d8",
                                    paver="ead8c0",
                                    cobble="ceae90",
                                )[name]
                            )
                            + rng.randint(-10, 9)
                        ).clip(0, 255)
                    )
                d.rounded_rectangle(
                    (x, j, x + w - 2, j + step - 3),
                    12 if name == "cobble" else 2,
                    color,
                    outline="#b89379" if name != "mint" else "white",
                    width=3,
                )
                if name == "oak":
                    for t in range(6):
                        u = rng.randrange(x, x + 300)
                        a = rng.randrange(j + 5, j + 119)
                        d.line((u, a, u + rng.randrange(25, 190), a + 1), "#e4ad78", 2)
    if name == "dots":
        d.rectangle((0, 0, 1024, 1024), "#ff98b2")
        for j in range(64, 1024, 128):
            for x in range(64, 1024, 128):
                d.ellipse((x - 24, j - 24, x + 24, j + 24), "#fff4e6")
    return im


plans = {}


def start(name, w, d, seed, spawn):
    global key, plan, parts, tiles, used
    key = name
    parts = []
    tiles = ["white"]
    used = set()
    random.seed(31)
    plan = plans[key] = dict(
        bounds=dict(x0=-w / 2, x1=w / 2, z0=-d / 2, z1=d / 2),
        seed=seed,
        target=[*spawn, 0],
        boxes=[],
    )


def finish():
    side = math.ceil(math.sqrt(len(tiles)))
    th = 2048 if key == "market" else 1024
    atlas = Image.new("RGB", (1024 * side, th * side), "white")
    for j, t in enumerate(tiles):
        im = (
            Image.open(Path("project") / t).convert("RGB")
            if t.startswith("Assets/")
            else pattern(t)
        )
        atlas.paste(
            im.resize((1024, th), Image.Resampling.LANCZOS),
            ((j % side) * 1024, j // side * th),
        )
    b = io.BytesIO()
    atlas.save(b, "PNG", compress_level=4)
    chunks = []
    idx = []
    n = m = 0
    for v, no, u, f, t in parts:
        idx.append(f + n)
        chunks.append([m, m + len(f), *np.round(v.min(0), 4), *np.round(v.max(0), 4)])
        m += len(f)
        n += len(v)
    v, no, u, _, t = zip(*parts)

    def arr(a, s, d):
        return enc(np.rint(np.concatenate(a) * s).astype(d).tobytes())

    data = dict(
        side=side,
        chunks=chunks,
        xyz=arr(v, 1000, "<i4"),
        normals=arr(no, 127, "i1"),
        uv=enc(np.concatenate(u).astype("<f4").tobytes()),
        tint=arr(t, 1, "u1"),
        faces=arr(idx, 1, "<u4"),
    )
    blob = enc(
        gzip.compress(json.dumps(data, separators=(",", ":")).encode(), 5, mtime=0)
    )
    (out / (key + ".js")).write_text(
        "/* Generated by tools/hd/build.py */\n(SG.unityPacks??={})."
        + key
        + '={atlas:"data:image/png;base64,'
        + enc(b.getvalue())
        + '",mesh:"'
        + blob
        + '"};\n'
    )
    plan.update(fbx=sorted(used), textures=tiles, triangles=m // 3, meshes=len(parts))
    print(key, len(used), len(plan["boxes"]), m // 3, len(blob), tiles)


def solid(x, z, w, h, d, y=0, kind="prop"):
    if kind:
        plan["boxes"].append(
            [
                round(float(a), 4)
                for a in (x - w / 2, y, z - d / 2, x + w / 2, y + h, z + d / 2)
            ]
            + [kind]
        )


def emit(v, no, u, f, col, tex=None):
    tex = tex or "white"
    if tex not in tiles:
        tiles.append(tex)
    t = np.empty((len(v), 4))
    t[:, :3] = rgb(col) if type(col) == str else col
    t[:, 3] = tiles.index(tex)
    parts.append((v, no, u, np.array(f), t))


cache = {}


def obj(name, x, z, w, h, d, y=0, r=0, k="prop", tint=None):
    used.add(name)
    if name not in cache:
        cache[name] = load(name)
    pieces = cache[name]
    allv = np.concatenate([p[0] for p in pieces])
    scale = np.array([w, h, d]) / np.maximum(1e-7, np.ptp(allv, axis=0))
    center = allv.min(0) + np.ptp(allv, axis=0) * [0.5, 0, 0.5]
    a = r * math.pi / 2
    c, s = math.cos(a), math.sin(a)
    rot = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
    for v, no, u, f, col, tex in pieces:
        color = col.copy()

        if tint:
            if isinstance(tint, str):
                color[:] = rgb(tint)
            else:
                for src, dst in tint.items():
                    color[(col == rgb(src)).all(1)] = rgb(dst)
        emit(
            (v - center) * scale @ rot + [x, y, z],
            unit(no / scale @ rot),
            u,
            f,
            color,
            tex,
        )
    if round(r) % 2:
        w, d = d, w
    if k == "table":
        solid(x, z, w, 0.12, d, y + h - 0.12)
        for i in (-1, 1):
            for j in (-1, 1):
                solid(
                    x + i * (w / 2 - 0.12),
                    z + j * (d / 2 - 0.12),
                    0.11,
                    h - 0.12,
                    0.11,
                    y,
                    "slender",
                )
    else:
        solid(x, z, w, h, d, y, k)


def box(x, z, w, h, d, col, y=0, k=None, tex=None, repeat=3):
    solid(x, z, w, h, d, y, k)
    vs = []
    ns = []
    us = []
    fs = []
    for a, b, c in [(0, 1, 2), (2, 0, 1), (1, 2, 0)]:
        for sign in [-1, 1]:
            n = np.eye(3)[a] * sign
            p = len(vs)
            for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                q = n + np.eye(3)[b] * i + np.eye(3)[c] * j * sign
                v = q * [w / 2, h / 2, d / 2]
                vs.append(v + [x, y + h / 2, z])
                ns.append(n)
                us.append(
                    [v[b] / repeat + 0.5, v[c] / repeat + 0.5] if tex else [0.5, 0.5]
                )
            fs.extend(np.array([0, 1, 2, 0, 2, 3]) + p)
    emit(np.array(vs), np.array(ns), np.array(us), fs, col, tex)


def roundel(x, z, w, h, d, col, y=0, k=None, shape="ball"):
    solid(x, z, w, h, d, y, k)
    profile = (
        [(math.sin(i * math.pi / 7), -math.cos(i * math.pi / 7)) for i in range(8)]
        if shape == "ball"
        else [(0, -1), (0.96, -1), (1, -0.91), (1, 0.91), (0.96, 1), (0, 1)]
        if shape == "drum"
        else [(0, -1), (1, -1), (0.02, 1)]
    )
    v = []
    n = []
    f = []
    for j, (radius, t) in enumerate(profile):
        for i in range(12):
            a = i * math.pi / 6
            q = [math.sin(a), 0, math.cos(a)]
            p = [q[0] * radius, t, q[2] * radius]
            v.append(p)
            n.append(p if shape == "ball" else q if radius == 1 else [0, t, 0])
            b = j * 12 + i
            c = j * 12 + (i + 1) % 12
            if j:
                f.extend([b - 12, c - 12, b, c - 12, c, b])
    emit(
        np.array(v) * [w / 2, h / 2, d / 2] + [x, y + h / 2, z],
        unit(np.array(n, float)),
        np.full((len(v), 2), 0.5),
        f,
        col,
    )


red, gold, blue, green, pink, white, wood, ink = (
    "ed394e",
    "ffbf18",
    "3281da",
    "16b898",
    "fa80ab",
    "ffffff",
    "995532",
    "253055",
)
pop = [red, gold, blue, green, pink]


def balcony(z, y, w=6):
    # Two parallel flights face the same landing. 0.225 m rise, 0.42 m run.
    box(0, z, w, 0.17, 2.2, wood, y - 0.17, "deck", "oak")
    for side in [-1, 1]:
        x = side * (w / 2 - 0.86)
        for j in range(10):
            h = y * (10 - j) / 10
            solid(x, z + 1.31 + 0.42 * j, 1.72, h, 0.42, 0, "stair")
            box(x, z + 1.31 + 0.42 * j, 1.72, h - 0.035, 0.418, wood)
            box(x, z + 1.31 + 0.42 * j, 1.74, 0.035, 0.437, "f0ad63", h - 0.035)
        for xx in (x,):
            box(xx, z, 0.18, y, 0.2, wood, 0, "slender")
        for j in range(6):
            box(side * (w / 2 - 0.1), z - 0.97 + j * 0.36, 0.09, 0.74, 0.09, wood, y)
        box(side * (w / 2 - 0.1), z, 0.1, 0.1, 2.18, gold, y + 0.7, "rail")
    for j in range(13):
        box(w * (j / 12 - 0.5), z - 1, 0.07, 0.66, 0.08, wood, y)
    box(0, z - 1, w, 0.11, 0.11, gold, y + 0.66, "rail")


def duck(x, z, s, y):
    for a, b, c, w, h, d, color in [
        (0, 0, 0, 0.94, 0.67, 0.87, gold),
        (0, 0.21, 0.39, 0.69, 0.67, 0.66, "ffda12"),
        (0, 0.54, 0.49, 0.43, 0.16, 0.32, "ff7119"),
        (-0.19, 0.483, 0.73, 0.089, 0.113, 0.08, ink),
        (0.19, 0.483, 0.73, 0.089, 0.113, 0.08, ink),
        (-0.4, 0, 0.16, 0.26, 0.35, 0.56, "ffab13"),
        (0.4, 0, 0.16, 0.26, 0.35, 0.56, "ffab13"),
    ]:
        roundel(x + a * s, z + b * s, w * s, h * s, d * s, color, y + c * s)


def books(x, z, gaps=False):
    obj("bookcaseOpen", x, z, 1.58, 2.56, 0.63, k=None, tint="ae6845")
    solid(x, z, 1.58, 2.56, 0.1, 0, "building")
    for j in range(4):
        h = 0.12 + j * 0.61
        solid(x, z, 1.58, 0.08, 0.62, h - 0.08)
        for i in range(9):
            if gaps and j == 1 and 1 < i < 8:
                continue
            hh = random.uniform(0.32, 0.5)
            u = x + (i - 4) * 0.154
            box(u, z + 0.14, 0.143, hh, 0.31, random.choice(pop + [ink]), h)
            box(u, z + 0.297, 0.12, 0.032, 0.01, white, h + 0.08)
            if gaps and j == 1:
                solid(u, z + 0.14, 0.143, hh, 0.31, h)


def gift(x, z, s, c, y=0):
    box(x, z, s, s, s, c, y, "prop")
    box(x, z, s * 1.03, 0.1, s * 1.03, c, y + s - 0.09)
    for a, b in [(0.1, s * 1.04), (s * 1.04, 0.1)]:
        box(x, z, a, s + 0.025, b, gold, y)
    for side in [-1, 1]:
        roundel(x + side * 0.1, z, 0.23, 0.15, 0.18, gold, y + s)


def house():
    start("house", 26, 22, [-10.5, -8.5], [0, 6])
    # Six zones, low trim and crown mouldings. Gaps connect both wings into loops.
    for x, z, w, d, c, t in [
        (0, 6.5, 8, 9, white, "oak"),
        (0, -4.5, 8, 13, "ffede4", "paver"),
        (-8.5, 5.5, 9, 11, "ffddc7", "oak"),
        (-8.5, -5.5, 9, 11, "a66d60", "oak"),
        (8.5, 5.5, 9, 11, white, "check"),
        (8.5, -5.5, 9, 11, white, "mint"),
    ]:
        box(x, z, w, 0.08, d, c, -0.08, None, t)

    def wall(x, z, l, side, c, trim, h=3.35, t=None):
        def strip(w, b, y, color, k=None, pattern=None):
            box(x, z, w if side else l, b, l if side else w, color, y, k, pattern)

        strip(0.2, h, 0, c, "building", t)
        strip(0.225, 0.85, 0, trim)
        for y in [0.02, 0.84, h - 0.15]:
            strip(0.26, 0.102, y, "fff4d8")
        for j in range(int(l / 0.65)):
            u = (j + 0.5) * 0.65 - l / 2
            box(
                x + (0 if side else u),
                z + (u if side else 0),
                0.24 if side else 0.045,
                0.78,
                0.045 if side else 0.24,
                "ffedc8",
                0.06,
            )

    for side in (-1, 1):
        for a, b in [(-11, -9.75), (-7.35, 0), (0, 4.6), (6.9, 11)]:
            wall(
                4 * side,
                (a + b) / 2,
                b - a,
                True,
                "ffdfac" if side < 0 else "bfe9db",
                "36aba9" if side < 0 else "5fb0c4",
                4.9 if b <= 0 else 3.35,
            )
        for a, b in [(4, 7.5), (9.8, 13)]:
            wall(
                side * (a + b) / 2,
                0,
                b - a,
                False,
                "ffd7ab" if side < 0 else "ffe7c6",
                red if side > 0 else pink,
            )
        for z in [-5.5, 5.5]:
            c, t = (
                ("ebbf8f", wood)
                if side < 0 and z < 0
                else (white, pink)
                if side < 0
                else ("d0fff3", green)
                if z < 0
                else ("fff1e2", red)
            )
            wall(13 * side, z, 11, True, c, t, 3.35, "dots" if t == pink else None)
            wall(
                8.5 * side,
                11 if z > 0 else -11,
                9,
                False,
                c,
                t,
                3.35,
                "dots" if t == pink else None,
            )
            for zz in [z - 2.9, z + 2.9]:
                box(side * 12.88, zz, 0.08, 1.78, 2.4, "a1e4ff", 1.06)
                for k in [-1, 0, 1]:
                    box(side * 12.8, zz + k * 1.2, 0.15, 1.9, 0.075, white, 1)
                    box(side * 12.8, zz, 0.15, 0.075, 2.54, white, 1.95 + k * 0.9)
                box(side * 12.75, zz, 0.42, 0.095, 2.76, white, 0.94)
                obj("plantSmall1", side * 12.65, zz, 0.36, 0.53, 0.35, 1.04, k=None)
    wall(0, -11, 8, False, "99dada", blue, 4.9)
    wall(0, 11, 8, False, "ffe6af", green)
    for s in [-1, 1]:
        wall(s * 2.75, 2, 2.5, False, "ffe6af", green, 4.9)
        obj("lampWall", s * 2.96, 2.24, 0.56, 0.31, 0.28, 2.55, k=None)
    # Clerestory, door heads and framed abstract prints
    for side in [-1, 1]:
        box(side * 4, -8.55, 0.2, 2.17, 2.4, "ffdfac", 2.73, "canopy")
        box(side * 4, 5.75, 0.2, 0.57, 2.3, "fff0cb", 2.78, "canopy")
        box(side * 8.65, 0, 2.3, 0.57, 0.2, "ffe6af", 2.78, "canopy")
        box(side * 4, 0.99, 0.22, 1.57, 2, "ffdfac", 3.33, "canopy")
        x = side * 2.15
        box(x, 2.16, 0.99, 1.13, 0.08, wood, 1.72)
        box(x, 2.21, 0.88, 1.02, 0.04, white, 1.775)
        roundel(x, 2.24, 0.68, 0.68, 0.06, red if side < 0 else blue, 1.9)
        roundel(x - 0.12, 2.27, 0.34, 0.34, 0.04, gold, 2.16)
    box(0, 2, 3, 2.1, 0.2, "ffdc98", 2.8, "canopy")
    for i in range(-2, 3):
        box(i * 1.7, 6.5, 0.12, 0.11, 8.93, "ffdeac", 3.24)
    for x, z, w, d in [
        (-8.5, 0, 9, 22),
        (8.5, 0, 9, 22),
        (0, 6.5, 8, 9),
        (0, -4.5, 8, 13),
    ]:
        for i in [-1, 1]:
            roundel(
                x,
                z + i * d * 0.24,
                0.95,
                0.085,
                0.95,
                "fff8c9",
                4.79 if z < 0 else 3.25,
                None,
                "drum",
            )
    # Living room
    obj(
        "rugRectangle",
        0,
        5.3,
        5.8,
        0.022,
        4.75,
        k=None,
        tint={"cd9491": "e98847", "f9a39e": "ffc753"},
    )
    obj("loungeSofa", 1.38, 2.92, 2.96, 1.36, 1.21, tint={"f9a39e": "10b5a6"})
    obj("loungeChair", 2.99, 3.72, 1.35, 1.28, 1.47, r=-1, tint={"f9a39e": "10b5a6"})
    for i in range(5):
        obj(
            "pillow" if i % 2 else "pillowBlue",
            0.22 + i * 0.58,
            3.02,
            0.61,
            0.54,
            0.28,
            0.57,
            k=None,
            tint=[red, gold, pink, red, gold][i],
        )
    books(-2.74, 2.44)
    obj("pottedPlant", -1.78, 2.77, 0.85, 1.93, 0.78)
    obj("lampRoundFloor", 3.36, 2.6, 0.57, 2.47, 0.56)
    obj("tableCoffee", -2.37, 4.67, 2.04, 0.62, 1.1, k="table")
    for i, n in enumerate(["burger-cheese", "cake-birthday", "plate", "soda-can"]):
        obj(
            n, -3.1 + i * 0.51, 4.7, 0.45, 0.075 if i == 2 else 0.42, 0.43, 0.62, k=None
        )
    obj("apple", -2.1, 4.7, 0.28, 0.29, 0.28, 0.695, k=None)
    obj("cabinetTelevision", 0, 10.35, 3, 0.73, 0.83, r=2)
    obj("televisionModern", 0, 10.35, 2.2, 1.41, 0.38, 0.73, 2)
    for i in [-1, 1]:
        obj("speaker", i * 1.9, 10.32, 0.49, 1.5, 0.52)
        obj("sideTable", i * 3.28, 8.4, 0.86, 0.72, 0.76)
        obj("lampRoundTable", i * 3.28, 8.4, 0.47, 0.69, 0.47, 0.72, k=None)
    # Playroom
    obj("bedSingle", -11.6, 8.6, 1.65, 0.96, 3.68)
    obj("rugRound", -8.8, 5, 5.3, 0.022, 5.3, k=None, tint=blue)
    obj("bookcaseOpenLow", -6.3, 0.56, 2.8, 1.16, 0.78)
    for i in range(5):
        obj("bear", -7.3 + i * 0.5, 0.55, 0.48, 0.55, 0.32, 1.16, k=None, tint=pop[i])
    for i in range(7):
        x = -10.6 + i * 0.61
        n = [3, 1, 1, 0, 1, 1, 3][i]
        for j in range(n):
            box(x, 4, 0.595, 0.5, 0.6, pop[(i + j) % 5], 0.5 * j, "prop")
        if n == 3:
            roundel(x, 4, 0.86, 0.75, 0.86, red, 1.5, None, "cone")
    for i in range(10):
        x = -11.6 + i % 5 * 1.45
        z = 6.55 + i // 5 * 1.81
        if i in (0, 5):
            continue
        if i % 3:
            gift(x, z, 0.66, pop[i % 5])
        else:
            obj("bear", x, z, 0.91, 1.06, 0.62, tint="bb7648")
    for i in range(7):
        x = -11.8 + math.cos(i * 2) * 0.65
        z = 1.82 + math.sin(i * 2) * 0.66
        h = 1.53 + i % 3 * 0.44
        box(x, z, 0.016, h, 0.016, white)
        roundel(x, z, 0.61, 0.77, 0.61, pop[i % 5], h)
        roundel(-5.18, 2 + i * 1.22, 0.55, 0.55, 0.55, pop[i % 5], 0, "prop")
    # Library and prep hall
    for i in range(3):
        books(-8 + i * 1.57, -10.55, True)
    for i in range(3):
        books(-12 + i * 1.58, -4.82, i % 2 == 0)
    obj("desk", -9, -2.55, 2.85, 0.87, 1.2, k="table")
    for n, x, z, w, h in [
        ("computerScreen", -9, -2.8, 1, 0.65),
        ("computerKeyboard", -9, -2.28, 0.68, 0.06),
        ("computerMouse", -8.5, -2.25, 0.15, 0.08),
        ("radio", -10, -2.6, 0.6, 0.37),
        ("books", -8, -2.86, 0.62, 0.42),
    ]:
        obj(n, x, z, w, h, 0.29, 0.87, k=None)
    obj("chairDesk", -10.6, -1.48, 0.8, 1.24, 0.85, r=2)
    for i in range(6):
        obj(
            "cardboardBoxOpen" if i > 3 else "cardboardBoxClosed",
            -5.45 + i % 2 * 0.8,
            -3.6 + i // 2 % 2 * 0.85,
            0.77,
            0.74,
            0.73,
            0.74 * (i // 4),
        )
    # Red diner
    for i, n in enumerate(
        "kitchenFridgeLarge kitchenCabinet kitchenSink kitchenCabinetDrawer kitchenStove kitchenCabinet kitchenCabinet".split()
    ):
        x = 5.05 + i * 1.06
        obj(
            n,
            x,
            0.7,
            1.06,
            2.25 if i == 0 else 1.02,
            1,
            tint={"f3cca8": red, "d7b495": "bd2436"},
        )
        if i:
            obj(
                "kitchenCabinetUpper",
                x,
                0.42,
                1.06,
                0.88,
                0.55,
                2,
                k=None,
                tint={"f3cca8": red},
            )
        if i in (1, 3, 4, 5, 6):
            obj(
                {
                    1: "kitchenBlender",
                    3: "toaster",
                    4: "pot-stew",
                    5: "kitchenMicrowave",
                    6: "kitchenCoffeeMachine",
                }[i],
                x,
                0.81,
                0.64,
                0.51,
                0.55,
                1.02,
                k=None,
            )
    for i in range(4):
        obj("kitchenCabinetDrawer", 6.4 + i, 3.49, 1, 0.98, 1, r=2)
        obj("stoolBar", 6.4 + i, 4.43, 0.58, 0.86, 0.57)
    obj("table", 8.62, 7.92, 3.9, 0.91, 1.65, k="table")
    for i in range(6):
        obj(
            ["bottle-ketchup", "bottle-musterd", "frying-pan"][i % 3],
            7.1 + i * 0.58,
            7.95,
            0.46,
            0.84 if i % 3 != 2 else 0.2,
            0.47,
            0.91,
            k=None,
        )
        obj(
            "chairCushion",
            7 + i % 3 * 1.45,
            6.65 + i // 3 * 2.5,
            0.69,
            1.24,
            0.66,
            r=2 * (i // 3),
        )
    for i in range(3):
        obj("plantSmall2", 10.7 - i * 2, 9.98, 0.71, 1.08, 0.74)
    # Bubble bath. Lowered interior and four physical rims.
    obj("bathtub", 8, -7.9, 4.1, 1.05, 2.15, k=None)
    roundel(8, -7.9, 3.86, 0.21, 1.96, "43d7f9", 0.49, "prop", "drum")
    for s in [-1, 1]:
        solid(8 + s * 1.92, -7.9, 0.24, 1.05, 2.02)
        solid(8, -7.9 + s * 0.99, 3.82, 1.05, 0.16)
    for i in range(8):
        duck(
            6.55 + i % 4 * 0.96,
            -8.24 + i // 4 * 1.29,
            0.42 + 0.11 * (i % 3),
            0.69 if i < 4 else 1.04,
        )
    for i in range(10):
        x = 6 + i % 5 * 1.2
        z = -6 + i // 5 * 1.1
        roundel(x, z, 0.62, 0.62, 0.62, pop[i % 5], 0, "prop")
    for i, n in enumerate(
        [
            "washer",
            "dryer",
            "bathroomCabinet",
            "bathroomSink",
            "toilet",
            "shower",
            "trashcan",
        ]
    ):
        obj(
            n, 5 + i * 1.12, -0.77, 1, [1.16, 1.16, 1.25, 1.2, 1, 2.65, 0.94][i], 1, r=2
        )
    obj("bathroomMirror", 8.4, -0.37, 1, 1.25, 0.34, 1.43, 2, k=None)
    obj("coatRackStanding", 11.8, -8, 0.72, 2.1, 0.72)
    for i in range(3):
        box(11.56 + i * 0.24, -7.8, 0.22, 0.84, 0.15, pop[i], 0.97)
    # Double height gallery
    balcony(-8.55, 2.25, 6.5)
    for j in range(8):
        y = 2.25 if j < 4 else 0
        x = (-2.4 + 1.6 * j) if j < 4 else (-3.32 if j % 2 else 3.32)
        z = -8.55 if j < 4 else -1.05 + (j // 2 - 2) * 1.94
        roundel(x, z, 0.87, 0.73, 0.87, pop[j % 5], y, "prop", "drum")
        if j % 3 == 0:
            duck(x, z, 0.85, y + 0.73)
        elif j % 3 == 1:
            obj("bear", x, z, 0.81, 0.92, 0.59, y + 0.73, tint=blue)
    for z in [-10.88, 1.88]:
        for s in [-1, 1]:
            x = 2.68 * s
            box(x, z, 2.34, 2.86, 0.07, ink, 1.33)
            for i in range(6):
                box(
                    x + (-0.42 if i % 2 == 0 else 0.73),
                    z + (0.06 if z < 0 else -0.06),
                    1.4 if i % 2 == 0 else 0.78,
                    0.87,
                    0.08,
                    [gold, white, white, blue, red, white][i],
                    1.41 + i // 2 * 0.92,
                )
    finish()


def outdoors(m):
    d = 14 if m else 13
    start("market" if m else "street", 28, d * 2, [-11.4, -d + 2.6], [0, 8.1])
    box(0, 0, 36, 0.18, 36, white, -0.18, None, "cobble" if m else "paver", 3.8)
    for s in [-1, 1]:
        for j, t in enumerate([-11, -5.4, 5.4, 11]):
            for side in [True, False]:
                x, z = (s * 16.2, t) if side else (t, s * (d + 2.2))
                r = -s if side else 1 + s
                # Keep glass exits clear. The rest is real climbable shop frontage.
                shift = s * ((14 if side else d) - 0.11)
                sx, sz = (shift, t) if side else (t, shift)
                solid(
                    sx,
                    sz,
                    0.34 if side else 5.57,
                    5 + j * 0.71 if m else [7, 12, 7, 10][j],
                    5.57 if side else 0.34,
                    0,
                    "building",
                )
                if m:
                    box(
                        sx,
                        sz,
                        0.32 if side else 5.57,
                        2.7,
                        5.57 if side else 0.32,
                        "a99586",
                        0,
                        None,
                        "cobble",
                        2.6,
                    )
                    obj(
                        ["building_02", "shed_wood_01", "building_01", "shed_wood_02"][
                            j
                        ],
                        x,
                        z,
                        5.68,
                        5 + j * 0.71,
                        4.4,
                        r=r,
                        k=None,
                    )
                    obj(
                        "tree_pine_01",
                        x + (s * 3 if side else 0),
                        z + (0 if side else s * 3),
                        5,
                        11 + j,
                        5,
                        k=None,
                    )
                    obj("rock_01", x, z, 6, 1.37, 4.55, r=r, k=None)
                else:
                    obj(
                        ["shops", "Eco_Building_Grid", "shops", "Eco_Building_Terrace"][
                            j
                        ],
                        x,
                        z,
                        5.65,
                        [7, 12, 7, 10][j],
                        4.4,
                        r=r,
                        k=None,
                    )
                    if j % 2 == 0:
                        box(
                            x,
                            z,
                            4.34 if side else 5.56,
                            6.89,
                            5.56 if side else 4.34,
                            "c45d46",
                        )
                        for level in range(2):
                            box(
                                sx,
                                sz,
                                0.36 if side else 5.6,
                                0.19,
                                5.6 if side else 0.36,
                                "ffe6bf",
                                3.1 + level * 1.84,
                            )
                            for offset in [-1.84, 0, 1.84]:
                                a, b = (sx, sz + offset) if side else (sx + offset, sz)
                                box(
                                    a,
                                    b,
                                    0.24 if side else 1.4,
                                    1.36,
                                    1.4 if side else 0.24,
                                    "ffe6bf",
                                    3.43 + level * 1.84,
                                )
                                box(
                                    a,
                                    b,
                                    0.28 if side else 1.21,
                                    1.18,
                                    1.21 if side else 0.28,
                                    "4088ae",
                                    3.52 + level * 1.84,
                                )
                                box(
                                    a,
                                    b,
                                    0.31 if side else 0.07,
                                    1.24,
                                    0.07 if side else 0.31,
                                    "fff5cc",
                                    3.48 + level * 1.84,
                                )
                    # Recessed shop glazing with brass mullions and striped scalloped awnings.
                    for u in range(12):
                        a = t + (u - 5.5) * 0.458
                        v = s * ((14 if side else d) - 0.27)
                        xx, zz = (v, a) if side else (a, v)
                        col = white if u % 2 else [red, green, red, blue][j]
                        box(
                            xx,
                            zz,
                            1.08 if side else 0.457,
                            0.14,
                            0.457 if side else 1.08,
                            col,
                            2.76,
                        )
                        roundel(
                            xx - (s * 0.48 if side else 0),
                            zz - (0 if side else s * 0.48),
                            0.22 if side else 0.46,
                            0.38,
                            0.46 if side else 0.22,
                            col,
                            2.52,
                        )
                    for i in range(5):
                        a = t + (i - 2) * 1.08
                        v = s * ((14 if side else d) - 0.02)
                        xx, zz = (v, a) if side else (a, v)
                        box(
                            xx,
                            zz,
                            0.14 if side else 1.04,
                            2.62,
                            1.04 if side else 0.14,
                            "427287" if i != 2 else "965036",
                        )
                        box(
                            xx,
                            zz,
                            0.17 if side else 0.88,
                            1.63,
                            0.88 if side else 0.17,
                            "91d5e7",
                            0.64,
                        )
        for i in range(4):
            a = s * (3.1 + i * 2.99)
            if m:
                obj("tree_pine_01", 13.12 * s, a, 2.52, 5 + abs(a) * 0.18, 2.52, k=None)
                solid(13.12 * s, a, 0.46, 3, 0.46, 0, "slender")
                obj("bush_01", a, s * 13.1, 1.47, 1.13, 1.06)
            else:
                obj("Palm_03", 13.18 * s, a, 2.6, 5.62, 2.6, k=None)
                solid(13.18 * s, a, 0.4, 3, 0.4, 0, "slender")
                obj("Bush_07", a, s * 12.46, 1.48, 0.87, 0.85)
    balcony(-3, 2.2)


def market():
    outdoors(True)
    stalls = [
        "Vegetable_market_with_objects",
        "Meat_market_with_objects",
        "Bakery_market_with_food",
        "Fish_market_with_sections",
        "VegetableMarket",
        "MeatMarket",
        "fish_market",
        "BakeryMarket",
        "VegetableMarket",
        "MeatMarket",
        "fish_market",
    ]
    for i, (x, z, r) in enumerate(
        [
            (-5.9, 1, 0),
            (5.93, 1, 0),
            (-5.55, -7, 0),
            (5.72, -7, 0),
            (-6, 8, 2),
            (6.1, 8, 2),
            (-10.58, -4, 1),
            (10.55, -3, -1),
            (-10.4, 5, 1),
            (10.68, 5, -1),
            (0, -10, 0),
        ]
    ):
        obj(stalls[i], x, z, 4.35, 3.18, 2.56, r=r, k=None)

        def at(a, b):
            return x + [a, b, -a, -b][r], z + [b, -a, -b, a][r]

        # Striped valance above the original Unity stall
        for j in range(13):
            a, b = at((j - 6) * 0.338, 1.26)
            c = white if j % 2 else [green, red, gold, blue][i % 4]
            box(a, b, 0.24 if r % 2 else 0.338, 0.39, 0.338 if r % 2 else 0.24, c, 2.32)
            roundel(
                a, b, 0.24 if r % 2 else 0.338, 0.32, 0.338 if r % 2 else 0.24, c, 2.18
            )
        solid(
            *at(0, 0),
            2.25 if r % 2 else 4.3,
            0.56,
            4.3 if r % 2 else 2.25,
            2.39,
            "canopy",
        )
        for a in [-1.9, 1.9]:
            for b in [-0.87, 0.87]:
                solid(*at(a, b), 0.12, 2.6, 0.12, 0, "slender")
        if i < 4:
            solid(*at(0, 0), 3.72, 1.04, 1.67)
        else:
            for j in [-1, 1]:
                obj(
                    ["apple_box", "crate_01", "vase_01", "box_wood_01"][i % 4],
                    *at(j * 0.88, 0.03),
                    1.37,
                    0.94,
                    1.05,
                    r=r,
                )
                obj(
                    ["round_cheese", "wicker_bottle", "apple_red", "vase_02"][i % 4],
                    *at(j * 0.88, 0.03),
                    0.71,
                    0.67,
                    0.71,
                    0.94,
                    r,
                    k=None,
                )
    for j, (x, z) in enumerate(
        [
            (-3.8, 4.9),
            (3.6, 4.9),
            (-6, -3.7),
            (6, -3.7),
            (-7.8, 11),
            (7.8, 11),
            (-2.4, -7.6),
            (2.4, -7.6),
            (-11, 0),
            (10, 0),
            (-6.8, -11.9),
            (6.8, -11.9),
        ]
    ):
        for i, n in enumerate(
            ["barrel_01", "vase_02", "box_wood_01", "wicker_bottle", "vase_01"]
        ):
            a = x + 0.89 * (i % 3 - 1)
            b = z + 0.87 * (i // 3)
            obj(n, a, b, 0.78, 0.95 if i == 0 else 0.79, 0.78)
            if i == 2:
                obj(
                    "apple_box" if j % 3 == 0 else "round_cheese",
                    a,
                    b,
                    0.79,
                    0.42,
                    0.69,
                    0.79,
                )
    for s in [-1, 1]:
        obj("wagon_01", s * 3.48, 10.96, 3.3, 1.57, 1.62)
        obj("banner_01a", s * 1.45, -3, 0.68, 2.05, 0.54, 2.2, k="slender")
        obj("flower_01", s * 3, 3, 1.11, 0.93, 0.79)
    for s in [-1, 1]:
        box(12.04 * s, 3.4, 0.13, 5.6, 0.13, wood, 0, "slender")
        obj("barrel_01", 1.6 * s, 6.66, 0.87, 1.15, 0.87)
        obj("apple_box", 1.6 * s, 6.66, 0.85, 0.45, 0.75, 1.15)
    obj("well_01", 0, -3, 1.68, 2.37, 1.63, 2.2)
    for i in range(17):
        x = (i - 8) * 1.48
        box(x, 3.4, 1.51, 0.04, 0.04, wood, 4 + x * x * 0.01)
        box(x, 3.4, 0.54, 0.75, 0.045, pop[i % 5], 3.26 + x * x * 0.01)
        roundel(x, 3.43, 0.23, 0.23, 0.05, white, 3.57 + x * x * 0.01)
    finish()


def street():
    outdoors(False)
    for s in (-1, 1):
        for i in range(6):
            box((i - 2.5) * 0.77, 11.3 * s, 0.47, 0.011, 2, white)
            box(12.3 * s, (i - 2.5) * 0.77, 2, 0.011, 0.47, white)
        for i in range(3):
            x = s * (6 + i % 2 * 3.77)
            z = 4.4 + i * 2.05
            obj(
                "detail-parasol-a",
                x,
                z,
                3.25,
                3.01,
                3.25,
                k=None,
                tint={
                    c: pop[(i + 2 * s) % 5]
                    for c in "20896b 339c75 5ac487 646981 777c93".split()
                },
            )
            solid(x, z, 0.13, 2.53, 0.13, 0, "slender")
            solid(x, z, 2.83, 0.38, 2.83, 2.51, "canopy")
            obj("tableRound", x, z, 1.57, 0.85, 1.53)
            for j in [-1, 1]:
                obj(
                    "chairCushion",
                    x + j * 1.21,
                    z,
                    0.55,
                    1.14,
                    0.56,
                    r=-j,
                    tint={"f9a39e": pop[i]},
                )
                obj("cup-coffee", x + j * 0.39, z, 0.36, 0.32, 0.34, 0.85, k=None)
            obj("sundae", x, z + 0.36, 0.29, 0.48, 0.32, 0.85, k=None)
            obj("hedge", s * 3.67, z, 1.11, 0.91, 1.66)
        obj("Van", 6.45 * s, -0.45, 2.51, 2.76, 4.93, r=s)
        box(6.45 * s, 0.845, 2.98, 1.07, 0.12, ink, 1.1)
        box(6.45 * s, 1.12, 3.23, 0.1, 0.63, gold, 1, "prop")
        for j in range(9):
            x = 6.45 * s + (j - 4) * 0.36
            box(x, 1.26, 0.36, 0.19, 0.92, white if j % 2 else red, 2.15)
            obj(
                ["fries", "soda", "burger-cheese"][j % 3],
                x,
                1.1,
                0.32,
                0.38,
                0.32,
                1.1,
                k=None,
            )
        obj(
            "ice-cream" if s < 0 else "burger-cheese",
            s * 6.45,
            -0.45,
            1.56,
            1.53,
            1.36,
            2.76,
            k=None,
        )
        obj("Car_B1" if s > 0 else "taxi", s * 9.68, -7.56, 1.93, 1.67, 4.12, r=1)
        obj("Bus_Stop_02", 5 * s, -11.35, 4.35, 2.63, 1.77)
        for i in range(3):
            obj(
                "Trash_Can_04",
                s * 11.56,
                -3.5 + i * 0.96,
                0.88,
                0.86,
                0.78,
                tint=pop[i],
            )
            obj("cardboardBoxClosed", s * 10.9, 1.4 + i * 0.84, 0.75, 0.75, 0.75)
        # Newsstand / fruit counter and rolled sunshade
        box(s * 9.46, -10.54, 3.16, 0.9, 1.2, wood, 0, "prop")
        for j in range(6):
            x = s * 9.46 + (j - 2.5) * 0.5
            obj(
                ["apple", "orange", "banana"][j % 3] if s > 0 else "books",
                x,
                -10.46,
                0.45,
                0.4,
                0.45,
                0.9,
                k=None,
            )
            box(x, -10.54, 0.5, 0.24, 1.49, white if j % 2 else green, 2.28)
        for u in [-1, 1]:
            box(s * 9.46 + u * 1.35, -10.91, 0.09, 2.4, 0.09, wood)
        obj("cardboardBoxOpen", s * 10.9, 1.4, 0.91, 0.72, 0.74, 0.75)
        for a in [s * 3.6, s * 9.8]:
            roundel(a, 10.94, 0.38, 0.86, 0.38, red, 0, "prop", "drum")
            roundel(a, 10.94, 0.48, 0.32, 0.48, red, 0.72)
            box(a, 10.94, 0.69, 0.21, 0.23, gold, 0.53)
        for i in range(3):
            x = s * (3.77 + i * 1.29)
            z = -5.62
            c = [red, blue, gold][i]
            box(x, z, 1.19, 2.19, 0.96, c, 0, "prop")
            box(x, z + 0.49, 1.04, 1.02, 0.06, "ccfaff", 1.04)
            for j in range(3):
                box(x, z + 0.54, 1.04, 0.06, 0.14, white, 1.04 + j * 0.33)
                for l in range(5):
                    roundel(
                        x + (l - 2) * 0.195,
                        z + 0.55,
                        0.15,
                        0.226,
                        0.15,
                        pop[(l + j) % 5],
                        1.08 + j * 0.33,
                        None,
                        "drum",
                    )
            box(x, z + 0.51, 0.76, 0.21, 0.06, ink, 0.23)
            box(x + 0.32, z + 0.52, 0.28, 0.25, 0.065, ink, 0.63)
            box(x + 0.32, z + 0.56, 0.14, 0.09, 0.03, green, 0.71)
        x = s * 3.32
        box(x, 1.9, 0.84, 1.14, 0.17, wood, 0, "prop")
        box(x, 2, 0.75, 0.92, 0.04, ink, 0.15)
        for i in range(4):
            box(x, 2.03, 0.57 - i * 0.061, 0.052, 0.035, white, 0.31 + 0.17 * i)
    for s in [-1, 1]:
        roundel(7.4 * s, 11.15, 0.67, 1.39, 0.67, red, 0, "prop", "drum")
        box(7.4 * s, 10.81, 0.38, 0.1, 0.045, ink, 0.98)
        box(7.4 * s, 10.805, 0.34, 0.24, 0.045, white, 0.57)
    obj("Fountain_03", 0, 4.51, 3.44, 2.47, 3.44, k=None)
    solid(0, 4.51, 3.04, 0.71, 3.04)
    solid(0, 4.51, 1.28, 1.74, 1.28, 0.71)
    for s in [-1, 1]:
        obj("Bush_07", 1.74 * s, 4.54, 0.94, 0.82, 1.77)
        obj("bench", s * 4, -8.28, 2.23, 0.96, 0.65)
        obj("pottedPlant", s * 1.47, -3, 0.87, 1.46, 0.86, 2.2)
    finish()


if __name__ == "__main__":
    house()
    market()
    street()
    (out / "plans.js").write_text(
        '(typeof module==="object"?module.exports:window.SG).layouts='
        + json.dumps(plans, separators=(",", ":"))
        + ";\n"
    )
