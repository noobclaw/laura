"""Derive all launcher assets from the approved JPEG. Never synthesize a substitute."""
from pathlib import Path
from hashlib import sha256
import struct
from check_l10n import ROOT

SOURCE=ROOT.parents[1]/'spec/studio-icon-source.jpg'
ARCHIVE=ROOT/'assets/studio-icon-source.jpg'
IOS=ROOT/'platforms/ios/App/Assets.xcassets/AppIcon.appiconset/Icon.png'
ANDROID=ROOT/'platforms/android/app/src/main/res'

def verify(path,size):
    header=path.read_bytes()[:26]
    if (header[:8]!=b'\x89PNG\r\n\x1a\n' or header[12:16]!=b'IHDR' or
            struct.unpack('>IIBB',header[16:26])!=(size,size,8,2)):
        raise ValueError(f'Expected opaque RGB {size}x{size} at {path}')

def render():
    source=SOURCE if SOURCE.exists() else ARCHIVE
    digest=sha256(source.read_bytes()).hexdigest()
    marker=ROOT/'assets/icons.sha256'
    files={IOS:1024,ROOT/'src/favicon.png':64,
           ROOT/'platforms/taptap_cn/icon.png':512,ROOT/'platforms/taptap_io/icon.png':512}
    for density,size in zip(['mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi'],[48,72,96,144,192]):
        files[ANDROID/f'mipmap-{density}/ic_launcher.png']=size
    try:
        from PIL import Image, ImageOps
    except ImportError:
        # The existing non-iOS jobs use bare Python. Validate checked-in outputs.
        if not marker.exists() or marker.read_text().splitlines()[0]!=digest:
            raise RuntimeError('Install Pillow to regenerate icons for the new JPEG')
        for path,expected in zip(files,marker.read_text().splitlines()[1:],strict=True):
            if sha256(path.read_bytes()).hexdigest()!=expected:raise ValueError(path)
    else:
        with Image.open(source) as raw:
            image=ImageOps.exif_transpose(raw).convert('RGB')
            for path,size in files.items():
                path.parent.mkdir(parents=True,exist_ok=True)
                ImageOps.fit(image,(size,size),method=Image.Resampling.LANCZOS,centering=(.5,.5)).save(path)
        if source!=ARCHIVE:
            ARCHIVE.parent.mkdir(parents=True,exist_ok=True)
            ARCHIVE.write_bytes(source.read_bytes())
        marker.write_text('\n'.join([digest]+[sha256(p.read_bytes()).hexdigest() for p in files])+'\n')
    for path,size in files.items():verify(path,size)
    print(f'{len(files)} studio PNGs verified, Icon.png 1024x1024 opaque RGB')

if __name__=='__main__':render()
