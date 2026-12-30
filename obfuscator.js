#!/usr/bin/env node
/*
 * Onyx — Obfuscateur VM style Luraph pour Lua/Luau (version Node.js).
 *
 * Compile un script Lua (fonctions, closures/upvalues, tables, boucles
 * for/while/repeat/generic-for, varargs, method calls, `continue` Luau,
 * assignations composees +=…, interpolation backtick) vers un bytecode
 * maison, puis emet un fichier Lua autonome facon Luraph/Jnkie :
 *   - table de slots numeriques (_S[12345]=string.byte, + slots decoy)
 *   - bytecode dans des chunks base85 signes par checksum (style Santi)
 *   - blob chiffre par LCG chaine (anti-tamper via check de closures)
 *   - VM : dispatcher geant a opcodes randomises par build, handlers
 *     melanges, branches mortes, protos decoy melanges aux vrais
 * Le fichier emis s'execute tel quel, directement.
 *
 * Usage :
 *   node obfuscator.js input.lua -o output.lua [--seed N]   (ONYX v3 : mode unique max)
 *
 * Limites : if-expressions Luau et goto/labels non supportes (erreur explicite).
 */
'use strict';
const fs = require('fs');

// ======================================================================
// RNG (mulberry32 seede — remplace random.Random de Python)
// ======================================================================
class RNG {
  constructor(seed) {
    this.state = (seed === null || seed === undefined) ? (Math.random() * 4294967296) >>> 0 : (seed >>> 0);
  }
  nextUint32() {
    this.state = (this.state + 0x6D2B79F5) >>> 0;
    let t = this.state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return (t ^ (t >>> 14)) >>> 0;
  }
  random() { return this.nextUint32() / 4294967296; }
  randrange(a, b) {
    if (b === undefined) { b = a; a = 0; }
    return a + Math.floor(this.random() * (b - a));
  }
  randint(a, b) { return this.randrange(a, b + 1); }
  choice(seq) { return seq[this.randrange(seq.length)]; }
  choices(pop, k) {
    const out = [];
    for (let i = 0; i < k; i++) out.push(pop[this.randrange(pop.length)]);
    return out;
  }
  shuffle(arr) {
    for (let i = arr.length - 1; i > 0; i--) {
      const j = this.randrange(i + 1);
      const t = arr[i]; arr[i] = arr[j]; arr[j] = t;
    }
    return arr;
  }
  // equivalent de random.sample(range(lo, hi), k) — valeurs dans [lo, hi)
  sampleRange(lo, hi, k) {
    const n = hi - lo;
    const res = [];
    const swapped = new Map();
    const get = (idx) => swapped.has(idx) ? swapped.get(idx) : lo + idx;
    for (let i = 0; i < k; i++) {
      const j = i + this.randrange(n - i);
      const vi = get(i), vj = get(j);
      res.push(vj);
      swapped.set(i, vj);
      swapped.set(j, vi);
    }
    return res;
  }
  sampleArray(arr, k) {
    const c = arr.slice();
    this.shuffle(c);
    return c.slice(0, k);
  }
}

// ======================================================================
// Conversions latin1 <-> octets (les strings Lua sont des Uint8Array)
// ======================================================================
function latin1ToBytes(s) {
  const u = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) u[i] = s.charCodeAt(i) & 0xff;
  return u;
}
function bytesToLatin1(u8) {
  let out = '';
  const CH = 8192;
  for (let i = 0; i < u8.length; i += CH) {
    out += String.fromCharCode.apply(null, u8.subarray(i, Math.min(i + CH, u8.length)));
  }
  return out;
}
// Wrapper pour distinguer float (ex: 5.0, 1e10) et int (5) comme Python :
// meme cle de dedupe que l'int equivalent (premier type vu gagne), mais la
// serialisation preserve ".0" pour que tonumber() retourne un float en Lua 5.4.
class FloatVal {
  constructor(v) { this.v = v; }
}
function constKey(v) {
  if (v instanceof Uint8Array) return 's:' + bytesToLatin1(v);
  if (v instanceof FloatVal) return 'n:' + String(v.v);
  return 'n:' + String(v);
}

class ParseError extends Error { constructor(m) { super(m); this.name = 'ParseError'; } }
class CompileError extends Error { constructor(m) { super(m); this.name = 'CompileError'; } }

// ======================================================================
// Lexer
// ======================================================================
const KEYWORDS = new Set([
  'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function',
  'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return',
  'then', 'true', 'until', 'while',
]);

const MULTI_OPS = [
  '...', '..=', '::', '..', '==', '~=', '<=', '>=', '//', '<<', '>>',
  '+=', '-=', '*=', '/=', '%=', '^=',
];

function tok(kind, text) { return { kind, text }; }

function longBracketLevel(s, i) {
  if (i >= s.length || s[i] !== '[') return -1;
  let j = i + 1;
  while (j < s.length && s[j] === '=') j++;
  if (j < s.length && s[j] === '[') return j - i - 1;
  return -1;
}

const NUM_RE = /(0[xX]([0-9a-fA-F_]+(\.[0-9a-fA-F_]*)?|\.[0-9a-fA-F_]+)([pP][+-]?[\d_]+)?|0[bB][01_]+|\d[\d_]*(\.\d[\d_]*)?([eEpP][+-]?[\d_]+)?|\.\d[\d_]*([eEpP][+-]?[\d_]+)?)/y;

function isDigit(c) { return c >= '0' && c <= '9'; }
function isNameStart(c) {
  const code = c.charCodeAt(0);
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c === '_' || code >= 128;
}
function isNameChar(c) {
  const code = c.charCodeAt(0);
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c === '_' || code >= 128;
}

function tokenize(src) {
  const toks = [];
  const n = src.length;
  let i = 0;
  while (i < n) {
    const c = src[i];
    if (c === ' ' || c === '\t' || c === '\r' || c === '\n' || c === '\x0b' || c === '\x0c') { i++; continue; }
    if (src.startsWith('--', i)) {
      const lvl = (i + 2 < n) ? longBracketLevel(src, i + 2) : -1;
      if (lvl >= 0) {
        const close = ']' + '='.repeat(lvl) + ']';
        const j = src.indexOf(close, i + 2);
        i = (j < 0) ? n : j + close.length;
      } else {
        const j = src.indexOf('\n', i);
        i = (j < 0) ? n : j + 1;
      }
      continue;
    }
    const lvl = longBracketLevel(src, i);
    if (lvl >= 0) {
      const close = ']' + '='.repeat(lvl) + ']';
      const j = src.indexOf(close, i);
      if (j < 0) throw new ParseError('long string non fermée');
      toks.push(tok('lstr', src.slice(i, j + close.length)));
      i = j + close.length;
      continue;
    }
    if (c === '"' || c === "'") {
      let j = i + 1;
      while (j < n) {
        if (src[j] === '\\') { j += 2; continue; }
        if (src[j] === c) break;
        j++;
      }
      if (j >= n) throw new ParseError('string non fermée');
      toks.push(tok('str', src.slice(i, j + 1)));
      i = j + 1;
      continue;
    }
    if (c === '`') {
      let j = i + 1;
      while (j < n) {
        if (src[j] === '\\') { j += 2; continue; }
        if (src[j] === '`') break;
        j++;
      }
      if (j >= n) throw new ParseError('backtick string non fermée');
      toks.push(tok('bstr', src.slice(i, j + 1)));
      i = j + 1;
      continue;
    }
    if (isDigit(c) || (c === '.' && i + 1 < n && isDigit(src[i + 1]))) {
      NUM_RE.lastIndex = i;
      const m = NUM_RE.exec(src);
      if (!m) throw new ParseError('nombre invalide');
      toks.push(tok('num', m[0]));
      i = NUM_RE.lastIndex;
      continue;
    }
    if (isNameStart(c)) {
      let j = i + 1;
      while (j < n && isNameChar(src[j])) j++;
      const word = src.slice(i, j);
      toks.push(tok(KEYWORDS.has(word) ? 'kw' : 'name', word));
      i = j;
      continue;
    }
    let matched = null;
    for (const op of MULTI_OPS) {
      if (src.startsWith(op, i)) { matched = op; break; }
    }
    if (matched) {
      toks.push(tok('op', matched));
      i += matched.length;
    } else {
      toks.push(tok('op', c));
      i += 1;
    }
  }
  toks.push(tok('eof', ''));
  return toks;
}

const ESC_MAP = { n: 10, r: 13, t: 9, a: 7, b: 8, f: 12, v: 11, '\\': 92, '"': 34, "'": 39, '`': 96, '{': 123, '}': 125 };

function decodeEscapes(inner) {
  const out = [];
  const n = inner.length;
  let i = 0;
  while (i < n) {
    const c = inner[i];
    if (c !== '\\') {
      out.push(c.charCodeAt(0) & 0xff);
      i++;
      continue;
    }
    i++;
    if (i >= n) { out.push(92); break; }
    const e = inner[i];
    if (e in ESC_MAP) {
      out.push(ESC_MAP[e]);
      i++;
    } else if (e === 'x') {
      out.push(parseInt(inner.slice(i + 1, i + 3), 16) & 0xff);
      i += 3;
    } else if (e === 'u') {
      const j = inner.indexOf('}', i);
      const cp = parseInt(inner.slice(i + 2, j), 16);
      const enc = new TextEncoder().encode(String.fromCodePoint(cp));
      for (const b of enc) out.push(b);
      i = j + 1;
    } else if (e === 'z') {
      i++;
      while (i < n && ' \t\r\n\x0b\x0c'.includes(inner[i])) i++;
    } else if (e === '\n') {
      out.push(10);
      i++;
    } else if (isDigit(e)) {
      let dig = '';
      while (i < n && isDigit(inner[i]) && dig.length < 3) { dig += inner[i]; i++; }
      out.push(parseInt(dig, 10) & 0xff);
    } else {
      out.push(e.charCodeAt(0) & 0xff);
      i++;
    }
  }
  return bytesToLatin1(Uint8Array.from(out));
}

function decodeQuoted(raw) {
  return decodeEscapes(raw.slice(1, -1));
}

function decodeLong(raw) {
  const m = raw.match(/\[(=*)\[/);
  const lvl = m[1].length;
  const close = ']' + '='.repeat(lvl) + ']';
  let content = raw.slice(m[0].length, raw.length - close.length);
  if (content.startsWith('\r\n')) content = content.slice(2);
  else if (content.startsWith('\n')) content = content.slice(1);
  return content;
}

function fromHexFloat(t) {
  const lower = t.toLowerCase();
  const pIdx = lower.indexOf('p');
  let mant = t, exp = 0;
  if (pIdx >= 0) {
    mant = t.slice(0, pIdx);
    exp = parseInt(t.slice(pIdx + 1), 10);
  }
  const parts = mant.slice(2).split('.');
  const ip = parts[0] ? parseInt(parts[0], 16) : 0;
  let val = ip;
  if (parts[1]) val += parseInt(parts[1], 16) / Math.pow(16, parts[1].length);
  return val * Math.pow(2, exp);
}

function parseNumValue(text) {
  const t = text.replace(/_/g, '');
  if (/^0[xX][0-9a-fA-F]+$/.test(t)) return parseInt(t, 16);
  if (/^0[xX][0-9a-fA-F]*\.[0-9a-fA-F]+([pP][+-]?\d+)?$/.test(t) ||
      /^0[xX][0-9a-fA-F]+\.[0-9a-fA-F]*([pP][+-]?\d+)?$/.test(t) ||
      /^0[xX][0-9a-fA-F]+[pP][+-]?\d+$/.test(t) ||
      /^0[xX]\.[0-9a-fA-F]+([pP][+-]?\d+)?$/.test(t)) {
    return new FloatVal(fromHexFloat(t));
  }
  if (/^0[bB][01]+$/.test(t)) return parseInt(t.slice(2), 2);
  if (/^\d+$/.test(t)) return parseInt(t, 10);
  return new FloatVal(parseFloat(t));
}

// ======================================================================
// Parser (AST en tableaux, tag en position 0)
// ======================================================================
const BINPRIO = Object.assign(Object.create(null), {
  'or': [1, 1], 'and': [2, 2],
  '<': [3, 3], '>': [3, 3], '<=': [3, 3], '>=': [3, 3], '~=': [3, 3], '==': [3, 3],
  '..': [5, 4],
  '+': [6, 6], '-': [6, 6],
  '*': [7, 7], '/': [7, 7], '%': [7, 7], '//': [7, 7],
  '^': [10, 9],
});
const UNARY_PRIO = 8;
const COMPOUND_OPS = Object.assign(Object.create(null), { '+=': '+', '-=': '-', '*=': '*', '/=': '/', '%=': '%', '^=': '^', '..=': '..' });

class Parser {
  constructor(toks) {
    this.toks = toks;
    this.i = 0;
  }
  cur() { return this.toks[this.i]; }
  peek(k) {
    if (k === undefined) k = 1;
    const j = this.i + k;
    return (j < this.toks.length) ? this.toks[j] : this.toks[this.toks.length - 1];
  }
  next() {
    const t = this.toks[this.i];
    if (this.i < this.toks.length - 1) this.i++;
    return t;
  }
  at(text) { return this.cur().text === text; }
  expect(text) {
    if (!this.at(text)) {
      throw new ParseError(`token #${this.i}: attendu '${text}', trouvé '${this.cur().text}' (${this.cur().kind})`);
    }
    return this.next();
  }
  expectName() {
    const t = this.cur();
    if (t.kind !== 'name' && t.kind !== 'kw') {
      throw new ParseError(`token #${this.i}: nom attendu, trouvé '${t.text}'`);
    }
    this.next();
    return t.text;
  }
  // annotation de type Luau optionnelle apres un nom de variable : skip
  skipOptType() {
    if (this.at(':')) { this.next(); this.skipType(); }
  }
  canStartExp(t) {
    if (t.kind === 'num' || t.kind === 'str' || t.kind === 'lstr' || t.kind === 'bstr' || t.kind === 'name') return true;
    if (t.kind === 'kw' && (t.text === 'nil' || t.text === 'true' || t.text === 'false' || t.text === 'function' || t.text === 'not')) return true;
    if (t.text === '...' || t.text === '-' || t.text === '#' || t.text === '{' || t.text === '(') return true;
    return false;
  }

  // --- types Luau (skip) ---
  skipBalanced(openT, closeT) {
    let depth = 0;
    while (this.cur().kind !== 'eof') {
      const tx = this.cur().text;
      this.next();
      if (tx === openT) depth++;
      else if (tx === closeT) {
        depth--;
        if (depth === 0) return;
      }
    }
  }
  skipTypeAtom() {
    const t = this.cur();
    if (t.text === '{') this.skipBalanced('{', '}');
    else if (t.text === '(') this.skipBalanced('(', ')');
    else if (t.text === '[') this.skipBalanced('[', ']');
    else if (t.text === '...') this.next();
    else if (t.kind === 'name' || t.kind === 'kw') {
      this.next();
      while (true) {
        if (this.at('.') && this.peek().kind === 'name') { this.next(); this.next(); }
        else if (this.at('<')) this.skipBalanced('<', '>');
        else break;
      }
    } else this.next();
  }
  skipType() {
    this.skipTypeAtom();
    while (true) {
      if (this.at('<') && this.cur().kind === 'op') { this.skipBalanced('<', '>'); continue; }
      const tx = this.cur().text;
      if (tx === '|' || tx === '&' || tx === '?') { this.next(); this.skipTypeAtom(); continue; }
      if (tx === '-' && this.peek().text === '>') { this.next(); this.next(); this.skipTypeAtom(); continue; }
      break;
    }
  }

  // --- grammaire ---
  parseChunk() {
    const block = this.parseBlock(new Set(['eof']));
    if (this.cur().kind !== 'eof') {
      throw new ParseError(`token #${this.i}: fin attendue, trouvé '${this.cur().text}'`);
    }
    return block;
  }
  parseBlock(stop) {
    const stats = [];
    while (this.cur().kind !== 'eof' && !stop.has(this.cur().text)) {
      if (this.at('return')) {
        this.next();
        let exps = [];
        if (this.cur().text !== ';' && !stop.has(this.cur().text) && this.canStartExp(this.cur())) {
          exps = this.parseExplist();
        }
        if (this.at(';')) this.next();
        stats.push(['return', exps]);
        break;
      }
      const st = this.parseStat();
      if (st !== null) stats.push(st);
    }
    return stats;
  }
  parseStat() {
    const t = this.cur();
    const tx = t.text;
    if (tx === ';') { this.next(); return null; }
    if (tx === 'do') {
      this.next();
      const body = this.parseBlock(new Set(['end']));
      this.expect('end');
      return ['do', body];
    }
    if (tx === 'while') {
      this.next();
      const cond = this.parseExp();
      this.expect('do');
      const body = this.parseBlock(new Set(['end']));
      this.expect('end');
      return ['while', cond, body];
    }
    if (tx === 'repeat') {
      this.next();
      const body = this.parseBlock(new Set(['until']));
      this.expect('until');
      const cond = this.parseExp();
      return ['repeat', body, cond];
    }
    if (tx === 'if') {
      this.next();
      const branches = [];
      let cond = this.parseExp();
      this.expect('then');
      branches.push([cond, this.parseBlock(new Set(['elseif', 'else', 'end']))]);
      while (this.at('elseif')) {
        this.next();
        cond = this.parseExp();
        this.expect('then');
        branches.push([cond, this.parseBlock(new Set(['elseif', 'else', 'end']))]);
      }
      let elseBody = null;
      if (this.at('else')) {
        this.next();
        elseBody = this.parseBlock(new Set(['end']));
      }
      this.expect('end');
      return ['if', branches, elseBody];
    }
    if (tx === 'for') {
      this.next();
      const first = this.expectName();
      this.skipOptType();
      if (this.at('=')) {
        this.next();
        const init = this.parseExp();
        this.expect(',');
        const limit = this.parseExp();
        let step = null;
        if (this.at(',')) { this.next(); step = this.parseExp(); }
        this.expect('do');
        const body = this.parseBlock(new Set(['end']));
        this.expect('end');
        return ['fornum', first, init, limit, step, body];
      }
      const names = [first];
      while (this.at(',')) { this.next(); names.push(this.expectName()); this.skipOptType(); }
      this.expect('in');
      const exprs = this.parseExplist();
      this.expect('do');
      const body = this.parseBlock(new Set(['end']));
      this.expect('end');
      return ['forgen', names, exprs, body];
    }
    if (tx === 'local') {
      this.next();
      if (this.at('function')) {
        this.next();
        const name = this.expectName();
        const fn = this.parseFuncbody();
        return ['localfunc', name, fn];
      }
      const names = [this.expectName()];
      this.skipOptType();
      while (this.at(',')) { this.next(); names.push(this.expectName()); this.skipOptType(); }
      let exprs = null;
      if (this.at('=')) { this.next(); exprs = this.parseExplist(); }
      return ['local', names, exprs];
    }
    if (tx === 'function') {
      this.next();
      const first = this.expectName();
      let target = ['name', first];
      let method = false;
      while (this.at('.')) {
        this.next();
        const part = this.expectName();
        target = ['index', target, ['str', latin1ToBytes(part)]];
      }
      if (this.at(':')) {
        this.next();
        const mname = this.expectName();
        target = ['index', target, ['str', latin1ToBytes(mname)]];
        method = true;
      }
      let fn = this.parseFuncbody();
      if (method) fn = ['func', ['self', ...fn[1]], fn[2], fn[3]];
      return ['assign', [target], [fn]];
    }
    if (tx === 'break') { this.next(); return ['break']; }
    if (tx === 'goto') {
      throw new ParseError(`token #${this.i}: goto/labels non supportés par le compilateur VM`);
    }
    if (t.kind === 'name' && tx === 'continue') {
      const nt = this.peek().text;
      if (nt === ';' || nt === 'end' || nt === 'else' || nt === 'elseif' || nt === 'until' || nt === '' || this.peek().kind === 'eof') {
        this.next();
        return ['continue'];
      }
    }
    if (t.kind === 'name' && (tx === 'type' || tx === 'export')) {
      const save = this.i;
      const ok = this.trySkipTypeDecl();
      if (ok) return null;
      this.i = save;
    }
    const first = this.parsePrefixExp();
    if (Object.hasOwn(COMPOUND_OPS, this.cur().text)) {
      const op = COMPOUND_OPS[this.next().text];
      const rhs = this.parseExp();
      return ['assign', [first], [['binop', op, first, rhs]]];
    }
    if (this.at(',') || this.at('=')) {
      const targets = [first];
      while (this.at(',')) { this.next(); targets.push(this.parsePrefixExp()); }
      this.expect('=');
      const exprs = this.parseExplist();
      return ['assign', targets, exprs];
    }
    if (first[0] === 'call' || first[0] === 'mcall') {
      return ['callstat', first];
    }
    throw new ParseError(`token #${this.i}: expression inattendue '${first[0]}' en début d'instruction`);
  }
  trySkipTypeDecl() {
    const save = this.i;
    if (this.at('export')) {
      this.next();
      if (!this.at('type')) { this.i = save; return false; }
    }
    if (!this.at('type')) { this.i = save; return false; }
    this.next();
    if (this.cur().kind !== 'name') { this.i = save; return false; }
    this.next();
    if (this.at('<')) this.skipBalanced('<', '>');
    if (this.at('=')) { this.next(); this.skipType(); return true; }
    this.i = save;
    return false;
  }
  parseFuncbody() {
    this.expect('(');
    const params = [];
    let isvar = false;
    if (!this.at(')')) {
      while (true) {
        if (this.at('...')) {
          this.next();
          isvar = true;
          if (this.at(':')) { this.next(); this.skipType(); }
          break;
        }
        const pname = this.expectName();
        params.push(pname);
        if (this.at(':')) { this.next(); this.skipType(); }
        if (this.at(',')) { this.next(); continue; }
        break;
      }
    }
    this.expect(')');
    if (this.at(':')) { this.next(); this.skipType(); }
    const body = this.parseBlock(new Set(['end']));
    this.expect('end');
    return ['func', params, isvar, body];
  }
  parseExplist() {
    const exps = [this.parseExp()];
    while (this.at(',')) { this.next(); exps.push(this.parseExp()); }
    return exps;
  }
  parseExp() { return this.parseSubexp(0); }
  parseSubexp(limit) {
    let node;
    const ttext = this.cur().text;
    if (ttext === '-' || ttext === 'not' || ttext === '#') {
      const op = this.next().text;
      node = ['unop', op, this.parseSubexp(UNARY_PRIO)];
    } else {
      node = this.parseSimpleExp();
    }
    while (true) {
      const op = this.cur().text;
      const prio = Object.hasOwn(BINPRIO, op) ? BINPRIO[op] : null;
      if (prio === null || prio[0] <= limit) break;
      this.next();
      const rhs = this.parseSubexp(prio[1]);
      node = ['binop', op, node, rhs];
    }
    return node;
  }
  parseSimpleExp() {
    const t = this.cur();
    const tx = t.text;
    if (tx === 'nil') { this.next(); return ['nil']; }
    if (tx === 'true') { this.next(); return ['true']; }
    if (tx === 'false') { this.next(); return ['false']; }
    if (t.kind === 'num') { this.next(); return ['num', parseNumValue(tx)]; }
    if (t.kind === 'str') { this.next(); return ['str', latin1ToBytes(decodeQuoted(tx))]; }
    if (t.kind === 'lstr') { this.next(); return ['str', latin1ToBytes(decodeLong(tx))]; }
    if (t.kind === 'bstr') { this.next(); return this.parseInterp(tx); }
    if (tx === '...') { this.next(); return ['vararg']; }
    if (tx === 'function') { this.next(); return this.parseFuncbody(); }
    if (tx === '{') return this.parseTable();
    return this.parsePrefixExp();
  }
  parseInterp(raw) {
    const inner = raw.slice(1, -1);
    const n = inner.length;
    const parts = [];
    let lit = '';
    const flushLit = () => {
      if (lit) {
        parts.push(['str', latin1ToBytes(decodeEscapes(lit))]);
        lit = '';
      }
    };
    let i = 0;
    while (i < n) {
      const c = inner[i];
      if (c === '\\' && i + 1 < n) {
        lit += inner.slice(i, i + 2);
        i += 2;
        continue;
      }
      if (c === '{') {
        if (i + 1 < n && inner[i + 1] === '{') {
          lit += '\\{';
          i += 2;
          continue;
        }
        let depth = 0;
        let j = i;
        let closed = false;
        while (j < n) {
          const cj = inner[j];
          if (cj === '"' || cj === "'") {
            const q = cj;
            j++;
            while (j < n && inner[j] !== q) {
              if (inner[j] === '\\') j++;
              j++;
            }
          } else if (cj === '`') {
            j++;
            while (j < n && inner[j] !== '`') {
              if (inner[j] === '\\') j++;
              j++;
            }
          } else if (cj === '{') {
            depth++;
          } else if (cj === '}') {
            depth--;
            if (depth === 0) { closed = true; break; }
          }
          j++;
        }
        if (!closed || j >= n) throw new ParseError('interpolation non fermée');
        flushLit();
        const exprSrc = inner.slice(i + 1, j);
        const sub = new Parser(tokenize(exprSrc));
        const e = sub.parseExp();
        parts.push(['call', ['name', 'tostring'], [e]]);
        i = j + 1;
        continue;
      }
      lit += c;
      i++;
    }
    flushLit();
    if (parts.length === 0) return ['str', new Uint8Array(0)];
    let node = parts[0];
    for (let pi = 1; pi < parts.length; pi++) node = ['binop', '..', node, parts[pi]];
    return node;
  }
  parseTable() {
    this.expect('{');
    const fields = [];
    while (!this.at('}')) {
      if (this.at('[')) {
        this.next();
        const key = this.parseExp();
        this.expect(']');
        this.expect('=');
        const val = this.parseExp();
        fields.push([key, val]);
      } else if (this.cur().kind === 'name' && this.peek().text === '=') {
        const kname = this.next().text;
        this.next();
        const val = this.parseExp();
        fields.push([['str', latin1ToBytes(kname)], val]);
      } else {
        const val = this.parseExp();
        fields.push([null, val]);
      }
      if (this.cur().text === ',' || this.cur().text === ';') { this.next(); continue; }
      break;
    }
    this.expect('}');
    return ['table', fields];
  }
  parseArgs() {
    const t = this.cur();
    if (t.text === '(') {
      this.next();
      let args = [];
      if (!this.at(')')) args = this.parseExplist();
      this.expect(')');
      return args;
    }
    if (t.kind === 'str') { this.next(); return [['str', latin1ToBytes(decodeQuoted(t.text))]]; }
    if (t.kind === 'lstr') { this.next(); return [['str', latin1ToBytes(decodeLong(t.text))]]; }
    if (t.kind === 'bstr') { this.next(); return [this.parseInterp(t.text)]; }
    if (t.text === '{') return [this.parseTable()];
    throw new ParseError(`token #${this.i}: arguments d'appel attendus`);
  }
  parsePrefixExp() {
    const t = this.cur();
    let node;
    if (t.kind === 'name') {
      this.next();
      node = ['name', t.text];
    } else if (t.text === '(') {
      this.next();
      const e = this.parseExp();
      this.expect(')');
      node = ['paren', e];
    } else {
      throw new ParseError(`token #${this.i}: expression préfixe attendue, trouvé '${t.text}'`);
    }
    while (true) {
      if (this.at('.')) {
        this.next();
        const nm = this.expectName();
        node = ['index', node, ['str', latin1ToBytes(nm)]];
      } else if (this.at('[')) {
        this.next();
        const key = this.parseExp();
        this.expect(']');
        node = ['index', node, key];
      } else if (this.at(':')) {
        this.next();
        const nm = this.expectName();
        const args = this.parseArgs();
        node = ['mcall', node, nm, args];
      } else if (this.cur().text === '(' || this.cur().kind === 'str' || this.cur().kind === 'lstr' || this.cur().kind === 'bstr' || this.at('{')) {
        const args = this.parseArgs();
        node = ['call', node, args];
      } else break;
    }
    return node;
  }
}

// ======================================================================
// Compilateur AST -> bytecode (VM pile, locaux en boites pour closures)
// ======================================================================
const OPDEFS = {
  'CONST': 1, 'LOADNIL': 0, 'NOP': 0, 'LOADBOOL': 1,
  'LOAD_LOCAL': 1, 'STORE_LOCAL': 1, 'NEWLOCAL': 1,
  'LOAD_UP': 1, 'STORE_UP': 1, 'LOAD_BOX_LOCAL': 1, 'LOAD_BOX_UP': 1,
  'LOAD_GLOBAL': 1, 'STORE_GLOBAL': 1,
  'INDEX': 0, 'SETINDEX': 0, 'ROT3': 0, 'POP': 0,
  'CALL': 2, 'CALLV': 2, 'CALLM': 3, 'CALLMV': 3,
  'RETURN': 1, 'RETURNV': 1,
  'JMP': 1, 'JMPF_POP': 1, 'JMPF_KEEP': 1, 'JMPT_KEEP': 1,
  'EQ': 0, 'NE': 0, 'LT': 0, 'LE': 0, 'GT': 0, 'GE': 0,
  'ADD': 0, 'SUB': 0, 'MUL': 0, 'DIV': 0, 'IDIV': 0, 'MOD': 0, 'POW': 0,
  'CONCAT': 0, 'NEG': 0, 'NOT': 0, 'LEN': 0,
  'NEWTABLE': 0, 'SETTABLE': 0, 'MARK': 0, 'SETLISTV': 1,
  'ADJUST': 1, 'ADJUSTV': 2,
  'MAKEFUNC': 2,
  'VARARG': 1, 'VARARGM': 0,
  'FORBODY': 2, 'FORTEST': 4, 'FORINC': 3, 'CHECKNIL': 2,
  'FORGEN_ASSIGN': 'var',
};

const BINOP_OPCODE = Object.assign(Object.create(null), {
  '+': 'ADD', '-': 'SUB', '*': 'MUL', '/': 'DIV', '//': 'IDIV', '%': 'MOD',
  '^': 'POW', '..': 'CONCAT',
  '==': 'EQ', '~=': 'NE', '<': 'LT', '<=': 'LE', '>': 'GT', '>=': 'GE',
});

class Ctx {
  constructor(obf, parent) {
    this.obf = obf;
    this.parent = parent || null;
    this.scopes = [new Map()];
    this.proto = {
      code: [], consts: [], constmap: new Map(),
      nparams: 0, vararg: false,
      updescs: [], upmap: new Map(),
    };
    this.protoIdx = obf.protos.length;
    obf.protos.push(this.proto);
    this.nextSlot = 1;
    this.loops = [];
  }
  newSlot() {
    const s = this.nextSlot;
    this.nextSlot++;
    return s;
  }
  const(value) {
    const key = constKey(value);
    const m = this.proto.constmap;
    if (m.has(key)) return m.get(key);
    const idx = this.proto.consts.length;
    m.set(key, idx + 1); // indices 1-based alignés sur les tables Lua
    this.proto.consts.push(value);
    return idx + 1;
  }
  constInt(v) { return this.const(v); }
  emit(op, operands) {
    this.proto.code.push([op, operands ? operands.slice() : []]);
    return this.proto.code.length - 1;
  }
  emitJump(op, prefixOperands) {
    const prefix = prefixOperands || [];
    const idx = this.emit(op, [...prefix, 0]);
    return [idx, prefix.length];
  }
  flatPos(targetIdx) {
    let pos = 1;
    const code = this.proto.code;
    for (let k = 0; k < targetIdx; k++) pos += 1 + code[k][1].length;
    return pos;
  }
  patch(instrIdx, operandPos, targetIdx) {
    this.proto.code[instrIdx][1][operandPos] = this.flatPos(targetIdx);
  }
  addUp(desc) {
    const key = desc[0] + ':' + desc[1];
    const m = this.proto.upmap;
    if (m.has(key)) return m.get(key);
    const pos = this.proto.updescs.length;
    m.set(key, pos);
    this.proto.updescs.push(desc);
    return pos;
  }
  topScope() { return this.scopes[this.scopes.length - 1]; }
}

function resolve(ctx, name) {
  for (let s = ctx.scopes.length - 1; s >= 0; s--) {
    if (ctx.scopes[s].has(name)) return ['local', ctx.scopes[s].get(name)];
  }
  if (ctx.parent !== null) {
    const r = resolve(ctx.parent, name);
    if (r[0] === 'local') return ['up', ctx.addUp(['local', r[1]])];
    if (r[0] === 'up') return ['up', ctx.addUp(['up', r[1]])];
  }
  return ['global', ctx.const(latin1ToBytes(name))];
}

function isMultret(node) {
  return node[0] === 'call' || node[0] === 'mcall' || node[0] === 'vararg';
}

function compileExp(ctx, node) {
  const kind = node[0];
  if (kind === 'nil') {
    ctx.emit('LOADNIL');
  } else if (kind === 'true') {
    ctx.emit('LOADBOOL', [1]);
  } else if (kind === 'false') {
    ctx.emit('LOADBOOL', [0]);
  } else if (kind === 'num') {
    ctx.emit('CONST', [ctx.const(node[1])]);
  } else if (kind === 'str') {
    ctx.emit('CONST', [ctx.const(node[1])]);
  } else if (kind === 'name') {
    const r = resolve(ctx, node[1]);
    if (r[0] === 'local') ctx.emit('LOAD_LOCAL', [r[1]]);
    else if (r[0] === 'up') ctx.emit('LOAD_UP', [r[1]]);
    else ctx.emit('LOAD_GLOBAL', [r[1]]);
  } else if (kind === 'vararg') {
    if (!ctx.proto.vararg) throw new CompileError('... utilisé dans une fonction non-vararg');
    ctx.emit('VARARG', [1]);
  } else if (kind === 'paren') {
    compileExp(ctx, node[1]);
  } else if (kind === 'index') {
    compileExp(ctx, node[1]);
    compileExp(ctx, node[2]);
    ctx.emit('INDEX');
  } else if (kind === 'unop') {
    compileExp(ctx, node[2]);
    ctx.emit({ 'not': 'NOT', '-': 'NEG', '#': 'LEN' }[node[1]]);
  } else if (kind === 'binop') {
    const op = node[1];
    if (op === 'and') {
      compileExp(ctx, node[2]);
      const jf = ctx.emitJump('JMPF_KEEP');
      compileExp(ctx, node[3]);
      ctx.patch(jf[0], jf[1], ctx.proto.code.length);
    } else if (op === 'or') {
      compileExp(ctx, node[2]);
      const jt = ctx.emitJump('JMPT_KEEP');
      compileExp(ctx, node[3]);
      ctx.patch(jt[0], jt[1], ctx.proto.code.length);
    } else if (Object.hasOwn(BINOP_OPCODE, op)) {
      compileExp(ctx, node[2]);
      compileExp(ctx, node[3]);
      ctx.emit(BINOP_OPCODE[op]);
    } else {
      throw new CompileError(`opérateur binaire non supporté: ${op}`);
    }
  } else if (kind === 'call') {
    compileCall(ctx, node, 1);
  } else if (kind === 'mcall') {
    compileCall(ctx, node, 1);
  } else if (kind === 'table') {
    compileTable(ctx, node);
  } else if (kind === 'func') {
    compileFunc(ctx, node);
  } else {
    throw new CompileError(`expression non supportée: ${kind}`);
  }
}

function compileMultret(ctx, node) {
  if (node[0] === 'call' || node[0] === 'mcall') {
    compileCall(ctx, node, -1);
  } else if (node[0] === 'vararg') {
    if (!ctx.proto.vararg) throw new CompileError('... utilisé dans une fonction non-vararg');
    ctx.emit('VARARGM');
  } else {
    compileExp(ctx, node);
  }
}

function compileCall(ctx, node, nret) {
  const isMethod = node[0] === 'mcall';
  let args, prefix, opNorm, opVar;
  if (isMethod) {
    compileExp(ctx, node[1]);
    const keyidx = ctx.const(latin1ToBytes(node[2]));
    args = node[3];
    prefix = [keyidx];
    opNorm = 'CALLM'; opVar = 'CALLMV';
  } else {
    compileExp(ctx, node[1]);
    args = node[2];
    prefix = [];
    opNorm = 'CALL'; opVar = 'CALLV';
  }
  if (args.length > 0 && isMultret(args[args.length - 1])) {
    for (let ai = 0; ai < args.length - 1; ai++) compileExp(ctx, args[ai]);
    ctx.emit('MARK');
    compileMultret(ctx, args[args.length - 1]);
    ctx.emit(opVar, [...prefix, args.length - 1, nret]);
  } else {
    for (const a of args) compileExp(ctx, a);
    ctx.emit(opNorm, [...prefix, args.length, nret]);
  }
}

function compileTable(ctx, node) {
  const fields = node[1];
  ctx.emit('NEWTABLE');
  let pos = 1;
  for (let idx = 0; idx < fields.length; idx++) {
    const key = fields[idx][0];
    const val = fields[idx][1];
    const isLast = idx === fields.length - 1;
    if (key !== null) {
      compileExp(ctx, key);
      compileExp(ctx, val);
      ctx.emit('SETTABLE');
    } else if (isLast && isMultret(val)) {
      ctx.emit('MARK');
      compileMultret(ctx, val);
      ctx.emit('SETLISTV', [pos]);
    } else {
      ctx.emit('CONST', [ctx.constInt(pos)]);
      compileExp(ctx, val);
      ctx.emit('SETTABLE');
      pos++;
    }
  }
}

function compileFunc(ctx, node) {
  const params = node[1], isvar = node[2], body = node[3];
  const child = new Ctx(ctx.obf, ctx);
  child.proto.nparams = params.length;
  child.proto.vararg = isvar;
  for (const p of params) {
    const slot = child.newSlot();
    child.scopes[0].set(p, slot);
  }
  for (const st of body) compileStat(child, st);
  const code = child.proto.code;
  if (code.length === 0 || (code[code.length - 1][0] !== 'RETURN' && code[code.length - 1][0] !== 'RETURNV')) {
    child.emit('RETURN', [0]);
  }
  for (const [kind2, idx] of child.proto.updescs) {
    if (kind2 === 'local') ctx.emit('LOAD_BOX_LOCAL', [idx]);
    else ctx.emit('LOAD_BOX_UP', [idx]);
  }
  ctx.emit('MAKEFUNC', [child.protoIdx + 1, child.proto.updescs.length]);
  return child.protoIdx;
}

function compileExplistAdjust(ctx, exps, count) {
  if (exps.length === 0) {
    ctx.emit('ADJUST', [count]);
    return;
  }
  const last = exps[exps.length - 1];
  if (exps.length < count && isMultret(last)) {
    for (let ei = 0; ei < exps.length - 1; ei++) compileExp(ctx, exps[ei]);
    ctx.emit('MARK');
    compileMultret(ctx, last);
    ctx.emit('ADJUSTV', [count, exps.length - 1]);
  } else {
    for (const e of exps) compileExp(ctx, e);
    const delta = count - exps.length;
    if (delta !== 0) ctx.emit('ADJUST', [delta]);
  }
}

function compileStore(ctx, target) {
  const kind = target[0];
  if (kind === 'name') {
    const r = resolve(ctx, target[1]);
    if (r[0] === 'local') ctx.emit('STORE_LOCAL', [r[1]]);
    else if (r[0] === 'up') ctx.emit('STORE_UP', [r[1]]);
    else ctx.emit('STORE_GLOBAL', [r[1]]);
  } else if (kind === 'index') {
    compileExp(ctx, target[1]);
    compileExp(ctx, target[2]);
    ctx.emit('ROT3');
    ctx.emit('SETINDEX');
  } else {
    throw new CompileError(`cible d'assignation invalide: ${kind}`);
  }
}

function compileBlock(ctx, stats, initScope) {
  ctx.scopes.push(initScope ? new Map(initScope) : new Map());
  for (const st of stats) compileStat(ctx, st);
  ctx.scopes.pop();
}

function compileStat(ctx, node) {
  const kind = node[0];
  if (kind === 'do') {
    compileBlock(ctx, node[1]);
  } else if (kind === 'local') {
    const names = node[1], exprs = node[2];
    const slots = names.map(() => ctx.newSlot());
    for (const s of slots) ctx.emit('NEWLOCAL', [s]);
    if (exprs !== null) {
      compileExplistAdjust(ctx, exprs, names.length);
      for (let si = slots.length - 1; si >= 0; si--) ctx.emit('STORE_LOCAL', [slots[si]]);
    }
    for (let ni = 0; ni < names.length; ni++) ctx.topScope().set(names[ni], slots[ni]);
  } else if (kind === 'localfunc') {
    const slot = ctx.newSlot();
    ctx.emit('NEWLOCAL', [slot]);
    ctx.topScope().set(node[1], slot);
    compileExp(ctx, node[2]);
    ctx.emit('STORE_LOCAL', [slot]);
  } else if (kind === 'assign') {
    const targets = node[1], exprs = node[2];
    compileExplistAdjust(ctx, exprs, targets.length);
    for (let ti = targets.length - 1; ti >= 0; ti--) compileStore(ctx, targets[ti]);
  } else if (kind === 'callstat') {
    compileCall(ctx, node[1], 0);
  } else if (kind === 'return') {
    const exps = node[1];
    if (exps.length === 0) {
      ctx.emit('RETURN', [0]);
    } else if (exps.length === 1 && isMultret(exps[0])) {
      ctx.emit('MARK');
      compileMultret(ctx, exps[0]);
      ctx.emit('RETURNV', [0]);
    } else if (isMultret(exps[exps.length - 1])) {
      for (let ei = 0; ei < exps.length - 1; ei++) compileExp(ctx, exps[ei]);
      ctx.emit('MARK');
      compileMultret(ctx, exps[exps.length - 1]);
      ctx.emit('RETURNV', [exps.length - 1]);
    } else {
      for (const e of exps) compileExp(ctx, e);
      ctx.emit('RETURN', [exps.length]);
    }
  } else if (kind === 'break') {
    if (ctx.loops.length === 0) throw new CompileError('break hors boucle');
    const j = ctx.emitJump('JMP');
    ctx.loops[ctx.loops.length - 1].breaks.push(j);
  } else if (kind === 'continue') {
    if (ctx.loops.length === 0) throw new CompileError('continue hors boucle');
    const lc = ctx.loops[ctx.loops.length - 1];
    if (lc.cont_target !== null) {
      ctx.emit('JMP', [ctx.flatPos(lc.cont_target)]);
    } else {
      const j = ctx.emitJump('JMP');
      lc.cont_patches.push(j);
    }
  } else if (kind === 'while') {
    const cond = node[1], body = node[2];
    const ltest = ctx.proto.code.length;
    compileExp(ctx, cond);
    const jf = ctx.emitJump('JMPF_POP');
    const lc = { breaks: [], cont_patches: [], cont_target: ltest };
    ctx.loops.push(lc);
    compileBlock(ctx, body);
    ctx.loops.pop();
    ctx.emit('JMP', [ctx.flatPos(ltest)]);
    const lend = ctx.proto.code.length;
    ctx.patch(jf[0], jf[1], lend);
    for (const [bi, bp] of lc.breaks) ctx.patch(bi, bp, lend);
  } else if (kind === 'repeat') {
    const body = node[1], cond = node[2];
    const lbody = ctx.proto.code.length;
    const lc = { breaks: [], cont_patches: [], cont_target: null };
    ctx.loops.push(lc);
    ctx.scopes.push(new Map());
    for (const st of body) compileStat(ctx, st);
    const condStart = ctx.proto.code.length;
    for (const [ci, cp] of lc.cont_patches) ctx.patch(ci, cp, condStart);
    lc.cont_patches = [];
    compileExp(ctx, cond);
    ctx.scopes.pop();
    ctx.loops.pop();
    const jf = ctx.emitJump('JMPF_POP');
    ctx.patch(jf[0], jf[1], lbody);
    const lend = ctx.proto.code.length;
    for (const [bi, bp] of lc.breaks) ctx.patch(bi, bp, lend);
  } else if (kind === 'if') {
    const branches = node[1], elseBody = node[2];
    const endJumps = [];
    for (let idx = 0; idx < branches.length; idx++) {
      const cond = branches[idx][0], body = branches[idx][1];
      compileExp(ctx, cond);
      const jf = ctx.emitJump('JMPF_POP');
      compileBlock(ctx, body);
      const hasMore = idx < branches.length - 1 || elseBody !== null;
      if (hasMore) endJumps.push(ctx.emitJump('JMP'));
      ctx.patch(jf[0], jf[1], ctx.proto.code.length);
    }
    if (elseBody !== null) compileBlock(ctx, elseBody);
    const lend = ctx.proto.code.length;
    for (const [ji, jp] of endJumps) ctx.patch(ji, jp, lend);
  } else if (kind === 'fornum') {
    const varname = node[1], init = node[2], limit = node[3], step = node[4], body = node[5];
    compileExp(ctx, init);
    const hslot = ctx.newSlot();
    ctx.emit('NEWLOCAL', [hslot]);
    ctx.emit('STORE_LOCAL', [hslot]);
    compileExp(ctx, limit);
    const lslot = ctx.newSlot();
    ctx.emit('NEWLOCAL', [lslot]);
    ctx.emit('STORE_LOCAL', [lslot]);
    if (step !== null) compileExp(ctx, step);
    else ctx.emit('CONST', [ctx.constInt(1)]);
    const sslot = ctx.newSlot();
    ctx.emit('NEWLOCAL', [sslot]);
    ctx.emit('STORE_LOCAL', [sslot]);
    const vslot = ctx.newSlot();
    const ltest = ctx.proto.code.length;
    const ft = ctx.emitJump('FORTEST', [hslot, lslot, sslot]);
    ctx.emit('FORBODY', [hslot, vslot]);
    const lc = { breaks: [], cont_patches: [], cont_target: null };
    ctx.loops.push(lc);
    compileBlock(ctx, body, new Map([[varname, vslot]]));
    ctx.loops.pop();
    const lincr = ctx.proto.code.length;
    for (const [ci, cp] of lc.cont_patches) ctx.patch(ci, cp, lincr);
    ctx.emit('FORINC', [hslot, sslot, ctx.flatPos(ltest)]);
    const lend = ctx.proto.code.length;
    ctx.patch(ft[0], ft[1], lend);
    for (const [bi, bp] of lc.breaks) ctx.patch(bi, bp, lend);
  } else if (kind === 'forgen') {
    const names = node[1], exprs = node[2], body = node[3];
    const fslot = ctx.newSlot();
    const sslot = ctx.newSlot();
    const cslot = ctx.newSlot();
    for (const s of [fslot, sslot, cslot]) ctx.emit('NEWLOCAL', [s]);
    compileExplistAdjust(ctx, exprs, 3);
    ctx.emit('STORE_LOCAL', [cslot]);
    ctx.emit('STORE_LOCAL', [sslot]);
    ctx.emit('STORE_LOCAL', [fslot]);
    const visSlots = names.map(() => ctx.newSlot());
    const total = Math.max(1, names.length);
    const ltest = ctx.proto.code.length;
    ctx.emit('LOAD_LOCAL', [fslot]);
    ctx.emit('LOAD_LOCAL', [sslot]);
    ctx.emit('LOAD_LOCAL', [cslot]);
    ctx.emit('CALL', [2, total]);
    const ck = ctx.emitJump('CHECKNIL', [total - 1]);
    ctx.emit('FORGEN_ASSIGN', [total, cslot, names.length, ...visSlots]);
    const lc = { breaks: [], cont_patches: [], cont_target: ltest };
    ctx.loops.push(lc);
    const initScope = new Map();
    for (let ni = 0; ni < names.length; ni++) initScope.set(names[ni], visSlots[ni]);
    compileBlock(ctx, body, initScope);
    ctx.loops.pop();
    ctx.emit('JMP', [ctx.flatPos(ltest)]);
    const lend = ctx.proto.code.length;
    ctx.patch(ck[0], ck[1], lend);
    for (const [bi, bp] of lc.breaks) ctx.patch(bi, bp, lend);
  } else {
    throw new CompileError(`instruction non supportée: ${kind}`);
  }
}

function compileChunk(ast) {
  const obf = { protos: [] };
  const ctx = new Ctx(obf, null);
  ctx.proto.nparams = 0;
  ctx.proto.vararg = true;
  for (const st of ast) compileStat(ctx, st);
  const code = ctx.proto.code;
  if (code.length === 0 || (code[code.length - 1][0] !== 'RETURN' && code[code.length - 1][0] !== 'RETURNV')) {
    ctx.emit('RETURN', [0]);
  }
  return [obf.protos, 0];
}

// ======================================================================
// Sérialisation + chiffrement du blob bytecode
// ======================================================================
const PRESETS = {
  // ONYX v3 HARD : mode unique, toujours le maximum, execution volontairement
  // lourde (comme Luraph) : junk dans chaque handler reel, dechiffrement a
  // chaque usage (aucun cache), sauts dechiffres a chaque saut, NOPs denses,
  // 3 passes de chiffrement. Le lag est le prix de la protection.
  max: { decoy_slots: 800, decoy_protos: 80, decoy_branches: 600, junk: 6, chunk: 300, frag: 50, passes: 3 },
};

class BlobBuilder {
  constructor() { this.parts = []; }
  u8(v) { this.parts.push(Uint8Array.of(v & 0xff)); }
  bytes(u8) { this.parts.push(u8); }
  uvarint(n) {
    let x = n;
    while (true) {
      const b = x % 128;
      x = Math.floor(x / 128);
      if (x > 0) this.u8(b | 0x80);
      else { this.u8(b); return; }
    }
  }
  encS(n) {
    const nn = Math.trunc(n);
    const zz = nn >= 0 ? nn * 2 : -nn * 2 - 1;
    this.uvarint(zz);
  }
  build() {
    let len = 0;
    for (const p of this.parts) len += p.length;
    const out = new Uint8Array(len);
    let o = 0;
    for (const p of this.parts) { out.set(p, o); o += p.length; }
    return out;
  }
}

function cipher(data, seed, K) {
  let s = seed;
  let prev = 0;
  const out = new Uint8Array(data.length);
  for (let i = 0; i < data.length; i++) {
    const b = data[i];
    s = ((s % K.bm) * (s % K.bm) + s * K.bmul + K.ba + K.bb) % 65536;
    const c = (b + (Math.floor(s / 256) % 256) + prev) % 256;
    out[i] = c;
    prev = c;
    s = (s + c) % 65536;
  }
  return out;
}

// Chiffrement des constantes (strings tag 4 + textes de nombres tag 3) :
// cle derivee des indices finaux (proto, constante). Dechiffrement a
// l'usage dans la VM (_dstr) — les constantes ne sont jamais en clair.
function encConstBytes(bytes, pidx1, ci1, K) {
  let s = (pidx1 * K.cm1 + ci1 * K.cm2) % 65536;
  let prev = 0;
  const out = new Uint8Array(bytes.length);
  for (let i = 0; i < bytes.length; i++) {
    s = ((s % K.dm) * (s % K.dm) + s * K.dmul + K.da + K.db) % 65536;
    const k = Math.floor(s / 256) % 256;
    const c = (bytes[i] + k + prev) % 256;
    out[i] = c;
    prev = c;
  }
  return out;
}

// Operande-cible des instructions de saut (indices dans le tableau d'operandes).
const JUMP_OPERAND = Object.assign(Object.create(null), {
  JMP: 0, JMPF_POP: 0, JMPF_KEEP: 0, JMPT_KEEP: 0, FORTEST: 3, FORINC: 2, CHECKNIL: 1,
});

// Cle de chiffrement des cibles de saut : xorshift32 sur (secret, proto, position).
// Miroir exact du _jdec Lua emis (bit32).
function jumpKey(pidx1, pos1, secret, K) {
  // Arithmetique pure (compatible Lua 5.1 -> Luau) : tous les produits
  // restent < 2^53, donc exacts en double comme en entier Lua 5.4.
  // Constantes randomisees par build (K, choisies dans emitVM).
  let x = (secret + pidx1 * K.jm1 + pos1 * K.jm2) % 4294967296;
  x = (x * K.jl + K.ja) % 4294967296;
  x = (x * K.jl + K.ja) % 4294967296;
  x = (x * K.jl + K.ja) % 4294967296;
  return x;
}

function serialize(protosFinal, opcodeValues, mainPos1, jumpSecret, K) {
  const bb = new BlobBuilder();
  bb.uvarint(protosFinal.length);
  bb.uvarint(mainPos1);
  // Checksum du bytecode (anti-alteration v3) : melange, dans l'ordre
  // d'ecriture, l'index de chaque proto, les valeurs d'opcodes et les
  // operandes (sauts encore chiffres). Le loader emis recalcule la meme
  // valeur sur les tableaux charges et declenche _fault en cas d'ecart.
  let _h = 2166136261;
  const _mix = (x) => {
    _h = (_h * K.hm) % 4294967296;
    _h = (_h + (((x % 4294967296) + 4294967296) % 4294967296)) % 4294967296;
    _h = (_h + K.ha) % 4294967296;
  };
  for (let pidx0 = 0; pidx0 < protosFinal.length; pidx0++) {
    const p = protosFinal[pidx0];
    const pidx1 = pidx0 + 1;
    _mix(pidx1);
    bb.uvarint(p.nparams);
    bb.uvarint(p.vararg ? 1 : 0);
    bb.uvarint(p.updescs.length);
    for (const [k2, idx] of p.updescs) {
      bb.uvarint(k2 === 'local' ? 0 : 1);
      bb.uvarint(idx);
    }
    const consts = p.consts;
    bb.uvarint(consts.length);
    for (let ci0 = 0; ci0 < consts.length; ci0++) { const c = consts[ci0]; const ci1 = ci0 + 1;
      if (c === null) {
        bb.uvarint(0);
      } else if (c === true) {
        bb.uvarint(1);
      } else if (c === false) {
        bb.uvarint(2);
      } else if (c instanceof Uint8Array) {
        bb.uvarint(4);
        bb.uvarint(c.length);
        bb.bytes(encConstBytes(c, pidx1, ci1, K));
      } else {
        bb.uvarint(3);
        let numVal = c, isFloat = false;
        if (c instanceof FloatVal) { numVal = c.v; isFloat = true; }
        let txt;
        if (!Number.isFinite(numVal)) {
          txt = numVal > 0 ? '1e999' : '-1e999';
        } else {
          txt = String(numVal);
          if (isFloat && !/[.eE]/.test(txt)) txt += '.0';
        }
        const tb = latin1ToBytes(txt);
        bb.uvarint(tb.length);
        bb.bytes(encConstBytes(tb, pidx1, ci1, K));
      }
    }
    bb.uvarint(p.code.length);
    let fpos = 1;
    for (const [op, operands] of p.code) {
      bb.uvarint(opcodeValues.get(op));
      _mix(opcodeValues.get(op));
      const jtIdx = JUMP_OPERAND[op];
      for (let oi = 0; oi < operands.length; oi++) {
        let v = operands[oi];
        if (jtIdx !== undefined && oi === jtIdx) {
          v = (v + jumpKey(pidx1, fpos, jumpSecret, K)) % 4294967296;
        }
        _mix(v);
        bb.encS(v);
      }
      fpos += 1 + operands.length;
    }
  }
  return [bb.build(), _h];
}

function makeChunks(data, rng, chunkSize, fragLen, K) {
  const pool = [];
  for (let c = 33; c < 127; c++) if (c !== 34 && c !== 39 && c !== 92) pool.push(String.fromCharCode(c));
  const alpha = rng.sampleArray(pool, 85).join('');
  const rev = {};
  for (let i = 0; i < alpha.length; i++) rev[alpha[i]] = i;
  const tlqSeed = rng.randrange(0, 1 << 30);
  let tlq = (K.tb + tlqSeed) % 1048576;
  const chunks = [];
  for (let start = 0; start < data.length; start += chunkSize) {
    const chunk = data.subarray(start, Math.min(start + chunkSize, data.length));
    const ln = chunk.length;
    const padLen = (4 - (ln % 4)) % 4;
    const padded = new Uint8Array(ln + padLen);
    padded.set(chunk);
    const chars = [];
    for (let g = 0; g < padded.length; g += 4) {
      const v = (((padded[g] << 24) | (padded[g + 1] << 16) | (padded[g + 2] << 8) | padded[g + 3]) >>> 0);
      for (const power of [52200625, 614125, 7225, 85, 1]) {
        chars.push(alpha[Math.floor(v / power) % 85]);
      }
    }
    const text = chars.join('');
    const frags = [];
    for (let fi = 0; fi < text.length; fi += fragLen) frags.push(text.slice(fi, fi + fragLen));
    const n1 = rng.randrange(0, 67108864);
    const n2 = rng.randrange(0, 268435456);
    let tle = (n1 + n2 + tlq) % 4294967296;
    for (const b of chunk) tle = (Math.imul(tle, K.ckm) + b) >>> 0;
    chunks.push([n1, n2, frags, tle, ln]);
    tlq = (tle % 1048575) + 1;
  }
  return [alpha, rev, tlqSeed, chunks];
}

// ======================================================================
// Templates des handlers VM (Lua émis)
// ======================================================================
function _push(v) { return `_sp=_sp+1 _st[_sp]=${v}`; }
function _popTo(v) { return `local ${v}=_st[_sp]_st[_sp]=nil _sp=_sp-1`; }
function _callTail(nretVar) {
  return [
    `if ${nretVar}<0 then for _i=1,_r.n do _sp=_sp+1 _st[_sp]=_r[_i] end`,
    `else for _i=1,${nretVar} do _sp=_sp+1 _st[_sp]=_r[_i] end end`,
  ];
}

function _handlers() {
  const H = {};
  H['CONST'] = (a, b, c, d) => [
    `local _v=_cs[${a}]`,
    `if _ct[${a}]==4 then _v=_dstr(_v,_pidx,${a}) elseif _ct[${a}]==3 then _v=_tonum(_dstr(_v,_pidx,${a})) end`,
    `_sp=_sp+1 _st[_sp]=_v`];
  H['LOADNIL'] = (a, b, c, d) => ['_sp=_sp+1 _st[_sp]=nil'];
  H['NOP'] = (a, b, c, d) => ['_jx=_jx+_pc%97'];
  H['LOADBOOL'] = (a, b, c, d) => [_push(`(${a}~=0)`)];
  H['LOAD_LOCAL'] = (a, b, c, d) => [_push(`_loc[${a}][1]`)];
  H['STORE_LOCAL'] = (a, b, c, d) => [`_loc[${a}][1]=_st[_sp]_st[_sp]=nil _sp=_sp-1`];
  H['NEWLOCAL'] = (a, b, c, d) => [`_loc[${a}]={}`];
  H['LOAD_UP'] = (a, b, c, d) => [_push(`_up[${a}+1][1]`)];
  H['STORE_UP'] = (a, b, c, d) => [`_up[${a}+1][1]=_st[_sp]_st[_sp]=nil _sp=_sp-1`];
  H['LOAD_BOX_LOCAL'] = (a, b, c, d) => [_push(`_loc[${a}]`)];
  H['LOAD_BOX_UP'] = (a, b, c, d) => [_push(`_up[${a}+1]`)];
  H['LOAD_GLOBAL'] = (a, b, c, d) => [_push(`_E[_dstr(_cs[${a}],_pidx,${a})]`)];
  H['STORE_GLOBAL'] = (a, b, c, d) => [`_E[_dstr(_cs[${a}],_pidx,${a})]=_st[_sp]_st[_sp]=nil _sp=_sp-1`];
  H['INDEX'] = (a, b, c, d) => [
    'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    '_st[_sp]=_st[_sp][_k]'];
  H['SETINDEX'] = (a, b, c, d) => [
    'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    'local _t=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    '_t[_k]=_v'];
  H['ROT3'] = (a, b, c, d) => [
    'local _c1=_st[_sp]local _b1=_st[_sp-1]local _a1=_st[_sp-2]',
    '_st[_sp-2]=_b1 _st[_sp-1]=_c1 _st[_sp]=_a1'];
  H['POP'] = (a, b, c, d) => ['_st[_sp]=nil _sp=_sp-1'];
  H['CALL'] = (a, b, c, d) => [
    'local _ag={}',
    `for _i=1,${a} do _ag[_i]=_st[_sp-${a}+_i] end`,
    `local _fn=_st[_sp-${a}]`,
    `for _i=_sp-${a},_sp do _st[_i]=nil end`,
    `_sp=_sp-${a}-1`,
    `local _r=_pk(_fn(_U(_ag,1,${a})))`,
  ].concat(_callTail(b));
  H['CALLV'] = (a, b, c, d) => [
    'local _mv={} local _mn=0',
    'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
    '_sp=_sp-1',
    'local _ag={}',
    `for _i=1,_mn do _ag[${a}+_i]=_mv[_mn-_i+1] end`,
    `for _i=1,${a} do _ag[_i]=_st[_sp-${a}+_i] end`,
    `local _fn=_st[_sp-${a}]`,
    `for _i=_sp-${a},_sp do _st[_i]=nil end`,
    `_sp=_sp-${a}-1`,
    `local _r=_pk(_fn(_U(_ag,1,${a}+_mn)))`,
  ].concat(_callTail(b));
  H['CALLM'] = (a, b, c, d) => [
    `local _obj=_st[_sp-${b}]`,
    `local _fn=_obj[_dstr(_cs[${a}],_pidx,${a})]`,
    'local _ag={}',
    `for _i=1,${b} do _ag[_i]=_st[_sp-${b}+_i] end`,
    `for _i=_sp-${b},_sp do _st[_i]=nil end`,
    `_sp=_sp-${b}-1`,
    `local _r=_pk(_fn(_obj,_U(_ag,1,${b})))`,
  ].concat(_callTail(c));
  H['CALLMV'] = (a, b, c, d) => [
    'local _mv={} local _mn=0',
    'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
    '_sp=_sp-1',
    `local _obj=_st[_sp-${b}]`,
    `local _fn=_obj[_dstr(_cs[${a}],_pidx,${a})]`,
    'local _ag={}',
    `for _i=1,_mn do _ag[${b}+_i]=_mv[_mn-_i+1] end`,
    `for _i=1,${b} do _ag[_i]=_st[_sp-${b}+_i] end`,
    `for _i=_sp-${b},_sp do _st[_i]=nil end`,
    `_sp=_sp-${b}-1`,
    `local _r=_pk(_fn(_obj,_U(_ag,1,${b}+_mn)))`,
  ].concat(_callTail(c));
  H['RETURN'] = (a, b, c, d) => [
    `local _t={n=${a}}`,
    `for _i=${a},1,-1 do _t[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end`,
    'return _t'];
  H['RETURNV'] = (a, b, c, d) => [
    'local _mv={} local _mn=0',
    'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
    '_sp=_sp-1',
    `local _t={n=${a}+_mn}`,
    `for _i=1,${a} do _t[_i]=_st[_sp-${a}+_i] end`,
    `for _i=1,_mn do _t[${a}+_i]=_mv[_mn-_i+1] end`,
    'return _t'];
  H['JMP'] = (a, b, c, d) => [`_pc=_jdec(${a},_pidx,_pc-2)`];
  H['JMPF_POP'] = (a, b, c, d) => [
    'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    `if not _v then _pc=_jdec(${a},_pidx,_pc-2) end`];
  H['JMPF_KEEP'] = (a, b, c, d) => [`if not _st[_sp] then _pc=_jdec(${a},_pidx,_pc-2) else _st[_sp]=nil _sp=_sp-1 end`];
  H['JMPT_KEEP'] = (a, b, c, d) => [`if _st[_sp] then _pc=_jdec(${a},_pidx,_pc-2) else _st[_sp]=nil _sp=_sp-1 end`];
  for (const [name, sym] of [['EQ', '=='], ['NE', '~='], ['LT', '<'], ['LE', '<='],
                             ['GT', '>'], ['GE', '>='], ['ADD', '+'], ['SUB', '-'],
                             ['MUL', '*'], ['DIV', '/'], ['MOD', '%'], ['POW', '^'],
                             ['CONCAT', '..']]) {
    H[name] = (a, b, c, d) => [`_st[_sp-1]=_st[_sp-1]${sym}_st[_sp] _st[_sp]=nil _sp=_sp-1`];
  }
  H['IDIV'] = (a, b, c, d) => [
    '_st[_sp-1]=_floor(_st[_sp-1]/_st[_sp])',
    '_st[_sp]=nil _sp=_sp-1'];
  H['NEG'] = (a, b, c, d) => ['_st[_sp]=-_st[_sp]'];
  H['NOT'] = (a, b, c, d) => ['_st[_sp]=not _st[_sp]'];
  H['LEN'] = (a, b, c, d) => ['_st[_sp]=#_st[_sp]'];
  H['NEWTABLE'] = (a, b, c, d) => ['_sp=_sp+1 _st[_sp]={}'];
  H['SETTABLE'] = (a, b, c, d) => [
    'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
    '_st[_sp][_k]=_v'];
  H['MARK'] = (a, b, c, d) => ['_sp=_sp+1 _st[_sp]=_MK'];
  H['SETLISTV'] = (a, b, c, d) => [
    'local _mv={} local _mn=0',
    'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
    '_sp=_sp-1',
    'local _t=_st[_sp]',
    `for _i=1,_mn do _t[${a}+_i-1]=_mv[_mn-_i+1] end`];
  H['ADJUST'] = (a, b, c, d) => [
    `if ${a}>0 then for _i=1,${a} do _sp=_sp+1 _st[_sp]=nil end elseif ${a}<0 then _sp=_sp+${a} end`];
  H['ADJUSTV'] = (a, b, c, d) => [
    'local _mv={} local _mn=0',
    'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
    '_sp=_sp-1',
    'local _fx={}',
    `for _i=1,${b} do _fx[_i]=_st[_sp-${b}+_i] _st[_sp-${b}+_i]=nil end`,
    `_sp=_sp-${b}`,
    `for _i=1,${a} do`,
    ' _sp=_sp+1',
    ` if _i<=${b} then _st[_sp]=_fx[_i] elseif _i-${b}<=_mn then _st[_sp]=_mv[_mn-(_i-${b})+1] else _st[_sp]=nil end`,
    'end'];
  H['MAKEFUNC'] = (a, b, c, d) => [
    'local _ups={}',
    `for _i=${b},1,-1 do _ups[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end`,
    `_sp=_sp+1 _st[_sp]=function(...) local _r=_run(_pr[${a}],_ups,...) return _U(_r,1,_r.n) end`];
  H['VARARG'] = (a, b, c, d) => [
    `for _i=1,${a} do _sp=_sp+1 _st[_sp]=_av[_npar+_i] end`];
  H['VARARGM'] = (a, b, c, d) => [
    'for _i=_npar+1,_av.n do _sp=_sp+1 _st[_sp]=_av[_i] end'];
  H['FORBODY'] = (a, b, c, d) => [`_loc[${b}]={_loc[${a}][1]}`];
  H['FORTEST'] = (a, b, c, d) => [
    `if (_loc[${c}][1]>0 and _loc[${a}][1]>_loc[${b}][1]) or (_loc[${c}][1]<=0 and _loc[${a}][1]<_loc[${b}][1]) then _pc=_jdec(${d},_pidx,_pc-5) end`];
  H['FORINC'] = (a, b, c, d) => [
    `_loc[${a}][1]=_loc[${a}][1]+_loc[${b}][1] _pc=_jdec(${c},_pidx,_pc-4)`];
  H['CHECKNIL'] = (a, b, c, d) => [`if _st[_sp-${a}]==nil then _sp=_sp-${a}-1 _pc=_jdec(${b},_pidx,_pc-3) end`];
  H['FORGEN_ASSIGN'] = (a, b, c, d) => [
    'local _vs={}',
    `for _i=1,${c} do _vs[_i]=_cd[_pc] _pc=_pc+1 end`,
    'local _vl={}',
    `for _i=${a},1,-1 do _vl[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end`,
    `_loc[${b}]={_vl[1]}`,
    `for _i=1,${c} do _loc[_vs[_i]]={_vl[_i]} end`];
  return H;
}

// ======================================================================
// Lignes de junk + expressions leurres
// ======================================================================
function _junkLines(rng, count, decoySlotIds) {
  const lines = [];
  const letters = 'abcdefghijklmnopqrstuvwxyz';
  for (let i = 0; i < count; i++) {
    let jv = '_';
    const nl = rng.randint(2, 4);
    for (let c = 0; c < nl; c++) jv += letters[rng.randrange(26)];
    jv += String(rng.randint(0, 99));
    const kind = rng.randrange(7);
    if (kind === 0) {
      lines.push(`local ${jv}=(_pc*${rng.randint(2, 97)}+${rng.randint(0, 65535)})%65536 _jx=_jx+${jv}%${rng.randint(2, 251)}`);
    } else if (kind === 1) {
      lines.push(`_jx=_jx+_pc%${rng.randint(2, 251)}`);
    } else if (kind === 2) {
      lines.push(`_jk[#_jk+1]=_pc%${rng.randint(2, 251)} if #_jk>24 then _jk={} end`);
    } else if (kind === 3 && decoySlotIds && decoySlotIds.length > 0) {
      lines.push(`local ${jv}=_S[${rng.choice(decoySlotIds)}]`);
    } else if (kind === 4) {
      lines.push('if _jx==_jx then _jx=_jx+0 end');
    } else if (kind === 5) {
      lines.push(`local ${jv}=#_jk+_pc%${rng.randint(2, 251)}`);
    } else {
      lines.push(`_jx=(_jx*33+${rng.randint(1, 65535)})%65536`);
    }
  }
  return lines;
}

function _decoyExpr(rng) {
  const k = rng.randrange(8);
  if (k === 0) return String(rng.randint(-100000, 1000000));
  if (k === 1) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789_';
    const kk = rng.randint(3, 18);
    let s = '';
    for (let i = 0; i < kk; i++) s += chars[rng.randrange(chars.length)];
    return "'" + s + "'";
  }
  if (k === 2) return rng.choice(['true', 'false']);
  if (k === 3) return `function() return ${rng.randint(-1000, 1000)} end`;
  if (k === 4) {
    const nn = rng.randint(1, 6);
    const parts = [];
    for (let i = 0; i < nn; i++) parts.push(String(rng.randint(0, 999)));
    return '{' + parts.join(',') + '}';
  }
  if (k === 5) return rng.choice(['string', 'math', 'table', 'print', 'pairs', 'select', 'type', 'tostring']);
  if (k === 6) return (rng.random() * 1000).toFixed(6);
  return `(${rng.randint(0, 100000)}*${rng.randint(2, 99)}+${rng.randint(0, 999)})%65536`;
}

// ======================================================================
// Émetteur Lua (style Luraph : slots numériques + dispatcher géant)
// ======================================================================
// Insere des constantes leurres dans un proto reel et remappe les operands
// qui referencent les constantes (CONST, LOAD/STORE_GLOBAL, CALLM/CALLMV).
function interleaveConsts(p, rng) {
  const newConsts = [];
  const map = new Map();
  const decoyConst = () => {
    const r = rng.randrange(0, 6);
    if (r === 0) return rng.randint(-100000, 1000000);
    if (r === 1) return new FloatVal(rng.randrange(0, 100000) / 1000);
    if (r === 2) {
      const L2 = 'abcdefghijklmnopqrstuvwxyz_';
      const n = rng.randint(3, 14);
      let s = '';
      for (let i = 0; i < n; i++) s += L2[rng.randrange(L2.length)];
      return latin1ToBytes(s);
    }
    if (r === 3) return null;
    if (r === 4) return rng.randrange(2) === 1;
    return rng.randint(0, 255);
  };
  p.consts.forEach((c, idx0) => {
    if (rng.random() < 0.30) {
      newConsts.push(decoyConst());
      if (rng.random() < 0.30) newConsts.push(decoyConst());
    }
    newConsts.push(c);
    map.set(idx0 + 1, newConsts.length);
  });
  if (rng.random() < 0.5) newConsts.push(decoyConst());
  for (const instr of p.code) {
    const op = instr[0];
    if (op === 'CONST' || op === 'LOAD_GLOBAL' || op === 'STORE_GLOBAL' || op === 'CALLM' || op === 'CALLMV') {
      instr[1][0] = map.get(instr[1][0]);
    }
  }
  p.consts = newConsts;
  p.constmap = new Map();
}

// Renommage d'identifiants par build : chaque nom interne recoit un nom
// aleatoire en "_Lettres_Nombre" (underscore interne = jamais confondu avec
// les variables de junk, qui n'ont pas d'underscore interne).
const RENAME_NAMES = [
  '_S', '_E', '_byte', '_char', '_floor', '_concat', '_U', '_sel', '_tonum', '_err',
  '_c', '_alpha', '_rev', '_ch', '_tlq', '_bs', '_bp', '_rd', '_rs', '_rstr', '_dstr',
  '_pr', '_np', '_main', '_opc', '_pk', '_MK', '_run', '_r', '_st8',
  '_cd', '_cs', '_ct', '_loc', '_up', '_av', '_npar', '_pidx', '_st', '_sp', '_pc', '_op',
  '_jk', '_jx', '_a', '_b', '_d', '_ag', '_fn', '_obj', '_mv', '_mn', '_t', '_v', '_k',
  '_fx', '_ups', '_vs', '_vl', '_i', '_c1', '_b1', '_a1',
  '_ci', '_e', '_s', '_fi', '_gi', '_go', '_bm', '_tle', '_bi', '_pv', '_sh', '_ln', '_o',
  '_pi', '_fl', '_nup', '_nc', '_tg', '_ncd', '_opv', '_oc', '_o1', '_o2', '_o3', '_j', '_p', '_jdec', '_JK', '_fault', '_x', '_dc', '_dcn', '_jo', '_ck',
];

function randomIdent(rng, taken) {
  const letters = 'abcdefghijklmnopqrstuvwxyz';
  let name;
  do {
    name = '_';
    const n1 = rng.randint(3, 6);
    for (let i = 0; i < n1; i++) name += letters[rng.randrange(26)];
    name += '_';
    const n2 = rng.randint(2, 4);
    for (let i = 0; i < n2; i++) name += letters[rng.randrange(26)];
    if (rng.random() < 0.4) name += String(rng.randint(0, 99));
  } while (taken.has(name));
  taken.add(name);
  return name;
}

// Remplace les identifiants internes (hors litteraux '...' — les litteraux
// emis ne contiennent ni quote ni backslash, donc pas d'echappement a gerer).
function renameIdents(text, map) {
  let out = '';
  let i = 0;
  const n = text.length;
  let inStr = false;
  while (i < n) {
    const ch = text[i];
    if (inStr) {
      out += ch;
      if (ch === "'") inStr = false;
      i++;
      continue;
    }
    if (ch === "'") { inStr = true; out += ch; i++; continue; }
    if (ch === '_') {
      let j = i + 1;
      while (j < n) {
        const cc = text.charCodeAt(j);
        const isId = (cc >= 65 && cc <= 90) || (cc >= 97 && cc <= 122) || (cc >= 48 && cc <= 57) || cc === 95;
        if (!isId) break;
        j++;
      }
      const id = text.slice(i, j);
      out += (map.has(id) ? map.get(id) : id);
      i = j;
      continue;
    }
    out += ch;
    i++;
  }
  return out;
}

// Insere des NOP (sans effet) aux
// frontieres d'instructions des protos reels, puis remappe les cibles de
// saut (positions plates) en consequence. Le bytecode reel devient ainsi
// indiscernable des instructions factices pour un desassembleur statique.
function insertJunkOps(p, rng) {
  const code = p.code;
  const n = code.length;
  if (n < 6) return;
  const starts = [];
  let pos = 1;
  for (const instr of code) { starts.push(pos); pos += 1 + instr[1].length; }
  const endPos = pos;
  const posToIdx = new Map();
  starts.forEach((s, i) => posToIdx.set(s, i));
  posToIdx.set(endPos, n);
  const insertAt = new Map();
  for (let i = 0; i < n; i++) {
    if (rng.random() < 0.30) {
      insertAt.set(i, rng.random() < 0.4 ? 3 : 2);
    }
  }
  if (insertAt.size === 0) return;
  const newCode = [];
  const idxMap = new Array(n + 1);
  for (let i = 0; i < n; i++) {
    const cnt = insertAt.get(i) || 0;
    for (let k = 0; k < cnt; k++) { newCode.push(['NOP', []]); }
    idxMap[i] = newCode.length;
    newCode.push(code[i]);
  }
  idxMap[n] = newCode.length;
  const newStarts = [];
  let npos = 1;
  for (const instr of newCode) { newStarts.push(npos); npos += 1 + instr[1].length; }
  const newEndPos = npos;
  for (const instr of code) {
    const jt = JUMP_OPERAND[instr[0]];
    if (jt !== undefined) {
      const oldIdx = posToIdx.get(instr[1][jt]);
      if (oldIdx === undefined) throw new Error('insertJunkOps: cible de saut invalide ' + instr[1][jt]);
      instr[1][jt] = oldIdx < n ? newStarts[idxMap[oldIdx]] : newEndPos;
    }
  }
  p.code = newCode;
}

function emitVM(protosReal, mainOld, cfg, rng, presetName) {
  const handlers = _handlers();
  const opNames = Object.keys(OPDEFS);
  const opcodeValues = new Map();
  const sampledVals = rng.sampleRange(100000, 1000000, opNames.length);
  opNames.forEach((n, i) => opcodeValues.set(n, sampledVals[i]));
  const usedVals = new Set(opcodeValues.values());
  const decoyVals = [];
  const pool = rng.sampleRange(100000, 1000000, cfg.decoy_branches + usedVals.size + 16);
  for (const v of pool) {
    if (!usedVals.has(v)) decoyVals.push(v);
    if (decoyVals.length >= cfg.decoy_branches) break;
  }

  // Constantes de chiffrement randomisees par build (ONYX v3 anti-analyse :
  // plus aucune constante magique fixe a retrouver par grep ; le loader emis
  // recoit les memes valeurs). Plages choisies pour des produits < 2^53.
  const K = {
    bm: rng.randint(100, 900), bmul: rng.randint(100, 5000), ba: rng.randint(0, 65535), bb: rng.randint(0, 65535),
    cm1: rng.randint(1000, 99999), cm2: rng.randint(1000, 99999),
    dm: rng.randint(100, 900), dmul: rng.randint(100, 5000), da: rng.randint(0, 65535), db: rng.randint(0, 65535),
    jm1: (rng.randrange(2147483648) * 2 + 1) % 4294967296, jm2: rng.randint(1000, 999999),
    jl: rng.randint(50000, 1048575) * 2 + 1, ja: rng.randrange(2147483648),
    hm: rng.randint(50000, 1048575) * 2 + 1, ha: rng.randrange(2147483648),
    ckm: rng.randint(50000, 1048575) * 2 + 1, tb: rng.randrange(1048576),
    sb: rng.randint(0, 65520), sm: rng.randint(3, 1000),
    sc1: rng.randint(0, 65520), sc2: rng.randint(0, 65520), sc3: rng.randint(0, 65520),
  };

  // protos decoy
  const decoys = [];
  for (let d = 0; d < cfg.decoy_protos; d++) {
    const code = [];
    const nInstr = rng.randint(5, 60);
    for (let i2 = 0; i2 < nInstr; i2++) {
      const op = rng.choice(opNames);
      const nops = OPDEFS[op];
      let operands;
      if (nops === 'var') {
        const nv = rng.randint(0, 4);
        operands = [rng.randint(1, 3), rng.randint(0, 40), nv];
        for (let i3 = 0; i3 < nv; i3++) operands.push(rng.randint(0, 40));
      } else {
        operands = [];
        for (let i3 = 0; i3 < nops; i3++) operands.push(rng.randint(-10, 2000));
      }
      code.push([op, operands]);
    }
    const consts = [];
    const nConsts = rng.randint(0, 8);
    const letters2 = 'abcdefghijklmnopqrstuvwxyz_';
    for (let i2 = 0; i2 < nConsts; i2++) {
      if (rng.randrange(2) === 0) {
        consts.push(rng.randint(-1000, 100000));
      } else {
        let s = '';
        const kk = rng.randint(2, 12);
        for (let i3 = 0; i3 < kk; i3++) s += letters2[rng.randrange(letters2.length)];
        consts.push(latin1ToBytes(s));
      }
    }
    decoys.push({ code, consts, nparams: rng.randint(0, 3), vararg: rng.random() < 0.5, updescs: [] });
  }

  for (const p of protosReal) interleaveConsts(p, rng);
  for (const p of protosReal) insertJunkOps(p, rng);

  const allProtos = protosReal.concat(decoys);
  const order = allProtos.map((_, i) => i);
  rng.shuffle(order);
  const finalIndex = new Map();
  order.forEach((old, nw) => finalIndex.set(old, nw));
  const finalProtos = order.map(old => allProtos[old]);
  for (const p of protosReal) {
    for (const instr of p.code) {
      if (instr[0] === 'MAKEFUNC') {
        const old = instr[1][0] - 1;
        instr[1][0] = finalIndex.get(old) + 1;
      }
    }
  }
  const mainPos1 = finalIndex.get(mainOld) + 1;

  const jumpSecret = rng.randrange(0, 4294967296);
  const [blob, codeHash] = serialize(finalProtos, opcodeValues, mainPos1, jumpSecret, K);
  const seeds = [];
  for (let i = 0; i < cfg.passes; i++) seeds.push(rng.randrange(65536));
  let data = blob;
  for (const sd of seeds) data = cipher(data, sd, K);
  const [alpha, rev, tlqSeed, chunks] = makeChunks(data, rng, cfg.chunk, cfg.frag, K);

  // slots
  const slotPlan = [
    ['byte', 'string.byte'], ['char', 'string.char'], ['floor', 'math.floor'],
    ['concat', 'table.concat'], ['unpack', 'table.unpack or unpack'],
    ['select', 'select'], ['tonumber', 'tonumber'], ['err', 'error'], ['E', '_E'],
  ];
  seeds.forEach((sd, i) => slotPlan.push(['seed' + i, String(sd)]));
  slotPlan.push(['tlq', String(tlqSeed)]);
  slotPlan.push(['jkey', String(jumpSecret)]);
  const decoySlotIds = [];
  const slotIds = rng.sampleRange(1, 1000000, slotPlan.length + cfg.decoy_slots);
  const slotMap = {};
  const assignLines = [];
  slotPlan.forEach(([key, expr], i) => {
    slotMap[key] = slotIds[i];
    assignLines.push(`_S[${slotIds[i]}]=${expr}`);
  });
  for (let i = 0; i < cfg.decoy_slots; i++) {
    const sid = slotIds[slotPlan.length + i];
    decoySlotIds.push(sid);
    assignLines.push(`_S[${sid}]=${_decoyExpr(rng)}`);
  }
  rng.shuffle(assignLines);

  function sim(seed, calls, K) {
    let s = seed;
    const out = [];
    for (const dcall of calls) {
      s = (s * K.sm + dcall) % 65521;
      out.push(s);
    }
    return out;
  }
  const ca = sim(K.sb, [K.sc1], K)[0];
  const cb = sim(K.sb, [K.sc2], K)[0];
  const cc = sim(K.sb, [K.sc1, K.sc3], K)[1];

  // ---- bootstrap aplati (machine a etats a transitions melangees),
  // ---- dispatcher en arbre binaire, identifiants randomises,
  // ---- sortie sur une seule ligne, zero commentaire.
  // NB : toutes les variables du bootstrap sont predeclarees (ligne unique
  // plus bas) ; les blocs ne font que des assignations, jamais de `local`
  // au niveau superieur (sinon portee limitee au bloc de l'etat).
  const B = [];
  const blk = (...ls) => { B.push(ls); };

  blk('_S={}', '_E=(_ENV or (getfenv and getfenv()) or _G)', ...assignLines);

  {
    const bLocal = [];
    for (const [key, local] of [['byte', '_byte'], ['char', '_char'], ['floor', '_floor'],
                                ['concat', '_concat'], ['unpack', '_U'], ['select', '_sel'],
                                ['tonumber', '_tonum'], ['err', '_err'], ['jkey', '_JK']]) {
      bLocal.push(`${local}=_S[${slotMap[key]}]`);
    }
    blk(...bLocal);
  }

  blk(
    '_c=(function()' +
    `local function m(x)local s=x return function(d)s=(s*${K.sm}+d)%65521 return s end end ` +
    `local f=m(${K.sb})local g=m(${K.sb})local h=f local a=f(${K.sc1})local b=g(${K.sc2})local c=f(${K.sc3}) ` +
    `return (h==f)and(f~=g)and a==${ca} and b==${cb} and c==${cc} ` +
    'end)()',
    '_fault=not _c'
  );

  blk(`_alpha='${alpha}'`, '_rev={}for _i=1,#_alpha do _rev[_byte(_alpha,_i)]=_i-1 end');

  {
    const bCh = ['_ch={'];
    for (const [n1, n2, frags, chk, ln] of chunks) {
      bCh.push(`{${n1},${n2},{`);
      for (const fr of frags) bCh.push(`'${fr}',`);
      bCh.push(`},${chk},${ln}},`);
    }
    bCh.push('}');
    blk(...bCh);
  }

  blk(
    `_tlq=(${K.tb}+_S[${slotMap['tlq']}])%1048576`,
    '_bs={}',
    'for _ci=1,#_ch do',
    'local _e=_ch[_ci]',
    "local _s=''",
    'for _fi=1,#_e[3] do _s=_s.._e[3][_fi] end',
    'local _bm={}',
    'for _gi=1,#_s,5 do',
    'local _v=0',
    'for _go=0,4 do _v=_v*85+_rev[_byte(_s,_gi+_go)] end',
    '_bm[#_bm+1]=_floor(_v/16777216)%256',
    '_bm[#_bm+1]=_floor(_v/65536)%256',
    '_bm[#_bm+1]=_floor(_v/256)%256',
    '_bm[#_bm+1]=_v%256',
    'end',
    'local _tle=(_e[1]+_e[2]+_tlq)%4294967296',
    `for _bi=1,_e[5] do _tle=(_tle*${K.ckm}+_bm[_bi])%4294967296 end`,
    "if _tle~=_e[4] then _err('',0) end",
    "for _bi=_e[5]+1,#_bm do if _bm[_bi]~=0 then _err('',0) end end",
    'for _bi=1,_e[5] do _bs[#_bs+1]=_bm[_bi] end',
    '_tlq=(_tle%1048575)+1',
    'end'
  );

  // Canaris d'environnement : les fonctions natives extraites des slots
  // doivent avoir le comportement des vraies. Le booleen _ck conditionne
  // la constante de dechiffrement du blob juste en dessous.
  blk("_ck=(_c and _char(65)=='A' and _byte('A')==65 and _floor(3.7)==3 and _floor(-3.2)==-4 and _tonum('0x1F')==31 and _sel('#',1,nil,3)==3 and _concat({'a','b'},'')=='ab')");

  {
    const bDec = [];
    for (let pi = seeds.length - 1; pi >= 0; pi--) {
      const sid = slotMap['seed' + pi];
      bDec.push(`do local _st=_S[${sid}]%65536 local _pv=0`);
      bDec.push(`for _i=1,#_bs do _st=((_st%${K.bm})*(_st%${K.bm})+_st*${K.bmul}+${K.ba}+(_ck and ${K.bb} or ${(K.bb + 15) % 65536}))%65536`);
      bDec.push('local _b=_bs[_i] _bs[_i]=(_b-_floor(_st/256)%256-_pv)%256 _pv=_b _st=(_st+_b)%65536 end');
      bDec.push('end');
    }
    blk(...bDec);
  }

  blk(
    '_bp=1',
    '_rd=function() local _v=0 local _sh=1 while true do local _b=_bs[_bp] _bp=_bp+1 _v=_v+(_b%128)*_sh _sh=_sh*128 if _b<128 then break end end return _v end',
    '_rs=function() local _v=_rd() if _v%2==0 then return _v/2 else return -((_v+1)/2) end end',
    "_rstr=function() local _ln=_rd() local _s='' for _i=1,_ln do _s=_s.._char(_bs[_bp]) _bp=_bp+1 end return _s end"
  );

  blk(
    '_dstr=function(_s,_pi,_ci)',
    `local _st=(_pi*${K.cm1}+_ci*${K.cm2})%65536`,
    'local _pv=0',
    "local _o=''",
    'for _i=1,#_s do',
    `_st=((_st%${K.dm})*(_st%${K.dm})+_st*${K.dmul}+${K.da}+${K.db})%65536`,
    'local _b=_byte(_s,_i)',
    '_o=_o.._char((_b-_floor(_st/256)%256-_pv)%256)',
    '_pv=_b',
    'end',
    'return _o',
    'end',
    '_jdec=function(_e,_pi,_pos)',
    `local _x=(_JK+_pi*${K.jm1}+_pos*${K.jm2})%4294967296`,
    `_x=(_x*${K.jl}+${K.ja})%4294967296`,
    `_x=(_x*${K.jl}+${K.ja})%4294967296`,
    `_x=(_x*${K.jl}+${K.ja})%4294967296`,
    'return (_e-_x)%4294967296',
    'end'
  );

  {
    const bL = ['_pr={}', '_np=_rd() _main=_rd()', '_opc={}', '_jo={}'];
    for (const opn of opNames) {
      const oc = OPDEFS[opn] === 'var' ? -1 : OPDEFS[opn];
      bL.push(`_opc[${opcodeValues.get(opn)}]=${oc}`);
      if (JUMP_OPERAND[opn] !== undefined) bL.push(`_jo[${opcodeValues.get(opn)}]=${JUMP_OPERAND[opn]}`);
    }
    blk(...bL);
  }

  blk(
    'for _pi=1,_np do',
    'local _npar=_rd() local _fl=_rd() local _nup=_rd()',
    'for _i=1,_nup do _rd() _rd() end',
    'local _nc=_rd() local _cs={} local _ct={}',
    'for _i=1,_nc do',
    'local _tg=_rd() _ct[_i]=_tg',
    'if _tg==1 then _cs[_i]=true elseif _tg==2 then _cs[_i]=false elseif _tg==3 or _tg==4 then _cs[_i]=_rstr() end',
    'end',
    'local _ncd=_rd() local _cd={}',
    'for _i=1,_ncd do',
    'local _opv=_rd() _cd[#_cd+1]=_opv',
    'local _oc=_opc[_opv]',
    "if _oc==nil then _err('',0) end",
    'if _oc<0 then',
    'local _o1=_rs() local _o2=_rs() local _o3=_rs()',
    '_cd[#_cd+1]=_o1 _cd[#_cd+1]=_o2 _cd[#_cd+1]=_o3',
    'for _j=1,_o3 do _cd[#_cd+1]=_rs() end',
    'else',
    'for _j=1,_oc do _cd[#_cd+1]=_rs() end',
    'end',
    'end',
    '_pr[_pi]={_cd,_cs,_npar,_fl,_ct,_pi}',
    'end'
  );

  // Anti-alteration v3 : checksum du bytecode charge compare a la valeur
  // du build (meme algorithme que dans serialize). Ecart => _fault silencieux.
  blk(
    'do local _h=2166136261 for _px=1,_np do',
    `_h=(_h*${K.hm})%4294967296 _h=(_h+_px)%4294967296 _h=(_h+${K.ha})%4294967296`,
    'local _cdx=_pr[_px][1] local _ix=1',
    'while _ix<=#_cdx do',
    'local _ox=_cdx[_ix] _ix=_ix+1',
    `_h=(_h*${K.hm})%4294967296 _h=(_h+((_ox%4294967296)+4294967296)%4294967296)%4294967296 _h=(_h+${K.ha})%4294967296`,
    'local _ocx=_opc[_ox] local _nvx=0 if _ocx<0 then _nvx=3+_cdx[_ix+2] else _nvx=_ocx end',
    `for _jx2=1,_nvx do local _vx=_cdx[_ix] _ix=_ix+1 _h=(_h*${K.hm})%4294967296 _h=(_h+((_vx%4294967296)+4294967296)%4294967296)%4294967296 _h=(_h+${K.ha})%4294967296 end`,
    'end end',
    `if _h~=${codeHash} then _fault=true end`,
    'end'
  );

  blk(
    "_pk=function(...) return {n=_sel('#',...),...} end",
    '_MK={}'
  );

  {
    const bRun = [
      '_run=function(_p,_up,...)',
      'local _cd=_p[1] local _cs=_p[2] local _npar=_p[3] local _ct=_p[5] local _pidx=_p[6]',
      'local _av=_pk(...)',
      'local _loc={}',
      'for _i=1,_npar do _loc[_i]={_av[_i]} end',
      'local _st={} local _sp=0 local _pc=1',
      'local _jk={} local _jx=0',
      'if _fault then return {n=0} end',
      'while true do',
      'local _op=_cd[_pc] _pc=_pc+1',
    ];
    const shuffledOps = opNames.slice();
    rng.shuffle(shuffledOps);
    const names4 = ['_a', '_b', '_c', '_d'];
    const items = [];
    shuffledOps.forEach(op => items.push({ v: opcodeValues.get(op), op }));
    decoyVals.forEach(v => items.push({ v, op: null }));
    items.sort((x, y) => x.v - y.v);
    const emitNode = (lo, hi) => {
      if (hi - lo === 1) {
        const it = items[lo];
        bRun.push(`if _op==${it.v} then`);
        if (it.op !== null) {
          bRun.push(..._junkLines(rng, cfg.junk, decoySlotIds));
          const nops = OPDEFS[it.op];
          const fetchN = nops === 'var' ? 3 : nops;
          for (let fi = 0; fi < fetchN; fi++) bRun.push(`local ${names4[fi]}=_cd[_pc]_pc=_pc+1`);
          let body = handlers[it.op](names4[0], names4[1], names4[2], names4[3]);
          if (typeof body === 'string') body = [body];
          body = body.map((ln) => {
            const pre = '_sp=_sp+1 _st[_sp]=';
            if (!ln.startsWith(pre)) return ln;
            const expr = ln.slice(pre.length);
            if (expr.includes('_st[') || expr.includes('_sp')) return ln;
            const roll = rng.random();
            if (roll < 0.4) return ln;
            if (roll < 0.7) return `_st[_sp+1]=${expr} _sp=_sp+1`;
            let jv = '_';
            const nl2 = rng.randint(2, 4);
            for (let q = 0; q < nl2; q++) jv += 'abcdefghijklmnopqrstuvwxyz'[rng.randrange(26)];
            jv += String(rng.randint(0, 99));
            return `local ${jv}=${expr} _sp=_sp+1 _st[_sp]=${jv}`;
          });
          bRun.push(...body);
        } else {
          bRun.push(..._junkLines(rng, rng.randint(2, 4), decoySlotIds));
          bRun.push('_jx=_jx+_pc%97');
        }
        bRun.push("else _err('',0) end");
        return;
      }
      const mid = (lo + hi) >> 1;
      bRun.push(`if _op<${items[mid].v} then`);
      emitNode(lo, mid);
      bRun.push('else');
      emitNode(mid, hi);
      bRun.push('end');
    };
    emitNode(0, items.length);
    bRun.push('end');
    bRun.push('end');
    blk(...bRun);
  }

  blk('_r=_run(_pr[_main],{},...)', 'return _U(_r,1,_r.n)');

  // ---- assemblage : etats melanges, identifiants randomises, une ligne ----
  const stateIds = rng.sampleRange(11, 999999, B.length);
  const L = [];
  L.push('local _S,_E,_byte,_char,_floor,_concat,_U,_sel,_tonum,_err,_c,_alpha,_rev,_ch,_tlq,_bs,_bp,_rd,_rs,_rstr,_dstr,_pr,_np,_main,_opc,_pk,_MK,_run,_r,_st8,_JK,_jdec,_fault,_dc,_dcn,_jo,_ck');
  L.push(`_st8=${stateIds[0]}`);
  L.push('while true do');
  const orderIdx = B.map((_, i) => i);
  rng.shuffle(orderIdx);
  orderIdx.forEach((bi, pos) => {
    L.push(pos === 0 ? `if _st8==${stateIds[bi]} then` : `elseif _st8==${stateIds[bi]} then`);
    L.push(...B[bi]);
    if (bi !== B.length - 1) L.push(`_st8=${stateIds[bi + 1]}`);
  });
  L.push('else break end');
  L.push('end');

  const taken = new Set(RENAME_NAMES);
  taken.add('_ENV');
  taken.add('_G');
  const renameMap = new Map();
  for (const nm of RENAME_NAMES) renameMap.set(nm, randomIdent(rng, taken));
  let text = renameIdents(L.join('\n'), renameMap);
  text = text.split('\n').join(' ') + '\n';
  const stats = {
    input_bytes: null,
    output_bytes: text.length,
    output_lines: text.split('\n').length - 1,
    real_protos: protosReal.length,
    total_protos: finalProtos.length,
    slots: assignLines.length,
    opcodes: opcodeValues.size,
    decoy_branches: decoyVals.length,
    chunks: chunks.length,
    passes: seeds.length,
  };
  return [text, stats];
}

// ======================================================================
// API publique
// ======================================================================
function protect(src, presetName, seed) {
  presetName = 'max'; // ONYX v3 : mode unique, toujours le maximum
  if (src.length >= 3 && src.charCodeAt(0) === 0xef && src.charCodeAt(1) === 0xbb && src.charCodeAt(2) === 0xbf) {
    src = src.slice(3);
  }
  const rng = new RNG(seed);
  const cfg = PRESETS.max;
  const ast = new Parser(tokenize(src)).parseChunk();
  const [protos, mainIdx] = compileChunk(ast);
  const [out, stats] = emitVM(protos, mainIdx, cfg, rng, presetName);
  return [out, stats];
}

// ======================================================================
// CLI
// ======================================================================
function main(argv) {
  const args = argv.slice(2);
  let input = null, output = null, preset = 'max', seed = null;
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === '-o' || a === '--output') output = args[++i];
    else if (a === '--preset') preset = args[++i];
    else if (a.startsWith('--preset=')) preset = a.slice('--preset='.length);
    else if (a === '--seed') seed = parseInt(args[++i], 10);
    else if (a.startsWith('--seed=')) seed = parseInt(a.slice('--seed='.length), 10);
    else if (a === '-h' || a === '--help') {
      console.log('usage: node obfuscator.js <input.lua> [-o output.lua] [--seed N] (mode unique : max)');
      return 0;
    } else if (a.charAt(0) === '-' && a !== '-') {
      console.error(`erreur: argument inconnu: ${a}`);
      return 2;
    } else if (input === null) input = a;
    else {
      console.error(`erreur: argument inconnu: ${a}`);
      return 2;
    }
  }
  if (input === null) {
    console.error('usage: node obfuscator.js <input.lua> [-o output.lua] [--seed N] (mode unique : max)');
    return 2;
  }
  if (preset !== 'max') {
    console.error(`note: ONYX v3 a un seul mode (max) — preset '${preset}' ignore`);
    preset = 'max';
  }
  if (seed === null || Number.isNaN(seed)) seed = Math.floor(Math.random() * (1 << 30));
  let src;
  try {
    src = fs.readFileSync(input, 'latin1');
  } catch (e) {
    console.error(`erreur: ${e.message}`);
    return 1;
  }
  let out, stats;
  try {
    [out, stats] = protect(src, preset, seed);
  } catch (e) {
    if (e instanceof ParseError || e instanceof CompileError) {
      console.error(`erreur: ${e.message}`);
      return 1;
    }
    throw e;
  }
  const dotIdx = input.lastIndexOf('.');
  const outPath = output || ((dotIdx >= 0 ? input.slice(0, dotIdx) : input) + '.obfuscated.lua');
  fs.writeFileSync(outPath, out, 'latin1');
  stats.input_bytes = src.length;
  console.error(`preset=${preset} seed=${seed} stats=${JSON.stringify(stats)} -> ${outPath}`);
  return 0;
}

module.exports = { protect, PRESETS, tokenize, Parser, ParseError, CompileError, RNG, emitVM, compileChunk };

if (require.main === module) {
  process.exit(main(process.argv));
}
