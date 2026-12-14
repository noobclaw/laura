"""Render the icon from the game's own primitives on an opaque browser surface."""
from pathlib import Path
import sys

APP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(APP / 'tests'))
from browser import session

if __name__ == '__main__':
    with session() as (browser, url):
        p = browser.new_page(viewport={'width':1024,'height':1024})
        p.goto(url)
        p.evaluate("""async()=>{
            const {surface,walnut,gem,bevel}=await import('./src/render/craft.js')
            const g=surface(256,256,4)
            g.drawImage(walnut(256,256),0,0,256,256)
            bevel(g,new Path2D('M42 0 Q42 42 0 50 M214 0 Q214 42 256 50 M0 206 Q42 214 42 256 M214 256 Q214 214 256 206'),0,256,12)
            gem(g,128,128,90,1,'crit',true)
            document.body.style.cssText='margin:0;overflow:hidden;background:#30190e'
            document.body.replaceChildren(g.canvas)
        }""")
        p.screenshot(path=APP/'platforms/ios/App/Assets.xcassets/AppIcon.appiconset/Icon.png')
