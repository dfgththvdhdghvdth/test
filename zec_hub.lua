-- ZEC Hub - one file, works on most executors (PC + mobile, strong + weak)
-- Add a game = one line in GAMES: Name = button text, Link = raw loadstring URL.

local ZEC_UI_URL = "https://raw.githubusercontent.com/dfgththvdhdghvdth/ZEC-ui/refs/heads/main/zec.lua"
local GAMES = {
	{ Name = "99 Nights", Link = "https://pasteblox.com/raw/bub84437tj" },
	{ Name = "Murder Mystery 2", Link = "https://pasteblox.com/raw/cpt35at9bk" },
	{ Name = "Dress to Impress", Link = "https://pasteblox.com/raw/3pvvk3yuk9" },
	{ Name = "Fight in a Town", Link = "https://pasteblox.com/raw/pftnu5pk7t" },
	{ Name = "Doors", Link = "https://pasteblox.com/raw/pa452xckn3" },
	{ Name = "Pistol Duels", Link = "https://pasteblox.com/raw/cbwtz5zveq" },
	{ Name = "Evade", Link = "https://pasteblox.com/raw/kz2qamdxut" },
	{ Name = "Blox Fruits", Link = "https://pasteblox.com/raw/ypfv6gtfgp" },
	{ Name = "Rosiege", Link = "https://pasteblox.com/raw/r88z7y2req" },
	{ Name = "Half Punch", Link = "https://pasteblox.com/raw/brbjjtrek4" },
	{ Name = "TSB", Link = "https://pasteblox.com/raw/aqy957uxwm" },
}

local function GG() local ok, g = pcall(function() return getgenv() end) if ok and type(g) == "table" then return g end return _G end
local function getLS() local g = GG() return (g and g.loadstring) or loadstring end
local function compile(src) local ls = getLS() if not ls then return nil, "loadstring unavailable in this executor" end return ls(src) end
local function defer(fn) if task and task.spawn then task.spawn(fn) else coroutine.resume(coroutine.create(fn)) end end
local function httpGet(url)
	local ok, res = pcall(function() return game:HttpGet(url, true) end)
	if ok and res and res ~= "" then return res end
	local ok2, res2 = pcall(function() return game:HttpGet(url) end)
	if ok2 and res2 and res2 ~= "" then return res2 end
	local g = GG()
	local req = g.request or g.http_request or http_request or (syn and syn.request)
	if req then
		local ok3, r = pcall(req, { Url = url, Method = "GET" })
		if ok3 and type(r) == "table" and (r.Body or r.body) then return r.Body or r.body end
	end
	return nil
end

local libSrc = httpGet(ZEC_UI_URL)
local libFn = libSrc and select(1, compile(libSrc))
local okLib, Zec = false, nil
if libFn then okLib, Zec = pcall(libFn) end
if not okLib or type(Zec) ~= "table" then warn("[ZEC Hub] UI library failed to load - check internet/executor") return end
local zec = Zec
if Zec.create then local okc, created = pcall(Zec.create) if okc and created then zec = created end end
local window = zec:CreateWindow({ Title = "ZEC Hub", Accent = Color3.fromRGB(214, 68, 88), Size = Vector2.new(812, 584), Key = Enum.KeyCode.LeftControl })
local tab = window:Tab({ Name = "Games" })
local section = tab:Section({ Title = "All Games" })
local function notify(title, text)
	pcall(function() window:Notify({ Title = title, Text = text, Duration = 5 }) end)
end
local function runGame(entry)
	defer(function()
		if not entry.Link or entry.Link == "" then
			notify("ZEC Hub", "No link set for " .. entry.Name .. ". Edit the GAMES table at the top.")
			return
		end
		local src
		for _ = 1, 2 do
			src = httpGet(entry.Link)
			if src and src ~= "" then break end
			if task and task.wait then task.wait(0.5) end
		end
		if not src then notify("ZEC Hub", "HttpGet failed for " .. entry.Name) return end
		local fn, cerr = compile(src)
		if not fn then notify("ZEC Hub", "Loadstring failed for " .. entry.Name .. ": " .. tostring(cerr):sub(1, 100)) return end
		local ok, err = pcall(fn)
		notify("ZEC Hub", ok and ("Executed: " .. entry.Name) or ("Error in " .. entry.Name .. ": " .. tostring(err):sub(1, 120)))
	end)
end

for _, entry in ipairs(GAMES) do
	section:Button({ Text = entry.Name .. " | Execute", Callback = function() runGame(entry) end })
end
pcall(function() window:SetWatermark(true) end)
notify("ZEC Hub", "Loaded. Pick a game and press Execute.")
