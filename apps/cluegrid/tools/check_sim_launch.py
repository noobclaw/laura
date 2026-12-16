"""Pick an available iPhone or check both the launch screenshot and its content area."""
import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import re
import subprocess

from PIL import Image, ImageChops, ImageStat


def choose_iphone(devices):
    candidates = []
    for runtime, phones in devices.items():
        match = re.search(r"\.iOS-(\d+(?:-\d+)*)$", runtime)
        if not match:
            continue
        version = tuple(map(int, match[1].split("-")))
        if version[0] < 16:  # ClueGrid's deployment target
            continue
        for phone in phones:
            if (phone.get("isAvailable") is not True or not phone.get("udid")
                    or not phone.get("name", "").startswith("iPhone")
                    or phone.get("state") not in ("Booted", "Shutdown")):
                continue
            candidates.append((version, phone["state"] == "Booted", phone["udid"]))
    if not candidates:
        raise ValueError("No available iPhone simulator with iOS 16 or later")
    return max(candidates)[2]


def simulator_udid():
    devices = subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "--json"], text=True
    )
    return choose_iphone(json.loads(devices)["devices"])


@dataclass(frozen=True)
class Metrics:
    near_white: float
    stddev: float
    colors: int

    @property
    def passes(self):
        return self.near_white < .80 and self.stddev > 14 and self.colors > 64

    def __str__(self):
        colors = str(self.colors) if self.colors <= 65536 else ">65536"
        return f"near-white={self.near_white:.3%}, RGB stddev={self.stddev:.3f}, colors={colors}"


def measure(rgb):
    # The minimum channel must be >= 250. Parchment (246,239,226) is paper.
    r, g, b = rgb.split()
    minimum = ImageChops.darker(ImageChops.darker(r, g), b)
    white = sum(minimum.histogram()[250:]) / (rgb.width * rgb.height)
    # Center each channel independently so every solid color has zero contrast.
    deviation = math.sqrt(sum(ImageStat.Stat(rgb).var) / 3)
    palette = rgb.getcolors(maxcolors=65536)
    return Metrics(white, deviation, len(palette) if palette is not None else 65537)


def validate(path):
    with Image.open(path) as image:
        if image.format != "PNG" or min(image.size) < 4:
            raise ValueError("Expected a PNG screenshot")
        rgba = image.convert("RGBA")
        rgb = Image.new("RGB", image.size, "white")
        rgb.paste(rgba, mask=rgba.getchannel("A"))
    # Exclude the status bar, home indicator, and screen edges from the second check.
    x, y = rgb.width // 10, rgb.height * 15 // 100
    center = rgb.crop((x, y, rgb.width - x, rgb.height - y))
    scores = {"full": measure(rgb), "center": measure(center)}
    failures = [f"{name}: {score}" for name, score in scores.items() if not score.passes]
    if failures:
        raise ValueError("Blank or insufficiently varied launch frame: " + "; ".join(failures))
    return scores


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--udid", action="store_true", help="Print the selected simulator UDID")
    parser.add_argument("png", nargs="?", type=Path)
    args = parser.parse_args()
    if args.udid == bool(args.png):
        parser.error("Specify either --udid or a screenshot path")
    try:
        if args.udid:
            print(simulator_udid())
        else:
            for name, score in validate(args.png).items():
                print(f"PASS {name}: {score}")
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
