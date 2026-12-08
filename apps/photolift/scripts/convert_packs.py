# Builds PixelLift's downloadable model packs as Core ML ML Programs:
#
#   faces  — GFPGAN v1.4 (TencentARC/GFPGAN, Apache-2.0): blind face restoration
#            on a 512x512 face aligned to the FFHQ template.
#            input  "face":     float32 [1,3,512,512] RGB in [-1, 1]
#            output "restored": float32 [1,3,512,512] RGB in [-1, 1]
#   color  — DDColor tiny (piddnad/DDColor, Apache-2.0): colorization.
#            input  "gray": float32 [1,3,512,512] RGB in [0,1] (the image's
#                           luminance rendered as gray RGB)
#            output "ab":   float32 [1,2,512,512] Lab chroma
#
# Both are converted in float32: GFPGAN's StyleGAN prior is known to collapse
# in fp16, and DDColor overflows fp16 in its attention.
#
# StyleGAN2's modulated convolution builds its kernel from the style vector at
# run time (a weight tensor that depends on the input), which Core ML's conv
# cannot take. With batch size 1 it is rewritten exactly as
#     conv(x * s, W) * demod,  demod_o = rsqrt(sum_i s_i^2 * |W_o,i|^2 + eps)
# so every conv weight is a constant.
import math, os, sys
import numpy as np
import torch, torch.nn as nn, torch.nn.functional as F
import coremltools as ct

OUT = sys.argv[1] if len(sys.argv) > 1 else "packs"
WHICH = (sys.argv[2] if len(sys.argv) > 2 else "faces,color").split(",")
# QUANT=int8: weight-only 8-bit (per-channel symmetric) storage, computed in
# float32 — a quarter of the download; the check below shows what it costs.
QUANT = os.environ.get("QUANT", "none")
os.makedirs(OUT, exist_ok=True)


def report(name, ref, mlmodel, feed, out_name):
    try:
        pred = mlmodel.predict(feed)[out_name]
        err = np.abs(pred - ref)
        psnr = 10 * math.log10(4.0 / max(float((err ** 2).mean()), 1e-12))
        print(f"{name}: max abs {err.max():.5f} mean abs {err.mean():.6f} psnr(range 2) {psnr:.2f} dB")
    except Exception as e:  # prediction needs macOS
        print(f"{name}: prediction check skipped ({e})")


def finish(ml, name, path, checks):
    """checks: [(label, ref, feed, out_name)]. Saves the model, quantised if asked."""
    for label, ref, feed, out_name in checks:
        report(f"{name} fp32 {label}", ref, ml, feed, out_name)
    if QUANT == "int8":
        from coremltools.optimize.coreml import OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights
        cfg = OptimizationConfig(global_config=OpLinearQuantizerConfig(mode="linear_symmetric", weight_threshold=2048))
        ml = linear_quantize_weights(ml, config=cfg)
        for label, ref, feed, out_name in checks:
            report(f"{name} int8 {label}", ref, ml, feed, out_name)
    ml.save(path)


def real_image(paths, size, gray=False):
    """A real photo for the accuracy check (random noise says little about faces)."""
    import glob
    from PIL import Image
    for pat in paths:
        for f in sorted(glob.glob(pat)):
            im = Image.open(f).convert("RGB").resize((size, size), Image.BICUBIC)
            a = np.asarray(im, dtype=np.float32) / 255.0
            if gray:
                a = np.repeat(a.mean(axis=2, keepdims=True), 3, axis=2)
            print("check image", f)
            return np.ascontiguousarray(a.transpose(2, 0, 1)[None])
    return None


# ---------------------------------------------------------------------- faces
if "faces" in WHICH:
    # The two architecture files are vendored by the workflow into
    # gfpgan_archs/ (the pip package drags in basicsr/facexlib it does not need).
    from gfpgan_archs.gfpganv1_clean_arch import GFPGANv1Clean
    import gfpgan_archs.stylegan2_clean_arch as sg

    def modulated_forward(self, x, style):
        b, c, h, w = x.shape
        s = self.modulation(style).view(1, c, 1, 1)
        if self.sample_mode == "upsample":
            x = F.interpolate(x, scale_factor=2, mode="bilinear", align_corners=False)
        elif self.sample_mode == "downsample":
            x = F.interpolate(x, scale_factor=0.5, mode="bilinear", align_corners=False)
        wgt = self.weight[0]  # (out, in, k, k)
        out = F.conv2d(x * s, wgt, padding=self.padding)
        if self.demodulate:
            w2 = wgt.pow(2).sum([2, 3])  # (out, in)
            demod = torch.rsqrt(torch.matmul(w2, s.view(c, 1).pow(2)) + self.eps)  # (out, 1)
            out = out * demod.view(1, -1, 1, 1)
        return out

    sg.ModulatedConv2d.forward = modulated_forward

    net = GFPGANv1Clean(out_size=512, num_style_feat=512, channel_multiplier=2, decoder_load_path=None,
                        fix_decoder=False, num_mlp=8, input_is_latent=True, different_w=True,
                        narrow=1, sft_half=True)
    sd = torch.load("GFPGANv1.4.pth", map_location="cpu", weights_only=False)
    net.load_state_dict(sd["params_ema"] if "params_ema" in sd else sd, strict=True)
    net.eval()

    class Faces(nn.Module):
        def __init__(self, g):
            super().__init__()
            self.g = g

        def forward(self, face):
            out = self.g(face, return_rgb=False, randomize_noise=False)[0]
            return torch.clamp(out, -1.0, 1.0)

    wrap = Faces(net).eval()
    rng = np.random.default_rng(3)
    probe = torch.from_numpy(rng.uniform(-1, 1, (1, 3, 512, 512)).astype(np.float32))
    with torch.no_grad():
        traced = torch.jit.trace(wrap, probe)
        ref = wrap(probe).numpy()
    ml = ct.convert(traced,
                    inputs=[ct.TensorType(name="face", shape=(1, 3, 512, 512), dtype=np.float32)],
                    outputs=[ct.TensorType(name="restored", dtype=np.float32)],
                    convert_to="mlprogram", minimum_deployment_target=ct.target.iOS15,
                    compute_precision=ct.precision.FLOAT32)
    ml.short_description = "GFPGAN v1.4 face restoration, 512px aligned faces (Apache-2.0, TencentARC/GFPGAN)"
    checks = [("noise", ref, {"face": probe.numpy()}, "restored")]
    img = real_image(["faces_check/*.png", "faces_check/*.jpg"], 512)
    if img is not None:
        x = (img * 2 - 1).astype(np.float32)
        with torch.no_grad():
            checks.append(("photo", wrap(torch.from_numpy(x)).numpy(), {"face": x}, "restored"))
    finish(ml, "faces", os.path.join(OUT, "faces-gfpgan-v14.mlpackage"), checks)

# ---------------------------------------------------------------------- color
if "color" in WHICH:
    # nn.MultiheadAttention traces an int() over a one-element shape tensor;
    # coremltools' cast only accepts 0-d constants, so unwrap those first.
    from coremltools.converters.mil import Builder as mb
    from coremltools.converters.mil.frontend.torch import ops as _ops
    _orig_cast = _ops._cast

    def _cast(context, node, dtype, dtype_name):
        x = _ops._get_inputs(context, node, expected=1)[0]
        if x.val is not None and np.ndim(x.val) > 0 and np.size(x.val) == 1:
            context.add(mb.const(val=dtype(np.asarray(x.val).reshape(()).item()), name=node.name))
            return
        return _orig_cast(context, node, dtype, dtype_name)

    _ops._cast = _cast

    sys.path.insert(0, os.path.abspath("DDColor"))
    from basicsr.archs.ddcolor_arch import DDColor

    net = DDColor(encoder_name="convnext-t", decoder_name="MultiScaleColorDecoder", input_size=[512, 512],
                  num_output_channels=2, last_norm="Spectral", do_normalize=False, num_queries=100,
                  num_scales=3, dec_layers=9)
    sd = torch.load("ddcolor_paper_tiny.pth", map_location="cpu", weights_only=False)
    sd = sd.get("params", sd) if isinstance(sd, dict) else sd
    missing, unexpected = net.load_state_dict(sd, strict=False)
    print("ddcolor missing", len(missing), missing[:5], "unexpected", len(unexpected), unexpected[:5])
    assert not missing, "DDColor weights do not match the architecture"
    net.eval()

    class Color(nn.Module):
        def __init__(self, m):
            super().__init__()
            self.m = m

        def forward(self, gray):
            return self.m(gray)

    wrap = Color(net).eval()
    rng = np.random.default_rng(5)
    g = rng.random((1, 1, 512, 512)).astype(np.float32)
    probe = torch.from_numpy(np.repeat(g, 3, axis=1))
    with torch.no_grad():
        traced = torch.jit.trace(wrap, probe)
        ref = wrap(probe).numpy()
    ml = ct.convert(traced,
                    inputs=[ct.TensorType(name="gray", shape=(1, 3, 512, 512), dtype=np.float32)],
                    outputs=[ct.TensorType(name="ab", dtype=np.float32)],
                    convert_to="mlprogram", minimum_deployment_target=ct.target.iOS15,
                    compute_precision=ct.precision.FLOAT32)
    ml.short_description = "DDColor tiny colorization, 512px (Apache-2.0, piddnad/DDColor)"
    checks = [("noise", ref, {"gray": probe.numpy()}, "ab")]
    img = real_image(["DDColor/assets/test_images/*.jpg", "DDColor/assets/test_images/*.png",
                      "DDColor/assets/*.jpg", "DDColor/assets/*.png"], 512, gray=True)
    if img is not None:
        x = img.astype(np.float32)
        with torch.no_grad():
            checks.append(("photo", wrap(torch.from_numpy(x)).numpy(), {"gray": x}, "ab"))
    finish(ml, "color", os.path.join(OUT, "color-ddcolor-tiny.mlpackage"), checks)

print("done")
