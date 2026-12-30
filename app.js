// ZEC Hub vault - frontend. No delete anywhere, by design.
const $ = (id) => document.getElementById(id);
const els = {
	auth: $('authScreen'), app: $('app'),
	password: $('passwordInput'), code: $('codeInput'),
	passwordStep: $('passwordStep'), codeStep: $('codeStep'),
	authMsg: $('authMsg'), devBox: $('devBox'), devCode: $('devCode'),
	crumb: $('crumb'),
	statCount: $('statCount'), statStorage: $('statStorage'), statLatest: $('statLatest'),
	recentList: $('recentList'), scriptList: $('scriptList'), search: $('searchInput'),
	name: $('scriptName'), code: $('scriptCode'), status: $('editorStatus'),
};

let currentId = null;
let cache = [];
let storageMode = 'local';

async function api(path, opts) {
	const res = await fetch(path, Object.assign({ credentials: 'same-origin', headers: { 'Content-Type': 'application/json' } }, opts || {}));
	const data = await res.json().catch(() => ({}));
	if (!res.ok) throw new Error(data.error || ('HTTP ' + res.status));
	return data;
}
function setAuthMsg(msg, ok) {
	els.authMsg.textContent = msg || '';
	els.authMsg.className = 'auth-msg' + (ok ? ' ok' : '');
}
function showApp() {
	els.auth.classList.add('hidden');
	els.app.classList.remove('hidden');
	loadScripts();
}
function showAuth() {
	els.app.classList.add('hidden');
	els.auth.classList.remove('hidden');
	els.passwordStep.classList.remove('hidden');
	els.codeStep.classList.add('hidden');
	els.devBox.classList.add('hidden');
	els.password.value = '';
	els.code.value = '';
	setAuthMsg('');
}

// ----- auth flow: password -> code (Discord webhook) -> verify -----
async function requestCode() {
	setAuthMsg('Sending the code...');
	try {
		const data = await api('/api/auth/request', { method: 'POST', body: JSON.stringify({ password: els.password.value }) });
		els.passwordStep.classList.add('hidden');
		els.codeStep.classList.remove('hidden');
		if (data.devCode) {
			els.devCode.textContent = data.devCode;
			els.devBox.classList.remove('hidden');
		}
		setAuthMsg('Code sent. Check your Discord webhook.', true);
		els.code.focus();
	} catch (e) {
		setAuthMsg(e.message);
	}
}
async function verifyCode() {
	setAuthMsg('Verifying...');
	try {
		await api('/api/auth/verify', { method: 'POST', body: JSON.stringify({ code: els.code.value.trim() }) });
		setAuthMsg('Welcome back.', true);
		showApp();
	} catch (e) {
		setAuthMsg(e.message);
	}
}
$('requestBtn').addEventListener('click', requestCode);
$('resendBtn').addEventListener('click', requestCode);
$('verifyBtn').addEventListener('click', verifyCode);
els.password.addEventListener('keydown', (e) => { if (e.key === 'Enter') requestCode(); });
els.code.addEventListener('keydown', (e) => { if (e.key === 'Enter') verifyCode(); });
$('logoutBtn').addEventListener('click', async () => {
	await api('/api/auth/logout', { method: 'POST' }).catch(() => {});
	showAuth();
});

// ----- view switching -----
document.querySelectorAll('.navbtn').forEach((btn) => {
	btn.addEventListener('click', () => {
		document.querySelectorAll('.navbtn').forEach((b) => b.classList.remove('active'));
		btn.classList.add('active');
		const view = btn.dataset.view;
		$('view-overview').classList.toggle('hidden', view !== 'overview');
		$('view-scripts').classList.toggle('hidden', view !== 'scripts');
		els.crumb.textContent = view === 'overview' ? 'Overview' : 'Scripts';
	});
});

// ----- scripts -----
function fmtDate(iso) {
	try { return new Date(iso).toLocaleString(); } catch { return iso || ''; }
}
function linesOf(s) { return (s.lines || 0) + ' lines'; }

function renderList() {
	const q = els.search.value.trim().toLowerCase();
	const items = cache.filter((s) => !q || s.name.toLowerCase().includes(q));
	if (!items.length) {
		els.scriptList.innerHTML = '<p class="empty-note">No script yet. Create your first one on the right.</p>';
	} else {
		els.scriptList.innerHTML = '';
		for (const s of items) {
			const b = document.createElement('button');
			b.className = 'script-item' + (s.id === currentId ? ' selected' : '');
			b.innerHTML = '<span class="sname"></span><span class="smeta"></span>';
			b.querySelector('.sname').textContent = s.name;
			b.querySelector('.smeta').textContent = linesOf(s) + ' · ' + fmtDate(s.updatedAt);
			b.addEventListener('click', () => loadScript(s.id));
			els.scriptList.appendChild(b);
		}
	}
	// overview stats + recent
	els.statCount.textContent = cache.length;
	els.statStorage.textContent = storageMode === 'github' ? 'GitHub repo' : 'Server file';
	els.statLatest.textContent = cache.length ? fmtDate(cache[0].updatedAt) : '—';
	if (!cache.length) {
		els.recentList.innerHTML = '<p class="empty-note">No script yet. Create your first one in the Scripts tab.</p>';
	} else {
		els.recentList.innerHTML = '';
		for (const s of cache.slice(0, 5)) {
			const d = document.createElement('div');
			d.className = 'recent-item';
			d.innerHTML = '<span class="rname"></span><span class="rmeta"></span>';
			d.querySelector('.rname').textContent = s.name;
			d.querySelector('.rmeta').textContent = linesOf(s) + ' · ' + fmtDate(s.updatedAt);
			d.addEventListener('click', () => loadScript(s.id));
			els.recentList.appendChild(d);
		}
	}
}

async function loadScripts() {
	try {
		const data = await api('/api/scripts');
		cache = data.scripts || [];
		storageMode = data.storage || 'local';
		renderList();
	} catch (e) {
		els.scriptList.innerHTML = '<p class="empty-note">Error: ' + e.message + '</p>';
	}
}

function setStatus(msg, kind) {
	els.status.textContent = msg;
	els.status.className = 'editor-status' + (kind ? ' ' + kind : '');
}
function newScript() {
	currentId = null;
	els.name.value = '';
	els.code.value = '';
	setStatus('New script');
	renderList();
	els.name.focus();
}
async function loadScript(id) {
	try {
		setStatus('Loading...');
		const data = await api('/api/scripts/' + encodeURIComponent(id));
		currentId = data.script.id;
		els.name.value = data.script.name;
		els.code.value = data.script.code;
		setStatus('Viewing source — saved ' + fmtDate(data.script.updatedAt));
		renderList();
	} catch (e) {
		setStatus(e.message, 'error');
	}
}
async function saveScript() {
	const name = els.name.value.trim();
	if (!name) { setStatus('Give your script a name first.', 'error'); els.name.focus(); return; }
	setStatus('Saving...');
	try {
		let data;
		if (currentId) {
			data = await api('/api/scripts/' + encodeURIComponent(currentId), { method: 'PUT', body: JSON.stringify({ name, code: els.code.value }) });
		} else {
			data = await api('/api/scripts', { method: 'POST', body: JSON.stringify({ name, code: els.code.value }) });
			currentId = data.script.id;
		}
		setStatus('Saved ✓', 'saved');
		await loadScripts();
	} catch (e) {
		setStatus(e.message, 'error');
	}
}

$('saveBtn').addEventListener('click', saveScript);
$('newScriptBtnTop').addEventListener('click', newScript);
$('copyBtn').addEventListener('click', async () => {
	try {
		await navigator.clipboard.writeText(els.code.value);
		setStatus('Source copied to clipboard.', 'saved');
	} catch {
		els.code.select();
		document.execCommand('copy');
		setStatus('Source copied to clipboard.', 'saved');
	}
});
els.search.addEventListener('input', renderList);

// ----- boot -----
api('/api/auth/me').then((d) => { if (d.authed) showApp(); }).catch(() => {});
