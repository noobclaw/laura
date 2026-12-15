"""Export the supplied, full-bleed studio artwork. Never synthesize replacement art."""
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT.parents[1]/'spec/studio-icon-source.jpg'
RES = ROOT/'platforms/android/app/src/main/res'
IOS = ROOT/'platforms/ios/Assets.xcassets/AppIcon.appiconset/MeadowHex.png'
SIZES = {'mdpi':48, 'hdpi':72, 'xhdpi':96, 'xxhdpi':144, 'xxxhdpi':192}


def main():
    with Image.open(SOURCE) as original:
        rgb = ImageOps.exif_transpose(original).convert('RGB')
    if rgb.width != rgb.height:
        raise ValueError('Expected square full-bleed studio artwork')
    outputs = {IOS:1024, ROOT/'store/icon-1024.png':1024, ROOT/'store/icon-512.png':512}
    outputs.update({RES/f'mipmap-{density}/ic_launcher.png':size for density,size in SIZES.items()})
    for path, size in outputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        image = rgb.resize((size,size), Image.Resampling.LANCZOS)
        image.info.clear()
        image.save(path, 'PNG', optimize=True)
        with Image.open(path) as check:
            assert check.mode == 'RGB' and check.size == (size,size)
            assert check.tobytes() == image.tobytes()
        print(size, 'RGB', path.relative_to(ROOT))


if __name__ == '__main__':
    main()
