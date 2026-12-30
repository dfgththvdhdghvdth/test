--[[
================================================================================
  deobf.lua — Déobfuscateur de la couche "chaînes" (Pasteblox / Eidolon)
  Cible : https://pasteblox.com/raw/3pvvk3yuk9  (Dress To Impress)
================================================================================

  CE QUE CE SCRIPT CASSE (couche 2 — l'encodage des chaînes du tableau roster) :
    • Les entrées préfixées "G"  = base64 à alphabet mélangé (table `root`,
      64 symboles, écrite en clair dans le fichier obfusqué).
    • Les entrées préfixées "("  = base85 custom (table `profile`, 85 symboles,
      elle aussi en clair).
    • Les alphabets sont extraits du source au runtime (copie embarquée plus
      bas en secours), les 3 inversions de segments du roster sont défaites,
      puis chaque entrée est décodée avec un port fidèle des décodeurs
      d'origine (vues dans le fichier, chunks 2-3).

  CE QUE CE SCRIPT NE CASSE PAS (honnêtement) :
    • Couche 3 : les chaînes décodées sont ensuite déchiffrées au runtime par
      un second mécanisme (PRNG LCG + substitution) avant usage.
    • Couche 4 : le corps principal est une VM Eidolon à control-flow aplati.
      Récupérer le Lua d'origine demande un "lifter" (mapper états -> opcodes,
      reconstruire le flot) : c'est le vrai travail, pas une formalité.
  Donc : chaînes = quelques minutes | source complet = effort réel.

  UTILISATION :
    1) Executor Roblox : exécute ce fichier tel quel — il récupère le raw
       Pasteblox via game:HttpGet, décode tout, écrit "deobf_out.lua"
       (via writefile si disponible) et expose la table DECODED_ROSTER.
    2) Lua classique   : place le source obfusqué dans un fichier nommé
       "obf_source.lua" (même dossier), puis lance ce script.
    3) Manuel          : colle ton source dans SOURCE_OVERRIDE ci-dessous,
       ou appelle DEOBF.decodeG("G...") / DEOBF.decodeParen("(...)") à la main
       (les alphabets embarqués suffisent).

  SORTIE : une table Lua `local DECODED_ROSTER = { ... }` dans l'ordre
  d'origine du roster (avant les 3 swaps). Au runtime, window(i) =
  roster[i+7376] s'applique APRÈS les swaps : sois cohérent en comparant.

  Fait pour tester la robustesse de sa propre protection (code de l'auteur).
================================================================================
]]

local DEOBF = {}
DEOBF._VERSION = "1.1"
DEOBF._SOURCE_URL = "https://pasteblox.com/raw/3pvvk3yuk9"

-- >>> OPTION : colle ici le source obfusqué si HttpGet/les fichiers échouent.
local SOURCE_OVERRIDE = nil
-- >>> OPTION : true pour aussi print() le dump complet même si writefile
--     réussit (la console d'un executor peut tronquer les gros prints).
local PRINT_FULL_OUTPUT = false

--------------------------------------------------------------------------------
-- Alphabets embarqués (secours + autotest). Au runtime, ceux extraits du
-- source font foi ; ceux-ci sont une copie fidèle des tables `root`/`profile`.
--------------------------------------------------------------------------------

local ROOT_LITERAL = [==[{g=39;n=21;["2"]=37;["6"]=58;h=13;b=27,A=32,G=29,i=15;o=30,N=19,X=49,e=36,s=7,Q=25,["1"]=24;u=1;["+"]=53,["5"]=44;y=46,J=41;["7"]=47,["4"]=45;B=0,["9"]=61,a=38,I=31;k=23;z=4;U=22,r=14,W=50;q=12,O=59,L=28,["8"]=3;Y=57;l=48,f=42;Z=5;m=54;K=18;p=2,d=20;C=40,["3"]=16,w=17,t=6,F=55,["/"]=52;M=11;S=60;["0"]=33,V=10,D=63,R=43,j=35,T=56,H=8,P=51;v=62,x=26,E=34,c=9}]==]

local PROFILE_LITERAL = [==[{[";"]=21,["?"]=76,["="]=10,P=37,["3"]=55,f=73,["4"]=6;["`"]=15;["["]=50;["0"]=27,["/"]=59,V=69,s=5,d=23;X=1;M=38,[":"]=53,r=57,U=74,m=33;_=8,["]"]=18;["5"]=56,["8"]=11;G=45;o=43;["*"]=28;H=30,S=20;["\\"]=17;[")"]=2;["#"]=12,["+"]=29;R=67;I=65,n=83,Z=52,D=63;K=49,["."]=64;F=80,e=19;E=47;O=40,t=44,["!"]=72,Q=7,W=22;["<"]=35,["6"]=48,T=24;h=62;["$"]=46,l=75,N=41;b=68,c=77;[">"]=60;["^"]=70,C=4;["\""]=81,["7"]=32;["@"]=3;i=84,j=58,p=82;J=0;[","]=34;A=39,L=51;["("]=14,Y=54;["&"]=26,["2"]=79;a=9;["%"]=13,["1"]=25,g=16,q=42,["9"]=61;B=66;["-"]=36,["'"]=31,k=71,u=78}]==]

--------------------------------------------------------------------------------
-- Mini-lecteur de littéraux Lua (strings échappées + tables simples).
-- Aucun eval/loadstring : on reproduit les règles d'échappement Lua/Luau.
--------------------------------------------------------------------------------

local function readStringLiteral(src, i)
	-- src[i] est un guillemet (simple ou double).
	-- Retourne (valeur, prochainIndex) ou (nil) si chaîne non terminée.
	local q = src:sub(i, i)
	local n = #src
	local j = i + 1
	local out = {}
	while j <= n do
		local c = src:sub(j, j)
		if c == q then
			return table.concat(out), j + 1
		elseif c == "\\" then
			local d = src:sub(j + 1, j + 1)
			if d == "" then
				return nil
			elseif d:match("%d") then
				local k = j + 1
				local val = 0
				local cnt = 0
				while cnt < 3 do
					local ch = src:sub(k, k)
					if ch:match("%d") then
						val = val * 10 + tonumber(ch)
						k = k + 1
						cnt = cnt + 1
					else
						break
					end
				end
				out[#out + 1] = string.char(val % 256)
				j = k
			elseif d == "x" then
				-- échappement hexadécimal Luau \xXX
				local hex = src:sub(j + 2, j + 3)
				if hex:match("^%x%x$") then
					out[#out + 1] = string.char(tonumber(hex, 16))
					j = j + 4
				else
					out[#out + 1] = "x"
					j = j + 2
				end
			elseif d == "z" then
				-- \z : saute les blancs suivants (Lua 5.2+/Luau)
				local k = j + 2
				while k <= n and src:sub(k, k):match("%s") do
					k = k + 1
				end
				j = k
			elseif d == "n" then
				out[#out + 1] = "\n"
				j = j + 2
			elseif d == "r" then
				out[#out + 1] = "\r"
				j = j + 2
			elseif d == "t" then
				out[#out + 1] = "\t"
				j = j + 2
			elseif d == "a" then
				out[#out + 1] = "\a"
				j = j + 2
			elseif d == "b" then
				out[#out + 1] = "\b"
				j = j + 2
			elseif d == "f" then
				out[#out + 1] = "\f"
				j = j + 2
			elseif d == "v" then
				out[#out + 1] = "\v"
				j = j + 2
			elseif d == "\n" then
				-- continuation de ligne : rien n'est émis
				j = j + 2
			else
				-- \\ \" \' et tout autre caractère échappé : le caractère
				-- lui-même (comportement du lexer Lua/Luau).
				out[#out + 1] = d
				j = j + 2
			end
		else
			out[#out + 1] = c
			j = j + 1
		end
	end
	return nil
end

local function extractTableLiterals(src, varname)
	-- Toutes les occurrences de `varname = { ... }`, littéraux complets,
	-- en respectant les strings (accolades dedans ignorées).
	local results = {}
	local pos = 1
	local n = #src
	while pos <= n do
		local s, e = src:find(varname .. "%s*=%s*{", pos)
		if not s then
			break
		end
		local before = src:sub(s - 1, s - 1)
		if before:match("[%w_]") then
			pos = e
		else
			local brace = e -- le motif se termine par '{'
			local depth = 0
			local j = brace
			local closePos = nil
			while j <= n do
				local c = src:sub(j, j)
				if c == '"' or c == "'" then
					local _, ni = readStringLiteral(src, j)
					if not ni then
						j = n + 1
						break
					end
					j = ni
				elseif c == "{" then
					depth = depth + 1
					j = j + 1
				elseif c == "}" then
					depth = depth - 1
					j = j + 1
					if depth == 0 then
						closePos = j - 1
						break
					end
				else
					j = j + 1
				end
			end
			if closePos then
				results[#results + 1] = src:sub(brace, closePos)
				pos = closePos + 1
			else
				pos = e
			end
		end
	end
	return results
end

local function parseAlphabet(lit)
	-- Parse "{clef=valeur;...}" où clef est un identifiant ou ["x"].
	local t = {}
	local i = 2
	local n = #lit
	local function skipSep()
		while i <= n do
			local c = lit:sub(i, i)
			if c == ";" or c == "," or c:match("%s") then
				i = i + 1
			else
				break
			end
		end
	end
	local function skipWs()
		while i <= n and lit:sub(i, i):match("%s") do
			i = i + 1
		end
	end
	while true do
		skipSep()
		if i > n or lit:sub(i, i) == "}" then
			break
		end
		local key
		local c = lit:sub(i, i)
		if c == "[" then
			-- forme ["x"] : '[' puis littéral chaîne puis ']'
			i = i + 1
			skipWs()
			local qc = lit:sub(i, i)
			if qc ~= '"' and qc ~= "'" then
				break
			end
			local val, ni = readStringLiteral(lit, i)
			if not val then
				break
			end
			key = val
			i = ni
			skipWs()
			if lit:sub(i, i) == "]" then
				i = i + 1
			end
		elseif c == '"' or c == "'" then
			-- forme "x" (par robustesse)
			local val, ni = readStringLiteral(lit, i)
			if not val then
				break
			end
			key = val
			i = ni
		else
			local id = lit:match("^([%a_][%w_]*)", i)
			if not id then
				break
			end
			key = id
			i = i + #id
		end
		skipWs()
		if lit:sub(i, i) ~= "=" then
			break
		end
		i = i + 1
		skipWs()
		local num = lit:match("^%-?%d+", i)
		if not num then
			break
		end
		t[key] = tonumber(num)
		i = i + #num
	end
	return t
end

local function parseStringList(lit)
	-- Parse une table ne contenant que des littéraux chaînes séparés
	-- par ';' ou ',' (format du roster).
	local out = {}
	local i = 2
	local n = #lit
	while i <= n do
		local c = lit:sub(i, i)
		if c == '"' or c == "'" then
			local val, ni = readStringLiteral(lit, i)
			if not val then
				break
			end
			out[#out + 1] = val
			i = ni
		elseif c == "}" then
			break
		else
			i = i + 1
		end
	end
	return out
end

local function isPermutation(t, lo, hi)
	if type(t) ~= "table" then
		return false
	end
	local seen = {}
	local count = 0
	for _, v in pairs(t) do
		count = count + 1
		if type(v) ~= "number" or v % 1 ~= 0 or v < lo or v > hi or seen[v] then
			return false
		end
		seen[v] = true
	end
	return count == (hi - lo + 1)
end

local function parseSwaps(src)
	-- Cherche ipairs({{1;666};{1;110};{111;666}}) juste après le roster.
	local s, e = src:find("ipairs%s*%(%s*{{")
	if s then
		local closePos = src:find("}}", e, true)
		if closePos then
			local chunk = src:sub(e, closePos + 1)
			local nums = {}
			for num in chunk:gmatch("%d+") do
				nums[#nums + 1] = tonumber(num)
			end
			if #nums >= 2 and #nums % 2 == 0 then
				local swaps = {}
				for i = 1, #nums, 2 do
					swaps[#swaps + 1] = {nums[i], nums[i + 1]}
				end
				return swaps
			end
		end
	end
	-- Valeurs vues dans le fichier cible.
	return {{1, 666}, {1, 110}, {111, 666}}
end

local function reverseRange(t, a, b)
	a = math.max(a, 1)
	b = math.min(b, #t)
	while a < b do
		t[a], t[b] = t[b], t[a]
		a = a + 1
		b = b - 1
	end
end

--------------------------------------------------------------------------------
-- Décodeurs (ports fidèles du code d'origine, telemetry retirée).
--------------------------------------------------------------------------------

-- Entrées "G..." : base64 custom, alphabet char -> 0..63.
-- Groupes de 4 symboles -> 3 octets (big-endian). '=' termine la chaîne :
-- le 1er octet est toujours émis, le 2e seulement si le symbole suivant
-- n'est pas '='. Les caractères hors alphabet (et hors '=') sont ignorés.
function DEOBF.decodeG(entry, alphabet)
	local s = entry:sub(2)
	local len = #s
	local out = {}
	local acc = 0
	local probe = 0
	local i = 1
	while i <= len do
		local ch = s:sub(i, i)
		local v = alphabet[ch]
		if v then
			acc = acc + v * (64 ^ (3 - probe))
			probe = probe + 1
			if probe == 4 then
				probe = 0
				local b1 = math.floor(acc / 65536)
				local b2 = math.floor((acc % 65536) / 256)
				local b3 = acc % 256
				out[#out + 1] = string.char(b1, b2, b3)
				acc = 0
			end
		elseif ch == "=" then
			out[#out + 1] = string.char(math.floor(acc / 65536))
			if i >= len or s:sub(i + 1, i + 1) ~= "=" then
				out[#out + 1] = string.char(math.floor((acc % 65536) / 256))
			end
			break
		end
		i = i + 1
	end
	return table.concat(out)
end

-- Entrées "(..." : base85 custom, alphabet char -> 0..84.
-- Groupes de 5 symboles -> 4 octets (big-endian), lus de gauche à droite.
-- Dernier groupe partiel (2..4 symboles) : positions manquantes paddées
-- avec 84, émission de (taille-1) octets. Groupe de 1 symbole : rien.
-- Un caractère hors alphabet annule l'émission du groupe entier.
function DEOBF.decodeParen(entry, alphabet)
	local s = entry:sub(2)
	local probe = #s
	local out = {}
	local shard = 1
	while shard <= probe do
		local remaining = (probe - shard) + 1
		local frame = remaining >= 5 and 5 or remaining
		local acc = 0
		local lease = frame > 1
		for budget = 0, 4 do
			local schema
			if budget < frame then
				schema = alphabet[s:sub(shard + budget, shard + budget)]
				if not schema then
					lease = false
					break
				end
			else
				schema = 84
			end
			acc = acc * 85 + schema
		end
		if lease then
			local b1 = math.floor(acc / 16777216) % 256
			local b2 = math.floor(acc / 65536) % 256
			local b3 = math.floor(acc / 256) % 256
			local b4 = acc % 256
			if frame == 5 then
				out[#out + 1] = string.char(b1, b2, b3, b4)
			elseif frame == 4 then
				out[#out + 1] = string.char(b1, b2, b3)
			elseif frame == 3 then
				out[#out + 1] = string.char(b1, b2)
			elseif frame == 2 then
				out[#out + 1] = string.char(b1)
			end
		end
		shard = shard + frame
	end
	return table.concat(out)
end

function DEOBF.decodeEntry(entry, root, profile)
	local c = entry:sub(1, 1)
	if c == "G" then
		return DEOBF.decodeG(entry, root)
	elseif c == "(" then
		return DEOBF.decodeParen(entry, profile)
	end
	return entry
end

--------------------------------------------------------------------------------
-- Extraction depuis le source obfusqué + pipeline complet.
--------------------------------------------------------------------------------

function DEOBF.parseSource(src)
	-- Alphabets : la première table qui valide comme permutation complète.
	local root, profile
	for _, lit in ipairs(extractTableLiterals(src, "root")) do
		local t = parseAlphabet(lit)
		if isPermutation(t, 0, 63) then
			root = t
			break
		end
	end
	for _, lit in ipairs(extractTableLiterals(src, "profile")) do
		local t = parseAlphabet(lit)
		if isPermutation(t, 0, 84) then
			profile = t
			break
		end
	end
	-- Roster : la déclaration `roster = { ... }` avec le plus d'entrées.
	local roster = nil
	for _, lit in ipairs(extractTableLiterals(src, "roster")) do
		local t = parseStringList(lit)
		if (not roster) or (#t > #roster) then
			roster = t
		end
	end
	local swaps = parseSwaps(src)
	return root, profile, roster, swaps
end

local function isTextLike(s)
	if #s == 0 then
		return false
	end
	for i = 1, #s do
		local b = s:byte(i)
		if not ((b >= 32 and b <= 126) or b == 9 or b == 10 or b == 13) then
			return false
		end
	end
	return true
end

local function luaQuote(s)
	local out = {'"'}
	for i = 1, #s do
		local b = s:byte(i)
		if b == 34 then
			out[#out + 1] = '\\"'
		elseif b == 92 then
			out[#out + 1] = '\\\\'
		elseif b == 10 then
			out[#out + 1] = '\\n'
		elseif b == 13 then
			out[#out + 1] = '\\r'
		elseif b == 9 then
			out[#out + 1] = '\\t'
		elseif b >= 32 and b <= 126 then
			out[#out + 1] = string.char(b)
		else
			out[#out + 1] = string.format("\\%03d", b)
		end
	end
	out[#out + 1] = '"'
	return table.concat(out)
end

function DEOBF.run(src)
	local root, profile, roster, swaps = DEOBF.parseSource(src)
	local notes = {}
	if not root then
		root = parseAlphabet(ROOT_LITERAL)
		notes[#notes + 1] = "root : alphabet embarqué utilisé (table non trouvée/validée dans le source)"
	end
	if not profile then
		profile = parseAlphabet(PROFILE_LITERAL)
		notes[#notes + 1] = "profile : alphabet embarqué utilisé (table non trouvée/validée dans le source)"
	end
	if not roster then
		return nil, "roster introuvable dans le source"
	end
	-- Restaurer l'ordre d'origine : défaire les inversions de segments
	-- dans l'ordre inverse de leur application (chaque inversion est
	-- son propre inverse).
	for i = #swaps, 1, -1 do
		reverseRange(roster, swaps[i][1], swaps[i][2])
	end
	local decoded = {}
	local stats = {total = #roster, g = 0, paren = 0, other = 0, text = 0}
	for i = 1, #roster do
		local e = roster[i]
		local c = e:sub(1, 1)
		if c == "G" then
			stats.g = stats.g + 1
		elseif c == "(" then
			stats.paren = stats.paren + 1
		else
			stats.other = stats.other + 1
		end
		local d = DEOBF.decodeEntry(e, root, profile)
		if isTextLike(d) then
			stats.text = stats.text + 1
		end
		decoded[i] = d
	end
	return {
		roster = roster,
		decoded = decoded,
		root = root,
		profile = profile,
		swaps = swaps,
		stats = stats,
		notes = notes,
	}
end

local function buildOutput(res)
	local swapTxt = {}
	for i = 1, #res.swaps do
		swapTxt[#swapTxt + 1] = "{" .. res.swaps[i][1] .. "," .. res.swaps[i][2] .. "}"
	end
	local lines = {}
	lines[#lines + 1] = "--[[ deobf_out.lua — chaînes du roster décodées (couche 2/4, voir deobf.lua)."
	lines[#lines + 1] = "     Ordre restauré : swaps défaits " .. table.concat(swapTxt, " ") .. "."
	lines[#lines + 1] = "     Le reste (non-texte) = bytecode VM encore chiffré (couches 3/4). ]]"
	lines[#lines + 1] = "local DECODED_ROSTER = {"
	for i = 1, #res.decoded do
		local tag = res.roster[i]:sub(1, 1)
		local kind
		if tag == "G" then
			kind = "base64-custom"
		elseif tag == "(" then
			kind = "base85-custom"
		else
			kind = "inchangée"
		end
		lines[#lines + 1] = string.format("  [%d] = %s, -- %s", i, luaQuote(res.decoded[i]), kind)
	end
	lines[#lines + 1] = "}"
	lines[#lines + 1] = "return DECODED_ROSTER"
	return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- Autotest (alphabets embarqués + échantillons vérifiés).
--------------------------------------------------------------------------------

function DEOBF.selfTest()
	local ok = true
	local function check(name, cond)
		if cond then
			print("[deobf] self-test OK : " .. name)
		else
			print("[deobf] self-test ÉCHEC : " .. name)
			ok = false
		end
	end
	local root = parseAlphabet(ROOT_LITERAL)
	local profile = parseAlphabet(PROFILE_LITERAL)
	check("alphabet root embarqué = permutation 0..63", isPermutation(root, 0, 63))
	check("alphabet profile embarqué = permutation 0..84", isPermutation(profile, 0, 84))
	check('decodeG("G1g2/Q3==") == "byte"', DEOBF.decodeG("G1g2/Q3==", root) == "byte")
	check('decodeParen("(,m") == "k"', DEOBF.decodeParen("(,m", profile) == "k")
	return ok
end

--------------------------------------------------------------------------------
-- Point d'entrée.
--------------------------------------------------------------------------------

local function getSource()
	if type(SOURCE_OVERRIDE) == "string" and #SOURCE_OVERRIDE > 0 then
		return SOURCE_OVERRIDE, "SOURCE_OVERRIDE"
	end
	if game and game.HttpGet then
		local ok, res = pcall(function()
			return game:HttpGet(DEOBF._SOURCE_URL)
		end)
		if ok and type(res) == "string" and #res > 1000 then
			return res, "HttpGet"
		end
	end
	if io and io.open then
		local f = io.open("obf_source.lua", "r")
		if f then
			local s = f:read("*a")
			f:close()
			if type(s) == "string" and #s > 0 then
				return s, "fichier obf_source.lua"
			end
		end
	end
	return nil
end

local function main()
	print("[deobf] déobfuscateur couche chaînes — v" .. DEOBF._VERSION)
	DEOBF.selfTest()
	local src, how = getSource()
	if not src then
		print("[deobf] aucun source obfusqué accessible pour l'instant.")
		print("[deobf] voies : executor Roblox (HttpGet auto), fichier obf_source.lua, ou colle le source dans SOURCE_OVERRIDE (haut de deobf.lua).")
		print("[deobf] en attendant, DEOBF.decodeG / DEOBF.decodeParen sont utilisables à la main avec les alphabets embarqués.")
		return
	end
	print("[deobf] source récupéré via " .. tostring(how) .. " (" .. #src .. " octets)")
	local res, err = DEOBF.run(src)
	if not res then
		print("[deobf] ÉCHEC : " .. tostring(err))
		return
	end
	local st = res.stats
	print("[deobf] roster : " .. st.total .. " entrées (G=" .. st.g .. ", (=" .. st.paren .. ", autres=" .. st.other .. ")")
	print("[deobf] chaînes texte-lisibles après décodage : " .. st.text .. "/" .. st.total .. " (le reste = bytecode VM, couches 3/4)")
	for _, note in ipairs(res.notes) do
		print("[deobf] note : " .. note)
	end
	local outText = buildOutput(res)
	local wrote = false
	if writefile then
		local ok = pcall(writefile, "deobf_out.lua", outText)
		if ok then
			wrote = true
			print("[deobf] sortie écrite dans deobf_out.lua (" .. #outText .. " octets)")
		end
	end
	if (not wrote) or PRINT_FULL_OUTPUT then
		print(outText)
	end
	print("[deobf] aperçu (textes lisibles) :")
	local shown = 0
	for i = 1, #res.decoded do
		if shown >= 15 then
			break
		end
		if isTextLike(res.decoded[i]) then
			print("  [" .. i .. "] " .. res.decoded[i])
			shown = shown + 1
		end
	end
	_G.DEOBF = DEOBF
	_G.DECODED_ROSTER = res.decoded
	print("[deobf] tables exposées : DEOBF, DECODED_ROSTER")
end

DEOBF.ROOT_LITERAL = ROOT_LITERAL
DEOBF.PROFILE_LITERAL = PROFILE_LITERAL
DEOBF._parseAlphabet = parseAlphabet -- debug/tests
DEOBF._isPermutation = isPermutation

_G.DEOBF = DEOBF
main()

return DEOBF
