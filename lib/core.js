// ZEC Hub vault - shared backend (local server.js + Vercel functions in /api)
// Auth: APP_PASSWORD (Vercel secret) + one-time code sent to a Discord webhook.
// The code is derived from the password + 5-minute window (stateless, works
// across serverless instances). Storage: GitHub file if configured, else local
// JSON file. There is intentionally NO delete route anywhere.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const os = require('os');

const PASSWORD = (process.env.APP_PASSWORD || '').trim();
const WEBHOOK = (process.env.DISCORD_WEBHOOK_URL || '').trim().replace(/\/+$/, '');
const DEV_SHOW_CODE = process.env.DEV_SHOW_CODE === '1';
const GH_TOKEN = process.env.GITHUB_TOKEN || '';
const GH_REPO = process.env.GITHUB_REPO || '';
const GH_BRANCH = process.env.GITHUB_BRANCH || 'main';
const GH_PATH = process.env.SCRIPTS_PATH || 'zec-scripts.json';
const USE_GITHUB = Boolean(GH_TOKEN && GH_REPO);
const MAX_BODY = 2 * 1024 * 1024;
const attempts = new Map();

function sendJson(res, status, obj, extraHeaders) {
	const body = JSON.stringify(obj);
	res.writeHead(status, Object.assign({ 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' }, extraHeaders || {}));
	res.end(body);
}
function readBody(req) {
	return new Promise((resolve, reject) => {
		// Vercel @vercel/node may pre-parse JSON into req.body and end the stream
		// before our handler runs: use it directly instead of waiting for 'end'.
		if (req.body !== undefined && req.body !== null) {
			if (typeof req.body === 'string') {
				if (!req.body) return resolve({});
				try { return resolve(JSON.parse(req.body)); } catch { return reject(new Error('Invalid JSON')); }
			}
			return resolve(req.body);
		}
		if (req.method === 'GET' || req.method === 'HEAD') return resolve({});
		let size = 0; const chunks = []; let done = false;
		const finish = () => {
			if (done) return; done = true;
			const raw = Buffer.concat(chunks).toString('utf8');
			if (!raw) return resolve({});
			try { resolve(JSON.parse(raw)); } catch { reject(new Error('Invalid JSON')); }
		};
		req.on('data', (c) => { size += c.length; if (size > MAX_BODY) { done = true; reject(new Error('Body too large')); req.destroy(); } else chunks.push(c); });
		req.on('end', finish);
		req.on('error', (e) => { if (!done) { done = true; reject(e); } });
		if (req.readableEnded) finish();
		setTimeout(finish, 3000).unref?.();
	});
}
function safeEqual(a, b) {
	const ba = Buffer.from(String(a)); const bb = Buffer.from(String(b));
	if (ba.length !== bb.length) return false;
	return crypto.timingSafeEqual(ba, bb);
}
// The login code is derived from the Discord webhook (a server-side secret
// shared across deployments) when one is configured, so a code issued by
// Production is also accepted by Preview/Development even if each scope has
// a different APP_PASSWORD. Without a webhook (local dev), fall back to the
// password. Old password-derived codes stay valid (see validCode).
const CODE_KEY = WEBHOOK ? 'zec-webhook:' + WEBHOOK : PASSWORD;
function codeForWindow(win, key) {
	const h = crypto.createHmac('sha256', key || CODE_KEY).update('zec-hub-code-' + win).digest();
	return String(h.readUInt32BE(0) % 1000000).padStart(6, '0');
}
function envFingerprint() {
	if (!PASSWORD) return 'none';
	// 6 hex chars of HMAC(password, label): identifies WHICH deployment/env
	// produced a code, without revealing the password or the code itself.
	return crypto.createHmac('sha256', PASSWORD).update('zec-hub-env').digest('hex').slice(0, 6);
}
function validCode(code) {
	const clean = String(code || '').replace(/\D/g, '');
	if (!PASSWORD || !/^\d{6}$/.test(clean)) return false;
	const win = Math.floor(Date.now() / 300000);
	// Accept windows +1..-5 (~35 min span): protects against slow Discord
	// reading/delivery and clock differences between serverless regions.
	for (let w = win + 1; w >= win - 5; w--) {
		if (safeEqual(clean, codeForWindow(w))) return true;
		if (CODE_KEY !== PASSWORD && safeEqual(clean, codeForWindow(w, PASSWORD))) return true;
	}
	return false;
}
function b64url(buf) { return Buffer.from(buf).toString('base64url'); }
function makeToken() {
	const payload = b64url(JSON.stringify({ exp: Date.now() + 12 * 3600 * 1000 }));
	const sig = b64url(crypto.createHmac('sha256', PASSWORD).update(payload).digest());
	return payload + '.' + sig;
}
function verifyToken(token) {
	if (!PASSWORD || !token || !token.includes('.')) return false;
	const [payload, sig] = token.split('.');
	const expect = b64url(crypto.createHmac('sha256', PASSWORD).update(payload).digest());
	if (!safeEqual(sig, expect)) return false;
	try { return JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')).exp > Date.now(); } catch { return false; }
}
function parseCookies(req) {
	const out = {};
	for (const part of String(req.headers.cookie || '').split(';')) {
		const i = part.indexOf('=');
		if (i > 0) out[part.slice(0, i).trim()] = decodeURIComponent(part.slice(i + 1).trim());
	}
	return out;
}
function isAuthed(req) { return verifyToken(parseCookies(req).zec_session); }
function sessionCookie(req, token) {
	const secure = req.headers['x-forwarded-proto'] === 'https' ? '; Secure' : '';
	return `zec_session=${token}; HttpOnly; Path=/; Max-Age=43200; SameSite=Lax${secure}`;
}

// ---------- storage ----------
function localFile() { return path.join(process.cwd(), 'data', 'scripts.json'); }
function emptyStore() { return { scripts: [] }; }
async function ghRequest(method, urlPath, body) {
	const res = await fetch('https://api.github.com/repos/' + GH_REPO + '/contents/' + urlPath, {
		method,
		headers: { Authorization: 'Bearer ' + GH_TOKEN, Accept: 'application/vnd.github+json', 'Content-Type': 'application/json' },
		body: body ? JSON.stringify(body) : undefined,
	});
	return res;
}
async function readStore() {
	if (USE_GITHUB) {
		const res = await ghRequest('GET', encodeURI(GH_PATH) + '?ref=' + encodeURIComponent(GH_BRANCH));
		if (res.status === 404) return { store: emptyStore(), sha: null };
		if (!res.ok) throw new Error('GitHub read failed (' + res.status + ')');
		const j = await res.json();
		const text = Buffer.from(j.content || '', 'base64').toString('utf8');
		return { store: JSON.parse(text || '{"scripts":[]}'), sha: j.sha };
	}
	const file = localFile();
	try {
		const text = fs.readFileSync(file, 'utf8');
		return { store: JSON.parse(text), sha: null };
	} catch {
		try {
			const text = fs.readFileSync(path.join(os.tmpdir(), 'zec-hub-scripts.json'), 'utf8');
			return { store: JSON.parse(text), sha: null };
		} catch { return { store: emptyStore(), sha: null }; }
	}
}
async function writeStore(store, sha) {
	const text = JSON.stringify(store, null, 2);
	if (USE_GITHUB) {
		const body = { message: 'ZEC Hub vault: save scripts', content: Buffer.from(text, 'utf8').toString('base64'), branch: GH_BRANCH };
		if (sha) body.sha = sha;
		const res = await ghRequest('PUT', encodeURI(GH_PATH), body);
		if (!res.ok) throw new Error('GitHub write failed (' + res.status + ')');
		return;
	}
	try {
		fs.mkdirSync(path.dirname(localFile()), { recursive: true });
		fs.writeFileSync(localFile(), text, 'utf8');
	} catch {
		fs.writeFileSync(path.join(os.tmpdir(), 'zec-hub-scripts.json'), text, 'utf8');
	}
}
function meta(s) {
	return { id: s.id, name: s.name, createdAt: s.createdAt, updatedAt: s.updatedAt, lines: String(s.code).split('\n').length, bytes: Buffer.byteLength(s.code) };
}
function cleanInput(body, requireAll) {
	const name = String(body.name || '').trim();
	const code = typeof body.code === 'string' ? body.code : '';
	if (requireAll && !name) throw new Error('Script name is required');
	if (name.length > 120) throw new Error('Name too long (120 max)');
	if (code.length > 1000000) throw new Error('Code too large (1 MB max)');
	return { name, code };
}

// ---------- handlers ----------
async function handleRequestCode(req, res) {
	if (req.method !== 'POST') return sendJson(res, 405, { error: 'Method not allowed' });
	if (!PASSWORD) return sendJson(res, 500, { error: 'APP_PASSWORD is not configured on the server' });
	const body = await readBody(req);
	if (!safeEqual(String(body.password || '').trim(), PASSWORD)) return sendJson(res, 401, { error: 'Wrong password', envId: envFingerprint() });
	const code = codeForWindow(Math.floor(Date.now() / 300000));
	if (WEBHOOK) {
		const r = await fetch(WEBHOOK, {
			method: 'POST', headers: { 'Content-Type': 'application/json' },
			body: JSON.stringify({ embeds: [{ title: 'ZEC Hub - login code', description: 'Your login code is **' + code + '**\nValid for a few minutes. Never share it.', color: 5814783 }] }),
		});
		if (!r.ok) return sendJson(res, 502, { error: 'Webhook failed (' + r.status + ')' });
		return sendJson(res, 200, { ok: true, envId: envFingerprint() });
	}
	if (DEV_SHOW_CODE) return sendJson(res, 200, { ok: true, devCode: code, envId: envFingerprint() });
	return sendJson(res, 500, { error: 'DISCORD_WEBHOOK_URL is not configured on the server' });
}
async function handleVerify(req, res) {
	if (req.method !== 'POST') return sendJson(res, 405, { error: 'Method not allowed' });
	const body = await readBody(req);
	const ip = String(req.headers['x-forwarded-for'] || (req.socket && req.socket.remoteAddress) || '');
	const key = ip + '|' + Math.floor(Date.now() / 300000);
	const tries = (attempts.get(key) || 0) + 1;
	attempts.set(key, tries);
	if (tries > 10) return sendJson(res, 429, { error: 'Too many attempts, wait a few minutes' });
	// The frontend sends back the fingerprint of the deployment that issued
	// the code. If it differs from ours, the code was generated by another
	// deployment/env (different APP_PASSWORD): say so explicitly instead of
	// a misleading 'expired code'.
	if (!validCode(body.code)) {
		if (body.envId && body.envId !== envFingerprint()) {
			return sendJson(res, 401, { error: 'Code genere par un autre deploiement (instance ' + body.envId + ' != ' + envFingerprint() + '). Demande et saisis le code sur la MEME URL.', envId: envFingerprint(), mismatch: true });
		}
		return sendJson(res, 401, { error: 'Invalid or expired code', envId: envFingerprint() });
	}
	return sendJson(res, 200, { ok: true }, { 'Set-Cookie': sessionCookie(req, makeToken()) });
}
async function handleApi(req, res) {
	try {
		const url = new URL(req.url, 'http://localhost');
		const p = url.pathname;
		if (p === '/api/auth/request') return await handleRequestCode(req, res);
		if (p === '/api/auth/verify') return await handleVerify(req, res);
		if (p === '/api/auth/logout') return sendJson(res, 200, { ok: true }, { 'Set-Cookie': 'zec_session=; HttpOnly; Path=/; Max-Age=0; SameSite=Lax' });
		if (p === '/api/auth/me') return sendJson(res, 200, { authed: isAuthed(req), storage: USE_GITHUB ? 'github' : 'local', envId: envFingerprint() });
		if (p === '/api/scripts' || p.startsWith('/api/scripts/')) {
			if (req.method === 'DELETE') return sendJson(res, 405, { error: 'Deletion is disabled in this vault' });
			if (!isAuthed(req)) return sendJson(res, 401, { error: 'Not logged in' });
			const { store, sha } = await readStore();
			const id = p.startsWith('/api/scripts/') ? decodeURIComponent(p.slice('/api/scripts/'.length)) : null;
			if (!id && req.method === 'GET') {
				const list = store.scripts.map(meta).sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt));
				return sendJson(res, 200, { scripts: list, storage: USE_GITHUB ? 'github' : 'local' });
			}
			if (!id && req.method === 'POST') {
				const { name, code } = cleanInput(await readBody(req), true);
				const now = new Date().toISOString();
				const script = { id: crypto.randomUUID(), name, code, createdAt: now, updatedAt: now };
				store.scripts.push(script);
				await writeStore(store, sha);
				return sendJson(res, 201, { script });
			}
			const script = store.scripts.find((s) => s.id === id);
			if (!script) return sendJson(res, 404, { error: 'Script not found' });
			if (req.method === 'GET') return sendJson(res, 200, { script });
			if (req.method === 'PUT') {
				const input = cleanInput(await readBody(req), false);
				if (input.name) script.name = input.name;
				if (typeof input.code === 'string') script.code = input.code;
				script.updatedAt = new Date().toISOString();
				await writeStore(store, sha);
				return sendJson(res, 200, { script });
			}
			return sendJson(res, 405, { error: 'Method not allowed' });
		}
		return sendJson(res, 404, { error: 'Not found' });
	} catch (e) {
		return sendJson(res, 500, { error: String(e && e.message || e) });
	}
}
module.exports = { handleApi };
