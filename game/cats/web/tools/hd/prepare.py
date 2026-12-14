# Use a new temp directory, never import third-party editor scripts.
from pathlib import Path
import json, os, sys, shutil, subprocess, tarfile, tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_city_pack import bake, BASE
import concurrent.futures

here = Path(__file__).resolve().parent
root = Path(tempfile.mkdtemp(prefix="cats-hd-", dir="/tmp"))
print("Working directory", root, flush=True)
project = root / "project"

kits = {
    "furniture": "bathroomCabinet bathroomMirror bathroomSink bathtub bear bedSingle bench benchCushion bookcaseOpen bookcaseOpenLow books cabinetTelevision cardboardBoxClosed cardboardBoxOpen chairCushion chairDesk chairRounded coatRackStanding computerKeyboard computerMouse computerScreen desk dryer kitchenBlender kitchenCabinet kitchenCabinetDrawer kitchenCabinetUpper kitchenCoffeeMachine kitchenFridgeLarge kitchenMicrowave kitchenSink kitchenStove lampRoundFloor lampRoundTable lampWall loungeChair loungeSofa loungeSofaCorner loungeSofaLong pillow pillowBlue plantSmall1 plantSmall2 pottedPlant radio rugRectangle rugRound shower sideTable speaker stoolBar table tableCoffee tableRound televisionModern toaster toilet trashcan washer",
    "food": "apple banana bottle-ketchup bottle-musterd burger-cheese cake-birthday can cup-coffee donut-sprinkles fries frying-pan ice-cream orange plate pot-stew soda soda-can sundae",
    "city-commercial": "detail-parasol-a",
    "fantasy-town": "fountain-round-detail tree-high-round hedge",
    "retro-urban": "truck-green detail-awning-wide",
    "car": "taxi sedan van",
}


def get(p):
    f = root / p
    if not f.exists():
        f.parent.mkdir(exist_ok=True)
        subprocess.run(
            [
                "curl",
                "-fsSL",
                "--max-time",
                "24",
                "--retry",
                "3",
                "--retry-all-errors",
                BASE + str(p),
                "-o",
                str(f),
            ],
            check=True,
        )
    return f.read_bytes()


paths = [Path(k) / (n + ".glb") for k, v in kits.items() for n in v.split()]
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    list(pool.map(get, paths))
(root / "ken.json").write_text(json.dumps({p.stem: bake(p, get) for p in paths}))


def unpack():
    for prefix in (
        "Cartoon City FREE",
        "Low-Poly Medieval Market",
        "RPG Poly Pack",
        "Toony Tiny City Demo",
    ):
        (pkg,) = Path.home().glob(
            "Library/Unity/Asset Store-5.x/*/*/" + prefix + "*.unitypackage"
        )
        with tarfile.open(pkg, "r:gz") as tf:
            blobs = {}
            for m in tf:
                if not m.isfile() or "/" not in m.name:
                    continue
                key, kind = m.name.split("/")[-2:]
                if kind in ("asset", "asset.meta"):
                    blobs[key, kind] = tf.extractfile(m).read()
                if kind != "pathname":
                    continue
                path = Path(tf.extractfile(m).read().decode().splitlines()[0])
                if path.parts[0] != "Assets":
                    continue
                if ".." in path.parts:
                    raise ValueError(path)
                if path.suffix.lower() not in (
                    ".fbx",
                    ".mat",
                    ".prefab",
                    ".unity",
                    ".png",
                    ".tga",
                    ".tif",
                    ".jpg",
                    ".asset",
                ):
                    continue
                target = project / path
                target.parent.mkdir(parents=True, exist_ok=True)
                for k, suffix in [("asset", ""), ("asset.meta", ".meta")]:
                    Path(str(target) + suffix).write_bytes(blobs[key, k])


unpack()
for name in ["Assets/Editor", "Packages", "ProjectSettings"]:
    (project / name).mkdir(exist_ok=True, parents=True)
(project / "Packages/manifest.json").write_text(
    '{"dependencies":{"com.unity.modules.physics":"1.0.0"}}'
)
(project / "ProjectSettings/ProjectVersion.txt").write_text(
    "m_EditorVersion: 2022.3.62f3c1\n"
)
shutil.copy(here / "Bake.cs", project / "Assets/Editor/Bake.cs")
unity = os.getenv(
    "UNITY",
    "/Applications/Unity/Hub/Editor/2022.3.62f3c1/Unity.app/Contents/MacOS/Unity",
)
subprocess.run(
    [
        unity,
        "-batchmode",
        "-nographics",
        "-projectPath",
        str(project),
        "-executeMethod",
        "Bake.Run",
        "-quit",
        "-logFile",
        str(root / "unity.log"),
    ],
    cwd=root,
    check=True,
)
subprocess.run([sys.executable, "-B", str(here / "build.py")], cwd=root, check=True)
