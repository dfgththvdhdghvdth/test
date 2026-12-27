-- SOL Hub (ZEC): Tell a Trusted Adult -- fenetres et titres en SOL, logique d'origine inchangee.
-- Anti-resurrection: la source de l'execution courante ecrase toujours l'ancien cache/loader.
task.wait(3)
local Players, RS, RunService, TeleportService, UIS, VIM, HttpService, CoreGui, WS, Lighting =
	game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"),
	game:GetService("TeleportService"), game:GetService("UserInputService"), game:GetService("VirtualInputManager"),
	game:GetService("HttpService"), game:GetService("CoreGui"), game:GetService("Workspace"), game:GetService("Lighting")

local player = Players.LocalPlayer
local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled

local C = {
	RETURN_PLACE_ID = 123104944483519, SPIN_COST = 500, TOTAL_LOBBY_PADS = 6,
	KILL_KEY = Enum.KeyCode.Delete, NOCLIP_KEY = Enum.KeyCode.G,
	CONFIG_FILE = "SOL_TellATrustedAdult.json", LOADER_FILE = "SOL_TellATrustedAdult_Loader.lua",
	NOCLIP_FLY_SPEED = 45,
}
local TIMING = {
	LOBBY_PAD_PICK_DELAY = 0.85, PRE_INTERACT_WAIT = 0.05, HOLD_E_SECONDS = 0.14,
	POST_PICKUP_DELAY = 0.01, DROP_SETTLE_DELAY = 0.22, POST_DROP_SETTLE = 0.015,
	BACK_OF_LIFT_RATIO = 0.40, DOWN_WALL_STANDOFF = 2.0, DOOR_MOVE_THRESHOLD = 0.5, CLEANUP_INTERVAL = 0.2,
}

local _SOL_EXEC_SEQ = (function()
	local e = (getgenv and getgenv()) or _G
	e.SOL_CurrentSourceSeq = (tonumber(e.SOL_CurrentSourceSeq) or 0) + 1
	return e.SOL_CurrentSourceSeq
end)()
local CLASS_OPTIONS = {
	"Intern","Courier","Janitor","Electrician","Medic","Thief","Photographer","Appraiser","Ventriloquist",
	"Hoarder","Radio Operator","Night Guard","Hunter","Gambler","Smuggler","Medium","Undertaker",
	"Lift Operator","Exorcist","The Hollow","The Soldier",
}
local CLASS_ALIASES = {
	["Radio Operator"] = "RadioOperator", ["Night Guard"] = "NightGuard",
	["Lift Operator"] = "LiftOperator", ["The Hollow"] = "Hollow", ["The Soldier"] = "Soldier",
}
local SCRAP_SLOTS = {
	Statue = 3, ["Marble Bust"] = 3, GoldBar = 2, ["Gold Bar"] = 2, Dumbbell = 2, Safe = 2, Boombox = 2,
	Sun = 3, ["The Sun"] = 3, BlackHole = 3, ["Black Hole"] = 3, Saturn = 2, Jupiter = 2, BigMeteor = 2, ["Fallen Star"] = 2,
}
local PET_COINS = { Mini = 400, UFO = 225, Gubby = 150, Rainbow = 100, Gold = 75, Cat = 50, MiniZombie = 15, WhiteCat = 10, OrangeCat = 10, BlackCat = 10 }
local DEFAULT_CONFIG = {
	ToggleGuiKey = "RightControl", AutoSpin = false, ChosenClasses = { Medium = true }, AutoEquipBestPet = false,
	AutoStart = false, RemoveMicrotransactions = true, AutoPlay = false, AutoRestart = false, AutoTamePets = false,
	EspMaster = false, ViewItems = false, ViewLuckyBlocks = false, ViewCats = false, ViewAnomalies = false, ViewPlayers = false,
	NoclipEnabled = false, Fullbright = false, InfiniteStamina = false,
}
local ESP_COLORS = {
	ITEM_GREEN = Color3.fromRGB(65,235,110), ITEM_GOLD = Color3.fromRGB(255,205,45), ITEM_MAGENTA = Color3.fromRGB(240,65,255),
	LUCKY_CYAN = Color3.fromRGB(45,225,255), CAT_WHITE = Color3.fromRGB(255,255,255), ANOMALY_RED = Color3.fromRGB(245,55,55), PLAYER_BLUE = Color3.fromRGB(65,145,255),
}
local FULLBRIGHT = {
	Brightness = 2.5, ClockTime = 14, FogEnd = 100000, FogStart = 0, GlobalShadows = false,
	OutdoorAmbient = Color3.fromRGB(200,200,200), Ambient = Color3.fromRGB(185,185,185), ExposureCompensation = 0.25,
}
local MTX_GUIS = { Shop = true, ShopButton = true, SkinMode = true }
local IGNORED_ANOM = { skin = true, lead = true, reflection = true }
local MATCH_WS = { "Pickups","Anomalies","AnomalyVisuals","LuckyBlocks","Cats","Lift","EscapeHall" }
local MATCH_MAP = { "Lift","Exit","EscapeHall","Pickups" }
local LOBBY_REMS = { "ReturnToLobby","BackToLobby","Lobby","Leave","Exit","Quit","MainMenu","Menu" }
local LOBBY_TOKS = { "lobby","leave","return" }
local SOLID_PARTS = { HumanoidRootPart = true, Torso = true, UpperTorso = true, LowerTorso = true, Head = true }

local function env() return (getgenv and getgenv()) or _G end
local function kill(i) if i and i.Parent then pcall(i.Destroy, i) end end
local function disc(c) if c and c.Connected then c:Disconnect() end; return nil end
local function hasTok(s, t) for _, v in ipairs(t) do if string.find(s, v, 1, true) then return true end end; return false end
local function getRem(to) local r = RS:FindFirstChild("Remotes"); return (r or not to) and r or RS:WaitForChild("Remotes", to) end
local function readF(p)
	if readfile and isfile and isfile(p) then local ok, s = pcall(readfile, p); return ok and typeof(s)=="string" and #s>500 and s or nil end
	return nil
end
local function qFn() local e = env(); return (syn and syn.queue_on_teleport) or e.queue_on_teleport or e.queueonteleport or queue_on_teleport or (fluxus and fluxus.queue_on_teleport) end

local function getSrc()
	if debug and debug.getinfo then
		for l = 1, 5 do
			local ok, i = pcall(debug.getinfo, l, "S")
			if ok and i and typeof(i.source)=="string" then
				if string.sub(i.source,1,1)=="@" then local s = readF(string.sub(i.source,2)); if s then return s end
				elseif #i.source>500 then return i.source end
			end
		end
	end
	local e = env(); local cur = e.SOL_CurrentSource; if typeof(cur)=="string" and #cur>500 and e.SOL_CurrentSourceSeq==_SOL_EXEC_SEQ then return cur end
	return readF(C.LOADER_FILE)
end
local function saveLoader(s)
	if typeof(s)=="string" and #s>500 then env().SOL_ScriptSource = s; env().SOL_CurrentSource = s; env().SOL_CurrentSourceSeq = _SOL_EXEC_SEQ; return writefile and pcall(writefile, C.LOADER_FILE, s) end
	return nil
end
env().SOL_CurrentSource = getSrc(); env().SOL_CurrentSourceSeq = _SOL_EXEC_SEQ -- SOL fix: source of THIS execution wins over any stale cache
saveLoader(getSrc())
if getgenv then getgenv().SOL_AutoReloadEnabled = true end

local tpQueued = false
local function queueReload(force)
	if (env().SOL_AutoReloadEnabled == false) or (tpQueued and not force) then return end
	local fn = qFn(); if not fn then return end
	local src = getSrc(); if src then saveLoader(src) end
	local pay = (isfile and readfile and isfile(C.LOADER_FILE))
		and string.format('task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p=game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) if isfile and readfile and isfile(%q) then loadstring(readfile(%q))() end end)', C.LOADER_FILE, C.LOADER_FILE)
		or (src and string.format('task.spawn(function() if not game:IsLoaded() then game.Loaded:Wait() end local p=game:GetService("Players") while not p.LocalPlayer do task.wait(0.1) end task.wait(0.5) loadstring(%q)() end)', src))
	if pay and pcall(fn, pay) then tpQueued = true end
end
queueReload(false)

local Config = {}
for k, v in pairs(DEFAULT_CONFIG) do Config[k] = typeof(v)=="table" and table.clone(v) or v end
local function keyCode(n) return (typeof(n)=="string" and Enum.KeyCode[n]) or Enum.KeyCode.RightControl end
local function cleanClasses(raw)
	local out = {}
	if typeof(raw)=="table" then
		for _, o in ipairs(CLASS_OPTIONS) do if raw[o] == true then out[o] = true end end
		for _, v in ipairs(raw) do if typeof(v)=="string" and table.find(CLASS_OPTIONS, v) then out[v] = true end end
	elseif typeof(raw)=="string" and table.find(CLASS_OPTIONS, raw) then out[raw] = true end
	return out
end
local function anyClass() for _, o in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[o] then return true end end; return false end
local function classSum()
	local s = {}; for _, o in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[o] then table.insert(s, o) end end
	return #s==0 and "None" or (#s<=2 and table.concat(s, ", ") or (#s.." selected"))
end
local function saveCfg() Config.RemoveMicrotransactions = true; if writefile then pcall(function() writefile(C.CONFIG_FILE, HttpService:JSONEncode(Config)) end) end end
if isfile and readfile and isfile(C.CONFIG_FILE) then
	local ok, d = pcall(function() return HttpService:JSONDecode(readfile(C.CONFIG_FILE)) end)
	if ok and typeof(d)=="table" then
		for k, dv in pairs(DEFAULT_CONFIG) do
			if k=="ChosenClasses" then Config.ChosenClasses = cleanClasses(d.ChosenClasses or d.ChosenClass)
			elseif d[k]~=nil and typeof(d[k])==typeof(dv) then Config[k] = d[k] end
		end
	end
end
if not Enum.KeyCode[Config.ToggleGuiKey] or Config.ToggleGuiKey=="Delete" then Config.ToggleGuiKey = "RightControl" end
Config.RemoveMicrotransactions = true

local function hasMatch()
	for _, n in ipairs(MATCH_WS) do if WS:FindFirstChild(n) then return true end end
	local m = WS:FindFirstChild("Map"); if m then for _, n in ipairs(MATCH_MAP) do if m:FindFirstChild(n) then return true end end end
	return false
end
local function detectLobby()
	if WS:FindFirstChild("Lobby") then return true end; if hasMatch() then return false end
	local dl = os.clock() + 1.5
	while os.clock() < dl do if WS:FindFirstChild("Lobby") then return true end; if hasMatch() then return false end; task.wait(0.1) end
	return true
end

local isLobby = detectLobby()
local state, running, guiVis, binding, inRes, handsFull, dropN = "farm", true, true, false, false, false, 0
local conns, Threads, UI: { [string]: any } = { Window = nil, StatusPara = nil }, {}, {}
local savedIcon, guardedPrompt, coinConn, dropRem = nil, nil, nil, nil
local buySt = { lastSec = nil, lastTick = nil, done = false }
local Fun = { noclip = false, step = nil, att = nil, lv = nil, vf = nil, fbConn = nil, savedLit = nil, savedAtmo = setmetatable({},{__mode="k"}), stamConn = nil, savedDrain = nil }
local plrChars, hookedEsp, espObjs, tamedCats = {}, setmetatable({},{__mode="k"}), {}, setmetatable({},{__mode="k"})

local function stopT(k) local t = Threads[k]; Threads[k] = nil; if t and t ~= coroutine.running() then pcall(task.cancel, t) end end
local function status(t)
	pcall(function() if UI.statusCallback then UI.statusCallback(t) end end)
	pcall(function()
		local p = UI.StatusPara; if not p then return end
		local txt = "Status: " .. tostring(t)
		if type(p.SetText) == "function" then p:SetText(txt)
		elseif type(p.SetDesc) == "function" then p:SetDesc(txt)
		elseif type(p.SetTitle) == "function" then p:SetTitle(txt) end
	end)
end
local function clearChams(d) if d and d.chams then for _, c in ipairs(d.chams) do kill(c) end; d.chams = nil end end
local function delEsp(i) local d = espObjs[i]; if not d then return end; for _, c in ipairs(d.conns or {}) do disc(c) end; clearChams(d); kill(d.hl); kill(d.bb); espObjs[i] = nil end
local function clearEsp(cat) for i, d in pairs(espObjs) do if not cat or d.cat == cat then delEsp(i) end end end

local function restoreMouse()
	if isLobby or isMobile then return end
	pcall(function() UIS.MouseBehavior = Enum.MouseBehavior.LockCenter; UIS.MouseIconEnabled = false; if savedIcon ~= nil then UIS.MouseIcon = savedIcon end end)
end
local function showCursor()
	if isLobby or isMobile then return end
	pcall(function() if savedIcon == nil and UIS.MouseIcon ~= "" then savedIcon = UIS.MouseIcon end; UIS.MouseBehavior = Enum.MouseBehavior.Default; UIS.MouseIconEnabled = true; UIS.MouseIcon = "" end)
	if UI.topCursor then local p = UIS:GetMouseLocation(); UI.topCursor.Position = UDim2.fromOffset(p.X, p.Y); UI.topCursor.Visible = true end
end
local function setGuiVis(v)
	guiVis = v
	if UI.Window then
		pcall(function()
			if UI._winSent ~= v then
				if v then UI.Window:Open() else UI.Window:Close() end
				UI._winSent = v
			end
		end)
	elseif UI.mainFrame then UI.mainFrame.Visible = v end
	if isMobile then if UI.mobOpen then UI.mobOpen.Visible = not v end; return end
	if UI.modal then UI.modal.Visible = (not isLobby) and v end; if UI.topCursor then UI.topCursor.Visible = (not isLobby) and v end
	if not isLobby then if v then showCursor() else restoreMouse() end end
end

local disableNoclip, disableFB, disableStam, refreshESP
local function cleanup(replace)
	if not running then return end
	running, guiVis, state, handsFull = false, false, "farm", false
	if not replace and getgenv then getgenv().SOL_AutoReloadEnabled = false end
	if disableNoclip then pcall(disableNoclip) end; if disableFB then pcall(disableFB) end; if disableStam then pcall(disableStam) end
	coinConn = disc(coinConn)
	for _, c in ipairs(conns) do disc(c) end; table.clear(conns); table.clear(plrChars); clearEsp(nil)
	for _, k in ipairs({ "playPad","autoSpin","coinWatch","voteHold","doorWatch","escapeWatch","cleanup","main" }) do stopT(k) end
	VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game); VIM:SendKeyEvent(false, Enum.KeyCode.Q, false, game)
	pcall(function() if UI.Window then UI.Window:Destroy() end end); kill(UI.screenGui); kill(UI.mobNoclip); table.clear(UI); guardedPrompt = nil
	if not isLobby and not isMobile then restoreMouse() end
	if not replace then print("[SOL] Script wiped") end
end
if getgenv then if getgenv().KillPickups then pcall(getgenv().KillPickups, true) end; getgenv().KillPickups = cleanup end
table.insert(conns, player.OnTeleport:Connect(function() if running then queueReload(true) end end))

local function getHRP() local ch = player.Character or player.CharacterAdded:Wait(); return ch:WaitForChild("HumanoidRootPart", 5) end
local function getBounds(i)
	if i:IsA("BasePart") then return i.CFrame, i.Size elseif i:IsA("Model") then return i:GetBoundingBox() end
	return nil, nil
end
local function getPos(i)
	if not i then return nil end
	if i:IsA("Attachment") then return i.WorldPosition end
	if i:IsA("Model") then return i:GetBoundingBox().Position end
	if i:IsA("BasePart") then return i.Position end
	local p = i:FindFirstChildWhichIsA("BasePart", true); return p and p.Position or nil
end
local function lookAt(pos)
	local hrp = getHRP(); if not hrp or not pos then return end
	local f, flat = hrp.Position, Vector3.new(pos.X, hrp.Position.Y, pos.Z)
	if (flat - f).Magnitude >= 0.05 then hrp.CFrame = CFrame.lookAt(f, flat) end
	local cam = WS.CurrentCamera; if cam and (pos - cam.CFrame.Position).Magnitude >= 0.05 then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos) end
end
local function tpPos(pos, look)
	local hrp = getHRP(); if not hrp or not pos then return false end
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, 2.6, 0)); hrp.AssemblyLinearVelocity = Vector3.zero
	if look then RunService.Heartbeat:Wait(); lookAt(look) end; return true
end
local function tpTo(t, look) local p = getPos(t); return p and tpPos(p, look ~= false and p or nil) or false end

local function getMoveMod()
	local ps = player:FindFirstChild("PlayerScripts"); local ms = ps and ps:FindFirstChild("Movement")
	local sh = RS:FindFirstChild("Shared"); local cs = sh and sh:FindFirstChild("Config")
	local m = ms and ms:IsA("ModuleScript") and select(2, pcall(require, ms))
	local c = cs and cs:IsA("ModuleScript") and select(2, pcall(require, cs))
	return (typeof(m)=="table" and m or nil), (typeof(c)=="table" and c or nil)
end
local function getMaxSlots()
	local max, sh = 6, RS:FindFirstChild("Shared")
	if sh then
		local cm = sh:FindFirstChild("Config"); if cm and cm:IsA("ModuleScript") then local ok, c = pcall(require, cm); if ok and c and c.Player and typeof(c.Player.MaxItems)=="number" then max = c.Player.MaxItems end end
		local cl = sh:FindFirstChild("ClassConfig"); if cl and cl:IsA("ModuleScript") then local ok, c = pcall(require, cl); if ok and c and typeof(c.extraSlots)=="function" then local oe, ex = pcall(c.extraSlots, player); if oe and typeof(ex)=="number" then return max + ex end end end
	end
	return max + (player:GetAttribute("Class")=="Janitor" and 1 or 0) + (tonumber(player:GetAttribute("Up_Pockets")) or 0)
end

local function pinStam(mMod)
	if not (debug and debug.getupvalues and debug.setupvalue) then return end
	local mx = (mMod and typeof(mMod.maxStamina)=="function" and select(2, pcall(mMod.maxStamina))) or 100
	if typeof(mx)~="number" or mx<=0 then mx = 100 end
	local cur
	if mMod and typeof(mMod.stamina)=="function" then
		local ok, v = pcall(mMod.stamina); if ok and typeof(v)=="number" then cur = v end
		local uo, ups = pcall(debug.getupvalues, mMod.stamina)
		if uo and typeof(ups)=="table" then for i, val in pairs(ups) do if typeof(val)=="number" then pcall(debug.setupvalue, mMod.stamina, i, mx) end end end
	end
	if getconnections then
		local okC, list = pcall(getconnections, RunService.Heartbeat)
		if okC and typeof(list)=="table" then
			for _, cn in ipairs(list) do
				local fn = cn.Function
				if typeof(fn)=="function" then
					local io, inf = pcall(debug.getinfo, fn, "S")
					if io and inf and typeof(inf.source)=="string" and string.find(inf.source, "Movement", 1, true) then
						local uo, ups = pcall(debug.getupvalues, fn)
						if uo and typeof(ups)=="table" then for i, val in pairs(ups) do if typeof(val)=="number" and val>0 and val<=mx+1 and (cur==nil or math.abs(val-cur)<0.5 or val<mx) then pcall(debug.setupvalue, fn, i, mx) end end end
					end
				end
			end
		end
	end
end
disableStam = function()
	Fun.stamConn = disc(Fun.stamConn)
	if Fun.savedDrain ~= nil then local _, sc = getMoveMod(); if sc and typeof(sc.Player)=="table" then pcall(function() sc.Player.StaminaDrain = Fun.savedDrain end) end; Fun.savedDrain = nil end
end
local function enableStam()
	if isLobby or not running or not Config.InfiniteStamina then return end
	Fun.stamConn = disc(Fun.stamConn); local mm, sc = getMoveMod()
	local function zero() if sc and typeof(sc.Player)=="table" and sc.Player.StaminaDrain~=0 then if Fun.savedDrain==nil and typeof(sc.Player.StaminaDrain)=="number" then Fun.savedDrain = sc.Player.StaminaDrain end; pcall(function() sc.Player.StaminaDrain = 0 end) end end
	zero(); pinStam(mm)
	Fun.stamConn = RunService.Heartbeat:Connect(function() if not running or isLobby or not Config.InfiniteStamina then disableStam(); return end; if not mm then mm, sc = getMoveMod() end; zero(); pinStam(mm) end)
end

local function applyFB()
	for p, v in pairs(FULLBRIGHT) do Lighting[p] = v end
	for _, o in ipairs(Lighting:GetDescendants()) do
		if o:IsA("Atmosphere") then
			if not Fun.savedAtmo[o] then Fun.savedAtmo[o] = { Density = o.Density, Offset = o.Offset, Glare = o.Glare, Haze = o.Haze } end
			o.Density, o.Haze, o.Glare = 0, 0, 0
		elseif o:IsA("ColorCorrectionEffect") or o:IsA("DepthOfFieldEffect") or o:IsA("SunRaysEffect") then
			if not Fun.savedAtmo[o] then Fun.savedAtmo[o] = { Enabled = o.Enabled } end; o.Enabled = false
		end
	end
end
disableFB = function()
	Fun.fbConn = disc(Fun.fbConn)
	if Fun.savedLit then pcall(function() for p, v in pairs(Fun.savedLit) do Lighting[p] = v end end); Fun.savedLit = nil end
	for o, orig in pairs(Fun.savedAtmo) do if o and o.Parent then pcall(function() for p, v in pairs(orig) do o[p] = v end end) end end
	Fun.savedAtmo = setmetatable({},{__mode="k"})
end
local function enableFB()
	if isLobby or not running or not Config.Fullbright then return end
	if not Fun.savedLit then Fun.savedLit = {}; for p in pairs(FULLBRIGHT) do Fun.savedLit[p] = Lighting[p] end end
	applyFB(); Fun.fbConn = disc(Fun.fbConn)
	Fun.fbConn = Lighting.Changed:Connect(function() if running and not isLobby and Config.Fullbright then applyFB() end end)
end

local function syncMobNoclip()
	if not isMobile or not UI.mobNoclip then return end
	UI.mobNoclip.Visible = Config.NoclipEnabled
	UI.mobNoclip.Text = Fun.noclip and "Noclip: ON" or "Noclip: OFF"
	UI.mobNoclip.BackgroundColor3 = Fun.noclip and Color3.fromRGB(46,160,82) or Color3.fromRGB(45,50,64)
end
local function clearNoclipC() kill(Fun.lv); kill(Fun.vf); kill(Fun.att); Fun.lv, Fun.vf, Fun.att = nil, nil, nil end
disableNoclip = function()
	Fun.noclip = false; syncMobNoclip(); Fun.step = disc(Fun.step); clearNoclipC()
	local ch = player.Character; if not ch then return end
	for _, p in ipairs(ch:GetDescendants()) do if p:IsA("BasePart") then if SOLID_PARTS[p.Name] then p.CanCollide = true end; p.AssemblyLinearVelocity, p.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end end
	local hrp, hum = ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid")
	if hum then hum.PlatformStand, hum.Sit = false, false; hum:ChangeState(Enum.HumanoidStateType.GettingUp); task.defer(function() if hum.Parent and not Fun.noclip then hum:ChangeState(Enum.HumanoidStateType.Running) end end) end
	if hrp then hrp.Anchored, hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = false, Vector3.zero, Vector3.zero end
end
local function enableNoclip()
	if not running or not Config.NoclipEnabled or Fun.noclip then return end
	Fun.noclip = true; syncMobNoclip(); Fun.step = disc(Fun.step)
	Fun.step = RunService.Stepped:Connect(function()
		if not running or not Config.NoclipEnabled or not Fun.noclip then disableNoclip(); return end
		local ch = player.Character; if not ch then return end
		for _, p in ipairs(ch:GetDescendants()) do if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end end
		local hrp, hum, cam = ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid"), WS.CurrentCamera; if not hrp or not cam then return end
		if hum then hum.PlatformStand = true; hum:ChangeState(Enum.HumanoidStateType.Physics) end
		local force = Vector3.new(0, hrp.AssemblyMass * WS.Gravity, 0)
		if not Fun.att or Fun.att.Parent ~= hrp then
			clearNoclipC()
			Fun.att = Instance.new("Attachment"); Fun.att.Name, Fun.att.Parent = "SOL_NoclipAtt", hrp
			Fun.vf = Instance.new("VectorForce"); Fun.vf.Name, Fun.vf.Attachment0, Fun.vf.RelativeTo, Fun.vf.ApplyAtCenterOfMass, Fun.vf.Force, Fun.vf.Parent = "SOL_AntiGrav", Fun.att, Enum.ActuatorRelativeTo.World, true, force, hrp
			Fun.lv = Instance.new("LinearVelocity"); Fun.lv.Name, Fun.lv.Attachment0, Fun.lv.VelocityConstraintMode, Fun.lv.RelativeTo, Fun.lv.MaxForce, Fun.lv.VectorVelocity, Fun.lv.Parent = "SOL_ZeroGravVel", Fun.att, Enum.VelocityConstraintMode.Vector, Enum.ActuatorRelativeTo.World, math.huge, Vector3.zero, hrp
		elseif Fun.vf then Fun.vf.Force = force end
		local lk, rt, dir = cam.CFrame.LookVector, cam.CFrame.RightVector, Vector3.zero
		if isMobile and hum then
			local hm = hum.MoveDirection
			if hm.Magnitude > 0.05 then
				local fl, fr = Vector3.new(lk.X,0,lk.Z), Vector3.new(rt.X,0,rt.Z)
				if fl.Magnitude > 0.001 then fl = fl.Unit end; if fr.Magnitude > 0.001 then fr = fr.Unit end
				dir += (lk * hm:Dot(fl)) + (rt * hm:Dot(fr))
			end
			if hum.Jump then dir += Vector3.yAxis end
		elseif not UIS:GetFocusedTextBox() then
			if UIS:IsKeyDown(Enum.KeyCode.W) then dir += lk end; if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= lk end
			if UIS:IsKeyDown(Enum.KeyCode.D) then dir += rt end; if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= rt end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end; if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
		end
		local vel = dir.Magnitude > 0 and (dir.Unit * C.NOCLIP_FLY_SPEED) or Vector3.zero
		if Fun.lv then Fun.lv.VectorVelocity = vel end; hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = vel, Vector3.zero
	end)
end

local function getCoinsObj()
	local pg = player:FindFirstChild("PlayerGui"); local h = pg and pg:FindFirstChild("LobbyHud")
	local s = h and h:FindFirstChild("Screen"); local sc = s and s:FindFirstChild("Scaled")
	local c = sc and sc:FindFirstChild("Coins"); return c and c:FindFirstChild("Amount") or nil
end
local function getCoins()
	local o = getCoinsObj(); if not o then return nil end
	if o:IsA("TextLabel") or o:IsA("TextBox") or o:IsA("TextButton") then
		local t = tostring(o.Text or ""); local ns, sf = string.match(t, "([%d%.]+)%s*([KkMm]?)")
		if ns then local n, l = tonumber(ns), string.lower(sf); if n and l=="k" then return math.floor(n*1000) elseif n and l=="m" then return math.floor(n*1000000) end end
		return tonumber((string.gsub(t, "[^%d]", "")))
	elseif o:IsA("ValueBase") then return tonumber(o.Value) end
	return nil
end
local function matchClass(id)
	if typeof(id)~="string" then return nil end; local lw = string.lower(id)
	for _, o in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[o] and (string.lower(CLASS_ALIASES[o] or o)==lw or string.lower(o)==lw) then return o end end
	return nil
end
local function stopSpin(msg)
	if Config.AutoSpin then Config.AutoSpin = false; saveCfg() end
	if UI.syncSpin then UI.syncSpin(false) end; if msg then status(msg) end
	coinConn = disc(coinConn); stopT("autoSpin"); stopT("coinWatch")
end
local function startSpin()
	stopT("autoSpin"); stopT("coinWatch"); coinConn = disc(coinConn)
	if not anyClass() then stopSpin("Select at least one class first!"); return end
	local ic = getCoins(); if ic and ic < C.SPIN_COST then stopSpin("Not enough coins (< 500)"); return end
	local function low() local c = getCoins(); if c and c < C.SPIN_COST then stopSpin("Stopped: Coins below 500"); return true end; return false end
	Threads.coinWatch = task.spawn(function()
		local hk; local function chk() if running and Config.AutoSpin then low() end end
		while running and Config.AutoSpin do
			local o = getCoinsObj()
			if o and o ~= hk then
				coinConn = disc(coinConn); hk = o
				coinConn = (o:IsA("TextLabel") or o:IsA("TextBox") or o:IsA("TextButton")) and o:GetPropertyChangedSignal("Text"):Connect(chk) or (o:IsA("ValueBase") and o.Changed:Connect(chk) or nil)
			end
			chk(); task.wait(0.1)
		end
		coinConn = disc(coinConn)
	end)
	Threads.autoSpin = task.spawn(function()
		local r = getRem(5); local cls = r and r:FindFirstChild("Class"); if not cls then stopSpin("Error: Remotes.Class not found"); return end
		local spins, cur = 0, tostring(player:GetAttribute("Class") or "")
		while running and Config.AutoSpin do
			if not anyClass() then stopSpin("Select at least one class first!"); return end; if low() then return end
			spins += 1; status(string.format("Rolling #%d (%s)...", spins, classSum()))
			local ok, res = pcall(function() return cls:InvokeServer("Roll", { id = cur, slot = 1, confirmed = true }) end)
			if not running or not Config.AutoSpin then return end
			if not ok or typeof(res)~="table" then stopSpin("Roll failed (invalid response)"); return end
			if res.ok == false then
				local why = tostring(res.reason or res.err or "Out of coins / rejected")
				if string.find(string.lower(why), "slow down", 1, true) then status("Rate limited — retrying..."); task.wait(1.0); continue end
				stopSpin("Stopped: " .. why); return
			end
			if typeof(res.rolled)=="string" then cur = res.rolled; local m = matchClass(res.rolled); if m then stopSpin("Rolled " .. m .. "!"); return end end
			if low() then return end; task.wait(0.65)
		end
	end)
end

local function petCoins(id)
	if PET_COINS[id] then return PET_COINS[id] end
	local sh = RS:FindFirstChild("Shared"); local pc = sh and sh:FindFirstChild("PetCatalog")
	if pc and pc:IsA("ModuleScript") then local ok, m = pcall(require, pc); if ok and m and m.ById and m.ById[id] then return tonumber(m.ById[id].Coins) or 0 end end
	return 0
end
local function equipBestPet()
	local ps = player:FindFirstChild("PlayerScripts")
	local profMod = ps and ps:FindFirstChild("Profile", true)
	if not (profMod and profMod:IsA("ModuleScript")) then status("Profile module not loaded yet"); return end
	local ok, prof = pcall(require, profMod)
	if not (ok and typeof(prof) == "table" and typeof(prof.get) == "function") then status("Profile module not loaded yet"); return end
	local ok2, data = pcall(prof.get)
	if not (ok2 and typeof(data) == "table" and typeof(data.Pets) == "table") then status("No owned pets found"); return end
	local bid, bc = nil, -1
	for id, count in pairs(data.Pets) do
		if typeof(count) == "number" and count > 0 then
			local c = petCoins(id)
			if c > bc then bid, bc = id, c end
		end
	end
	if not bid then status("No owned pets found"); return end
	if data.EquippedPet == bid then status(string.format("Best pet already equipped: %s (+%d%%)", bid, bc)); return end
	local sh = RS:FindFirstChild("Shared"); local netMod = sh and sh:FindFirstChild("Net")
	local pr = (netMod and netMod:IsA("ModuleScript") and select(2, pcall(function() return require(netMod).func("Pets") end)))
		or (getRem(5) and getRem(5):FindFirstChild("Pets"))
	if not pr then status("Error: Pets remote not found"); return end
	local ok3, res = pcall(function() return pr:InvokeServer("Equip", bid) end)
	status((ok3 and (res == nil or (typeof(res) == "table" and res.ok ~= false)))
		and string.format("Equipped best pet: %s (+%d%%)", bid, bc)
		or ("Failed to equip: " .. tostring(typeof(res) == "table" and res.reason or res)))
end

local function isPadFree(pad)
	if (pad:GetAttribute("Occupied") or pad:GetAttribute("InUse") or pad:GetAttribute("Started")) == true then return false end
	local ca = pad:GetAttribute("Players") or pad:GetAttribute("Count") or pad:GetAttribute("PlayerCount"); if typeof(ca)=="number" and ca>0 then return false end
	for _, ch in ipairs(pad:GetChildren()) do
		if ch:IsA("BoolValue") and (ch.Name=="Occupied" or ch.Name=="InUse" or ch.Name=="Started") and ch.Value then return false end
		if (ch:IsA("IntValue") or ch:IsA("NumberValue")) and (ch.Name=="Players" or ch.Name=="Count" or ch.Name=="PlayerCount") and ch.Value>0 then return false end
		if ch:IsA("ObjectValue") and ch.Value~=nil and ch.Value~=player then return false end
	end
	local ring, pts, rad = pad:FindFirstChild("Ring"), {}, 7.5
	local rp, pp = ring and getPos(ring), getPos(pad)
	if rp then table.insert(pts, rp) end; if pp then table.insert(pts, pp) end
	if ring and ring:IsA("BasePart") then rad = math.max(rad, math.max(ring.Size.X, ring.Size.Z)*0.65+2.5)
	elseif pad:IsA("Model") then local _, sz = pad:GetBoundingBox(); rad = math.max(rad, math.max(sz.X, sz.Z)*0.55+2.0) end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr~=player and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if hrp then for _, pt in ipairs(pts) do if Vector2.new(hrp.Position.X-pt.X, hrp.Position.Z-pt.Z).Magnitude<=rad and math.abs(hrp.Position.Y-pt.Y)<=12 then return false end end end
	end
	return true
end
local function playPad()
	stopT("playPad"); queueReload(true)
	Threads.playPad = task.spawn(function()
		local lob = WS:FindFirstChild("Lobby") or WS:WaitForChild("Lobby", 8)
		local pads = lob and (lob:FindFirstChild("Pads") or lob:WaitForChild("Pads", 8)); if not pads then status("Lobby.Pads not found!"); return end
		local pad, idx
		while running and not pad do
			for i = 1, C.TOTAL_LOBBY_PADS do local p = pads:FindFirstChild("Pad"..i); if p and p:FindFirstChild("Ring") and isPadFree(p) then pad, idx = p, i; break end end
			if not pad then status("All 6 pads busy — waiting..."); task.wait(0.35) end
		end
		if not running or not pad then return end
		local ring = pad:FindFirstChild("Ring"); if not tpTo(ring, false) then status("Failed to teleport to Pad"..idx); return end
		status("Joining Pad"..idx.."..."); task.wait(TIMING.LOBBY_PAD_PICK_DELAY*0.5); if not running then return end
		if not isPadFree(pad) then status("Pad"..idx.." taken — retrying..."); playPad(); return end
		local hrp, rp = getHRP(), getPos(ring); if hrp and rp then hrp.CFrame = CFrame.new(rp + Vector3.new(0,2.5,0)); hrp.AssemblyLinearVelocity = Vector3.zero end
		task.wait(TIMING.LOBBY_PAD_PICK_DELAY*0.5); if not running then return end
		if not isPadFree(pad) then status("Pad"..idx.." taken — retrying..."); playPad(); return end
		local pr = getRem(5); pr = pr and pr:FindFirstChild("Pad")
		if pr and pr:IsA("RemoteEvent") then pr:FireServer("Pick", idx, 1); status("Joined Pad"..idx.."!") else status("Teleported to Pad"..idx.." (Remotes.Pad missing)") end
	end)
end

local function isPlrObj(i)
	if not i then return false end
	local cam, lc = WS.CurrentCamera, player.Character
	if (cam and (i==cam or i:IsDescendantOf(cam))) or (lc and (i==lc or i:IsDescendantOf(lc))) then return true end
	for _, p in ipairs(Players:GetPlayers()) do if (p.Character and (i==p.Character or i:IsDescendantOf(p.Character))) or (i:IsA("Model") and (i.Name==p.Name or i.Name==tostring(p.UserId))) then return true end end
	local c = i
	while c and c~=WS do
		if c:IsA("Model") then
			if plrChars[c] and plrChars[c].Parent==Players then return true end
			local p = Players:GetPlayerFromCharacter(c); if p and p.Parent==Players then plrChars[c] = p; return true end
		end
		c = c.Parent
	end
	return false
end
local function inFolder(i, n) local c = i.Parent; while c and c~=WS do if c.Name==n then return true end; c = c.Parent end; return false end
local function getMapChild(n) local m = WS:FindFirstChild("Map"); return (m and m:FindFirstChild(n)) or WS:FindFirstChild(n) end
local function getLift() return getMapChild("Lift") end
local function getExit() return getMapChild("Exit") end
local function getFloor() local l = getLift(); return l and l:FindFirstChild("Floor") end
local function getDown() local l = getLift(); return l and l:FindFirstChild("Down") end
local function getBack() local l = getLift(); return l and (l:FindFirstChild("Back") or l:FindFirstChild("Back", true)) end
local function getLanding()
	local m, h = WS:FindFirstChild("Map"), getMapChild("EscapeHall")
	return (h and (h:FindFirstChild("Landing") or h:FindFirstChild("Landing", true))) or (m and (m:FindFirstChild("Landing") or m:FindFirstChild("Landing", true))) or WS:FindFirstChild("Landing", true)
end
local function findPrompt(i) return i:FindFirstChildWhichIsA("ProximityPrompt", true) end

local function buyActive()
	if buySt.done then return false, 0 end
	local now, pg = os.clock(), player:FindFirstChild("PlayerGui")
	local bg = pg and pg:FindFirstChild("Buy"); local s = bg and bg:FindFirstChild("Screen")
	local sc = s and s:FindFirstChild("Scaled"); local bi = sc and sc:FindFirstChild("Buy"); local fr = bi and bi:FindFirstChild("Frame")
	local uiSec
	if bg and (not bg:IsA("ScreenGui") or bg.Enabled) and fr and (not fr:IsA("GuiObject") or fr.Visible) then
		for _, ch in ipairs(fr:GetChildren()) do if ch:IsA("TextLabel") then local n = string.match(string.upper(ch.Text or ""), "STARTS%s+IN%s+(%d+)"); if n then uiSec = tonumber(n); break end end end
	end
	if uiSec ~= nil then
		if uiSec <= 0 then buySt.done = true; return false, 0 end
		if buySt.lastSec == nil or uiSec ~= buySt.lastSec then buySt.lastSec, buySt.lastTick = uiSec, now; return true, uiSec end
	end
	if buySt.lastSec and buySt.lastTick then local rem = buySt.lastSec - (now - buySt.lastTick); if rem <= 0 then buySt.done = true; return false, 0 end; return true, math.ceil(rem) end
	return false, nil
end

local function purgeRacks() local l = getLift(); if l then for _, n in ipairs({ "FlameRack","RevolverRack" }) do kill(l:FindFirstChild(n) or l:FindFirstChild(n, true)) end end end
local function syncDownP(p)
	if not p or not p:IsA("ProximityPrompt") or not p.Parent or not Config.RemoveMicrotransactions then return end
	local r = tostring(p.ActionText or "")
	if string.find(string.upper(r), "FILL QUOTA", 1, true) then if p.Enabled then p.Enabled = false end elseif r == "Go down" and not p.Enabled then p.Enabled = true end
end
local function guardDown()
	if not running or isLobby or not Config.RemoveMicrotransactions then return end
	local d = getDown(); local att = d and d:FindFirstChild("Attachment"); local p = att and att:FindFirstChildWhichIsA("ProximityPrompt"); if not p then return end
	syncDownP(p)
	if guardedPrompt ~= p then
		guardedPrompt = p
		table.insert(conns, p:GetPropertyChangedSignal("ActionText"):Connect(function() syncDownP(p) end))
		table.insert(conns, p:GetPropertyChangedSignal("Enabled"):Connect(function() if string.find(string.upper(tostring(p.ActionText or "")), "FILL QUOTA", 1, true) and p.Enabled then p.Enabled = false end end))
	end
end

local function lookBackDown()
	local hrp = getHRP(); if not hrp then return end
	local b = getBack(); local bp = b and getPos(b)
	if bp then local fl = Vector3.new(bp.X, hrp.Position.Y, bp.Z); if (fl - hrp.Position).Magnitude >= 0.05 then hrp.CFrame = CFrame.lookAt(hrp.Position, fl) end end
	local cam = WS.CurrentCamera; if cam then local ld = hrp.CFrame.LookVector; cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(ld.X*0.15, -1, ld.Z*0.15)) end
end
local function backFloorPos(floor)
	if not floor then return nil end; local cf, sz = getBounds(floor); if not cf then return getPos(floor) end
	local c, topY, bDir = cf.Position, cf.Position.Y + sz.Y*0.5, -cf.LookVector
	local ex = getExit(); local ep = ex and getPos(ex)
	if ep then local aw = Vector3.new(c.X-ep.X, 0, c.Z-ep.Z); if aw.Magnitude > 0.1 then bDir = aw.Unit end end
	local sDir = bDir:Cross(Vector3.yAxis); sDir = sDir.Magnitude > 0.001 and sDir.Unit or cf.RightVector
	local dep = math.abs(cf.RightVector:Dot(bDir))*sz.X + math.abs(cf.LookVector:Dot(bDir))*sz.Z
	local wid = math.abs(cf.RightVector:Dot(sDir))*sz.X + math.abs(cf.LookVector:Dot(sDir))*sz.Z
	dropN += 1; local dp = c + bDir*math.max(2.0, dep*TIMING.BACK_OF_LIFT_RATIO) + sDir*(((dropN%3)-1)*math.min(2.2, wid*0.22))
	return Vector3.new(dp.X, topY, dp.Z)
end
local function safeDownPos(down)
	local dp, fl = getPos(down), getFloor(); if not dp then return nil, nil end; if not fl then return dp, dp end
	local cf, sz = getBounds(fl); if not cf then local fp = getPos(fl) or dp; local inv = Vector3.new(fp.X-dp.X, 0, fp.Z-dp.Z); return dp + (inv.Magnitude>0.05 and inv.Unit or Vector3.zero)*TIMING.DOWN_WALL_STANDOFF, dp end
	local c, topY = cf.Position, cf.Position.Y + sz.Y*0.5; local inv = Vector3.new(c.X-dp.X, 0, c.Z-dp.Z)
	local sp = inv.Magnitude>0.05 and (Vector3.new(dp.X,topY,dp.Z)+inv.Unit*math.min(TIMING.DOWN_WALL_STANDOFF,inv.Magnitude)) or Vector3.new(c.X,topY,c.Z)
	local loc, hx, hz = cf:PointToObjectSpace(sp), math.max(0.5, sz.X*0.5-2.2), math.max(0.5, sz.Z*0.5-2.2)
	local sw = cf:PointToWorldSpace(Vector3.new(math.clamp(loc.X,-hx,hx), loc.Y, math.clamp(loc.Z,-hz,hz)))
	return Vector3.new(sw.X, topY, sw.Z), dp
end
local function nearFloor(it, fl)
	if not fl then return false end; local ip, cf, sz = getPos(it), getBounds(fl); if not ip or not cf or not sz then return false end
	local loc = cf:PointToObjectSpace(ip)
	return math.abs(loc.X)<=math.max(0.5,sz.X*0.5-0.5) and math.abs(loc.Z)<=math.max(0.5,sz.Z*0.5-0.5) and loc.Y>=-2 and loc.Y<=12
end
local function itemVal(it) local v = it:GetAttribute("Value"); return typeof(v)=="number" and v or (tonumber(v) or 0) end
local function itemSlots(it)
	local a = it:GetAttribute("Slots"); if typeof(a)=="number" and a>0 then return a end
	local n = tostring(it.Name or ""); return SCRAP_SLOTS[n] or SCRAP_SLOTS[string.gsub(n, "^%a+%s+", "")] or 1
end
local function rarityCol(it)
	local r = typeof(it:GetAttribute("Rarity"))=="string" and string.lower(it:GetAttribute("Rarity")) or ""
	return r=="golden" and ESP_COLORS.ITEM_GOLD or (r=="rainbow" and ESP_COLORS.ITEM_MAGENTA or ESP_COLORS.ITEM_GREEN)
end

local function resAdornee(t)
	if not t or not t.Parent then return nil end
	if t:IsA("Model") then return t:FindFirstChildWhichIsA("BasePart", true) and t or nil elseif t:IsA("BasePart") then return t end
	local m = t:FindFirstChildWhichIsA("Model", true); return (m and m:FindFirstChildWhichIsA("BasePart", true)) and m or t:FindFirstChildWhichIsA("BasePart", true)
end
local function mkChams(root, col)
	local list = {}
	local function add(p)
		if not p:IsA("BasePart") or p.Transparency>=0.95 then return end; local l = string.lower(p.Name)
		if l=="humanoidrootpart" or l=="hitbox" or l=="root" then return end
		local b = Instance.new("BoxHandleAdornment"); b.Name, b.Adornee, b.AlwaysOnTop, b.ZIndex, b.Size, b.Color3, b.Transparency, b.Parent = "SOL_CatCham", p, true, 10, p.Size, col, 0.55, UI.screenGui or p; table.insert(list, b)
	end
	add(root); for _, d in ipairs(root:GetDescendants()) do add(d) end; return #list>0 and list or nil
end
local function mkEsp(tgt, cat, col, txt, hasVal, chams)
	if not running or isLobby or not Config.EspMaster or not tgt or not tgt.Parent then return end
	local ad = resAdornee(tgt); if not ad then return end
	local ex = espObjs[tgt]
	if ex then
		if ex.cat~=cat then delEsp(tgt) else
			if ex.hl then ex.hl.Adornee, ex.hl.FillColor, ex.hl.OutlineColor = ad, col, col end
			if ex.lbl then ex.lbl.Text, ex.lbl.TextColor3 = txt, col end
			clearChams(ex); if chams then ex.chams = mkChams(ad, col) end; return
		end
	end
	local ap = ad:IsA("BasePart") and ad or (ad:FindFirstChild("Head") or ad:FindFirstChild("HumanoidRootPart") or (ad:IsA("Model") and ad.PrimaryPart) or ad:FindFirstChildWhichIsA("BasePart", true)); if not ap then return end
	local hl = Instance.new("Highlight"); hl.Name, hl.Adornee, hl.DepthMode, hl.FillColor, hl.FillTransparency, hl.OutlineColor, hl.OutlineTransparency, hl.Enabled, hl.Parent = "SOL_ESP_"..cat, ad, Enum.HighlightDepthMode.AlwaysOnTop, col, 0.5, col, 0, true, UI.screenGui or ad
	local bb = Instance.new("BillboardGui"); bb.Name, bb.Adornee, bb.Size, bb.StudsOffset, bb.AlwaysOnTop, bb.MaxDistance, bb.Parent = "SOL_Tag_"..cat, ap, UDim2.new(0,160,0,hasVal and 36 or 22), Vector3.new(0,2.3,0), true, 600, UI.screenGui or ap
	local lbl = Instance.new("TextLabel"); lbl.Size, lbl.BackgroundTransparency, lbl.Font, lbl.TextSize, lbl.TextColor3, lbl.TextStrokeTransparency, lbl.TextStrokeColor3, lbl.Text, lbl.Parent = UDim2.new(1,0,1,0), 1, Enum.Font.GothamBold, 12, col, 0.25, Color3.new(0,0,0), txt, bb
	local d = { cat = cat, hl = hl, bb = bb, lbl = lbl, chams = chams and mkChams(ad, col) or nil, conns = {} }
	if hasVal then
		local function u() if tgt.Parent and espObjs[tgt] then local c = rarityCol(tgt); hl.FillColor, hl.OutlineColor, lbl.TextColor3 = c, c, c; lbl.Text = string.format("%s\n$%s", tgt.Name, tostring(itemVal(tgt))) end end
		table.insert(d.conns, tgt:GetAttributeChangedSignal("Rarity"):Connect(u)); table.insert(d.conns, tgt:GetAttributeChangedSignal("Value"):Connect(u))
	end
	table.insert(d.conns, tgt.AncestryChanged:Connect(function(_, p) if not p then delEsp(tgt) end end)); espObjs[tgt] = d
end

local function espItem(i) if Config.EspMaster and Config.ViewItems then mkEsp(i, "Items", rarityCol(i), string.format("%s\n$%s", i.Name, tostring(itemVal(i))), true) end end
local function espLucky(b) if Config.EspMaster and Config.ViewLuckyBlocks then mkEsp(b, "LuckyBlocks", ESP_COLORS.LUCKY_CYAN, b.Name, false) end end
local function espPlr(p, ch) if Config.EspMaster and Config.ViewPlayers and p and p~=player and ch then mkEsp(ch, "Players", ESP_COLORS.PLAYER_BLUE, p.DisplayName or p.Name, false) end end
local function retryEsp(e, fk, fn, cat, col, chams)
	task.spawn(function() for _ = 1, 15 do task.wait(0.1); if not running or isLobby or not Config.EspMaster or not Config[fk] or not e.Parent then return end; local t, n = fn(e); if t then mkEsp(t, cat, col, n or e.Name, false, chams); return end end end)
end
local function catAdornee(cat)
	if not cat or not cat.Parent then return nil end; local ref = RS:FindFirstChild("Cat")
	if ref then
		local function fm(n) local m = cat:FindFirstChild(n, true); return (m and m:IsA("BasePart")) and ((m.Parent and m.Parent:IsA("Model") and m.Parent~=WS) and m.Parent or m) or nil end
		if ref:IsA("Model") and ref.PrimaryPart then local m = fm(ref.PrimaryPart.Name); if m then return m end end
		for _, d in ipairs(ref:GetDescendants()) do if d:IsA("BasePart") then local m = fm(d.Name); if m then return m end end end
	end
	return resAdornee(cat)
end
local function espCat(c) if Config.EspMaster and Config.ViewCats and c and c.Parent then local b = catAdornee(c); if b then mkEsp(b, "Cats", ESP_COLORS.CAT_WHITE, c.Name, false, true) else retryEsp(c, "ViewCats", catAdornee, "Cats", ESP_COLORS.CAT_WHITE, true) end end end
local function anomBody(t)
	if t:IsA("Model") then local i = t:FindFirstChildWhichIsA("Model"); return (i and i:FindFirstChildWhichIsA("BasePart",true)) and i or (t:FindFirstChildWhichIsA("BasePart",true) and t or nil), (i and i.Name or t.Name)
	elseif t:IsA("Folder") or t:IsA("Configuration") then local i = t:FindFirstChildWhichIsA("Model",true); if i and i:FindFirstChildWhichIsA("BasePart",true) then return i, i.Name end; local p = t:FindFirstChildWhichIsA("BasePart",true); return p, p and p.Name or t.Name
	elseif t:IsA("BasePart") then return t, t.Name end; return nil, t.Name
end
local function exAnom(i) return not i or not i.Parent or IGNORED_ANOM[string.lower(i.Name)] or inFolder(i,"Lead") or inFolder(i,"Reflection") end
local function espAnom(e) if Config.EspMaster and Config.ViewAnomalies and not isPlrObj(e) and not exAnom(e) then local b, n = anomBody(e); if b then mkEsp(b, "Anomalies", ESP_COLORS.ANOMALY_RED, n, false) else retryEsp(e, "ViewAnomalies", anomBody, "Anomalies", ESP_COLORS.ANOMALY_RED, false) end end end
local function hookF(f, fn) if f and not hookedEsp[f] then hookedEsp[f] = true; table.insert(conns, f.ChildAdded:Connect(function(ch) if running and not isLobby and Config.EspMaster then task.defer(fn, ch) end end)) end end
local function isBackrooms() local m = WS:FindFirstChild("Map"); local t = m and m:GetAttribute("Theme"); return typeof(t)=="string" and string.lower(t)=="backrooms" end
local function scanMonster()
	if not running or isLobby or not Config.EspMaster or not Config.ViewAnomalies then return end
	local m = WS:FindFirstChild("Monster"); if not m then return end
	for i, d in pairs(espObjs) do if i~=m and i:IsDescendantOf(m) and d.cat=="Anomalies" then delEsp(i) end end
	mkEsp(m, "Anomalies", ESP_COLORS.ANOMALY_RED, m.Name, false, isBackrooms())
end
local function hookBackrooms()
	local m, mn = WS:FindFirstChild("Map"), WS:FindFirstChild("Monster")
	if m and not hookedEsp[m] then hookedEsp[m] = true; table.insert(conns, m:GetAttributeChangedSignal("Theme"):Connect(function() if running and not isLobby then scanMonster(); refreshESP() end end)) end
	if mn and not hookedEsp[mn] then hookedEsp[mn] = true; table.insert(conns, mn.DescendantAdded:Connect(function(d) if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and (d:IsA("BasePart") or d:IsA("Model")) then task.defer(scanMonster) end end)) end
end
local function ignAnomSub(i)
	if exAnom(i) or (inFolder(i,"Monster") and not isBackrooms()) then return true end
	local c = i.Parent; while c and c~=WS do if espObjs[c] and espObjs[c].cat=="Anomalies" then return true end; c = c.Parent end
	return false
end
local function unkHum(m) return m and m:IsA("Model") and m.Parent and not isPlrObj(m) and (m:FindFirstChildOfClass("Humanoid") or m:FindFirstChildWhichIsA("Humanoid",true))~=nil end

refreshESP = function()
	if isLobby or not Config.EspMaster then clearEsp(nil); return end
	for _, spec in ipairs({ { "ViewItems","Pickups","Items",espItem }, { "ViewLuckyBlocks","LuckyBlocks","LuckyBlocks",espLucky }, { "ViewCats","Cats","Cats",espCat } }) do
		if not Config[spec[1]] then clearEsp(spec[3]) else local f = WS:FindFirstChild(spec[2]); if f then hookF(f, spec[4]); for _, ch in ipairs(f:GetChildren()) do spec[4](ch) end end end
	end
	if Config.ViewAnomalies then
		hookBackrooms(); scanMonster()
		local av = WS:FindFirstChild("AnomalyVisuals"); if av then hookF(av, espAnom); for _, ch in ipairs(av:GetChildren()) do espAnom(ch) end end
		for _, i in ipairs(WS:GetDescendants()) do
			if i:IsA("Folder") and i.Name=="AnomalyVisuals" then hookF(i, espAnom); for _, ch in ipairs(i:GetChildren()) do espAnom(ch) end
			elseif (i:IsA("Model") or i:IsA("BasePart")) and not inFolder(i,"AnomalyVisuals") and not inFolder(i,"Anomalies") and not ignAnomSub(i) then
				if i.Name=="Monster" then mkEsp(i, "Anomalies", ESP_COLORS.ANOMALY_RED, i.Name, false, isBackrooms()) elseif unkHum(i) then mkEsp(i, "Anomalies", ESP_COLORS.ANOMALY_RED, i.Name, false) end
			end
		end
	else clearEsp("Anomalies") end
	if Config.ViewPlayers then for _, p in ipairs(Players:GetPlayers()) do if p~=player and p.Character then espPlr(p, p.Character) end end else clearEsp("Players") end
end

local function tamePets()
	if not running or isLobby or not Config.AutoPlay or not Config.AutoTamePets then return false end
	local f = WS:FindFirstChild("Cats") or getMapChild("Cats"); if not f then return false end
	local any = false
	for _, cat in ipairs(f:GetChildren()) do
		if not running or not Config.AutoPlay or not Config.AutoTamePets then break end
		if cat and cat.Parent and not tamedCats[cat] then
			local p = findPrompt(cat)
			local tObj = (p and p.Parent) or ((cat:IsA("Model") or cat:IsA("BasePart")) and cat) or cat:FindFirstChildWhichIsA("Model", true) or cat:FindFirstChildWhichIsA("BasePart", true)
			local pos = tObj and getPos(tObj)
			if pos then
				status("Taming pet: " .. cat.Name .. "..."); tpPos(pos, pos); task.wait(0.12)
				if p then
					if fireproximityprompt then
						local ws = os.clock(); while not p.Enabled and os.clock()-ws<0.5 do task.wait(0.03) end
						fireproximityprompt(p); local h = p.HoldDuration or 0; task.wait(h>0 and h+0.1 or 0.15)
					else VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game); task.wait(math.max(TIMING.HOLD_E_SECONDS, p.HoldDuration or 0.25)); VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end
					tamedCats[cat] = true; any = true; status("Tamed pet: " .. cat.Name)
				else tamedCats[cat] = true; status("Pet found (" .. cat.Name .. ") — no prompt") end
				task.wait(0.1)
			end
		end
	end
	return any
end

local function quotaMet()
	local d = getDown(); local p = d and findPrompt(d); if not p then return false end
	local t = string.upper(tostring(p.ActionText or "")); return not string.find(t, "FILL QUOTA", 1, true) and t == "GO DOWN"
end
local function heldCount()
	local n, ch, bp = 0, player.Character, player:FindFirstChild("Backpack")
	if ch then for _, c in ipairs(ch:GetChildren()) do if c:IsA("Tool") or c:GetAttribute("Value")~=nil or c:GetAttribute("Rarity")~=nil then n += 1 end end end
	if bp then for _, c in ipairs(bp:GetChildren()) do if c:IsA("Tool") then n += 1 end end end; return n
end
local function isPicked(it, f) return not it or not it.Parent or (f and not it:IsDescendantOf(f)) or (player.Character and it:IsDescendantOf(player.Character)) or false end
local function tryPickup(it, f)
	task.wait(TIMING.PRE_INTERACT_WAIT)
	for a = 1, 2 do
		if not running or state~="farm" or not Config.AutoPlay or handsFull or isPicked(it,f) then return isPicked(it,f) end
		local p = findPrompt(it); local fp = (p and p.Parent and getPos(p.Parent)) or getPos(it); local hrp = getHRP()
		if hrp and fp then if (hrp.Position-fp).Magnitude>6 then hrp.CFrame = CFrame.new(fp+Vector3.new(0,2.5,0)); hrp.AssemblyLinearVelocity = Vector3.zero; task.wait(0.03) end; lookAt(fp) end
		if p and fireproximityprompt then
			local ws = os.clock(); while not p.Enabled and os.clock()-ws<0.25 do task.wait(0.03) end
			fireproximityprompt(p); local h = p.HoldDuration or 0; task.wait(h>0 and h+0.02 or 0.03)
		else VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game); task.wait(TIMING.HOLD_E_SECONDS); VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end
		local dl = os.clock()+0.14; while os.clock()<dl do if handsFull or isPicked(it,f) then return isPicked(it,f) end; task.wait(0.02) end
		if a==1 then task.wait(0.03) end
	end
	return isPicked(it,f)
end
local function dropAll(fl)
	local bp = backFloorPos(fl)
	if bp then tpPos(bp, nil); local hrp = getHRP(); if hrp then hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end; task.wait(0.05); lookBackDown(); task.wait(TIMING.DROP_SETTLE_DELAY) end
	local att, maxA = 0, getMaxSlots()+8
	while running and Config.AutoPlay and att<maxA do
		local ch = player.Character; local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if ch and not ch:FindFirstChildWhichIsA("Tool") then local b = player:FindFirstChild("Backpack"); local nt = b and b:FindFirstChildWhichIsA("Tool"); if not nt then break end; if hum then hum:EquipTool(nt); task.wait(0.06) end end
		if heldCount()==0 then break end
		local hrp = getHRP(); if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
		att += 1; lookBackDown()
		if not (dropRem and dropRem.Parent) then local r = getRem(nil); local d = r and r:FindFirstChild("Drop"); if d and d:IsA("RemoteEvent") then dropRem = d end end
		if dropRem then dropRem:FireServer() else VIM:SendKeyEvent(true, Enum.KeyCode.Q, false, game); task.wait(0.02); VIM:SendKeyEvent(false, Enum.KeyCode.Q, false, game) end
		task.wait(TIMING.POST_DROP_SETTLE+0.05)
	end
end
local function stopVote() stopT("voteHold"); VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end
local function startVote()
	stopVote(); if not Config.AutoPlay then return end
	Threads.voteHold = task.spawn(function()
		if running and Config.AutoPlay and heldCount()>0 then dropAll(getFloor()) end
		if not running or state~="vote" or not Config.AutoPlay then return end
		local d = getDown(); if not d then state = "farm"; return end
		local sp, dp = safeDownPos(d); if sp and dp then tpPos(sp, dp) else tpTo(d, true) end; task.wait(0.05)
		while running and state=="vote" and Config.AutoPlay do
			d = getDown(); if not d then state = "farm"; break end
			local p = findPrompt(d); if p and string.find(string.upper(tostring(p.ActionText or "")), "FILL QUOTA", 1, true) then state = "farm"; stopVote(); status("Quota not met — resuming farm"); break end
			local ss, cdp = safeDownPos(d); local hrp = getHRP()
			if hrp and ss and cdp then if Vector2.new(hrp.Position.X-ss.X,hrp.Position.Z-ss.Z).Magnitude>3.5 or (hrp.Position-cdp).Magnitude>8 then tpPos(ss,cdp); task.wait(0.05) else lookAt(cdp) end end
			if p and fireproximityprompt then if p.Enabled then fireproximityprompt(p); task.wait(math.max(p.HoldDuration or 0,0.25)+0.05) else task.wait(0.1) end
			else VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game); task.wait(0.25) end
		end
		VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end)
end
local function startDoor()
	stopT("doorWatch")
	Threads.doorWatch = task.spawn(function()
		local ex = getExit(); local l, r = ex and ex:FindFirstChild("DoorL"), ex and ex:FindFirstChild("DoorR")
		if not l and not r then state = "farm"; return end; local bl, br = l and l.Position, r and r.Position
		while running and state=="waitDoors" do
			if (l and l.Parent and bl and (l.Position-bl).Magnitude>=TIMING.DOOR_MOVE_THRESHOLD) or (r and r.Parent and br and (r.Position-br).Magnitude>=TIMING.DOOR_MOVE_THRESHOLD) then state = "farm"; break end
			task.wait(0.05)
		end
	end)
end
local function startEscape()
	stopT("escapeWatch"); stopT("doorWatch"); stopVote(); if not Config.AutoPlay then return end
	Threads.escapeWatch = task.spawn(function()
		local dl = os.clock()+10
		while running and state=="escape" and Config.AutoPlay and os.clock()<dl do
			local l = getLanding(); if l then task.wait(0.15); if not running or state~="escape" or not Config.AutoPlay then return end; tpTo(l,true); task.wait(0.1); if running and state=="escape" and Config.AutoPlay and l.Parent then tpTo(l,true) end; return end
			task.wait(0.05)
		end
	end)
end
local function toLobby()
	local r, fired = getRem(nil), {}
	if r then
		local function fr(rem) if rem and not fired[rem] then fired[rem]=true; if rem:IsA("RemoteEvent") then pcall(rem.FireServer,rem) elseif rem:IsA("RemoteFunction") then task.spawn(function() pcall(rem.InvokeServer,rem) end) end end end
		for _, n in ipairs(LOBBY_REMS) do fr(r:FindFirstChild(n)) end; for _, ch in ipairs(r:GetChildren()) do if hasTok(string.lower(ch.Name), LOBBY_TOKS) then fr(ch) end end
	end
	local pg = player:FindFirstChild("PlayerGui")
	if pg and firesignal then for _, d in ipairs(pg:GetDescendants()) do if (d:IsA("TextButton") or d:IsA("ImageButton")) and (hasTok(string.lower(d.Name), LOBBY_TOKS) or hasTok(d:IsA("TextButton") and string.lower(d.Text or "") or "", LOBBY_TOKS)) then pcall(firesignal,d.MouseButton1Click); pcall(firesignal,d.Activated) end end end
	pcall(function() TeleportService:Teleport(C.RETURN_PLACE_ID, player) end)
end

local function initGame()
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then plrChars[p.Character]=p; delEsp(p.Character); if Config.EspMaster and Config.ViewPlayers and p~=player then task.defer(espPlr,p,p.Character) end end
		table.insert(conns, p.CharacterAdded:Connect(function(ch) plrChars[ch]=p; delEsp(ch); if Config.EspMaster and Config.ViewPlayers and p~=player then task.wait(0.1); if running and ch.Parent then espPlr(p,ch) end end end))
		table.insert(conns, p.CharacterRemoving:Connect(function(ch) plrChars[ch]=nil; delEsp(ch) end))
	end
	table.insert(conns, Players.PlayerAdded:Connect(function(p)
		table.insert(conns, p.CharacterAdded:Connect(function(ch) plrChars[ch]=p; delEsp(ch); if Config.EspMaster and Config.ViewPlayers and p~=player then task.wait(0.1); if running and ch.Parent then espPlr(p,ch) end end end))
	end))
	table.insert(conns, Players.PlayerRemoving:Connect(function(p) for ch, o in pairs(plrChars) do if o==p then plrChars[ch]=nil; delEsp(ch) end end end))
	local pg = player:FindFirstChild("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if pg then for _, i in ipairs(pg:GetDescendants()) do if MTX_GUIS[i.Name] then kill(i) end end; table.insert(conns, pg.DescendantAdded:Connect(function(i) if running and not isLobby and MTX_GUIS[i.Name] then task.defer(kill,i) end end)) end
	purgeRacks(); guardDown()
	table.insert(conns, WS.DescendantAdded:Connect(function(i)
		if not running then return end
		if i.Parent==WS and (i.Name=="Map" or i.Name=="Monster") then task.defer(function() hookBackrooms(); if i.Name=="Monster" then scanMonster() end end) end
		if i.Name=="FlameRack" or i.Name=="RevolverRack" then local l = getLift(); if l and i:IsDescendantOf(l) then task.defer(kill,i); return end end
		if not Config.EspMaster then return end
		if Config.ViewLuckyBlocks and i.Name=="LuckyBlocks" then hookF(i,espLucky) elseif Config.ViewCats and i.Name=="Cats" then hookF(i,espCat) elseif Config.ViewItems and i.Name=="Pickups" then hookF(i,espItem)
		elseif Config.ViewAnomalies then
			if i.Name=="AnomalyVisuals" and i:IsA("Folder") then hookF(i,espAnom); for _, ch in ipairs(i:GetChildren()) do task.defer(espAnom,ch) end
			elseif inFolder(i,"AnomalyVisuals") and i.Parent and i.Parent.Name=="AnomalyVisuals" then task.defer(espAnom,i)
			elseif not inFolder(i,"AnomalyVisuals") and not inFolder(i,"Anomalies") and not ignAnomSub(i) then
				if i.Name=="Monster" and (i:IsA("Model") or i:IsA("BasePart")) then task.defer(mkEsp,i,"Anomalies",ESP_COLORS.ANOMALY_RED,i.Name,false,isBackrooms())
				elseif i:IsA("Humanoid") and i.Parent and i.Parent:IsA("Model") then task.defer(function() if running and not isLobby and Config.EspMaster and Config.ViewAnomalies and not ignAnomSub(i.Parent) and unkHum(i.Parent) then mkEsp(i.Parent,"Anomalies",ESP_COLORS.ANOMALY_RED,i.Parent.Name,false) end end)
				elseif unkHum(i) then task.defer(mkEsp,i,"Anomalies",ESP_COLORS.ANOMALY_RED,i.Name,false) end
			end
		end
	end))
	Threads.cleanup = task.spawn(function() while running do purgeRacks(); guardDown(); for ch, o in pairs(plrChars) do if not ch.Parent or not o or o.Parent~=Players then plrChars[ch]=nil end end; task.wait(TIMING.CLEANUP_INTERVAL) end end)
	local rem = getRem(10)
	if rem then
		local rr = rem:FindFirstChild("Results") or rem:WaitForChild("Results", 10)
		if rr and rr:IsA("RemoteEvent") then table.insert(conns, rr.OnClientEvent:Connect(function()
			if not running or isLobby or not Config.AutoPlay or inRes then return end; inRes = true; queueReload(true)
			task.spawn(function()
				if Config.AutoRestart then status("Results → PlayAgain..."); task.wait(0.2); local pa = getRem(nil); pa = pa and pa:FindFirstChild("PlayAgain"); if pa and pa:IsA("RemoteEvent") then pcall(pa.FireServer,pa) end; task.wait(2.0)
				else status("Results → lobby..."); task.wait(0.2); toLobby(); task.wait(1.0); if running and not isLobby and not Config.AutoRestart then toLobby() end; task.wait(2.5) end
				inRes = false
			end)
		end)) end
		local tt = rem:FindFirstChild("Toast") or rem:WaitForChild("Toast", 10)
		if tt and tt:IsA("RemoteEvent") then table.insert(conns, tt.OnClientEvent:Connect(function(m)
			if typeof(m)~="string" then if typeof(m)=="table" then m = m.message or m.text or m.msg or m[1] end; if typeof(m)~="string" then return end end
			if string.find(m,"The way out",1,true) or string.find(m,"Up the stairs",1,true) then state = "escape"; startEscape()
			elseif string.find(m,"Quota met",1,true) then state = "vote"; stopT("doorWatch"); startVote()
			elseif string.find(m,"Your hands are full",1,true) or (state=="farm" and m=="Bad") then handsFull = true; status("Hands full — returning to lift!")
			elseif string.find(m,"Not enough in the lift, it stays.",1,true) or m=="Bad" then stopVote(); state = "farm"; status("Not enough in lift — farming!")
			elseif string.find(m,"Vote passed",1,true) then state = "waitSold"; stopVote()
			elseif string.find(m,"Sold",1,true) and string.find(m,"coins to everyone",1,true) then state = "waitDoors"; stopVote(); startDoor() end
		end)) end
	end
	refreshESP(); if Config.Fullbright then enableFB() end; if Config.InfiniteStamina then enableStam() end
	Threads.main = task.spawn(function()
		local pk = WS:WaitForChild("Pickups", 10); if not pk then return end
		hookF(pk, espItem); if Config.EspMaster and Config.ViewItems then for _, i in ipairs(pk:GetChildren()) do espItem(i) end end
		while running do
			if Config.AutoPlay then
				if Config.AutoTamePets and tamePets() then task.wait(0.05); continue end
				if (state=="waitDoors" or state=="waitSold") and not quotaMet() then state = "farm" end
				if state=="farm" then
					if quotaMet() then state = "vote"; stopT("doorWatch"); startVote()
					else
						local w, sec = buyActive()
						if w then status("Waiting for round start ("..tostring(sec).."s)..."); task.wait(0.25)
						else
							handsFull = false; local fl, free, got = getFloor(), math.max(0, getMaxSlots()-heldCount()), false
							local list = {}; for _, i in ipairs(pk:GetChildren()) do if i:IsA("Model") or i:IsA("BasePart") then table.insert(list, i) end end
							table.sort(list, function(a, b) return itemVal(a) > itemVal(b) end)
							for _, it in ipairs(list) do
								if not running or state~="farm" or not Config.AutoPlay or handsFull or buyActive() or free<=0 then break end
								if Config.AutoTamePets and tamePets() then break end
								if it.Parent and not nearFloor(it, fl) then
									local nd = itemSlots(it)
									if nd<=free and tpTo(it,true) and tryPickup(it,pk) then got = true; free = math.max(0, free-nd); task.wait(TIMING.POST_PICKUP_DELAY) end
								end
							end
							if (handsFull or heldCount()>0) and running and Config.AutoPlay then dropAll(fl); handsFull = false elseif not got then task.wait(0.15) end
							task.wait(0.05)
						end
					end
				else task.wait(0.1) end
			else task.wait(0.1) end
		end
	end)
end

local function ui(cls, props, par, rad)
	local i = Instance.new(cls); for k, v in pairs(props) do i[k] = v end
	if rad then local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, rad); c.Parent = i end
	i.Parent = par; return i
end
local function dragBtn(h, fr)
	local dr, ds, sp, di
	table.insert(conns, h.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or (isMobile and i.UserInputType==Enum.UserInputType.Touch) then dr, di, ds, sp = true, i, i.Position, fr.Position end end))
	table.insert(conns, UIS.InputChanged:Connect(function(i) if dr and (i.UserInputType==Enum.UserInputType.MouseMovement or (isMobile and i==di and i.UserInputType==Enum.UserInputType.Touch)) then local d = i.Position-ds; fr.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y) end end))
	table.insert(conns, UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or (isMobile and i==di) then dr, di = false, nil end end))
end

local function createZecUI()
	local par = (gethui and gethui()) or CoreGui or player:WaitForChild("PlayerGui")
	kill(par:FindFirstChild("TellATrustedAdult_dudeDX")); kill(par:FindFirstChild("SOL_TTA"))
	if not isMobile and not isLobby then
		local sg = ui("ScreenGui", { Name = "SOL_TTA", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2147483647, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, par)
		UI.screenGui = sg
		UI.modal = ui("TextButton", { Size = UDim2.new(0,0,0,0), BackgroundTransparency = 1, Text = "", Modal = true, Visible = (not isLobby) and guiVis }, sg)
		UI.topCursor = ui("ImageLabel", { Size = UDim2.fromOffset(20,20), BackgroundTransparency = 1, Image = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png", ZIndex = 10 }, sg)
	elseif isMobile then
		local sg = ui("ScreenGui", { Name = "SOL_TTA", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2147483647, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, par)
		UI.screenGui = sg
		local nb = ui("TextButton", { Size = UDim2.new(0,116,0,36), Position = UDim2.new(1,-134,0.42,0), BackgroundColor3 = Color3.fromRGB(45,50,64), Font = Enum.Font.GothamBold, Text = "Noclip: OFF", TextColor3 = Color3.new(1,1,1), TextSize = 12, ZIndex = 500, Visible = Config.NoclipEnabled }, sg, 8)
		ui("UIStroke", { Color = Color3.fromRGB(80,90,115), Thickness = 1.5 }, nb); dragBtn(nb, nb)
		nb.MouseButton1Click:Connect(function() if Config.NoclipEnabled then if Fun.noclip then disableNoclip(); status("Noclip: OFF") else enableNoclip(); status("Noclip: ON") end end end); UI.mobNoclip = nb
		syncMobNoclip()
	end
	local ZecLib = nil
	for _, url in ipairs({
		"https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua",
	}) do
		local ok, lib = pcall(function()
			local src = game:HttpGet(url)
			local chunk = loadstring(src)
			if type(chunk) ~= "function" then error("loadstring failed") end
			return chunk()
		end)
		if ok and type(lib) == "table" then ZecLib = lib; break end
		warn("[SOL] ZEC load failed via " .. url .. ": " .. tostring(lib))
	end
	if not ZecLib then warn("[SOL] ZEC not loaded: window not created"); return false end
	local eRef = env()
	if eRef.SOL_TTA_Window then pcall(function() eRef.SOL_TTA_Window:Destroy() end); eRef.SOL_TTA_Window = nil end
	local Window
	local okW, resW = pcall(function()
		local foundation = ZecLib.create()
		return foundation:CreateWindow({
			Title = "SOL", Subtitle = "Tell a Trusted Adult", Initial = "SOL", Footer = "SOL",
			GuiName = "SOL_TTA",
			Size = Vector2.new(580, 460),
			Key = keyCode(Config.ToggleGuiKey),
			SidebarWidth = 208,
		})
	end)
	if not okW or type(resW) ~= "table" then warn("[SOL] ZEC CreateWindow failed: " .. tostring(resW)); return false end
	Window = resW
	UI.Window = Window; UI._winSent = true; eRef.SOL_TTA_Window = Window
	Window.OnDestroy = function() UI.Window = nil; UI._winSent = nil; if env().SOL_TTA_Window == Window then env().SOL_TTA_Window = nil end end
	pcall(function() Window:TabGroup("SOL") end)
	local function newTab(title, icon)
		local t
		local okT, r = pcall(function() return Window:Tab({ Name = title, Icon = icon }) end)
		if okT and r then t = r end
		return t or Window
	end
	local function newSection(tab)
		local s
		local okS, r = pcall(function() return tab:Section({ Title = "SOL" }) end)
		if okS and r then s = r end
		return s or tab
	end
	local function addToggle(sec, title, key, locked, cb)
		local el
		local okT, r = pcall(function()
			return sec:Toggle({
				Text = title,
				Default = locked == true or Config[key] == true,
				Locked = locked == true or nil,
				Callback = function(on)
					if locked then Config[key] = true; saveCfg(); return end
					Config[key] = on == true; saveCfg()
					if cb then cb(on == true) end
				end,
			})
		end)
		if okT then el = r end
		return el, function(v) if el and type(el.SetSilent) == "function" then pcall(function() el:SetSilent(v == true) end) end end
	end
	local function addNoclip(sec)
		return addToggle(sec, isMobile and "Noclip" or "Noclip (G)", "NoclipEnabled", false, function(on)
			if on then
				if isMobile then syncMobNoclip(); status("Noclip button enabled") else status("Noclip ready (G)") end
			else disableNoclip(); status("Noclip disabled") end
		end)
	end
	local function addGuiKey(sec)
		local el
		local okK, r = pcall(function()
			return sec:Keybind({
				Text = "GUI Toggle Key",
				Default = keyCode(Config.ToggleGuiKey),
				Callback = function(key)
					local keyName = (key and key.Name) or ""
					if type(keyName) ~= "string" or keyName == "" then return end
					if keyName == "MouseLeft" or keyName == "MouseRight" then
						status("Mouse buttons are not supported for the GUI toggle key")
						if el and type(el.Set) == "function" then pcall(function() el:Set(keyCode(Config.ToggleGuiKey)) end) end
						return
					end
					if keyName == "Delete" or keyName == "G" or not Enum.KeyCode[keyName] then
						status(keyName == "Delete" and "Delete is reserved" or "G is reserved")
						if el and type(el.Set) == "function" then pcall(function() el:Set(keyCode(Config.ToggleGuiKey)) end) end
						return
					end
					Config.ToggleGuiKey = keyName; saveCfg()
					pcall(function() Window:SetKey(key) end)
					status("GUI toggle key set to " .. keyName)
				end,
			})
		end)
		if okK then el = r end
		return el
	end
	local function addClassDrop(sec)
		local opts, selected = {}, {}
		for _, o in ipairs(CLASS_OPTIONS) do
			opts[#opts + 1] = { code = o, label = o }
			if Config.ChosenClasses[o] then selected[#selected + 1] = o end
		end
		local el
		local okD, r = pcall(function()
			return sec:Dropdown({
				Text = "Choose Class",
				Options = opts,
				Default = selected,
				Multi = true,
				Callback = function(values)
					local m = {}
					if type(values) == "table" then
						for _, v in ipairs(values) do if type(v) == "string" and table.find(CLASS_OPTIONS, v) then m[v] = true end end
					elseif type(values) == "string" and table.find(CLASS_OPTIONS, values) then m[values] = true end
					Config.ChosenClasses = m; saveCfg(); status(classSum())
				end,
			})
		end)
		if okD then el = r end
		UI.syncClassDrop = function()
			if el and type(el.SetSilent) == "function" then
				local s2 = {}
				for _, o in ipairs(CLASS_OPTIONS) do if Config.ChosenClasses[o] then s2[#s2 + 1] = o end end
				pcall(function() el:SetSilent(s2) end)
			end
		end
		return el
	end
	local function addStatus(sec)
		local p
		local okP, r = pcall(function() return sec:Paragraph({ Title = "SOL", Text = "Status: waiting" }) end)
		if okP then p = r end
		UI.StatusPara = p
		return p
	end
	if isLobby then
		local sec = newSection(newTab("Main", "house"))
		addStatus(sec)
		if not isMobile then addGuiKey(sec) end
		local _, spinSync = addToggle(sec, "Auto Spin", "AutoSpin", false, function(on) if on then startSpin() else stopSpin("Auto Spin stopped") end end)
		UI.syncSpin = spinSync
		addClassDrop(sec)
		addToggle(sec, "Auto Equip Best Pet", "AutoEquipBestPet", false, function(on) if on then task.spawn(equipBestPet) else status("Auto Equip Best Pet disabled") end end)
		addToggle(sec, "Auto Start", "AutoStart", false, function(on) if on then status("Auto Start enabled"); playPad() else stopT("playPad"); status("Auto Start disabled") end end)
		pcall(function() sec:Button({ Text = "Play", Callback = function() playPad() end }) end)
		addNoclip(newSection(newTab("Fun", "sparkles")))
		if Config.AutoSpin then startSpin() end; if Config.AutoEquipBestPet then task.spawn(equipBestPet) end; if Config.AutoStart then playPad() end
	else
		local sec = newSection(newTab("Main", "house"))
		addStatus(sec)
		if not isMobile then addGuiKey(sec) end
		addToggle(sec, "Remove Microtransactions", "RemoveMicrotransactions", true, nil)
		addToggle(sec, "Auto Play", "AutoPlay", false, function(on) stopVote(); stopT("escapeWatch"); stopT("doorWatch"); handsFull = false; state = "farm"; status(on and "Auto Play enabled" or "Auto Play paused") end)
		addToggle(sec, "Auto Restart", "AutoRestart", false, function(on) status(on and "Auto Restart enabled" or "Auto Restart disabled") end)
		addToggle(sec, "Auto Tame Pets", "AutoTamePets", false, function(on) status(on and "Auto Tame Pets enabled (with Auto Play)" or "Auto Tame Pets disabled") end)
		pcall(function() sec:Paragraph({ Title = "Highly recommended to enable only when solo." }) end)
		local espSec = newSection(newTab("ESP", "eye"))
		for _, r in ipairs({ {"Enable ESP","EspMaster"}, {"Items","ViewItems"}, {"Lucky Blocks","ViewLuckyBlocks"}, {"Cats","ViewCats"}, {"Anomalies","ViewAnomalies"}, {"Players","ViewPlayers"} }) do
			addToggle(espSec, r[1], r[2], false, function() refreshESP() end)
		end
		local funSec = newSection(newTab("Fun", "sparkles"))
		addNoclip(funSec)
		addToggle(funSec, "Fullbright", "Fullbright", false, function(on) if on then enableFB() else disableFB() end end)
		addToggle(funSec, "Infinite Stamina", "InfiniteStamina", false, function(on) if on then enableStam() else disableStam() end end)
	end
	return true
end

table.insert(conns, UIS.InputBegan:Connect(function(inp, gp)
	if not running or binding or inp.UserInputType~=Enum.UserInputType.Keyboard then return end
	if inp.KeyCode==C.KILL_KEY then cleanup(false); return end
	if gp or UIS:GetFocusedTextBox() then return end
	if inp.KeyCode==C.NOCLIP_KEY and Config.NoclipEnabled then if Fun.noclip then disableNoclip(); status("Noclip: OFF") else enableNoclip(); status("Noclip: ON") end end
end))
if not isMobile and not isLobby then table.insert(conns, RunService.RenderStepped:Connect(function() if running and guiVis and UI.topCursor then local p = UIS:GetMouseLocation(); UI.topCursor.Position = UDim2.fromOffset(p.X, p.Y) end end)) end

createZecUI()
if not isLobby then initGame() end
