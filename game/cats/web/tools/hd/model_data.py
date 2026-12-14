import numpy as np, json
from pathlib import Path

models = {}
with open("models.bin", "rb") as f:
    for l in open("models.log"):
        o = json.loads(l)
        v = np.fromfile(f, "<f4", o["count"] * 11).reshape(-1, 11)
        idx = np.fromfile(f, "<i4", o["indices"])
        if len(idx):
            models.setdefault(o["name"].replace("rpgpp_lt_", ""), []).append(
                (o, v, idx)
            )
