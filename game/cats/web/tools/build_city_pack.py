#!/usr/bin/env python3
"""Bake the pinned Kenney GLBs. Python 3.10+, numpy, Pillow. See ATTRIBUTION.md."""
import argparse
import base64
import hashlib
import io
import json
from pathlib import Path
import subprocess
import numpy as np
from PIL import Image

WEB = Path(__file__).resolve().parents[1]
BASE = 'https://raw.githubusercontent.com/shorepine/kenney/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/'
KITS = {
    'car': 'taxi sedan sedan-sports van delivery hatchback-sports suv police',
    'city-commercial': 'building-a building-b building-d building-f building-g building-i building-m building-skyscraper-b building-skyscraper-c detail-parasol-a',
    'city-roads': 'light-curved light-square-double construction-cone construction-barrier sign-highway',
    'city-suburban': 'tree-large tree-small planter',
    'coaster': 'bench trash',
    'nature': 'plant_bushLarge tree_default tree_oak',
    'retro-urban': 'detail-light-traffic',
    'racing': 'billboard',
}


def bake(path, read):
    raw = read(path)
    assert raw[:4] == b'glTF'
    end = 20 + int.from_bytes(raw[12:16], 'little')
    doc = json.loads(raw[20:end])
    buf = raw[end+8:]

    def view(i):
        v = doc['bufferViews'][i]
        off = v.get('byteOffset', 0)
        return buf[off:off+v['byteLength']]

    def array(i, width):
        a = doc['accessors'][i]
        dtype = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]
        item = np.dtype(dtype).itemsize
        stride = doc['bufferViews'][a['bufferView']].get('byteStride', item*width)
        return np.ndarray((a['count'], width), dtype, view(a['bufferView']),
                          a.get('byteOffset', 0), (stride, item))

    textures = []
    for im in doc.get('images', []):
        data = read(path.parent / im['uri']) if 'uri' in im else view(im['bufferView'])
        textures.append(np.asarray(Image.open(io.BytesIO(data)).convert("RGBA").convert("RGB")))

    pieces = []

    def visit(i, parent):
        node = doc['nodes'][i]
        # Apply the glTF node hierarchy before normalizing model bounds.
        if 'matrix' in node:
            local = np.array(node['matrix']).reshape(4, 4).T
        else:
            x, y, z, w = node.get('rotation', [0, 0, 0, 1])
            cross = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
            local = np.eye(4)
            local[:3, :3] = (np.eye(3)+2*(w*cross+cross@cross))*node.get('scale', [1]*3)
            local[:3, 3] = node.get('translation', [0]*3)
        world = parent @ local
        assert np.linalg.det(world[:3, :3]) > 0, 'Unexpected mirrored or singular node'
        for child in node.get('children', []):
            visit(child, world)
        if 'mesh' not in node:
            return
        for p in doc['meshes'][node['mesh']]['primitives']:
            assert p.get('mode', 4) == 4
            attrs = p['attributes']
            xyz = array(attrs['POSITION'], 3) @ world[:3, :3].T + world[:3, 3]
            mat = doc['materials'][p['material']]['pbrMetallicRoughness']
            if 'baseColorTexture' in mat:
                tex = textures[doc['textures'][mat['baseColorTexture']['index']]['source']]
                uv = array(attrs['TEXCOORD_0'], 2)
                # glTF images use top-left UV origin. Read actual palette texels.
                x, y = (np.floor(uv.astype(float) * tex.shape[1::-1]).astype(int) % tex.shape[1::-1]).T
                rgb = tex[y, x]
            else:
                v = np.array(mat['baseColorFactor'][:3])
                srgb = np.where(v <= .0031308, v*12.92, 1.055*v**(1/2.4)-.055)
                rgb = np.tile(np.rint(srgb*255), (len(xyz), 1))
            pieces.append(np.c_[xyz, rgb][array(p['indices'], 1).ravel()])

    for i in doc['scenes'][doc.get('scene', 0)]['nodes']:
        visit(i, np.eye(4))
    data = np.concatenate(pieces)
    pos = data[:, :3]
    size = np.ptp(pos, axis=0)
    coords = np.rint((pos-pos.min(axis=0))/size*65535)
    palette, colors = np.unique(data[:, 3:].astype('u1'), axis=0, return_inverse=True)
    vertices, indices = np.unique(np.c_[coords, colors.ravel()], axis=0, return_inverse=True)
    assert len(vertices) < 65536 and len(palette) <= 256
    # Normalized positions + sRGB palette index + triangle indices. Rebuild flat normals in JS.
    payload = vertices[:, :3].astype('<u2').tobytes() + vertices[:, 3].astype('u1').tobytes()
    payload += indices.astype('<u2').tobytes()
    colors = [int.from_bytes(c.tobytes(), 'big') for c in palette]
    print(path.stem, size.round(3), len(indices)//3, ' '.join('%06x' % c for c in colors[:18]))
    return [size.round(6).tolist(), colors, len(vertices), base64.b64encode(payload).decode()]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('cache', type=Path)
    parser.add_argument('--download', action='store_true')
    args = parser.parse_args()
    manifest = WEB/'assets/cartoon_city/ATTRIBUTION.md'
    hashes = {}

    def read(key):
        filename = args.cache/key
        if args.download and not filename.exists():
            filename.parent.mkdir(exist_ok=True, parents=True)
            subprocess.run(['curl', '-fsSL', '--retry', '4', '--retry-all-errors',
                            BASE+key.as_posix(), '-o', str(filename)], check=True)
        data = filename.read_bytes()
        hashes[key] = hashlib.sha256(data).hexdigest()
        return data

    models = {name: bake(Path(kit)/(name+'.glb'), read)
              for kit, names in KITS.items() for name in names.split()}
    output = '/* Generated by tools/build_city_pack.py. Kenney CC0. */\nwindow.SG.CITY_PACK='
    output += json.dumps(models, separators=(',', ':')) + ';\n'
    assert len(output.encode()) <= 1800000
    lines = [f'- [{key}]({BASE}{key})  `{sha}`' for key, sha in sorted(hashes.items())]
    credit = """# City — Kenney CC0

Source art by [Kenney](https://kenney.nl/assets), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
Downloaded 2026-12-13 from the [pinned GLB mirror](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d).
This is the open asset fallback, not the ithappy Cartoon City Free product.
Commercial buildings, cars, street furniture, signs and vegetation are converted to
quantized triangle meshes with sampled vertex colors. Non-palette artwork on the
traffic signal and billboard is approximated at vertices. In-game variants use
custom colors, lit windows, signs and additional geometry.

Rebuild from web/ with Python, NumPy and Pillow using
`python3 tools/build_city_pack.py /tmp/city-source --download`.
Omit --download to rebuild offline from cache. Verify input SHA256 below.

"""
    if manifest.exists() and manifest.read_text() != credit+'\n'.join(lines)+'\n':
        raise ValueError('source manifest differs, review inputs before replacing')
    manifest.write_text(credit+'\n'.join(lines)+'\n')
    (WEB/'src/render/city_pack.js').write_text(output)
    print(len(models), 'models,', len(output), 'bytes')


if __name__ == '__main__':
    main()
