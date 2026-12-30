--[[
================================================================================
  source_clair.lua — tout ce qui est LISIBLE du script Pasteblox/Eidolon
  Cible : https://pasteblox.com/raw/3pvvk3yuk9  (Dress To Impress)
  Objet : évaluer l'efficacité réelle de la protection Eidolon.
================================================================================

  CARTE DES COUCHES (du clair vers le dur) :

  [1] cfg du key-system ........ EN CLAIR dans le fichier d'origine.
      → recopié verbatim ci-dessous (section 1).

  [2] Chaînes du roster ........ Encodées "G..." (base64 custom, alphabet
      `root`) et "(..." (base85 custom, alphabet `profile`) — alphabets
      ÉCRITS EN CLAIR dans le fichier. Cassées en quelques minutes :
      décodeurs portés fidèlement en section 2, outil complet : deobf.lua.
      Preuves sur échantillons réels : "G1g2/Q3==" -> "byte",
      "Gk+94Qkw0GtZEbtd=" -> "__metatable".

  [3] Déchiffrement runtime .... frame(ct, key) : PRNG LCG + état chaîné.
      La "table de substitution" du bootstrap vaut schema[v]=char(v-1)
      (le shuffle est cosmétique) : le cipher se réduit à
          etat = (etat + octet + prng()) % 256, octet émis = etat.
      Porté en section 3 ; deobf.lua v2 le cracke par clés plausibles
      (index roster / argument window) avec scoring de lisibilité.

  [4] VM Eidolon aplatie ....... LE vrai rempart. Le corps principal est un
      interpréteur à control-flow aplati (état géant comparé à des centaines
      de seuils) qui exécute le bytecode stocké dans le roster. Récupérer
      le Lua d'origine = écrire un "lifter" (mapper états -> opcodes,
      reconstruire registres et flot). NON inclus ici : ce n'est pas une
      affaire de transcription mais un projet de reverse-engineering.
      (Le sandbox ne peut de toute façon pas rapatrier les 141 chunks ;
      dépose le fichier complet dans le repo en obf_source.lua si tu veux
      une analyse VM poussée en local.)

  [X] Module "Player Data Replication" ... LEURRE. Code mort (enabled=false),
      constantes inventées, appels dispersés dans le fichier. À ignorer :
      il ne protège rien, il noie. Retiré de cette version claire.

  COMMENT OBTENIR LE DUMP COMPLET DES CHAÎNES CLAIRES :
  lance deobf.lua (v2) dans un executor Roblox — il fetch le raw Pasteblox
  via HttpGet, décode couches 2+3 et écrit deobf_out.lua. En Lua local,
  deobf.lua lit un fichier obf_source.lua placé à côté.

  VERDICT provisoire sur l'efficacité : couches 1-3 = transparentes pour qui
  lit les décodeurs dans le fichier (~minutes). La couche 4 (VM) est le seul
  vrai obstacle — et elle ne protège que la STRUCTURE, pas les constantes,
  qui fuient toutes par les couches 2-3.
================================================================================
]]

--------------------------------------------------------------------------------
-- [1] cfg — verbatim du fichier d'origine (début du script, avant Eidolon).
--------------------------------------------------------------------------------

local cfg = {
	slug = "3pvvk3yuk9",
	origin = "https://pasteblox.com",
	file = "3pvvk3yuk9",
	layout = "split",
	name = "pasteblox",
	title = "Dress To Impress",
	sub = "Dress To Impress",
	discord = nil,
	icon = nil,
	colors = {"#ffa6d8", "#a288ff"},
	poweredBy = true,
	freeKeys = true,
	groups = {},
	copy = {
		kicker = "Key required",
		getKey = "Get key",
		redeem = "Redeem",
		checking = "Checking",
		placeholder = "Paste your key",
		idleFree = "Get a key, paste it in, then redeem.",
		idleOwner = "Paste the key the owner gave you.",
		pasteFirst = "Paste your key first.",
		thatsTheLink = "That's the link. Open it in your browser, then paste the key here.",
		checkingStatus = "Checking your key",
		accepted = "Key accepted",
		welcome = "You're in",
		loading = "Loading the script",
		linkToast = "Key link copied",
		linkStatus = "Link copied. Open it in your browser to get a key.",
		linkStatusOwner = "Link copied. Keys come from the owner, the page explains.",
		discordToast = "Discord invite copied",
		discordStatus = "Invite copied. Paste it in your browser.",
		noClipboard = "No clipboard here. Copy the %s from the box.",
		discord = "Discord",
		footer = "Secured by",
		unreachable = "Couldn't reach pasteblox. Try again.",
		unknown = "Something went wrong. Try again.",
		invalid_key = "That key doesn't exist. Check it or get a new one.",
		expired = "This key has expired. Get a new one.",
		revoked = "This key was revoked by the owner.",
		wrong_device = "This key is locked to another device.",
		blacklisted = "You're blacklisted from this script.",
		disabled = "The key system is off right now.",
	},
}

-- hand the readable config above to the core below (obfuscated in production)
local __boot = (getgenv and getgenv()) or _G
__boot.__pasteblox_boot = cfg

-- [X] (module decoy "Player Data Replication" retiré : enabled=false, aucun
--     effet sur l'exécution. Les appels `if profileTelemetry.enabled then ...`
--     éparpillés dans le fichier d'origine sont du bruit mort.)

--------------------------------------------------------------------------------
-- [2] Décodeurs du roster — versions lisibles (logique identique à l'original,
--     telemetry retirée). Les tables `root`/`profile` complètes sont dans
--     deobf.lua (ROOT_LITERAL / PROFILE_LITERAL), extraites du fichier.
--------------------------------------------------------------------------------

-- Entrées "G..." : base64 à alphabet mélangé (char -> 0..63).
-- Groupes de 4 symboles -> 3 octets big-endian. '=' termine : le 1er octet
-- est toujours émis, le 2e si le suivant n'est pas '='. Hors-alphabet ignoré.
local function decodeG(entry, root)
	local s = entry:sub(2)
	local out, acc, probe = {}, 0, 0
	for i = 1, #s do
		local ch = s:sub(i, i)
		local v = root[ch]
		if v then
			acc = acc + v * (64 ^ (3 - probe))
			probe = probe + 1
			if probe == 4 then
				probe = 0
				out[#out + 1] = string.char(
					math.floor(acc / 65536),
					math.floor((acc % 65536) / 256),
					acc % 256)
				acc = 0
			end
		elseif ch == "=" then
			out[#out + 1] = string.char(math.floor(acc / 65536))
			if i >= #s or s:sub(i + 1, i + 1) ~= "=" then
				out[#out + 1] = string.char(math.floor((acc % 65536) / 256))
			end
			break
		end
	end
	return table.concat(out)
end

-- Entrées "(..." : base85 custom (char -> 0..84), groupes de 5 -> 4 octets,
-- lus de gauche à droite. Groupe final partiel (2..4) : padding par 84,
-- émission de (taille-1) octets. Caractère invalide = groupe annulé.
local function decodeParen(entry, profile)
	local s = entry:sub(2)
	local out, shard = {}, 1
	while shard <= #s do
		local frame = math.min(#s - shard + 1, 5)
		local acc, emit = 0, frame > 1
		for i = 0, 4 do
			local v
			if i < frame then
				v = profile[s:sub(shard + i, shard + i)]
				if not v then
					emit = false
					break
				end
			else
				v = 84
			end
			acc = acc * 85 + v
		end
		if emit then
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

--------------------------------------------------------------------------------
-- [3] frame(ct, key) — déchiffrement runtime des constantes. Port lisible.
--     Le bootstrap construit schema[v]=char(v-1) via un shuffle sans effet :
--     l'octet émis est donc l'état courant. Résultat préfixé par roster[200].
--------------------------------------------------------------------------------

local function frameDecrypt(ct, key, prefix)
	local channel = key % 35184372088832 -- 2^45
	local credit = key % 255 + 2
	local witness = {}
	local function ledger() -- PRNG : 4 octets par recharge, dépilés par la fin
		if #witness == 0 then
			channel = (channel * 237 + 137186686401) % 35184372088832
			repeat
				credit = (credit * 76) % 257
			until credit ~= 1
			local e = credit % 32
			local s = 13 - ((credit - e) / 32)
			local w = (math.floor(channel / 2^s) % 4294967296) / 2^e
			local d = math.floor((w % 1) * 4294967296) + math.floor(w)
			local r = d % 65536
			local o = (d - r) / 65536
			witness = {r % 256, (r - r % 256) / 256, o % 256, (o - o % 256) / 256}
		end
		local v = witness[#witness]
		witness[#witness] = nil
		return v
	end
	local state = 131
	local out = {}
	if prefix and prefix ~= "" then
		out[#out + 1] = prefix
	end
	for i = 1, #ct do
		state = (ct:byte(i) + ledger() + state) % 256
		out[#out + 1] = string.char(state)
	end
	return table.concat(out)
end

--------------------------------------------------------------------------------
-- [4] VM Eidolon — NON incluse (voir l'en-tête). Les ~700 chaînes du roster,
--     décodées couches 2-3, s'obtiennent en lançant deobf.lua v2 :
--     executor (HttpGet auto) ou Lua local avec obf_source.lua à côté.
--     Le bytecode lui-même resterait à lifter depuis le dispatcher aplati.
--------------------------------------------------------------------------------

return cfg
