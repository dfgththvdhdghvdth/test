// ZEC Hub vault - frontend facon LuaProtect. Scripts only, no delete, by design.
const $ = (id) => document.getElementById(id);
const els = {
	auth: $('authScreen'), app: $('app'),
	password: $('passwordInput'), code: $('codeInput'),
	passwordStep: $('passwordStep'), codeStep: $('codeStep'),
	authMsg: $('authMsg'), devBox: $('devBox'), devCode: $('devCode'), envLine: $('envLine'),
	crumb: $('crumb'), phTitle: $('phTitle'),
	statCount: $('statCount'), statTotalNote: $('statTotalNote'),
	statSaved: $('statSaved'), statSavedBar: $('statSavedBar'), statSavedNote: $('statSavedNote'),
	statRecent: $('statRecent'), statRecentNote: $('statRecentNote'),
	statStorage: $('statStorage'), statStorageNote: $('statStorageNote'),
	lastHourSaved: $('lastHourSaved'), recentList: $('recentList'),
	rangeTotal: $('rangeTotal'), rangeDaysLabel: $('rangeDaysLabel'), rangeNote: $('rangeNote'),
	scriptList: $('scriptList'), search: $('searchInput'), topSearch: $('topSearch'),
	name: $('scriptName'), code: $('scriptCode'), status: $('editorStatus'),
};

let currentId = null;
let authEnvId = null; // fingerprint of the deployment that issued the code
let cache = [];
let storageMode = 'local';
let rangeDays = 7;

async function api(path, opts) {
	const res = await fetch(path, Object.assign({ credentials: 'same-origin', headers: { 'Content-Type': 'application/json' } }, opts || {}));
	const data = await res.json().catch(() => ({}));
	if (!res.ok) { const err = new Error(data.error || ('HTTP ' + res.status)); err.data = data; throw err; }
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

// ----- auth: password -> Discord webhook code -> verify -----
async function requestCode() {
	setAuthMsg('Envoi du code...');
	try {
		const data = await api('/api/auth/request', { method: 'POST', body: JSON.stringify({ password: els.password.value }) });
		els.passwordStep.classList.add('hidden');
		els.codeStep.classList.remove('hidden');
		if (data.devCode) {
			els.devCode.textContent = data.devCode;
			els.devBox.classList.remove('hidden');
		}
		if (data.envId) { authEnvId = data.envId; els.envLine.textContent = 'Instance serveur : ' + data.envId; }
		setAuthMsg('Code envoyé. Regarde ton Discord.', true);
		els.code.focus();
	} catch (e) { if (e.data && e.data.envId) els.envLine.textContent = 'Instance serveur : ' + e.data.envId; setAuthMsg(e.message); }
}
async function verifyCode() {
	setAuthMsg('Vérification...');
	try {
		await api('/api/auth/verify', { method: 'POST', body: JSON.stringify({ code: els.code.value.replace(/\D/g, ''), envId: authEnvId }) });
		setAuthMsg('Bienvenue.', true);
		showApp();
	} catch (e) {
		if (e.data && e.data.envId) els.envLine.textContent = 'Instance serveur : ' + e.data.envId;
		setAuthMsg(e.message);
	}
}
$('requestBtn').addEventListener('click', requestCode);
$('resendBtn').addEventListener('click', requestCode);
$('verifyBtn').addEventListener('click', verifyCode);
els.password.addEventListener('keydown', (e) => { if (e.key === 'Enter') requestCode(); });
els.code.addEventListener('keydown', (e) => { if (e.key === 'Enter') verifyCode(); });
$('logoutBtn')?.addEventListener('click', async () => {
	await api('/api/auth/logout', { method: 'POST' }).catch(() => {});
	showAuth();
});

// ----- navigation (LuaProtect-style sidebar) -----
function showView(view, title) {
	$('view-overview').classList.toggle('hidden', view !== 'overview');
	$('view-scripts').classList.toggle('hidden', view !== 'scripts');
	$('view-placeholder').classList.toggle('hidden', view !== 'placeholder');
	if (title) els.crumb.textContent = title;
}
function goTo(navEl) {
	const nav = navEl.dataset.nav;
	document.querySelectorAll('.navbtn').forEach((b) => b.classList.toggle('active', b === navEl || (nav === 'editor' && b.dataset.nav === 'scripts')));
	if (nav === 'overview') { showView('overview', 'Overview'); }
	else if (nav === 'scripts') { showView('scripts', 'Scripts'); }
	else if (nav === 'editor') { showView('scripts', 'Éditeur de script'); setTimeout(() => els.name.focus(), 30); }
	else { els.phTitle.textContent = navEl.dataset.title || 'Section'; showView('placeholder', navEl.dataset.title || 'Section'); }
}
document.querySelectorAll('[data-nav]').forEach((el) => el.addEventListener('click', () => goTo(el)));
$('burgerBtn').addEventListener('click', () => els.app.classList.toggle('collapsed'));
$('upgradeBtn').addEventListener('click', () => { els.phTitle.textContent = 'Passer à la version supérieure'; showView('placeholder', 'Upgrade'); });
$('aiBtn').addEventListener('click', () => { els.phTitle.textContent = 'AI'; showView('placeholder', 'AI'); });
$('bellBtn').addEventListener('click', () => { els.phTitle.textContent = 'Notifications'; showView('placeholder', 'Notifications'); });
document.querySelectorAll('.range-btn').forEach((btn) => {
	btn.addEventListener('click', () => {
		document.querySelectorAll('.range-btn').forEach((b) => b.classList.remove('active'));
		btn.classList.add('active');
		rangeDays = parseInt(btn.dataset.days, 10) || 7;
		renderList();
	});
});
els.topSearch.addEventListener('input', () => {
	els.search.value = els.topSearch.value;
	showView('scripts', 'Scripts');
	document.querySelectorAll('.navbtn').forEach((b) => b.classList.toggle('active', b.dataset.nav === 'scripts'));
	renderList();
});
document.addEventListener('keydown', (e) => {
	if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); els.topSearch.focus(); }
});

// ----- scripts -----
function fmtDate(iso) { try { return new Date(iso).toLocaleString(); } catch { return iso || ''; } }
function withinDays(iso, days) { return (Date.now() - new Date(iso).getTime()) <= days * 86400000; }
function linesOf(s) { return (s.lines || 0) + ' lignes'; }

function renderList() {
	const q = els.search.value.trim().toLowerCase();
	const items = cache.filter((s) => !q || s.name.toLowerCase().includes(q));
	if (!items.length) {
		els.scriptList.innerHTML = cache.length ? '<p class="empty-note">Aucun script ne correspond.</p>' : '<p class="empty-note">Aucun script pour le moment. Crée le premier à droite.</p>';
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
	// Overview stats
	const total = cache.length;
	const createdIn = cache.filter((s) => withinDays(s.createdAt, rangeDays)).length;
	const editedIn = cache.filter((s) => withinDays(s.updatedAt, rangeDays)).length;
	const lastHour = cache.filter((s) => withinDays(s.updatedAt, 1 / 24)).length;
	els.statCount.textContent = total;
	els.statTotalNote.textContent = 'Tous les scripts ' + total + ' (' + total + ' au total)';
	els.statSaved.textContent = total;
	els.statSavedBar.style.width = total ? '100%' : '0%';
	els.statSavedNote.textContent = total ? 'Dans ton vault' : 'Aucun script pour le moment';
	els.statRecent.textContent = createdIn;
	els.statRecentNote.textContent = 'Scripts uniques sur ' + rangeDays + ' jours';
	els.statStorage.textContent = storageMode === 'github' ? 'GitHub' : 'Fichier local';
	els.statStorageNote.textContent = total ? total + ' script(s) stocké(s)' : 'Aucune donnée pour le moment';
	els.lastHourSaved.textContent = lastHour;
	els.rangeTotal.textContent = createdIn;
	els.rangeDaysLabel.textContent = rangeDays;
	const setRow = (barId, valId, pctId, val) => {
		const pct = total ? Math.round((val / total) * 100) : 0;
		$(barId).style.width = pct + '%';
		$(valId).textContent = val;
		$(pctId).textContent = pct + '%';
	};
	setRow('barCreated', 'valCreated', 'pctCreated', createdIn);
	setRow('barActive', 'valActive', 'pctActive', total);
	setRow('barEdited', 'valEdited', 'pctEdited', editedIn);
	els.rangeNote.textContent = total ? (total + ' script(s) actif(s) au total') : 'Aucun script sur cette période';
	// Recent list
	if (!cache.length) {
		els.recentList.innerHTML = '<p class="empty-note">Aucun script pour le moment</p>';
	} else {
		els.recentList.innerHTML = '';
		for (const s of cache.slice(0, 5)) {
			const d = document.createElement('div');
			d.className = 'recent-item';
			d.innerHTML = '<span class="rname"></span><span class="rmeta"></span>';
			d.querySelector('.rname').textContent = s.name;
			d.querySelector('.rmeta').textContent = linesOf(s);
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
		els.scriptList.innerHTML = '<p class="empty-note">Erreur : ' + e.message + '</p>';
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
	setStatus('Nouveau script');
	renderList();
	els.name.focus();
}
async function loadScript(id) {
	try {
		setStatus('Chargement...');
		const data = await api('/api/scripts/' + encodeURIComponent(id));
		currentId = data.script.id;
		els.name.value = data.script.name;
		els.code.value = data.script.code;
		setStatus('Source affichée — enregistré le ' + fmtDate(data.script.updatedAt));
		showView('scripts', 'Scripts');
		document.querySelectorAll('.navbtn').forEach((b) => b.classList.toggle('active', b.dataset.nav === 'scripts'));
		renderList();
	} catch (e) { setStatus(e.message, 'error'); }
}
async function saveScript() {
	const name = els.name.value.trim();
	if (!name) { setStatus('Donne un nom à ton script.', 'error'); els.name.focus(); return; }
	setStatus('Enregistrement...');
	try {
		let data;
		if (currentId) {
			data = await api('/api/scripts/' + encodeURIComponent(currentId), { method: 'PUT', body: JSON.stringify({ name, code: els.code.value }) });
		} else {
			data = await api('/api/scripts', { method: 'POST', body: JSON.stringify({ name, code: els.code.value }) });
			currentId = data.script.id;
		}
		setStatus('Enregistré ✓', 'saved');
		await loadScripts();
	} catch (e) { setStatus(e.message, 'error'); }
}
$('saveBtn').addEventListener('click', saveScript);
$('newBtn').addEventListener('click', newScript);
$('copyBtn').addEventListener('click', async () => {
	try { await navigator.clipboard.writeText(els.code.value); }
	catch { els.code.select(); document.execCommand('copy'); }
	setStatus('Source copiée dans le presse-papier.', 'saved');
});
els.search.addEventListener('input', renderList);

// ----- boot -----
api('/api/auth/me').then((d) => { els.envLine.textContent = 'Instance serveur : ' + (d.envId || '?'); if (d.authed) showApp(); }).catch(() => {});
