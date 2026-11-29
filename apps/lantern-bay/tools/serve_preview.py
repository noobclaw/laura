"""Serve the explicitly built Web export on loopback only."""
import argparse
import functools
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--port',type=int,default=8766);args=parser.parse_args()
    directory=Path(__file__).resolve().parents[1]/'build/web'
    if not (directory/'index.html').is_file(): raise SystemExit('Export Web to build/web first.')
    handler=functools.partial(SimpleHTTPRequestHandler,directory=str(directory))
    print(f'Local preview http://127.0.0.1:{args.port}/',flush=True)
    ThreadingHTTPServer(('127.0.0.1',args.port),handler).serve_forever()
