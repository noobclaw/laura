# Convert Real-ESRGAN realesr-general-x4v3 (+ wdn variant, + the 50/50 weight
# blend used for "Light" denoise) to Core ML ML Programs for the iOS Neural
# Engine. Same network and weights as the ncnn models (scripts/convert_model.py),
# so the two engines must agree; the app checks that on the simulator.
#
# Input  "input":  float32 [1, 3, T, T], RGB in 0..1 (T = TILE)
# Output "output": float32 [1, 3, 4T, 4T], RGB in 0..1 (clamped)
#
# Weights: xinntao/Real-ESRGAN (BSD-3-Clause).
import os, sys
import numpy as np
import torch, torch.nn as nn, torch.nn.functional as F
import coremltools as ct

TILE = int(os.environ.get("TILE", "256"))
OUT = sys.argv[1] if len(sys.argv) > 1 else "coreml"


class SRVGGNetCompact(nn.Module):
    def __init__(self, num_in_ch=3, num_out_ch=3, num_feat=64, num_conv=32, upscale=4):
        super().__init__()
        self.upscale = upscale
        self.body = nn.ModuleList()
        self.body.append(nn.Conv2d(num_in_ch, num_feat, 3, 1, 1))
        self.body.append(nn.PReLU(num_parameters=num_feat))
        for _ in range(num_conv):
            self.body.append(nn.Conv2d(num_feat, num_feat, 3, 1, 1))
            self.body.append(nn.PReLU(num_parameters=num_feat))
        self.body.append(nn.Conv2d(num_feat, num_out_ch * upscale * upscale, 3, 1, 1))
        self.upsampler = nn.PixelShuffle(upscale)

    def forward(self, x):
        out = x
        for m in self.body:
            out = m(out)
        out = self.upsampler(out)
        base = F.interpolate(x, scale_factor=self.upscale, mode="nearest")
        return out + base


class Clamped(nn.Module):
    def __init__(self, net):
        super().__init__()
        self.net = net

    def forward(self, x):
        return torch.clamp(self.net(x), 0.0, 1.0)


def load_sd(p):
    d = torch.load(p, map_location="cpu", weights_only=False)
    return d["params_ema"] if "params_ema" in d else d["params"]


sd_a = load_sd("realesr-general-x4v3.pth")
sd_b = load_sd("realesr-general-wdn-x4v3.pth")
convs = [k for k in sd_a if k.startswith("body.") and k.endswith(".weight") and sd_a[k].dim() == 4]
num_conv = len(convs) - 2
print("num_conv", num_conv, "feat", sd_a["body.0.weight"].shape[0])

os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1)
probe = torch.from_numpy(rng.random((1, 3, TILE, TILE), dtype=np.float32))
jobs = [("general-x4v3-dn0", sd_a),
        ("general-x4v3-dn05", {k: (sd_a[k] * 0.5 + sd_b[k] * 0.5) for k in sd_a}),
        ("general-x4v3-dn1", sd_b)]
# Illustration mode: realesr-animevideov3 (BSD-3, same SRVGGNetCompact family,
# 16 body convs), tuned for line art, flat colour and anime frames.
if os.path.exists("realesr-animevideov3.pth"):
    jobs.append(("anime-x4v3", load_sd("realesr-animevideov3.pth")))
if os.environ.get("ONLY"):
    jobs = [j for j in jobs if j[0] in os.environ["ONLY"].split(",")]
for name, sd in jobs:
    n_conv = len([k for k in sd if k.startswith("body.") and k.endswith(".weight") and sd[k].dim() == 4]) - 2
    m = SRVGGNetCompact(num_conv=n_conv)
    m.load_state_dict(sd, strict=True)
    m.eval()
    net = Clamped(m).eval()
    with torch.no_grad():
        traced = torch.jit.trace(net, probe)
        ref = net(probe).numpy()
    mlmodel = ct.convert(
        traced,
        inputs=[ct.TensorType(name="input", shape=(1, 3, TILE, TILE), dtype=np.float32)],
        outputs=[ct.TensorType(name="output", dtype=np.float32)],
        convert_to="mlprogram",
        minimum_deployment_target=ct.target.iOS15,
        compute_precision=ct.precision.FLOAT16,
    )
    mlmodel.short_description = f"Real-ESRGAN {name} x4, {TILE}px tiles (BSD-3-Clause, xinntao/Real-ESRGAN)"
    path = os.path.join(OUT, name + ".mlpackage")
    mlmodel.save(path)
    np.save(os.path.join(OUT, name + "-probe-ref.npy"), ref[:, :, :64, :64])
    print("saved", path, "ref mean", float(ref.mean()))
print("done")
