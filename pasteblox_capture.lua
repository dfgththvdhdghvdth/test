-- ============================================
--  ONYX - Capture Pasteblox v3 (hookfunction)
--  Recupere le 2e loader / payload reel, charge
--  apres validation de la cle.
--  v3 : remplace les vraies fonctions C de
--  l'executor (loadstring, load, request) ->
--  inpossible a contourner par le coeur obfusque.
--  Le boot (raw) est detecte et IGNORE dans les
--  captures : tout fichier pbx_* sauve est NOUVEAU.
--
--  Mode d'emploi :
--  1) Execute ce fichier dans ton executor.
--  2) Lis le resume des hooks affiche dans la console.
--  3) Fenetre de cle : Get key -> colle ta cle -> Redeem.
--  4) Attends "Loading the script" : le 2e loader est
--     telecharge a ce moment et sauve automatiquement :
--        pbx_loadstring_N.lua  (code passe a loadstring)
--        pbx_net_N.lua         (reponses HttpGet/request)
--  5) Attache pbx_loadstring_* ET pbx_net_* ici
--     en glisser-deposer (jamais de copier-coller).
--
--  NB : hooks actifs tant que l'executor est ouvert.
-- ============================================

local URL = "https://pasteblox.com/raw/r3h487punp"
local hf = hookfunction or hookfunc

local real_loadstring = loadstring
local real_load = load
local captures = 0
local BOOT_SRC = nil

local function save_capture(name, code)
    captures = captures + 1
    local path = "pbx_" .. name .. "_" .. captures .. ".lua"
    local ok, err = pcall(writefile, path, code)
    if ok then
        print("[PBX] #" .. captures .. " NOUVEAU sauve : " .. path .. " (" .. #code .. " octets)")
    else
        print("[PBX] #" .. captures .. " writefile impossible (" .. tostring(err) .. ") : presse-papier seulement")
    end
    if #code < 200000 and setclipboard then
        pcall(setclipboard, code)
    end
    return path
end

local function save_raw(code)
    local ok, err = pcall(writefile, "pbx_raw.lua", code)
    if ok then
        print("[PBX] boot sauve : pbx_raw.lua (" .. #code .. " octets) - a ignorer")
    else
        print("[PBX] boot writefile impossible (" .. tostring(err) .. ")")
    end
end

local function is_boot(code)
    return BOOT_SRC ~= nil and code == BOOT_SRC
end

local function set_global(name, value)
    local t = nil
    if getgenv then t = getgenv() end
    if not t and type(_G) == "table" then t = _G end
    if t then pcall(function() t[name] = value end) end
    if type(_G) == "table" then pcall(function() rawset(_G, name, value) end) end
end

-- wrapper "capture" reutilisable pour loadstring/load
local function make_loader_wrapper(orig, fname)
    return function(chunk, ...)
        if type(chunk) == "string" and #chunk > 20 then
            if is_boot(chunk) then
                print("[PBX] (" .. fname .. " a recharge le boot : ignore)")
            else
                print("[PBX] " .. fname .. " intercepte (" .. #chunk .. " octets)")
                save_capture(fname, chunk)
            end
        end
        return orig(chunk, ...)
    end
end

local function install_loader_hooks(report)
    -- voie 1 : hookfunction (remplacement C, incontournable)
    if hf and type(real_loadstring) == "function" then
        local ok, orig = pcall(hf, real_loadstring, make_loader_wrapper(real_loadstring, "loadstring"))
        if ok and orig then
            report[#report + 1] = "loadstring : hookfunction OK"
        else
            report[#report + 1] = "loadstring : hookfunction ECHOUE (" .. tostring(orig) .. ")"
        end
    else
        report[#report + 1] = "loadstring : hookfunction absent"
    end
    if hf and type(real_load) == "function" then
        local ok = pcall(hf, real_load, make_loader_wrapper(real_load, "load"))
        report[#report + 1] = "load : hookfunction " .. (ok and "OK" or "absent/echoue")
    end
    -- voie 2 : assignation globale (secours)
    if real_loadstring then
        set_global("loadstring", make_loader_wrapper(real_loadstring, "loadstring"))
    end
    if real_load then
        set_global("load", make_loader_wrapper(real_load, "load"))
    end
end

local function make_request_wrapper(orig, fname)
    return function(opts, ...)
        local res = orig(opts, ...)
        if type(res) == "table" and type(res.Body) == "string" and #res.Body > 20 then
            if is_boot(res.Body) then
                print("[PBX] (" .. fname .. " a re-telecharge le boot : ignore)")
            else
                local url = (type(opts) == "table" and opts.Url) or "?"
                print("[PBX] " .. fname .. " -> " .. tostring(url) .. " (" .. #res.Body .. " octets)")
                save_capture("net_" .. fname:gsub("[^%w_]", "_"), res.Body)
            end
        end
        return res
    end
end

local function install_request_hooks(report)
    local found = 0
    local function hook_one(fn, fname, container)
        if type(fn) ~= "function" then return end
        found = found + 1
        if hf then
            local ok = pcall(hf, fn, make_request_wrapper(fn, fname))
            if ok then
                report[#report + 1] = fname .. " : hookfunction OK"
                return
            end
        end
        local wrapped = make_request_wrapper(fn, fname)
        if container then pcall(function() container.request = wrapped end)
        else set_global(fname, wrapped) end
        report[#report + 1] = fname .. " : assignation OK"
    end
    hook_one(request, "request", nil)
    if syn and syn.request then hook_one(syn.request, "syn.request", syn) end
    if http and http.request then hook_one(http.request, "http.request", http) end
    hook_one(http_request, "http_request", nil)
    if found == 0 then report[#report + 1] = "request : AUCUNE API trouvee" end
end

local function install_http_hooks(report)
    if not (hookmetamethod and game and getnamecallmethod) then
        report[#report + 1] = "HttpGet : hookmetamethod absent (non intercepte)"
        return
    end
    local ok, err = pcall(function()
        local old = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local args = { ... }
            local res = old(self, ...)
            if (method == "HttpGet" or method == "HttpPost") and type(res) == "string" and #res > 20 then
                if is_boot(res) then
                    print("[PBX] (" .. method .. " a re-telecharge le boot : ignore)")
                else
                    print("[PBX] " .. method .. " -> " .. tostring(args[1]) .. " (" .. #res .. " octets)")
                    save_capture("net_" .. method, res)
                end
            end
            return res
        end)
    end)
    report[#report + 1] = "HttpGet : " .. (ok and "hook __namecall OK" or ("ECHOUE (" .. tostring(err) .. ")"))
end

print("[PBX] recuperation de " .. URL .. " ...")
local ok, src = pcall(function() return game:HttpGet(URL) end)

if not ok or type(src) ~= "string" then
    print("[PBX] ERREUR HttpGet : " .. tostring(src))
    print("[PBX] Verifie ta connexion / ton executor, puis relance ce script.")
else
    BOOT_SRC = src
    save_raw(src)

    local report = {}
    install_loader_hooks(report)
    install_request_hooks(report)
    install_http_hooks(report)
    print("[PBX] ----- resume des hooks -----")
    for _, line in ipairs(report) do print("[PBX]   " .. line) end
    print("[PBX] ----------------------------")

    local fn, ferr = nil, nil
    if real_loadstring then
        fn, ferr = real_loadstring(src)
    elseif real_load then
        fn, ferr = real_load(src)
    end
    if fn then
        local ok2, err2 = pcall(fn)
        if ok2 then
            print("[PBX] boot lance. MAINTENANT : Get key -> colle ta cle -> Redeem -> attends 'Loading the script'.")
        else
            print("[PBX] erreur pendant l'execution du boot : " .. tostring(err2))
        end
    else
        print("[PBX] erreur de compilation du boot : " .. tostring(ferr))
    end

    print("[PBX] Hooks actifs. Chaque NOUVEAU fichier pbx_* sauve = le 2e loader/payload.")
    print("[PBX] Quand le script est charge en jeu, attache pbx_loadstring_* ET pbx_net_* ici (glisser-deposer).")
    print("[PBX] Si la console montre 'ECHOUE' ou 'absent', copie-moi les lignes [PBX] apres le Redeem.")
end
