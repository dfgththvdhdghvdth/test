-- ======================================================================
-- AEGIS CAPTURE
-- Recupere le code obfusque que le loader charge en 2e etape, au moment
-- ou il appelle loadstring(...), et le sauvegarde dans workspace/.
--
-- Utilisation (dans ton executor, a la place du loader habituel) :
--   1. Execute ce script
--   2. Si une GUI/cle est demandee, fais comme d'habitude (entre ta cle)
--   3. Quand le payload se charge, il est capture automatiquement :
--        workspace/aegis_stage2.lua   <- le code obfusque a m'envoyer
--        workspace/aegis_loader.lua   <- le loader lui-meme
--   4. Envoie-moi ces fichiers.
--
-- Rappel : a utiliser uniquement sur des loaders/scripts dont tu as
-- les droits (les tiens, ou autorisation de l'auteur).
-- ======================================================================

local LOADER_URL = "https://api.aegisloader.com/loader/p4Iihk8R6S"

-- true  = apres capture, le payload s'execute normalement (usage normal)
-- false = on capture seulement, le stage 2 n'est PAS execute
local EXECUTE_PAYLOAD = true

local capturedCount = 0

local function saveCode(code, fname)
	capturedCount = capturedCount + 1
	local ok, err = pcall(function()
		writefile(fname, code)
	end)
	if ok then
		print("[capture] sauvegarde:", fname, "(" .. #code .. " octets)")
	else
		warn("[capture] writefile impossible:", tostring(err))
		print("[capture] (le code n'a pas pu etre sauvegarde)")
	end
	if #code < 200000 then
		pcall(function()
			setclipboard(code)
		end)
	end
end

local G = (getgenv and getgenv()) or _G
local origLoadstring = G.loadstring or loadstring
local origLoad = G.load

local function makeCapture(origFn, fname)
	return function(src, chunkname, ...)
		if type(src) == "string" and #src > 20 then
			saveCode(src, fname)
		end
		if EXECUTE_PAYLOAD then
			return origFn(src, chunkname, ...)
		end
		return function()
			return nil
		end
	end
end

print("=== AEGIS CAPTURE ===")
print("[capture] 1) recuperation du loader:", LOADER_URL)

local okFetch, loaderSrc = pcall(function()
	return game:HttpGet(LOADER_URL)
end)
if not okFetch or type(loaderSrc) ~= "string" then
	warn("[capture] echec HttpGet du loader:", tostring(loaderSrc))
	return
end
print("[capture] loader recupere:", #loaderSrc, "octets")
saveCode(loaderSrc, "aegis_loader.lua")
capturedCount = capturedCount - 1 -- le loader ne compte pas comme une capture de stage2

print("[capture] 2) hook loadstring installe")
G.loadstring = makeCapture(origLoadstring, "aegis_stage2.lua")
if origLoad then
	G.load = makeCapture(origLoad, "aegis_stage2.lua")
end

print("[capture] 3) execution du loader (entre ta cle si demande)...")
local chunk, cerr = origLoadstring(loaderSrc, "aegis_loader")
if not chunk then
	G.loadstring = origLoadstring
	if origLoad then
		G.load = origLoad
	end
	warn("[capture] loader illisible:", tostring(cerr))
	return
end

local okRun, rerr = pcall(chunk)

G.loadstring = origLoadstring
if origLoad then
	G.load = origLoad
end

if not okRun then
	print("[capture] le loader s'est arrete ici (normal si la cle passe par une GUI, relance et interagis):", tostring(rerr))
end

print("[capture] termine. captures stage2:", capturedCount)
if capturedCount > 0 then
	print("[capture] envoie-moi workspace/aegis_stage2.lua (+ aegis_loader.lua)")
else
	print("[capture] rien capture pour le moment : si le loader attend une cle dans une GUI,")
	print("[capture] laisse ce script tourne, entre la cle dans la GUI, puis verifie workspace/.")
end
