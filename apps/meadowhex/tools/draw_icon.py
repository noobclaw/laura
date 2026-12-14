"""Render our Canvas art into an opaque universal iOS icon."""
from pathlib import Path
import base64
from PIL import Image
from threading import Thread
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from functools import partial
from playwright.sync_api import sync_playwright

root=Path(__file__).resolve().parents[1]
server=ThreadingHTTPServer(('127.0.0.1',0),partial(SimpleHTTPRequestHandler,directory=str(root)))
Thread(target=server.serve_forever,daemon=True).start()
with sync_playwright() as pw:
    chrome=Path(r'C:\Program Files\Google\Chrome\Application\chrome.exe')
    browser=pw.chromium.launch(**({'executable_path':str(chrome)} if chrome.exists() else {}))
    p=browser.new_page()
    p.goto('http://127.0.0.1:'+str(server.server_port)+'/tools/')
    png=p.evaluate("""async()=>{
        const {brush}=await import('/src/render/craft.js')
        const cv=document.createElement('canvas')
        cv.width=cv.height=1024
        const c=cv.getContext('2d',{alpha:false})
        c.scale(8,8)
        const {grad,box,tree,oval,path,house,flowers,fence,steam}=brush(c)
        box(0,0,128,128,grad(0,0,40,120,'#abddd6','#fff6bf','#f1b657'))
        oval(32,26,15,15,'#fff7cd')
        path([7,54,64,22,121,54,121,88,64,120,7,88],'#8e532c',2)
        path([7,45,64,14,121,45,121,79,64,110,7,79],grad(18,27,76,99,'#faf07e','#99bd48','#589133'),2)
        tree(28,66,1.05);tree(43,59,1.25);tree(98,68,1.45)
        house(65,82,1.11);steam(57,16,.5,1)
        flowers(40,89);flowers(58,97);fence(74,94,4,8,-4)
        const rgba=c.getImageData(0,0,1024,1024).data
        const chunks=[]
        for(let j=0;j<rgba.length;j+=8192){
          chunks.push(String.fromCharCode(...rgba.slice(j,j+8192).filter((v,i)=>i%4<3)))
        }
        return btoa(chunks.join(''))
    }""")
    target=root/'platforms/ios/Assets.xcassets/AppIcon.appiconset/MeadowHex.png'
    Image.frombytes('RGB',(1024,1024),base64.b64decode(png)).save(target)
    browser.close()
server.shutdown()
