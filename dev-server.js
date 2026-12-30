// ZEC Hub vault - local dev server (on Vercel, the /api functions are used).
// Run: APP_PASSWORD=yourpassword DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/... node server.js
// The request handler is also exported: if a platform imports this file as a
// serverless function instead of running it, it gets a valid (req, res) handler
// instead of a listen() side effect (which caused FUNCTION_INVOCATION_FAILED).
const http = require('http');
const fs = require('fs');
const path = require('path');
const core = require('./lib/core');

const ROOT = __dirname;
const MIME = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8' };
const FILES = { '/': 'index.html', '/index.html': 'index.html', '/style.css': 'style.css', '/app.js': 'app.js' };

function requestHandler(req, res) {
	const pathname = new URL(req.url || '/', 'http://localhost').pathname;
	if (pathname.startsWith('/api/')) return core.handleApi(req, res);
	const file = FILES[pathname];
	if (!file) { res.writeHead(404); return res.end('Not found'); }
	fs.readFile(path.join(ROOT, file), (err, data) => {
		if (err) { res.writeHead(404); return res.end('Not found'); }
		res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'text/plain' });
		res.end(data);
	});
}

if (require.main === module) {
	const port = process.env.PORT || 8080;
	http.createServer(requestHandler).listen(port, '0.0.0.0', () => {
		console.log('[ZEC Hub] running on http://0.0.0.0:' + port);
		console.log('[ZEC Hub] storage:', process.env.GITHUB_TOKEN && process.env.GITHUB_REPO ? 'github (' + process.env.GITHUB_REPO + ')' : 'local data/scripts.json');
		if (!process.env.DISCORD_WEBHOOK_URL && process.env.DEV_SHOW_CODE === '1') {
			console.log('[ZEC Hub] DEV mode: login codes are returned by the API (local only!)');
		}
	});
}

module.exports = requestHandler;
