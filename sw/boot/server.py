"""Loopback-only compiler for trusted, local C sources. Serial stays in the browser."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import sys
import webbrowser
from threading import Lock
from build import ROOT, compile_image, tool_prefix, run

compiler = Lock()

ASSETS = {'/explorer.js': ('explorer.js','text/javascript'), '/link.js': ('link.js','text/javascript'), '/': ('index.html','text/html'), '/app.js': ('app.js','text/javascript'),
          '/style.css': ('style.css','text/css'), '/vm.js': ('vm.js','text/javascript')}


class Handler(BaseHTTPRequestHandler):
    def send(self, obj, mime='application/json', code=200):
        data = obj if isinstance(obj,bytes) else json.dumps(obj,ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header('Content-Type', mime+'; charset=utf-8')
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Security-Policy',
                         "default-src 'self'; img-src 'self' data:; frame-ancestors 'none'; object-src 'none'")
        self.end_headers()
        self.wfile.write(data)

    def local(self):
        return self.headers.get('Host') == self.server.host

    def do_GET(self):
        if not self.local():
            return self.send_error(403)
        if self.path in ASSETS:
            path, mime = ASSETS[self.path]
            return self.send((ROOT/'web'/path).read_bytes(), mime)
        if self.path == '/config':
            try:
                version = run([tool_prefix()+'gcc','--version'], ROOT).splitlines()[0]
                error = ''
            except Exception as exc:
                version,error = '',str(exc)
            examples = {p.stem:p.read_text(encoding='utf-8') for p in (ROOT/'examples').glob('*.c')}
            return self.send(dict(version=version,error=error,examples=examples,
                                  boot='\n'.join((ROOT/'boot.hex').read_text(encoding='ascii').splitlines()[:1024])))
        self.send_error(404)

    def do_POST(self):
        if not self.local() or self.headers.get('Origin') != 'http://'+self.server.host:
            return self.send_error(403)
        if self.path != '/compile' or self.headers.get_content_type() != 'application/json':
            return self.send_error(400)
        try:
            length=int(self.headers.get('Content-Length','0'))
            if not 0 < length <= 131072:
                return self.send_error(413)
            job=json.loads(self.rfile.read(length))
            source=job['source']
            if not isinstance(source,str) or not 0 < len(source) <= 65536:
                raise ValueError('源文件为空或超过 65536 字符')
            with compiler:
                image = compile_image(source,job['library'])
            self.send(image)
        except Exception as exc:
            self.send({'error':str(exc)},code=400)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1',8765),Handler) as server:
        server.host='127.0.0.1:8765'
        print('RV32I Studio  http://'+server.host+'   [Ctrl+C to stop]',flush=True)
        if '--no-browser' not in sys.argv:
            webbrowser.open('http://'+server.host)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
