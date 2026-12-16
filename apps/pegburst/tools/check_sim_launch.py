"""Select an iPhone and validate the pixels captured by simctl."""
import json
import math
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat


def iphone(devices):
    candidates=[]
    for runtime,items in devices.items():
        if '.iOS-' not in runtime:
            continue
        version=tuple(map(int,runtime.split('.iOS-')[-1].split('-')))
        for device in items:
            if not device.get('isAvailable') or not device['name'].startswith('iPhone'):
                continue
            if device['state'] in ('Shutdown','Booted'):
                candidates.append((version,device['state']=='Booted',device['udid'],device['state']))
    if not candidates:
        raise ValueError('No available iPhone Simulator. Check the installed iOS runtime.')
    return max(candidates)[2:]


def pixels(rgb):
    # A flat, saturated color has zero spatial variation in every channel.
    r,g,b=rgb.split()
    minimum=ImageChops.darker(ImageChops.darker(r,g),b)
    white=sum(minimum.histogram()[240:])/(rgb.width*rgb.height)
    deviation=math.sqrt(sum(s*s for s in ImageStat.Stat(rgb).stddev)/3)
    colors=rgb.getcolors(maxcolors=64)
    return white,deviation,colors is None


def verify_screenshot(path):
    with Image.open(path) as image:
        if image.format!='PNG' or image.height<=image.width:
            raise ValueError('Expected a portrait simulator PNG')
        full=image.convert('RGB')
    # Exclude system bars and screen corners in a second pass. Otherwise a
    # dark, empty WebView plus the status bar can masquerade as rendered art.
    w,h=full.size
    content=full.crop((w//10,h//8,w-w//10,h-h//8))
    for name,area in [('screen',full),('content',content)]:
        white,dev,many=pixels(area)
        detail=f'{name} near-white={white:.2%}, RGB stddev={dev:.2f}, >64 colors={many}'
        print(detail,flush=True)
        if white>=0.80 or dev<=18 or not many:
            raise ValueError('Blank or flat PegBurst launch screenshot. '+detail)


if __name__=='__main__':
    if sys.argv[1:]==['--device']:
        print(*iphone(json.load(sys.stdin)['devices']))
    else:
        verify_screenshot(Path(sys.argv[1]))
