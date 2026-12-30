#!/usr/bin/env node
/*
 * Site ONYX + API d'obfuscation (Node.js, aucune dependance).
 *
 * Lancement depuis la racine du repo :  node server.js
 * API :
 *   GET  /api/health      -> {ok, presets}
 *   POST /api/obfuscate   -> {source, preset, seed?}
 *                            {output, stats} ou {error}
 */
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { protect, PRESETS, ParseError, CompileError } = require('./obfuscator.js');

const ROOT = __dirname;
const MAX_SOURCE = 512 * 1024;

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.lua': 'text/plain; charset=utf-8',
  '.md': 'text/markdown; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.zip': 'application/zip',
};

function sendJson(res, obj, code) {
  const body = Buffer.from(JSON.stringify(obj), 'utf8');
  res.writeHead(code || 200, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': body.length,
  });
  res.end(body);
}

function serveStatic(req, res, urlPath) {
  let rel;
  try {
    rel = decodeURIComponent(urlPath);
  } catch (e) {
    sendJson(res, { error: 'not found' }, 404);
    return;
  }
  if (rel === '/' || rel === '') rel = '/index.html';
  const filePath = path.normalize(path.join(ROOT, rel));
  if (filePath !== ROOT && !filePath.startsWith(ROOT + path.sep)) {
    sendJson(res, { error: 'not found' }, 404);
    return;
  }
  fs.stat(filePath, (err, st) => {
    if (err || !st.isFile()) {
      sendJson(res, { error: 'not found' }, 404);
      return;
    }
    const type = MIME[path.extname(filePath).toLowerCase()] || 'application/octet-stream';
    res.writeHead(200, { 'Content-Type': type, 'Content-Length': st.size });
    if (req.method === 'HEAD') {
      res.end();
      return;
    }
    fs.createReadStream(filePath).pipe(res);
  });
}

const server = http.createServer((req, res) => {
  const urlPath = (req.url || '/').split('?')[0];

  if (req.method === 'GET' && urlPath === '/api/health') {
    sendJson(res, { ok: true, presets: Object.keys(PRESETS) });
    return;
  }

  if (req.method === 'POST' && urlPath === '/api/obfuscate') {
    const chunks = [];
    let total = 0;
    let aborted = false;
    req.on('data', (c) => {
      total += c.length;
      if (total > 8 * 1024 * 1024) {
        aborted = true;
        req.destroy();
      } else {
        chunks.push(c);
      }
    });
    req.on('end', () => {
      if (aborted) return;
      try {
        const raw = Buffer.concat(chunks).toString('utf8');
        const data = JSON.parse(raw || '{}');
        const src = (data.source !== undefined && data.source !== null) ? String(data.source) : '';
        const preset = (data.preset !== undefined && data.preset !== null) ? String(data.preset) : 'executor';
        if (Buffer.byteLength(src, 'utf8') > MAX_SOURCE) {
          sendJson(res, { error: 'Script trop volumineux (max 512 Ko).' }, 400);
          return;
        }
        if (!Object.prototype.hasOwnProperty.call(PRESETS, preset)) {
          sendJson(res, { error: `Preset inconnu : ${preset}` }, 400);
          return;
        }
        let seed = data.seed;
        if (seed !== undefined && seed !== null && seed !== '') seed = parseInt(seed, 10);
        else seed = undefined;
        const [out, stats] = protect(src, preset, seed);
        stats.input_bytes = Buffer.byteLength(src, 'utf8');
        sendJson(res, { output: out, stats });
      } catch (e) {
        if (e instanceof ParseError || e instanceof CompileError) {
          sendJson(res, { error: `${e.name} : ${e.message}` }, 400);
        } else {
          sendJson(res, { error: `Entrée invalide : ${e.message}` }, 400);
        }
      }
    });
    return;
  }

  if (req.method === 'GET' || req.method === 'HEAD') {
    serveStatic(req, res, urlPath);
    return;
  }

  sendJson(res, { error: 'not found' }, 404);
});

const port = parseInt(process.env.PORT || '8080', 10);
server.listen(port, '0.0.0.0', () => {
  console.log(`ONYX site sur http://0.0.0.0:${port}`);
});
