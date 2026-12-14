from contextlib import contextmanager
from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from threading import Thread
from playwright.sync_api import sync_playwright

APP=Path(__file__).resolve().parents[1]
CHROME=Path(r'C:\Program Files\Google\Chrome\Application\chrome.exe')
class Quiet(SimpleHTTPRequestHandler):
    def log_message(self,*args): pass

@contextmanager
def session():
    server=ThreadingHTTPServer(('127.0.0.1',0),partial(Quiet,directory=str(APP)))
    Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(CHROME) if CHROME.exists() else None)
            yield browser,f'http://127.0.0.1:{server.server_port}/'
            browser.close()
    finally:
        server.shutdown()
        server.server_close()

if __name__=='__main__':
    with session() as (browser,url):
        p=browser.new_page()
        p.goto(url)
        print(p.evaluate("async()=> (await import('./src/core/bot.js')).runTableBotSuite(32)"))
