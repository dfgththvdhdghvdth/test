#!/usr/bin/env python3
"""Site ONYX + API d'obfuscation (bibliothèque standard uniquement).

Lance depuis la racine du repo :  python3 website/server.py
API :
  GET  /api/health      -> {ok, presets}
  POST /api/obfuscate   -> {source, preset, seed?, loader_url?}
                           {output, stats} ou {error}
"""
import json
import os
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, ROOT)

import vm_obfuscator as vo  # noqa: E402

MAX_SOURCE = 512 * 1024


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        kwargs.setdefault('directory', HERE)
        super().__init__(*args, **kwargs)

    def log_message(self, fmt, *args):  # silencieux
        pass

    def _send_json(self, obj, code=200):
        body = json.dumps(obj).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == '/api/health':
            self._send_json({'ok': True, 'presets': list(vo.PRESETS)})
            return
        super().do_GET()

    def do_POST(self):
        if self.path != '/api/obfuscate':
            self._send_json({'error': 'not found'}, 404)
            return
        try:
            length = int(self.headers.get('Content-Length', 0))
            raw = self.rfile.read(length) if length > 0 else b'{}'
            data = json.loads(raw or b'{}')
            src = data.get('source', '')
            preset = data.get('preset', 'executor')
            loader_url = (data.get('loader_url') or '').strip()
            if len(src.encode('utf-8', 'ignore')) > MAX_SOURCE:
                self._send_json({'error': 'Script trop volumineux (max 512 Ko).'}, 400)
                return
            if preset not in vo.PRESETS:
                self._send_json({'error': f'Preset inconnu : {preset}'}, 400)
                return
            seed = data.get('seed')
            if seed is not None and seed != '':
                seed = int(seed)
            else:
                seed = None
            out, stats = vo.protect(src, preset=preset, seed=seed)
            stats['input_bytes'] = len(src.encode('utf-8', 'ignore'))
            if loader_url:
                out = vo.loader_snippet(loader_url)
            self._send_json({'output': out, 'stats': stats})
        except ValueError as e:
            self._send_json({'error': f'Entrée invalide : {e}'}, 400)
        except Exception as e:  # erreurs de parsing / compilation Lua
            self._send_json({'error': f'{type(e).__name__} : {e}'}, 400)


if __name__ == '__main__':
    port = int(os.environ.get('PORT', '8080'))
    server = ThreadingHTTPServer(('0.0.0.0', port), Handler)
    print(f'ONYX site sur http://0.0.0.0:{port}', flush=True)
    server.serve_forever()
