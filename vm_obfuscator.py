#!/usr/bin/env python3
"""
vm_obfuscator.py — Obfuscateur VM style Luraph pour Lua/Luau.

Compile un script Lua (subset large : fonctions, closures/upvalues, coroutines
via appels, tables, boucles for/while/repeat/generic-for, varargs, method calls,
`continue` Luau, assignations composées `+=`…, interpolation backtick) vers un
bytecode maison, puis émet un fichier Lua autonome façon Luraph/Jnkie :

  - table de slots numériques (_S[12345]=string.byte, + centaines de slots decoy)
  - bytecode sérialisé dans des chunks base85 signés par checksum (style Santi)
  - blob chiffré par LCG chaîné (anti-tamper : la constante de décode dépend
    d'un check d'intégrité de closures)
  - interpréteur VM : dispatcher géant à opcodes randomisés par build,
    handlers mélangés, branches decoy, protos decoy mélangés aux vrais
  - loader final : le fichier émis s'exécute tel quel via
      loadstring(game:HttpGet("..."))()   (héberge le fichier où tu veux)

Usage :
    python3 vm_obfuscator.py input.lua -o output.lua [--preset light|standard|executor|paranoid] [--seed N]

Presets :
    light     VM propre, peu de decoys
    standard  + anti-tamper closures, decoy slots/protos/branches modérés
    executor  + gros volume de decoys, junk MBA dans les handlers (défaut)
    paranoid  executor + double chiffrement du blob

Limites honnêtes :
    - if-expressions Luau et goto/labels : non supportés (erreur explicite).
    - Comme tout obfuscateur 100% client, un dump runtime dans un executor
      reste possible : le but est de rendre l'analyse statique et le lifting
      extrêmement coûteux, pas de promettre l'impossible.
"""

import argparse
import random
import re
import sys

# ======================================================================
# Lexer
# ======================================================================

KEYWORDS = {
    'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function',
    'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return',
    'then', 'true', 'until', 'while',
}

MULTI_OPS = [
    '...', '..=', '::', '..', '==', '~=', '<=', '>=', '//', '<<', '>>',
    '+=', '-=', '*=', '/=', '%=', '^=',
]


class Tok:
    __slots__ = ('kind', 'text')

    def __init__(self, kind, text):
        self.kind = kind  # name|kw|num|str|lstr|bstr|op
        self.text = text

    def __repr__(self):
        return f'Tok({self.kind},{self.text!r})'


def _long_bracket_level(s, i):
    if i >= len(s) or s[i] != '[':
        return -1
    j = i + 1
    while j < len(s) and s[j] == '=':
        j += 1
    if j < len(s) and s[j] == '[':
        return j - i - 1
    return -1


def tokenize(src):
    toks = []
    i, n = 0, len(src)
    num_re = re.compile(
        r'(0[xX][0-9a-fA-F_]+|0[bB][01_]+|\d[\d_]*(\.\d[\d_]*)?([eEpP][+-]?[\d_]+)?|\.\d[\d_]*([eEpP][+-]?[\d_]+)?)'
    )
    while i < n:
        c = src[i]
        if c in ' \t\r\n\x0b\x0c':
            i += 1
            continue
        if src.startswith('--', i):
            lvl = _long_bracket_level(src, i + 2) if i + 2 < n else -1
            if lvl >= 0:
                close = ']' + '=' * lvl + ']'
                j = src.find(close, i + 2)
                i = n if j < 0 else j + len(close)
            else:
                j = src.find('\n', i)
                i = n if j < 0 else j + 1
            continue
        lvl = _long_bracket_level(src, i)
        if lvl >= 0:
            close = ']' + '=' * lvl + ']'
            j = src.find(close, i)
            if j < 0:
                raise ValueError('long string non fermée')
            toks.append(Tok('lstr', src[i:j + len(close)]))
            i = j + len(close)
            continue
        if c in '"\'':
            j = i + 1
            while j < n:
                if src[j] == '\\':
                    j += 2
                    continue
                if src[j] == c:
                    break
                j += 1
            if j >= n:
                raise ValueError('string non fermée')
            toks.append(Tok('str', src[i:j + 1]))
            i = j + 1
            continue
        if c == '`':
            j = i + 1
            while j < n:
                if src[j] == '\\':
                    j += 2
                    continue
                if src[j] == '`':
                    break
                j += 1
            if j >= n:
                raise ValueError('backtick string non fermée')
            toks.append(Tok('bstr', src[i:j + 1]))
            i = j + 1
            continue
        if c.isdigit() or (c == '.' and i + 1 < n and src[i + 1].isdigit()):
            m = num_re.match(src, i)
            toks.append(Tok('num', m.group(0)))
            i = m.end()
            continue
        if c.isalpha() or c == '_':
            j = i + 1
            while j < n and (src[j].isalnum() or src[j] == '_'):
                j += 1
            word = src[i:j]
            toks.append(Tok('kw' if word in KEYWORDS else 'name', word))
            i = j
            continue
        matched = None
        for op in MULTI_OPS:
            if src.startswith(op, i):
                matched = op
                break
        if matched:
            toks.append(Tok('op', matched))
            i += len(matched)
        else:
            toks.append(Tok('op', c))
            i += 1
    toks.append(Tok('eof', ''))
    return toks


_ESC_MAP = {'n': 10, 'r': 13, 't': 9, 'a': 7, 'b': 8, 'f': 12, 'v': 11,
            '\\': 92, '"': 34, "'": 39, '`': 96, '{': 123, '}': 125}


def decode_escapes(inner):
    out = bytearray()
    i, n = 0, len(inner)
    while i < n:
        c = inner[i]
        if c != '\\':
            out.extend(c.encode('latin1'))
            i += 1
            continue
        i += 1
        if i >= n:
            out.append(92)
            break
        e = inner[i]
        if e in _ESC_MAP:
            out.append(_ESC_MAP[e])
            i += 1
        elif e == 'x':
            out.append(int(inner[i + 1:i + 3], 16))
            i += 3
        elif e == 'u':
            j = inner.index('}', i)
            cp = int(inner[i + 2:j], 16)
            out.extend(chr(cp).encode('utf-8'))
            i = j + 1
        elif e == 'z':
            i += 1
            while i < n and inner[i] in ' \t\r\n\x0b\x0c':
                i += 1
        elif e == '\n':
            out.append(10)
            i += 1
        elif e.isdigit():
            j = i
            dig = ''
            while j < n and inner[j].isdigit() and len(dig) < 3:
                dig += inner[j]
                j += 1
            out.append(int(dig) & 0xFF)
            i = j
        else:
            out.extend(e.encode('latin1'))
            i += 1
    return list(out)


def decode_quoted(raw):
    """Token string complet ('...' ou \"...\") -> octets."""
    return decode_escapes(raw[1:-1])


def decode_long(raw):
    m = re.match(r'\[(=*)\[', raw)
    lvl = len(m.group(1))
    close = ']' + '=' * lvl + ']'
    content = raw[m.end():-len(close)]
    if content.startswith('\r\n'):
        content = content[2:]
    elif content.startswith('\n'):
        content = content[1:]
    return [ord(c) for c in content]


def parse_num_value(text):
    t = text.replace('_', '')
    if re.fullmatch(r'0[xX][0-9a-fA-F]+', t):
        if 'p' in t.lower():
            return float.fromhex(t)
        return int(t, 16)
    if re.fullmatch(r'0[bB][01]+', t):
        return int(t[2:], 2)
    if re.fullmatch(r'\d+', t):
        return int(t)
    return float(t)


# ======================================================================
# Parser (AST en tuples)
# ======================================================================

class ParseError(Exception):
    pass


BINPRIO = {
    'or': (1, 1), 'and': (2, 2),
    '<': (3, 3), '>': (3, 3), '<=': (3, 3), '>=': (3, 3), '~=': (3, 3), '==': (3, 3),
    '..': (5, 4),
    '+': (6, 6), '-': (6, 6),
    '*': (7, 7), '/': (7, 7), '%': (7, 7), '//': (7, 7),
    '^': (10, 9),
}
UNARY_PRIO = 8
COMPOUND_OPS = {'+=': '+', '-=': '-', '*=': '*', '/=': '/', '%=': '%', '^=': '^', '..=': '..'}


class Parser:
    def __init__(self, toks):
        self.toks = toks
        self.i = 0

    # --- utilitaires ---
    def cur(self):
        return self.toks[self.i]

    def peek(self, k=1):
        j = self.i + k
        return self.toks[j] if j < len(self.toks) else self.toks[-1]

    def next(self):
        t = self.toks[self.i]
        if self.i < len(self.toks) - 1:
            self.i += 1
        return t

    def at(self, text):
        return self.cur().text == text

    def expect(self, text):
        if not self.at(text):
            raise ParseError(f"token #{self.i}: attendu {text!r}, trouvé {self.cur().text!r} ({self.cur().kind})")
        return self.next()

    def expect_name(self):
        t = self.cur()
        if t.kind not in ('name', 'kw'):
            raise ParseError(f"token #{self.i}: nom attendu, trouvé {t.text!r}")
        self.next()
        return t.text

    def can_start_exp(self, tok):
        if tok.kind in ('num', 'str', 'lstr', 'bstr', 'name'):
            return True
        if tok.kind == 'kw' and tok.text in ('nil', 'true', 'false', 'function', 'not'):
            return True
        if tok.text in ('...', '-', '#', '{', '('):
            return True
        return False

    # --- types Luau (skip) ---
    def skip_balanced(self, open_t, close_t):
        depth = 0
        while self.cur().kind != 'eof':
            tx = self.cur().text
            self.next()
            if tx == open_t:
                depth += 1
            elif tx == close_t:
                depth -= 1
                if depth == 0:
                    return

    def skip_type_atom(self):
        t = self.cur()
        if t.text == '{':
            self.skip_balanced('{', '}')
        elif t.text == '(':
            self.skip_balanced('(', ')')
        elif t.text == '[':
            self.skip_balanced('[', ']')
        elif t.text == '...':
            self.next()
        elif t.kind in ('name', 'kw'):
            self.next()
            while True:
                if self.at('.') and self.peek().kind == 'name':
                    self.next()
                    self.next()
                elif self.at('<'):
                    self.skip_balanced('<', '>')
                else:
                    break
        else:
            self.next()

    def skip_type(self):
        self.skip_type_atom()
        while True:
            if self.at('<') and self.cur().kind == 'op':
                self.skip_balanced('<', '>')
                continue
            if self.cur().text in ('|', '&', '?'):
                self.next()
                self.skip_type_atom()
                continue
            if self.cur().text == '-' and self.peek().text == '>':
                self.next()
                self.next()
                self.skip_type_atom()
                continue
            break

    # --- grammaire ---
    def parse_chunk(self):
        block = self.parse_block({'eof'})
        if self.cur().kind != 'eof':
            raise ParseError(f"token #{self.i}: fin attendue, trouvé {self.cur().text!r}")
        return block

    def parse_block(self, stop):
        stats = []
        while self.cur().kind != 'eof' and self.cur().text not in stop:
            if self.at('return'):
                self.next()
                exps = []
                if self.cur().text != ';' and self.cur().text not in stop \
                        and self.can_start_exp(self.cur()):
                    exps = self.parse_explist()
                if self.at(';'):
                    self.next()
                stats.append(('return', exps))
                break
            st = self.parse_stat()
            if st is not None:
                stats.append(st)
        return stats

    def parse_stat(self):
        t = self.cur()
        tx = t.text
        if tx == ';':
            self.next()
            return None
        if tx == 'do':
            self.next()
            body = self.parse_block({'end'})
            self.expect('end')
            return ('do', body)
        if tx == 'while':
            self.next()
            cond = self.parse_exp()
            self.expect('do')
            body = self.parse_block({'end'})
            self.expect('end')
            return ('while', cond, body)
        if tx == 'repeat':
            self.next()
            body = self.parse_block({'until'})
            self.expect('until')
            cond = self.parse_exp()
            return ('repeat', body, cond)
        if tx == 'if':
            self.next()
            branches = []
            cond = self.parse_exp()
            self.expect('then')
            branches.append((cond, self.parse_block({'elseif', 'else', 'end'})))
            while self.at('elseif'):
                self.next()
                c = self.parse_exp()
                self.expect('then')
                branches.append((c, self.parse_block({'elseif', 'else', 'end'})))
            else_body = None
            if self.at('else'):
                self.next()
                else_body = self.parse_block({'end'})
            self.expect('end')
            return ('if', branches, else_body)
        if tx == 'for':
            self.next()
            first = self.expect_name()
            if self.at('='):
                self.next()
                init = self.parse_exp()
                self.expect(',')
                limit = self.parse_exp()
                step = None
                if self.at(','):
                    self.next()
                    step = self.parse_exp()
                self.expect('do')
                body = self.parse_block({'end'})
                self.expect('end')
                return ('fornum', first, init, limit, step, body)
            names = [first]
            while self.at(','):
                self.next()
                names.append(self.expect_name())
            self.expect('in')
            exprs = self.parse_explist()
            self.expect('do')
            body = self.parse_block({'end'})
            self.expect('end')
            return ('forgen', names, exprs, body)
        if tx == 'local':
            self.next()
            if self.at('function'):
                self.next()
                name = self.expect_name()
                fn = self.parse_funcbody()
                return ('localfunc', name, fn)
            names = [self.expect_name()]
            while self.at(','):
                self.next()
                names.append(self.expect_name())
            # annotation de type Luau éventuelle sur le dernier nom (rare) : skip ':' type
            exprs = None
            if self.at('='):
                self.next()
                exprs = self.parse_explist()
            return ('local', names, exprs)
        if tx == 'function':
            self.next()
            first = self.expect_name()
            target = ('name', first)
            method = False
            while self.at('.'):
                self.next()
                part = self.expect_name()
                target = ('index', target, ('str', part.encode('latin1')))
            if self.at(':'):
                self.next()
                mname = self.expect_name()
                target = ('index', target, ('str', mname.encode('latin1')))
                method = True
            fn = self.parse_funcbody()
            if method:
                fn = ('func', ['self'] + list(fn[1]), fn[2], fn[3])
            return ('assign', [target], [fn])
        if tx == 'break':
            self.next()
            return ('break',)
        if tx == 'goto':
            raise ParseError(f"token #{self.i}: goto/labels non supportés par le compilateur VM")
        # continue (Luau)
        if t.kind == 'name' and tx == 'continue':
            nt = self.peek().text
            if nt in (';', 'end', 'else', 'elseif', 'until', '') or self.peek().kind == 'eof':
                self.next()
                return ('continue',)
        # déclarations de types Luau : type X = ... / export type X = ...
        if t.kind == 'name' and tx in ('type', 'export'):
            save = self.i
            ok = self.try_skip_type_decl()
            if ok:
                return None
            self.i = save
        # assignation ou appel
        first = self.parse_prefix_exp()
        if self.cur().text in COMPOUND_OPS:
            op = COMPOUND_OPS[self.next().text]
            rhs = self.parse_exp()
            return ('assign', [first], [('binop', op, first, rhs)])
        if self.at(',') or self.at('='):
            targets = [first]
            while self.at(','):
                self.next()
                targets.append(self.parse_prefix_exp())
            self.expect('=')
            exprs = self.parse_explist()
            return ('assign', targets, exprs)
        if first[0] in ('call', 'mcall'):
            return ('callstat', first)
        raise ParseError(f"token #{self.i}: expression inattendue {first[0]!r} en début d'instruction")

    def try_skip_type_decl(self):
        save = self.i
        if self.at('export'):
            self.next()
            if not self.at('type'):
                self.i = save
                return False
        if not self.at('type'):
            self.i = save
            return False
        self.next()  # type
        if self.cur().kind != 'name':
            self.i = save
            return False
        self.next()  # nom du type
        if self.at('<'):
            self.skip_balanced('<', '>')
        if self.at('='):
            self.next()
            self.skip_type()
            return True
        self.i = save
        return False

    def parse_funcbody(self):
        self.expect('(')
        params = []
        isvar = False
        if not self.at(')'):
            while True:
                if self.at('...'):
                    self.next()
                    isvar = True
                    if self.at(':'):
                        self.next()
                        self.skip_type()
                    break
                pname = self.expect_name()
                params.append(pname)
                if self.at(':'):
                    self.next()
                    self.skip_type()
                if self.at(','):
                    self.next()
                    continue
                break
        self.expect(')')
        if self.at(':'):
            self.next()
            self.skip_type()
        body = self.parse_block({'end'})
        self.expect('end')
        return ('func', params, isvar, body)

    def parse_explist(self):
        exps = [self.parse_exp()]
        while self.at(','):
            self.next()
            exps.append(self.parse_exp())
        return exps

    def parse_exp(self):
        return self.parse_subexp(0)

    def parse_subexp(self, limit):
        t = self.cur()
        if t.text in ('-', 'not', '#'):
            op = self.next().text
            node = ('unop', op, self.parse_subexp(UNARY_PRIO))
        else:
            node = self.parse_simple_exp()
        while True:
            op = self.cur().text
            prio = BINPRIO.get(op)
            if prio is None or prio[0] <= limit:
                break
            self.next()
            rhs = self.parse_subexp(prio[1])
            node = ('binop', op, node, rhs)
        return node

    def parse_simple_exp(self):
        t = self.cur()
        tx = t.text
        if tx == 'nil':
            self.next()
            return ('nil',)
        if tx == 'true':
            self.next()
            return ('true',)
        if tx == 'false':
            self.next()
            return ('false',)
        if t.kind == 'num':
            self.next()
            return ('num', parse_num_value(tx))
        if t.kind == 'str':
            self.next()
            return ('str', bytes(decode_quoted(tx)))
        if t.kind == 'lstr':
            self.next()
            return ('str', bytes(decode_long(tx)))
        if t.kind == 'bstr':
            self.next()
            return self.parse_interp(tx)
        if tx == '...':
            self.next()
            return ('vararg',)
        if tx == 'function':
            self.next()
            return self.parse_funcbody()
        if tx == '{':
            return self.parse_table()
        return self.parse_prefix_exp()

    def parse_interp(self, raw):
        inner = raw[1:-1]
        parts = []
        lit = ''
        i = 0
        n = len(inner)

        def flush_lit():
            nonlocal lit
            if lit:
                parts.append(('str', bytes(decode_escapes(lit))))
                lit = ''

        while i < n:
            c = inner[i]
            if c == '\\' and i + 1 < n:
                lit += inner[i:i + 2]
                i += 2
                continue
            if c == '{':
                if i + 1 < n and inner[i + 1] == '{':
                    lit += '\\{'
                    i += 2
                    continue
                # trouver le '}' correspondant en sautant les strings
                depth = 0
                j = i
                while j < n:
                    cj = inner[j]
                    if cj in '"\'':
                        q = cj
                        j += 1
                        while j < n and inner[j] != q:
                            if inner[j] == '\\':
                                j += 1
                            j += 1
                    elif cj == '`':
                        j += 1
                        while j < n and inner[j] != '`':
                            if inner[j] == '\\':
                                j += 1
                            j += 1
                    elif cj == '{':
                        depth += 1
                    elif cj == '}':
                        depth -= 1
                        if depth == 0:
                            break
                    j += 1
                if j >= n:
                    raise ParseError('interpolation non fermée')
                flush_lit()
                expr_src = inner[i + 1:j]
                sub = Parser(tokenize(expr_src))
                e = sub.parse_exp()
                parts.append(('call', ('name', 'tostring'), [e]))
                i = j + 1
                continue
            lit += c
            i += 1
        flush_lit()
        if not parts:
            return ('str', b'')
        node = parts[0]
        for p in parts[1:]:
            node = ('binop', '..', node, p)
        return node

    def parse_table(self):
        self.expect('{')
        fields = []
        while not self.at('}'):
            if self.at('['):
                self.next()
                key = self.parse_exp()
                self.expect(']')
                self.expect('=')
                val = self.parse_exp()
                fields.append((key, val))
            elif self.cur().kind == 'name' and self.peek().text == '=':
                kname = self.next().text
                self.next()  # =
                val = self.parse_exp()
                fields.append((('str', kname.encode('latin1')), val))
            else:
                val = self.parse_exp()
                fields.append((None, val))
            if self.cur().text in (',', ';'):
                self.next()
                continue
            break
        self.expect('}')
        return ('table', fields)

    def parse_args(self):
        t = self.cur()
        if t.text == '(':
            self.next()
            args = []
            if not self.at(')'):
                args = self.parse_explist()
            self.expect(')')
            return args
        if t.kind == 'str':
            self.next()
            return [('str', bytes(decode_quoted(t.text)))]
        if t.kind == 'lstr':
            self.next()
            return [('str', bytes(decode_long(t.text)))]
        if t.kind == 'bstr':
            self.next()
            return [self.parse_interp(t.text)]
        if t.text == '{':
            return [self.parse_table()]
        raise ParseError(f"token #{self.i}: arguments d'appel attendus")

    def parse_prefix_exp(self):
        t = self.cur()
        if t.kind == 'name':
            self.next()
            node = ('name', t.text)
        elif t.text == '(':
            self.next()
            e = self.parse_exp()
            self.expect(')')
            node = ('paren', e)
        else:
            raise ParseError(f"token #{self.i}: expression préfixe attendue, trouvé {t.text!r}")
        while True:
            if self.at('.'):
                self.next()
                nm = self.expect_name()
                node = ('index', node, ('str', nm.encode('latin1')))
            elif self.at('['):
                self.next()
                key = self.parse_exp()
                self.expect(']')
                node = ('index', node, key)
            elif self.at(':'):
                self.next()
                nm = self.expect_name()
                args = self.parse_args()
                node = ('mcall', node, nm, args)
            elif self.cur().text == '(' or self.cur().kind in ('str', 'lstr', 'bstr') or self.at('{'):
                args = self.parse_args()
                node = ('call', node, args)
            else:
                break
        return node


# ======================================================================
# Compilateur AST -> bytecode (VM pile, locaux en boîtes pour closures)
# ======================================================================

OPDEFS = {
    'CONST': 1, 'LOADNIL': 0, 'LOADBOOL': 1,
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
}

BINOP_OPCODE = {
    '+': 'ADD', '-': 'SUB', '*': 'MUL', '/': 'DIV', '//': 'IDIV', '%': 'MOD',
    '^': 'POW', '..': 'CONCAT',
    '==': 'EQ', '~=': 'NE', '<': 'LT', '<=': 'LE', '>': 'GT', '>=': 'GE',
}


class CompileError(Exception):
    pass


class Ctx:
    def __init__(self, obf, parent=None):
        self.obf = obf
        self.parent = parent
        self.scopes = [{}]
        self.proto = {
            'code': [], 'consts': [], 'constmap': {},
            'nparams': 0, 'vararg': False,
            'updescs': [], 'upmap': {},
        }
        self.proto_idx = len(obf.protos)
        obf.protos.append(self.proto)
        self.next_slot = 1
        self.loops = []

    def new_slot(self):
        s = self.next_slot
        self.next_slot += 1
        return s

    def const(self, value):
        if isinstance(value, bytes):
            key = ('s', value)
        else:
            key = ('n', value)
        m = self.proto['constmap']
        if key in m:
            return m[key]
        idx = len(self.proto['consts'])
        m[key] = idx + 1  # indices 1-based alignés sur les tables Lua _cs
        self.proto['consts'].append(value)
        return idx + 1

    def const_int(self, v):
        return self.const(v)

    def emit(self, op, operands=()):
        self.proto['code'].append([op, list(operands)])
        return len(self.proto['code']) - 1

    def emit_jump(self, op, prefix_operands=()):
        idx = self.emit(op, list(prefix_operands) + [0])
        return idx, len(prefix_operands)

    def flat_pos(self, target_idx):
        # position 1-based dans le tableau plat _cd (opcode + opérandes entrelacés)
        pos = 1
        for instr in self.proto['code'][:target_idx]:
            pos += 1 + len(instr[1])
        return pos

    def patch(self, instr_idx, operand_pos, target_idx):
        self.proto['code'][instr_idx][1][operand_pos] = self.flat_pos(target_idx)

    def add_up(self, desc):
        m = self.proto['upmap']
        if desc in m:
            return m[desc]
        pos = len(self.proto['updescs'])
        m[desc] = pos
        self.proto['updescs'].append(desc)
        return pos


def resolve(ctx, name):
    for sc in reversed(ctx.scopes):
        if name in sc:
            return ('local', sc[name])
    if ctx.parent is not None:
        r = resolve(ctx.parent, name)
        if r[0] == 'local':
            return ('up', ctx.add_up(('local', r[1])))
        if r[0] == 'up':
            return ('up', ctx.add_up(('up', r[1])))
    return ('global', ctx.const(name.encode('latin1')))


def is_multret(node):
    return node[0] in ('call', 'mcall', 'vararg')


def compile_exp(ctx, node):
    """Laisse exactement 1 valeur sur la pile."""
    kind = node[0]
    if kind == 'nil':
        ctx.emit('LOADNIL')
    elif kind == 'true':
        ctx.emit('LOADBOOL', [1])
    elif kind == 'false':
        ctx.emit('LOADBOOL', [0])
    elif kind == 'num':
        ctx.emit('CONST', [ctx.const(node[1])])
    elif kind == 'str':
        ctx.emit('CONST', [ctx.const(node[1])])
    elif kind == 'name':
        r = resolve(ctx, node[1])
        if r[0] == 'local':
            ctx.emit('LOAD_LOCAL', [r[1]])
        elif r[0] == 'up':
            ctx.emit('LOAD_UP', [r[1]])
        else:
            ctx.emit('LOAD_GLOBAL', [r[1]])
    elif kind == 'vararg':
        if not ctx.proto['vararg']:
            raise CompileError('... utilisé dans une fonction non-vararg')
        ctx.emit('VARARG', [1])
    elif kind == 'paren':
        compile_exp(ctx, node[1])
    elif kind == 'index':
        compile_exp(ctx, node[1])
        compile_exp(ctx, node[2])
        ctx.emit('INDEX')
    elif kind == 'unop':
        compile_exp(ctx, node[2])
        ctx.emit({'not': 'NOT', '-': 'NEG', '#': 'LEN'}[node[1]])
    elif kind == 'binop':
        op = node[1]
        if op == 'and':
            compile_exp(ctx, node[2])
            jf = ctx.emit_jump('JMPF_KEEP')
            compile_exp(ctx, node[3])
            ctx.patch(jf[0], jf[1], len(ctx.proto['code']))
        elif op == 'or':
            compile_exp(ctx, node[2])
            jt = ctx.emit_jump('JMPT_KEEP')
            compile_exp(ctx, node[3])
            ctx.patch(jt[0], jt[1], len(ctx.proto['code']))
        elif op in BINOP_OPCODE:
            compile_exp(ctx, node[2])
            compile_exp(ctx, node[3])
            ctx.emit(BINOP_OPCODE[op])
        else:
            raise CompileError(f'opérateur binaire non supporté: {op}')
    elif kind == 'call':
        compile_call(ctx, node, 1)
    elif kind == 'mcall':
        compile_call(ctx, node, 1)
    elif kind == 'table':
        compile_table(ctx, node)
    elif kind == 'func':
        compile_func(ctx, node)
    else:
        raise CompileError(f'expression non supportée: {kind}')


def compile_multret(ctx, node):
    if node[0] in ('call', 'mcall'):
        compile_call(ctx, node, -1)
    elif node[0] == 'vararg':
        if not ctx.proto['vararg']:
            raise CompileError('... utilisé dans une fonction non-vararg')
        ctx.emit('VARARGM')
    else:
        compile_exp(ctx, node)


def compile_call(ctx, node, nret):
    is_method = node[0] == 'mcall'
    if is_method:
        compile_exp(ctx, node[1])
        keyidx = ctx.const(node[2].encode('latin1'))
        args = node[3]
        prefix = [keyidx]
        op_norm, op_var = 'CALLM', 'CALLMV'
    else:
        compile_exp(ctx, node[1])
        args = node[2]
        prefix = []
        op_norm, op_var = 'CALL', 'CALLV'
    if args and is_multret(args[-1]):
        for a in args[:-1]:
            compile_exp(ctx, a)
        ctx.emit('MARK')
        compile_multret(ctx, args[-1])
        ctx.emit(op_var, prefix + [len(args) - 1, nret])
    else:
        for a in args:
            compile_exp(ctx, a)
        ctx.emit(op_norm, prefix + [len(args), nret])


def compile_table(ctx, node):
    fields = node[1]
    ctx.emit('NEWTABLE')
    pos = 1
    for idx, (key, val) in enumerate(fields):
        is_last = idx == len(fields) - 1
        if key is not None:
            compile_exp(ctx, key)
            compile_exp(ctx, val)
            ctx.emit('SETTABLE')
        elif is_last and is_multret(val):
            ctx.emit('MARK')
            compile_multret(ctx, val)
            ctx.emit('SETLISTV', [pos])
        else:
            ctx.emit('CONST', [ctx.const_int(pos)])
            compile_exp(ctx, val)
            ctx.emit('SETTABLE')
            pos += 1


def compile_func(ctx, node):
    _, params, isvar, body = node
    child = Ctx(ctx.obf, parent=ctx)
    child.proto['nparams'] = len(params)
    child.proto['vararg'] = isvar
    for p in params:
        slot = child.new_slot()
        child.scopes[0][p] = slot
    for st in body:
        compile_stat(child, st)
    code = child.proto['code']
    if not code or code[-1][0] not in ('RETURN', 'RETURNV'):
        child.emit('RETURN', [0])
    for (kind, idx) in child.proto['updescs']:
        if kind == 'local':
            ctx.emit('LOAD_BOX_LOCAL', [idx])
        else:
            ctx.emit('LOAD_BOX_UP', [idx])
    ctx.emit('MAKEFUNC', [child.proto_idx + 1, len(child.proto['updescs'])])
    # NB: l'indice proto stocké dans le code est 1-based (aligné sur le pc Lua)
    return child.proto_idx


def compile_explist_adjust(ctx, exps, count):
    """Évalue exps et laisse exactement `count` valeurs (pile au niveau statement)."""
    if not exps:
        ctx.emit('ADJUST', [count])
        return
    last = exps[-1]
    if len(exps) < count and is_multret(last):
        for e in exps[:-1]:
            compile_exp(ctx, e)
        ctx.emit('MARK')
        compile_multret(ctx, last)
        ctx.emit('ADJUSTV', [count, len(exps) - 1])
    else:
        for e in exps:
            compile_exp(ctx, e)
        delta = count - len(exps)
        if delta != 0:
            ctx.emit('ADJUST', [delta])


def compile_store(ctx, target):
    kind = target[0]
    if kind == 'name':
        r = resolve(ctx, target[1])
        if r[0] == 'local':
            ctx.emit('STORE_LOCAL', [r[1]])
        elif r[0] == 'up':
            ctx.emit('STORE_UP', [r[1]])
        else:
            ctx.emit('STORE_GLOBAL', [r[1]])
    elif kind == 'index':
        compile_exp(ctx, target[1])
        compile_exp(ctx, target[2])
        ctx.emit('ROT3')
        ctx.emit('SETINDEX')
    else:
        raise CompileError(f'cible d\'assignation invalide: {kind}')


def compile_block(ctx, stats, init_scope=None):
    ctx.scopes.append(dict(init_scope) if init_scope else {})
    for st in stats:
        compile_stat(ctx, st)
    ctx.scopes.pop()


def compile_stat(ctx, node):
    kind = node[0]
    if kind == 'do':
        compile_block(ctx, node[1])
    elif kind == 'local':
        names, exprs = node[1], node[2]
        slots = [ctx.new_slot() for _ in names]
        for s in slots:
            ctx.emit('NEWLOCAL', [s])
        if exprs is not None:
            compile_explist_adjust(ctx, exprs, len(names))
            for s in reversed(slots):
                ctx.emit('STORE_LOCAL', [s])
        for nm, s in zip(names, slots):
            ctx.scopes[-1][nm] = s
    elif kind == 'localfunc':
        slot = ctx.new_slot()
        ctx.emit('NEWLOCAL', [slot])
        ctx.scopes[-1][node[1]] = slot
        compile_exp(ctx, node[2])
        ctx.emit('STORE_LOCAL', [slot])
    elif kind == 'assign':
        targets, exprs = node[1], node[2]
        compile_explist_adjust(ctx, exprs, len(targets))
        for tgt in reversed(targets):
            compile_store(ctx, tgt)
    elif kind == 'callstat':
        compile_call(ctx, node[1], 0)
    elif kind == 'return':
        exps = node[1]
        if not exps:
            ctx.emit('RETURN', [0])
        elif len(exps) == 1 and is_multret(exps[0]):
            ctx.emit('MARK')
            compile_multret(ctx, exps[0])
            ctx.emit('RETURNV', [0])
        elif is_multret(exps[-1]):
            for e in exps[:-1]:
                compile_exp(ctx, e)
            ctx.emit('MARK')
            compile_multret(ctx, exps[-1])
            ctx.emit('RETURNV', [len(exps) - 1])
        else:
            for e in exps:
                compile_exp(ctx, e)
            ctx.emit('RETURN', [len(exps)])
    elif kind == 'break':
        if not ctx.loops:
            raise CompileError('break hors boucle')
        j = ctx.emit_jump('JMP')
        ctx.loops[-1]['breaks'].append(j)
    elif kind == 'continue':
        if not ctx.loops:
            raise CompileError('continue hors boucle')
        lc = ctx.loops[-1]
        if lc.get('cont_target') is not None:
            ctx.emit('JMP', [ctx.flat_pos(lc['cont_target'])])
        else:
            j = ctx.emit_jump('JMP')
            lc['cont_patches'].append(j)
    elif kind == 'while':
        _, cond, body = node
        ltest = len(ctx.proto['code'])
        compile_exp(ctx, cond)
        jf = ctx.emit_jump('JMPF_POP')
        lc = {'breaks': [], 'cont_patches': [], 'cont_target': ltest}
        ctx.loops.append(lc)
        compile_block(ctx, body)
        ctx.loops.pop()
        ctx.emit('JMP', [ctx.flat_pos(ltest)])
        lend = len(ctx.proto['code'])
        ctx.patch(jf[0], jf[1], lend)
        for (bi, bp) in lc['breaks']:
            ctx.patch(bi, bp, lend)
    elif kind == 'repeat':
        _, body, cond = node
        lbody = len(ctx.proto['code'])
        lc = {'breaks': [], 'cont_patches': [], 'cont_target': None}
        ctx.loops.append(lc)
        ctx.scopes.append({})
        for st in body:
            compile_stat(ctx, st)
        cond_start = len(ctx.proto['code'])
        for (ci, cp) in lc['cont_patches']:
            ctx.patch(ci, cp, cond_start)
        lc['cont_patches'] = []
        compile_exp(ctx, cond)
        ctx.scopes.pop()
        ctx.loops.pop()
        jf = ctx.emit_jump('JMPF_POP')
        ctx.patch(jf[0], jf[1], lbody)
        lend = len(ctx.proto['code'])
        for (bi, bp) in lc['breaks']:
            ctx.patch(bi, bp, lend)
    elif kind == 'if':
        _, branches, else_body = node
        end_jumps = []
        for idx, (cond, body) in enumerate(branches):
            compile_exp(ctx, cond)
            jf = ctx.emit_jump('JMPF_POP')
            compile_block(ctx, body)
            has_more = idx < len(branches) - 1 or else_body is not None
            if has_more:
                end_jumps.append(ctx.emit_jump('JMP'))
            ctx.patch(jf[0], jf[1], len(ctx.proto['code']))
        if else_body is not None:
            compile_block(ctx, else_body)
        lend = len(ctx.proto['code'])
        for (ji, jp) in end_jumps:
            ctx.patch(ji, jp, lend)
    elif kind == 'fornum':
        _, varname, init, limit, step, body = node
        compile_exp(ctx, init)
        hslot = ctx.new_slot()
        ctx.emit('NEWLOCAL', [hslot])
        ctx.emit('STORE_LOCAL', [hslot])
        compile_exp(ctx, limit)
        lslot = ctx.new_slot()
        ctx.emit('NEWLOCAL', [lslot])
        ctx.emit('STORE_LOCAL', [lslot])
        if step is not None:
            compile_exp(ctx, step)
        else:
            ctx.emit('CONST', [ctx.const_int(1)])
        sslot = ctx.new_slot()
        ctx.emit('NEWLOCAL', [sslot])
        ctx.emit('STORE_LOCAL', [sslot])
        vslot = ctx.new_slot()
        ltest = len(ctx.proto['code'])
        ft_idx, ft_pos = ctx.emit_jump('FORTEST', [hslot, lslot, sslot])
        ctx.emit('FORBODY', [hslot, vslot])
        lc = {'breaks': [], 'cont_patches': [], 'cont_target': None}
        ctx.loops.append(lc)
        compile_block(ctx, body, init_scope={varname: vslot})
        ctx.loops.pop()
        lincr = len(ctx.proto['code'])
        for (ci, cp) in lc['cont_patches']:
            ctx.patch(ci, cp, lincr)
        ctx.emit('FORINC', [hslot, sslot, ctx.flat_pos(ltest)])
        lend = len(ctx.proto['code'])
        ctx.patch(ft_idx, ft_pos, lend)
        for (bi, bp) in lc['breaks']:
            ctx.patch(bi, bp, lend)
    elif kind == 'forgen':
        _, names, exprs, body = node
        fslot = ctx.new_slot()
        sslot = ctx.new_slot()
        cslot = ctx.new_slot()
        for s in (fslot, sslot, cslot):
            ctx.emit('NEWLOCAL', [s])
        compile_explist_adjust(ctx, exprs, 3)
        ctx.emit('STORE_LOCAL', [cslot])
        ctx.emit('STORE_LOCAL', [sslot])
        ctx.emit('STORE_LOCAL', [fslot])
        vis_slots = [ctx.new_slot() for _ in names]
        total = max(1, len(names))
        ltest = len(ctx.proto['code'])
        ctx.emit('LOAD_LOCAL', [fslot])
        ctx.emit('LOAD_LOCAL', [sslot])
        ctx.emit('LOAD_LOCAL', [cslot])
        ctx.emit('CALL', [2, total])
        ck_idx, ck_pos = ctx.emit_jump('CHECKNIL', [total - 1])
        ctx.emit('FORGEN_ASSIGN', [total, cslot, len(names)] + vis_slots)
        lc = {'breaks': [], 'cont_patches': [], 'cont_target': ltest}
        ctx.loops.append(lc)
        compile_block(ctx, body, init_scope={nm: s for nm, s in zip(names, vis_slots)})
        ctx.loops.pop()
        ctx.emit('JMP', [ctx.flat_pos(ltest)])
        lend = len(ctx.proto['code'])
        ctx.patch(ck_idx, ck_pos, lend)
        for (bi, bp) in lc['breaks']:
            ctx.patch(bi, bp, lend)
    else:
        raise CompileError(f'instruction non supportée: {kind}')


class _ObfState:
    def __init__(self):
        self.protos = []


def compile_chunk(ast):
    obf = _ObfState()
    ctx = Ctx(obf, parent=None)
    ctx.proto['nparams'] = 0
    ctx.proto['vararg'] = True
    for st in ast:
        compile_stat(ctx, st)
    code = ctx.proto['code']
    if not code or code[-1][0] not in ('RETURN', 'RETURNV'):
        ctx.emit('RETURN', [0])
    return obf.protos, 0


# ======================================================================
# Sérialisation + chiffrement du blob bytecode
# ======================================================================

PRESETS = {
    'light':    dict(decoy_slots=40,  decoy_protos=2,  decoy_branches=10,  junk=1, chunk=900, frag=100, passes=1),
    'standard': dict(decoy_slots=150, decoy_protos=8,  decoy_branches=60,  junk=2, chunk=600, frag=80,  passes=1),
    'executor': dict(decoy_slots=400, decoy_protos=25, decoy_branches=200, junk=4, chunk=420, frag=60,  passes=1),
    'paranoid': dict(decoy_slots=600, decoy_protos=40, decoy_branches=400, junk=6, chunk=300, frag=50,  passes=2),
}


def _uvarint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def _enc_s(n):
    zz = (n << 1) ^ (n >> 63)
    return _uvarint(zz)


def _cipher(data, seed):
    s = seed
    prev = 0
    out = bytearray()
    for b in data:
        s = ((s % 257) * (s % 257) + s * 669 + 523 + 237) % 65536
        c = (b + (s // 256) % 256 + prev) % 256
        out.append(c)
        prev = c
        s = (s + c) % 65536
    return bytes(out)


def _serialize(protos_final, opcode_values, main_pos1):
    blob = bytearray()
    blob += _uvarint(len(protos_final))
    blob += _uvarint(main_pos1)
    for p in protos_final:
        blob += _uvarint(p['nparams'])
        blob += _uvarint(1 if p['vararg'] else 0)
        blob += _uvarint(len(p['updescs']))
        for (k2, idx) in p['updescs']:
            blob += _uvarint(0 if k2 == 'local' else 1)
            blob += _uvarint(idx)
        consts = p['consts']
        blob += _uvarint(len(consts))
        for c in consts:
            if c is None:
                blob += _uvarint(0)
            elif c is True:
                blob += _uvarint(1)
            elif c is False:
                blob += _uvarint(2)
            elif isinstance(c, bytes):
                blob += _uvarint(4)
                blob += _uvarint(len(c))
                blob += c
            else:
                blob += _uvarint(3)
                txt = str(c) if isinstance(c, int) else repr(c)
                tb = txt.encode('ascii')
                blob += _uvarint(len(tb))
                blob += tb
        code = p['code']
        blob += _uvarint(len(code))
        for op, operands in code:
            blob += _uvarint(opcode_values[op])
            for o in operands:
                blob += _enc_s(int(o))
    return bytes(blob)


def _make_chunks(data, rng, chunk_size, frag_len):
    """Découpe en chunks base85 (alphabet permuté) avec checksum chaîné façon Santi."""
    pool = [chr(c) for c in range(33, 127) if c not in (34, 39, 92)]
    alpha = ''.join(rng.sample(pool, 85))
    rev = {ch: i for i, ch in enumerate(alpha)}
    tlq_seed = rng.randrange(0, 1 << 30)
    tlq = (188671 + tlq_seed) % 1048576
    chunks = []
    for start in range(0, len(data), chunk_size):
        chunk = data[start:start + chunk_size]
        ln = len(chunk)
        padded = chunk + b'\x00' * ((-ln) % 4)
        chars = []
        for g in range(0, len(padded), 4):
            v = (padded[g] << 24) | (padded[g + 1] << 16) | (padded[g + 2] << 8) | padded[g + 3]
            digs = []
            for power in (85 ** 4, 85 ** 3, 85 ** 2, 85, 1):
                digs.append((v // power) % 85)
            chars.extend(alpha[d] for d in digs)
        text = ''.join(chars)
        frags = [text[i:i + frag_len] for i in range(0, len(text), frag_len)]
        n1 = rng.randrange(0, 67108864)
        n2 = rng.randrange(0, 268435456)
        tle = (n1 + n2 + tlq) % 4294967296
        for b in chunk:
            tle = (tle * 234549 + b) % 4294967296
        chunks.append([n1, n2, frags, tle, ln])
        tlq = (tle % 1048575) + 1
    return alpha, rev, tlq_seed, chunks


# ======================================================================
# Templates des handlers VM (Lua émis)
# ======================================================================

def _push(var):
    return f'_sp=_sp+1 _st[_sp]={var}'


def _pop_to(var):
    return f'local {var}=_st[_sp]_st[_sp]=nil _sp=_sp-1'


def _call_tail(nret_var):
    return [
        f'if {nret_var}<0 then for _i=1,_r.n do _sp=_sp+1 _st[_sp]=_r[_i] end',
        f'else for _i=1,{nret_var} do _sp=_sp+1 _st[_sp]=_r[_i] end end',
    ]


def _handlers():
    H = {}
    H['CONST'] = [lambda a, b, c, d: _push(f'_cs[{a}]')]
    H['LOADNIL'] = [lambda a, b, c, d: '_sp=_sp+1 _st[_sp]=nil']
    H['LOADBOOL'] = [lambda a, b, c, d: _push(f'({a}~=0)')]
    H['LOAD_LOCAL'] = [lambda a, b, c, d: _push(f'_loc[{a}][1]')]
    H['STORE_LOCAL'] = [lambda a, b, c, d: f'_loc[{a}][1]=_st[_sp]_st[_sp]=nil _sp=_sp-1']
    H['NEWLOCAL'] = [lambda a, b, c, d: f'_loc[{a}]={{}}']
    H['LOAD_UP'] = [lambda a, b, c, d: _push(f'_up[{a}+1][1]')]
    H['STORE_UP'] = [lambda a, b, c, d: f'_up[{a}+1][1]=_st[_sp]_st[_sp]=nil _sp=_sp-1']
    H['LOAD_BOX_LOCAL'] = [lambda a, b, c, d: _push(f'_loc[{a}]')]
    H['LOAD_BOX_UP'] = [lambda a, b, c, d: _push(f'_up[{a}+1]')]
    H['LOAD_GLOBAL'] = [lambda a, b, c, d: _push(f'_E[_cs[{a}]]')]
    H['STORE_GLOBAL'] = [lambda a, b, c, d: f'_E[_cs[{a}]]=_st[_sp]_st[_sp]=nil _sp=_sp-1']
    H['INDEX'] = [lambda a, b, c, d: [
        'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        '_st[_sp]=_st[_sp][_k]']]
    H['SETINDEX'] = [lambda a, b, c, d: [
        'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        'local _t=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        '_t[_k]=_v']]
    H['ROT3'] = [lambda a, b, c, d: [
        'local _c1=_st[_sp]local _b1=_st[_sp-1]local _a1=_st[_sp-2]',
        '_st[_sp-2]=_b1 _st[_sp-1]=_c1 _st[_sp]=_a1']]
    H['POP'] = [lambda a, b, c, d: '_st[_sp]=nil _sp=_sp-1']
    H['CALL'] = [lambda a, b, c, d: [
        'local _ag={}',
        f'for _i=1,{a} do _ag[_i]=_st[_sp-{a}+_i] end',
        f'local _fn=_st[_sp-{a}]',
        f'for _i=_sp-{a},_sp do _st[_i]=nil end',
        f'_sp=_sp-{a}-1',
        f'local _r=_pk(_fn(_U(_ag,1,{a})))',
    ] + _call_tail(b)]
    H['CALLV'] = [lambda a, b, c, d: [
        'local _mv={} local _mn=0',
        'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        '_sp=_sp-1',
        'local _ag={}',
        f'for _i=1,_mn do _ag[{a}+_i]=_mv[_mn-_i+1] end',
        f'for _i=1,{a} do _ag[_i]=_st[_sp-{a}+_i] end',
        f'local _fn=_st[_sp-{a}]',
        f'for _i=_sp-{a},_sp do _st[_i]=nil end',
        f'_sp=_sp-{a}-1',
        f'local _r=_pk(_fn(_U(_ag,1,{a}+_mn)))',
    ] + _call_tail(b)]
    H['CALLM'] = [lambda a, b, c, d: [
        f'local _obj=_st[_sp-{b}]',
        f'local _fn=_obj[_cs[{a}]]',
        'local _ag={}',
        f'for _i=1,{b} do _ag[_i]=_st[_sp-{b}+_i] end',
        f'for _i=_sp-{b},_sp do _st[_i]=nil end',
        f'_sp=_sp-{b}-1',
        f'local _r=_pk(_fn(_obj,_U(_ag,1,{b})))',
    ] + _call_tail(c)]
    H['CALLMV'] = [lambda a, b, c, d: [
        'local _mv={} local _mn=0',
        'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        '_sp=_sp-1',
        f'local _obj=_st[_sp-{b}]',
        f'local _fn=_obj[_cs[{a}]]',
        'local _ag={}',
        f'for _i=1,_mn do _ag[{b}+_i]=_mv[_mn-_i+1] end',
        f'for _i=1,{b} do _ag[_i]=_st[_sp-{b}+_i] end',
        f'for _i=_sp-{b},_sp do _st[_i]=nil end',
        f'_sp=_sp-{b}-1',
        f'local _r=_pk(_fn(_obj,_U(_ag,1,{b}+_mn)))',
    ] + _call_tail(c)]
    H['RETURN'] = [lambda a, b, c, d: [
        f'local _t={{n={a}}}',
        f'for _i={a},1,-1 do _t[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        'return _t']]
    H['RETURNV'] = [lambda a, b, c, d: [
        'local _mv={} local _mn=0',
        'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        '_sp=_sp-1',
        f'local _t={{n={a}+_mn}}',
        f'for _i=1,{a} do _t[_i]=_st[_sp-{a}+_i] end',
        f'for _i=1,_mn do _t[{a}+_i]=_mv[_mn-_i+1] end',
        'return _t']]
    H['JMP'] = [lambda a, b, c, d: f'_pc={a}']
    H['JMPF_POP'] = [lambda a, b, c, d: [
        'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        f'if not _v then _pc={a} end']]
    H['JMPF_KEEP'] = [lambda a, b, c, d:
        f'if not _st[_sp] then _pc={a} else _st[_sp]=nil _sp=_sp-1 end']
    H['JMPT_KEEP'] = [lambda a, b, c, d:
        f'if _st[_sp] then _pc={a} else _st[_sp]=nil _sp=_sp-1 end']
    for name, sym in [('EQ', '=='), ('NE', '~='), ('LT', '<'), ('LE', '<='),
                      ('GT', '>'), ('GE', '>='), ('ADD', '+'), ('SUB', '-'),
                      ('MUL', '*'), ('DIV', '/'), ('MOD', '%'), ('POW', '^'),
                      ('CONCAT', '..')]:
        H[name] = [lambda a, b, c, d, s=sym:
                   f'_st[_sp-1]=_st[_sp-1]{s}_st[_sp] _st[_sp]=nil _sp=_sp-1']
    H['IDIV'] = [lambda a, b, c, d: [
        '_st[_sp-1]=_floor(_st[_sp-1]/_st[_sp])',
        '_st[_sp]=nil _sp=_sp-1']]
    H['NEG'] = [lambda a, b, c, d: '_st[_sp]=-_st[_sp]']
    H['NOT'] = [lambda a, b, c, d: '_st[_sp]=not _st[_sp]']
    H['LEN'] = [lambda a, b, c, d: '_st[_sp]=#_st[_sp]']
    H['NEWTABLE'] = [lambda a, b, c, d: '_sp=_sp+1 _st[_sp]={}']
    H['SETTABLE'] = [lambda a, b, c, d: [
        'local _v=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        'local _k=_st[_sp]_st[_sp]=nil _sp=_sp-1',
        '_st[_sp][_k]=_v']]
    H['MARK'] = [lambda a, b, c, d: '_sp=_sp+1 _st[_sp]=_MK']
    H['SETLISTV'] = [lambda a, b, c, d: [
        'local _mv={} local _mn=0',
        'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        '_sp=_sp-1',
        'local _t=_st[_sp]',
        f'for _i=1,_mn do _t[{a}+_i-1]=_mv[_mn-_i+1] end']]
    H['ADJUST'] = [lambda a, b, c, d: [
        f'if {a}>0 then for _i=1,{a} do _sp=_sp+1 _st[_sp]=nil end elseif {a}<0 then _sp=_sp+{a} end']]
    H['ADJUSTV'] = [lambda a, b, c, d: [
        'local _mv={} local _mn=0',
        'while _st[_sp]~=_MK do _mn=_mn+1 _mv[_mn]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        '_sp=_sp-1',
        'local _fx={}',
        f'for _i=1,{b} do _fx[_i]=_st[_sp-{b}+_i] _st[_sp-{b}+_i]=nil end',
        f'_sp=_sp-{b}',
        f'for _i=1,{a} do',
        f' _sp=_sp+1',
        f' if _i<={b} then _st[_sp]=_fx[_i] elseif _i-{b}<=_mn then _st[_sp]=_mv[_mn-(_i-{b})+1] else _st[_sp]=nil end',
        'end']]
    H['MAKEFUNC'] = [lambda a, b, c, d: [
        'local _ups={}',
        f'for _i={b},1,-1 do _ups[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        f'_sp=_sp+1 _st[_sp]=function(...) local _r=_run(_pr[{a}],_ups,...) return _U(_r,1,_r.n) end']]
    H['VARARG'] = [lambda a, b, c, d: [
        f'for _i=1,{a} do _sp=_sp+1 _st[_sp]=_av[_npar+_i] end']]
    H['VARARGM'] = [lambda a, b, c, d: [
        'for _i=_npar+1,_av.n do _sp=_sp+1 _st[_sp]=_av[_i] end']]
    H['FORBODY'] = [lambda a, b, c, d: f'_loc[{b}]={{_loc[{a}][1]}}']
    H['FORTEST'] = [lambda a, b, c, d: [
        f'if (_loc[{c}][1]>0 and _loc[{a}][1]>_loc[{b}][1]) or (_loc[{c}][1]<=0 and _loc[{a}][1]<_loc[{b}][1]) then _pc={d} end']]
    H['FORINC'] = [lambda a, b, c, d: [
        f'_loc[{a}][1]=_loc[{a}][1]+_loc[{b}][1] _pc={c}']]
    H['CHECKNIL'] = [lambda a, b, c, d: f'if _st[_sp-{a}]==nil then _sp=_sp-{a}-1 _pc={b} end']
    H['FORGEN_ASSIGN'] = [lambda a, b, c, d: [
        'local _vs={}',
        f'for _i=1,{c} do _vs[_i]=_cd[_pc] _pc=_pc+1 end',
        'local _vl={}',
        f'for _i={a},1,-1 do _vl[_i]=_st[_sp] _st[_sp]=nil _sp=_sp-1 end',
        f'_loc[{b}]={{_vl[1]}}',
        f'for _i=1,{c} do _loc[_vs[_i]]={{_vl[_i]}} end']]
    return H


# ======================================================================
# Émetteur Lua (style Luraph : slots numériques + dispatcher géant)
# ======================================================================

def _junk_lines(rng, count, decoy_slot_ids):
    lines = []
    for _ in range(count):
        jv = '_' + ''.join(rng.choices('abcdefghijklmnopqrstuvwxyz', k=rng.randint(2, 4))) + str(rng.randint(0, 99))
        kind = rng.randrange(7)
        if kind == 0:
            lines.append(f'local {jv}=(_pc*{rng.randint(2, 97)}+{rng.randint(0, 65535)})%65536 _jx=_jx+{jv}%{rng.randint(2, 251)}')
        elif kind == 1:
            lines.append(f'_jx=_jx+_pc%{rng.randint(2, 251)}')
        elif kind == 2:
            lines.append(f'_jk[#_jk+1]=_pc%{rng.randint(2, 251)} if #_jk>24 then _jk={{}} end')
        elif kind == 3 and decoy_slot_ids:
            lines.append(f'local {jv}=_S[{rng.choice(decoy_slot_ids)}]')
        elif kind == 4:
            lines.append('if _jx==_jx then _jx=_jx+0 end')
        elif kind == 5:
            lines.append(f'local {jv}=#_jk+_pc%{rng.randint(2, 251)}')
        else:
            lines.append(f'_jx=(_jx*33+{rng.randint(1, 65535)})%65536')
    return lines


def _decoy_expr(rng):
    k = rng.randrange(8)
    if k == 0:
        return str(rng.randint(-100000, 1000000))
    if k == 1:
        return "'" + ''.join(rng.choices('abcdefghijklmnopqrstuvwxyz0123456789_', k=rng.randint(3, 18))) + "'"
    if k == 2:
        return rng.choice(['true', 'false'])
    if k == 3:
        return f'function() return {rng.randint(-1000, 1000)} end'
    if k == 4:
        return '{' + ','.join(str(rng.randint(0, 999)) for _ in range(rng.randint(1, 6))) + '}'
    if k == 5:
        return rng.choice(['string', 'math', 'table', 'print', 'pairs', 'select', 'type', 'tostring'])
    if k == 6:
        return f'{rng.random() * 1000:.6f}'
    return f'({rng.randint(0, 100000)}*{rng.randint(2, 99)}+{rng.randint(0, 999)})%65536'


def emit_vm(protos_real, main_old, cfg, rng, preset_name):
    handlers = _handlers()
    op_names = list(OPDEFS.keys())
    opcode_values = dict(zip(op_names, rng.sample(range(100000, 1000000), len(op_names))))
    used_vals = set(opcode_values.values())
    decoy_vals = []
    pool = rng.sample(range(100000, 1000000), cfg['decoy_branches'] + len(used_vals) + 16)
    for v in pool:
        if v not in used_vals:
            decoy_vals.append(v)
        if len(decoy_vals) >= cfg['decoy_branches']:
            break

    # protos decoy
    decoys = []
    for _ in range(cfg['decoy_protos']):
        code = []
        for _2 in range(rng.randint(5, 60)):
            op = rng.choice(op_names)
            nops = OPDEFS[op]
            if nops == 'var':
                _nv = rng.randint(0, 4)
                operands = [rng.randint(1, 3), rng.randint(0, 40), _nv] + \
                    [rng.randint(0, 40) for _3 in range(_nv)]
            else:
                operands = [rng.randint(-10, 2000) for _3 in range(nops)]
            code.append([op, operands])
        consts = []
        for _2 in range(rng.randint(0, 8)):
            consts.append(rng.choice([rng.randint(-1000, 100000),
                                      ''.join(rng.choices('abcdefghijklmnopqrstuvwxyz_', k=rng.randint(2, 12))).encode('latin1')]))
        decoys.append({'code': code, 'consts': consts, 'nparams': rng.randint(0, 3),
                       'vararg': rng.random() < 0.5, 'updescs': []})

    all_protos = list(protos_real) + decoys
    order = list(range(len(all_protos)))
    rng.shuffle(order)
    final_index = {old: new for new, old in enumerate(order)}
    final_protos = [all_protos[i] for i in order]
    for p in protos_real:
        for instr in p['code']:
            if instr[0] == 'MAKEFUNC':
                old = instr[1][0] - 1
                instr[1][0] = final_index[old] + 1
    main_pos1 = final_index[main_old] + 1

    blob = _serialize(final_protos, opcode_values, main_pos1)
    seeds = [rng.randrange(65536) for _ in range(cfg['passes'])]
    data = blob
    for sd in seeds:
        data = _cipher(data, sd)
    alpha, _rev, tlq_seed, chunks = _make_chunks(data, rng, cfg['chunk'], cfg['frag'])

    # slots
    slot_plan = [
        ('byte', 'string.byte'), ('char', 'string.char'), ('floor', 'math.floor'),
        ('concat', 'table.concat'), ('unpack', 'table.unpack or unpack'),
        ('select', 'select'), ('tonumber', 'tonumber'), ('err', 'error'), ('E', '_E'),
    ]
    for i, sd in enumerate(seeds):
        slot_plan.append((f'seed{i}', str(sd)))
    slot_plan.append(('tlq', str(tlq_seed)))
    decoy_slot_ids = []
    slot_ids = rng.sample(range(1, 1000000), len(slot_plan) + cfg['decoy_slots'])
    slot_map = {}
    assign_lines = []
    for (key, expr), sid in zip(slot_plan, slot_ids):
        slot_map[key] = sid
        assign_lines.append(f'_S[{sid}]={expr}')
    decoy_exprs = [_decoy_expr(rng) for _ in range(cfg['decoy_slots'])]
    for expr, sid in zip(decoy_exprs, slot_ids[len(slot_plan):]):
        decoy_slot_ids.append(sid)
        assign_lines.append(f'_S[{sid}]={expr}')
    rng.shuffle(assign_lines)

    def sim(seed, calls):
        s = seed
        out = []
        for d in calls:
            s = (s * 83 + d) % 65521
            out.append(s)
        return out
    ca = sim(7800, [993])[0]
    cb = sim(7800, [814])[0]
    cc = sim(7800, [993, 250])[1]

    L = []
    L.append(f'-- This file was protected using ONYX VM v1.0 [preset={preset_name}]')
    L.append('local _S={}')
    L.append('local _E=(_ENV or (getfenv and getfenv()) or _G)')
    L.extend(assign_lines)
    for key, local in [('byte', '_byte'), ('char', '_char'), ('floor', '_floor'),
                       ('concat', '_concat'), ('unpack', '_U'), ('select', '_sel'),
                       ('tonumber', '_tonum'), ('err', '_err')]:
        L.append(f'local {local}=_S[{slot_map[key]}]')
    L.append(
        'local _c=(function()'
        'local function m(x)local s=x return function(d)s=(s*83+d)%65521 return s end end '
        'local f=m(7800)local g=m(7800)local h=f local a=f(993)local b=g(814)local c=f(250) '
        f'return (h==f)and(f~=g)and a=={ca} and b=={cb} and c=={cc} '
        'end)()'
    )
    L.append(f"local _alpha='{alpha}'")
    L.append('local _rev={}for _i=1,#_alpha do _rev[_byte(_alpha,_i)]=_i-1 end')
    L.append('local _ch={')
    for (n1, n2, frags, chk, ln) in chunks:
        L.append(f'{{{n1},{n2},{{')
        for fr in frags:
            L.append(f"'{fr}',")
        L.append(f'}},{chk},{ln}}},')
    L.append('}')
    L.append(f"local _tlq=(188671+_S[{slot_map['tlq']}])%1048576")
    L.append('local _bs={}')
    L.append('for _ci=1,#_ch do')
    L.append('local _e=_ch[_ci]')
    L.append("local _s=''")
    L.append('for _fi=1,#_e[3] do _s=_s.._e[3][_fi] end')
    L.append('local _bm={}')
    L.append('for _gi=1,#_s,5 do')
    L.append('local _v=0')
    L.append('for _go=0,4 do _v=_v*85+_rev[_byte(_s,_gi+_go)] end')
    L.append('_bm[#_bm+1]=_floor(_v/16777216)%256')
    L.append('_bm[#_bm+1]=_floor(_v/65536)%256')
    L.append('_bm[#_bm+1]=_floor(_v/256)%256')
    L.append('_bm[#_bm+1]=_v%256')
    L.append('end')
    L.append('local _tle=(_e[1]+_e[2]+_tlq)%4294967296')
    L.append('for _bi=1,_e[5] do _tle=(_tle*234549+_bm[_bi])%4294967296 end')
    L.append("if _tle~=_e[4] then _err('',0) end")
    L.append("for _bi=_e[5]+1,#_bm do if _bm[_bi]~=0 then _err('',0) end end")
    L.append('for _bi=1,_e[5] do _bs[#_bs+1]=_bm[_bi] end')
    L.append('_tlq=(_tle%1048575)+1')
    L.append('end')
    for pi in range(len(seeds) - 1, -1, -1):
        sid = slot_map[f'seed{pi}']
        L.append(f'do local _st=_S[{sid}]%65536 local _pv=0')
        L.append('for _i=1,#_bs do _st=((_st%257)*(_st%257)+_st*669+523+(_c and 237 or 222))%65536')
        L.append('local _b=_bs[_i] _bs[_i]=(_b-_floor(_st/256)%256-_pv)%256 _pv=_b _st=(_st+_b)%65536 end')
        L.append('end')
    L.append('local _bp=1')
    L.append('local function _rd() local _v=0 local _sh=1 while true do local _b=_bs[_bp] _bp=_bp+1 _v=_v+(_b%128)*_sh _sh=_sh*128 if _b<128 then break end end return _v end')
    L.append('local function _rs() local _v=_rd() if _v%2==0 then return _v/2 else return -((_v+1)/2) end end')
    L.append("local function _rstr() local _ln=_rd() local _s='' for _i=1,_ln do _s=_s.._char(_bs[_bp]) _bp=_bp+1 end return _s end")
    L.append('local _pr={}')
    L.append('local _np=_rd() local _main=_rd()')
    L.append('local _opc={}')
    for _opn in op_names:
        _oc = -1 if OPDEFS[_opn] == 'var' else OPDEFS[_opn]
        L.append(f'_opc[{opcode_values[_opn]}]={_oc}')
    L.append('for _pi=1,_np do')
    L.append('local _npar=_rd() local _fl=_rd() local _nup=_rd()')
    L.append('for _i=1,_nup do _rd() _rd() end')
    L.append('local _nc=_rd() local _cs={}')
    L.append('for _i=1,_nc do')
    L.append('local _tg=_rd()')
    L.append('if _tg==1 then _cs[_i]=true elseif _tg==2 then _cs[_i]=false elseif _tg==3 then _cs[_i]=_tonum(_rstr()) elseif _tg==4 then _cs[_i]=_rstr() end')
    L.append('end')
    L.append('local _ncd=_rd() local _cd={}')
    L.append('for _i=1,_ncd do')
    L.append('local _opv=_rd() _cd[#_cd+1]=_opv')
    L.append('local _oc=_opc[_opv]')
    L.append("if _oc==nil then _err('',0) end")
    L.append('if _oc<0 then')
    L.append('local _o1=_rs() local _o2=_rs() local _o3=_rs()')
    L.append('_cd[#_cd+1]=_o1 _cd[#_cd+1]=_o2 _cd[#_cd+1]=_o3')
    L.append('for _j=1,_o3 do _cd[#_cd+1]=_rs() end')
    L.append('else')
    L.append('for _j=1,_oc do _cd[#_cd+1]=_rs() end')
    L.append('end')
    L.append('end')
    L.append('_pr[_pi]={_cd,_cs,_npar,_fl}')
    L.append('end')
    L.append("local _pk=function(...) return {n=_sel('#',...),...} end")
    L.append('local _MK={}')
    L.append('local function _run(_p,_up,...)')
    L.append('local _cd=_p[1] local _cs=_p[2] local _npar=_p[3]')
    L.append('local _av=_pk(...)')
    L.append('local _loc={}')
    L.append('for _i=1,_npar do _loc[_i]={_av[_i]} end')
    L.append('local _st={} local _sp=0 local _pc=1')
    L.append('local _jk={} local _jx=0')
    L.append('while true do')
    L.append('local _op=_cd[_pc] _pc=_pc+1')
    shuffled_ops = list(op_names)
    rng.shuffle(shuffled_ops)
    names = ['_a', '_b', '_c', '_d']
    for hi, op in enumerate(shuffled_ops):
        kw = 'if' if hi == 0 else 'elseif'
        L.append(f'{kw} _op=={opcode_values[op]} then')
        L.extend(_junk_lines(rng, cfg['junk'], decoy_slot_ids))
        nops = OPDEFS[op]
        fetch_n = 3 if nops == 'var' else nops
        for fi in range(fetch_n):
            L.append(f'local {names[fi]}=_cd[_pc]_pc=_pc+1')
        _hf = handlers[op]
        if isinstance(_hf, list):
            _hf = _hf[0]
        body = _hf(names[0], names[1], names[2], names[3])
        if isinstance(body, str):
            body = [body]
        L.extend(body)
    for dv in decoy_vals:
        L.append(f'elseif _op=={dv} then')
        L.extend(_junk_lines(rng, rng.randint(2, 4), decoy_slot_ids))
        L.append('_jx=_jx+_pc%97')
    L.append("else _err('',0) end")
    L.append('end')
    L.append('end')
    L.append('local _r=_run(_pr[_main],{},...)')
    L.append('return _U(_r,1,_r.n)')
    filler = {'light': 0, 'standard': 100, 'executor': 600, 'paranoid': 1500}.get(preset_name, 0)
    for _ in range(filler):
        L.append('-- ' + ''.join(rng.choices('0123456789abcdef', k=24)))
    text = '\n'.join(L) + '\n'
    stats = {
        'input_bytes': None,
        'output_bytes': len(text.encode('latin1')),
        'output_lines': text.count('\n'),
        'real_protos': len(protos_real),
        'total_protos': len(final_protos),
        'slots': len(assign_lines),
        'opcodes': len(opcode_values),
        'decoy_branches': len(decoy_vals),
        'chunks': len(chunks),
        'passes': len(seeds),
    }
    return text, stats


def protect(src, preset='executor', seed=None):
    if src.startswith('\xef\xbb\xbf'):
        src = src[3:]
    rng = random.Random(seed)
    cfg = PRESETS[preset]
    ast = Parser(tokenize(src)).parse_chunk()
    protos, main_idx = compile_chunk(ast)
    out, stats = emit_vm(protos, main_idx, cfg, rng, preset)
    thunks = stats.get('tmp')
    return out, stats


def loader_snippet(url):
    return f'loadstring(game:HttpGet("{url}"))()'


def main():
    ap = argparse.ArgumentParser(description='Obfuscateur VM style Luraph pour Lua/Luau')
    ap.add_argument('input')
    ap.add_argument('-o', '--output', default=None)
    ap.add_argument('--preset', choices=list(PRESETS.keys()), default='executor')
    ap.add_argument('--seed', type=int, default=None)
    ap.add_argument('--loader', default=None, help='URL d\'hébergement : affiche aussi le loader loadstring')
    args = ap.parse_args()
    seed = args.seed if args.seed is not None else random.randrange(1 << 30)
    src = open(args.input, 'rb').read().decode('latin1')
    try:
        out, stats = protect(src, preset=args.preset, seed=seed)
    except (ParseError, CompileError, ValueError) as e:
        print(f'erreur: {e}', file=sys.stderr)
        sys.exit(1)
    out_path = args.output or (args.input.rsplit('.', 1)[0] + '.obfuscated.lua')
    with open(out_path, 'wb') as f:
        f.write(out.encode('latin1'))
    stats['input_bytes'] = len(src.encode('latin1'))
    print(f'preset={args.preset} seed={seed} stats={stats} -> {out_path}', file=sys.stderr)
    if args.loader:
        print(loader_snippet(args.loader))


if __name__ == '__main__':
    main()
