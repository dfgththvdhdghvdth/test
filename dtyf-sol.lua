--[[
	NOVA CORE - le plus gros projet de la maison, en un seul fichier.
	====================================================================
	1) Bibliotheque UI ZEC embarquee (fenetres, onglets, widgets, themes)
	2) Registry PerfectusHub embarque (jeux supportes + liens, hors-ligne)
	3) Base de connaissances KNOWLEDGE generee depuis les 111 fonctionnalites
	   du registry (chaque fonctionnalite = une fiche indexee par mots-cles,
	   avec alias, etapes de raisonnement, notes EN/FR et fiches liees)
	4) FAQ embarquee (une paire question/reponse FR+EN par fonctionnalite),
	   dossiers par jeu et dictionnaire de synonymes FR<->EN pour le cerveau
	5) Nova Brain: IA 100% locale et autonome - comprehension FR/EN,
	   memoire persistante, capteurs de session, calculatrice sure,
	   scan de la base (dont le scan "remotes" sur les metadonnees KB),
	   planification multi-etapes, generation de snippets.
	   AUCUN appel API pour l'IA: pas de PLua, pas de provider, pas de cle.
	6) Hub: Dashboard (detection du jeu par Place ID), AI Core (chat),
	   Games (recherche registry + fonctionnalites), Tools, Explorer
	   (base de connaissances, dossiers, bibliotheque de snippets),
	   Settings (+ Theme/Config automatiques de la library).
	7) Smart Brain v2: stemming FR/EN, concepts, synthese semantique sur
	   paraphrases jamais vues + Auto Farm universel pilote par le chat.
	8) Script Forge (generation de scripts complets) + Learning Brain:
	   chaque demande est analysee, les synonymes sont appris et le
	   niveau du cerveau monte avec l'usage (persistant, 100% local).

	Lancement : execute ce fichier dans ton executor, dans n'importe quel jeu.
	La library et le registry sont embarques: rien a telecharger.
]]

local ZecLib = (function()
-- ============================================================================
-- ZEC - library UI extraite du script Pulse Hub (Murder Mystery 2)
-- Code de rendu original de Pulse Hub (modules ZecUtility -> ZecFoundation).
-- Theme clair Light par defaut + preset Ocean (Crimson en sombre)
-- client Pulse Hub.
--
-- Chargement :
--   local Zec = loadstring(game:HttpGet(
--     "https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()
--
-- Usage :
--   local zec = Zec.create()                       -- environnement auto
--   local window = zec:CreateWindow({ Title = "...", Accent = Color3.fromRGB(214, 68, 88),
--       Size = Vector2.new(812, 584), Key = Enum.KeyCode.LeftControl, ... })
--   local tab = window:Tab({ Name = "Combat", Icon = "swords" })
--   local section = tab:Section({ Title = "General" })
--   section:Toggle({ Text = "Kill Aura", Default = false, Callback = function(v) end })
--   section:Slider({ Text = "Radius", Min = 1, Max = 20, Default = 8, Decimals = 1, Callback = function(v) end })
--   section:Dropdown({ Text = "Gun", Options = {{code="a", label="Alpha"}}, Default = "a", Callback = function(v) end })
--   section:Button({ Text = "Kill All", Callback = function() end })
--   section:Keybind({ Text = "Fly", Default = Enum.KeyCode.F, Callback = function(k) end })
--   section:Colorpicker({ Text = "ESP", Default = Color3.fromRGB(255,0,0), Callback = function(c) end })
--   window:Notify({ Title = "...", Text = "...", Duration = 5 })
--   window:SetWatermark(true) / window:SetWatermarkTitle("...")
--
-- Raccourci direct (fenetre sans passer par create) :
--   local window = Zec:CreateWindow({ ... })
--
-- API native : window:Tab / SelectTab / TabGroup / Notify / Toggle / Destroy /
--   SetWatermark / SetWatermarkTitle / SetAccent / SetDensity / SetBlur / Search...
--   tab:Section / SubTabs / Sub / Group / Header / Note / Columns / Grid / PlayerList
--   section:Toggle / Slider / ProgressBar / Dropdown (Multi) / Button / Keybind / ToggleKey /
--     Colorpicker / Container / Input / Label / Paragraph / Divider / SetCollapsed
-- Compatibilite : executors faibles comme forts. Aucune API executor
--   n'est obligatoire : fichiers/gethui/syn/buffer sont optionnels, et
--   typeof/task/stdlib absents sont completes automatiquement.
--   Bouton Discord obligatoire integre aux fenetres (lien d'invitation immuable).
-- ============================================================================

-- environnement par defaut : construit depuis les globales de l'executor
local function defaultEnvironment()
	local sources = {}
	local function addSource(candidate)
		if type(candidate) ~= "table" then return end
		for _, existing in ipairs(sources) do
			if existing == candidate then return end
		end
		table.insert(sources, candidate)
	end
	if type(getfenv) == "function" then
		local ok, envTable = pcall(getfenv)
		if ok then addSource(envTable) end
	end
	if type(getgenv) == "function" then
		local ok, envTable = pcall(getgenv)
		if ok then addSource(envTable) end
	end
	addSource(_G)
	local env = setmetatable({}, { __index = function(_, key)
		for _, source in ipairs(sources) do
			local value = source[key]
			if value ~= nil then return value end
		end
		return nil
	end })
	if env.getgenv == nil then
		env.getgenv = function() return sources[1] or _G end
	end
	if env.game == nil then
		error("[Zec] game introuvable - utilise un executor Roblox")
	end
	return env
end

-- Compatibilite executor : complete les API absentes (anciens executors ou
-- env partielle passee a create()). Ne touche a rien si tout est present.
local function compatProbe(value, key)
	local ok, result = pcall(function() return value[key] end)
	if ok then return result end
	return nil
end

local function compatTypeof(value)
	local t = type(value)
	if t == "table" then
		if type(rawget(value, "ClassName")) == "string" then return "Instance" end
		if rawget(value, "EnumType") ~= nil and type(rawget(value, "Name")) == "string" then return "EnumItem" end
		if type(rawget(value, "R")) == "number" and type(rawget(value, "G")) == "number" and type(rawget(value, "B")) == "number" then return "Color3" end
		if type(rawget(value, "X")) == "table" and type(rawget(value, "Y")) == "table" then return "UDim2" end
		if type(rawget(value, "X")) == "number" and type(rawget(value, "Y")) == "number" and type(rawget(value, "Z")) == "number" then return "Vector3" end
		if type(rawget(value, "Scale")) == "number" and type(rawget(value, "Offset")) == "number" then return "UDim" end
		if type(rawget(value, "X")) == "number" and type(rawget(value, "Y")) == "number" then return "Vector2" end
		return t
	elseif t == "userdata" then
		if type(compatProbe(value, "ClassName")) == "string" then return "Instance" end
		if compatProbe(value, "EnumType") ~= nil then return "EnumItem" end
		if type(compatProbe(value, "R")) == "number" and type(compatProbe(value, "G")) == "number" then return "Color3" end
		local x = compatProbe(value, "X")
		if type(x) == "number" then
			if type(compatProbe(value, "Z")) == "number" then return "Vector3" end
			return "Vector2"
		end
		if x ~= nil and type(compatProbe(x, "Scale")) == "number" then return "UDim2" end
		if type(compatProbe(value, "Scale")) == "number" and type(compatProbe(value, "Offset")) == "number" then return "UDim" end
		return "userdata"
	end
	return t
end

local function makeTaskShim(env)
	local shim = {}
	local queue = {}
	local dead = {}
	local function warn(message)
		local sink = env.warn or print
		pcall(sink, "[Zec] task shim: " .. tostring(message))
	end
	local function pump()
		local now = env.os.clock()
		for i = #queue, 1, -1 do
			local item = queue[i]
			if item.time <= now then
				table.remove(queue, i)
				if not dead[item.co] then
					local ok, message
					if item.isWait then
						local okDelta, delta = pcall(function() return now - item.started end)
						if not okDelta or type(delta) ~= "number" then delta = item.waitSeconds or 0 end
						ok, message = coroutine.resume(item.co, delta)
					else
						ok, message = coroutine.resume(item.co, table.unpack(item.args))
					end
					if not ok then warn(message) end
				end
			end
		end
	end
	local function schedule(seconds, co, args, isWait)
		local now = env.os.clock()
		queue[#queue + 1] = {time = now + (seconds or 0), started = now, waitSeconds = seconds or 0, co = co, args = args or {}, isWait = isWait == true}
	end
	function shim.spawn(fn, ...)
		pump()
		local co = coroutine.create(fn)
		local ok, message = coroutine.resume(co, ...)
		if not ok then warn(message) end
		return co
	end
	function shim.defer(fn, ...)
		pump()
		local co = coroutine.create(fn)
		schedule(0, co, {...})
		return co
	end
	function shim.delay(seconds, fn, ...)
		pump()
		local co = coroutine.create(fn)
		schedule(seconds, co, {...})
		return co
	end
	function shim.wait(seconds)
		if not coroutine.isyieldable() then return seconds or 0 end
		schedule(seconds, coroutine.running(), {}, true)
		return coroutine.yield()
	end
	function shim.cancel(co)
		if co then dead[co] = true end
	end
	function shim.status(co)
		return coroutine.status(co)
	end
	pcall(function()
		local runService = env.game:GetService("RunService")
		if runService and runService.Heartbeat then runService.Heartbeat:Connect(pump) end
	end)
	return shim
end

local function ensureCompat(env)
	if type(env) ~= "table" then return end
	if env.math == nil and type(math) == "table" then env.math = math end
	if env.string == nil and type(string) == "table" then env.string = string end
	if env.os == nil and type(os) == "table" then env.os = os end
	if env.table == nil and type(table) == "table" then env.table = table end
	if env.ipairs == nil and type(ipairs) == "function" then env.ipairs = ipairs end
	if env.pairs == nil and type(pairs) == "function" then env.pairs = pairs end
	if env.next == nil and type(next) == "function" then env.next = next end
	if env.pcall == nil and type(pcall) == "function" then env.pcall = pcall end
	if env.select == nil and type(select) == "function" then env.select = select end
	if env.tostring == nil and type(tostring) == "function" then env.tostring = tostring end
	if env.tonumber == nil and type(tonumber) == "function" then env.tonumber = tonumber end
	if env.type == nil and type(type) == "function" then env.type = type end
	if env.coroutine == nil and type(coroutine) == "table" then env.coroutine = coroutine end
	if env.warn == nil and type(warn) == "function" then env.warn = warn end
	if env.bit == nil and type(bit32) == "table" then env.bit = bit32 end
	if env.typeof == nil then env.typeof = compatTypeof end
	if env.task == nil then env.task = makeTaskShim(env) end
end
local ZecUtility = {}

local TEXT_CLASSES = {TextLabel = true, TextButton = true, TextBox = true}

function ZecUtility.create(environment, windows, connections, services)
	local registries = {}
	local detached = {}
	local utility = {radiusMult = 1, textScale = 1}

	function utility.newReg()
		local registry = {}
		table.insert(registries, registry)
		return registry
	end

	function utility.sweep()
		local entries = {}

		for _, registry in registries do
			for object in registry do
				table.insert(entries, {object = object, registry = registry})
			end
		end

		local parents = {}
		local started = environment.os.clock()

		for _, entry in entries do
			local object, registry = entry.object, entry.registry

			if registry[object] ~= nil then
				ZecUtility._sweepEntry(environment, object, registry, parents, detached)
			end

			if environment.os.clock() - started > 0.001 then
				environment.task.wait()
				started = environment.os.clock()
				parents = {}
			end
		end
	end

	function utility.regCount()
		local count = 0

		for _, registry in registries do
			for _ in registry do
				count += 1
			end
		end

		return count
	end

	function utility.startSweep()
		if utility.sweeping then
			return
		end

		utility.sweeping = true
		environment.task.spawn(function()
			while true do
				environment.task.wait(15)
				local hasWindows = false

				for _, window in environment.ipairs(windows) do
					if not window.Destroyed then
						hasWindows = true
					end
				end

				utility.sweep()

				if not hasWindows then
					utility.sweeping = false
					return
				end
			end
		end)
	end

	utility.textReg = utility.newReg()
	utility.cornerReg = utility.newReg()

	function utility.new(className, properties, children)
		local object = environment.Instance.new(className)
		local parent

		for key, value in environment.pairs(properties or {}) do
			if key == "Parent" then
				parent = value
				continue
			end

			object[key] = value
		end

		for _, child in environment.ipairs(children or {}) do
			child.Parent = object
		end

		if TEXT_CLASSES[className] then
			local font = object.FontFace
			local size = object.TextSize
			utility.textReg[object] = {weight = font.Weight, style = font.Style, size = size}

			if utility.textScale ~= 1 then
				object.TextSize = environment.math.max(8, environment.math.floor(size * utility.textScale + 0.5))
			end
		end

		if className == "UICorner" then
			local radius = object.CornerRadius
			utility.cornerReg[object] = radius

			if utility.radiusMult ~= 1 and radius.Scale == 0 then
				object.CornerRadius = environment.UDim.new(0, environment.math.floor(radius.Offset * utility.radiusMult + 0.5))
			end
		end

		if parent then
			object.Parent = parent
		end

		return object
	end

	function utility.setTextSize(object, size)
		local entry = utility.textReg[object]

		if entry then
			entry.size = size
		end

		object.TextSize = environment.math.max(8, environment.math.floor(size * utility.textScale + 0.5))
	end

	function utility.corner(parent, radius)
		local value = environment.typeof(radius) == "UDim" and radius or environment.UDim.new(0, radius or 8)
		return utility.new("UICorner", {CornerRadius = value, Parent = parent})
	end

	function utility.radiusOne(object)
		local radius = utility.cornerReg[object]

		if radius and radius.Scale == 0 then
			object.CornerRadius = environment.UDim.new(0, environment.math.floor(radius.Offset * utility.radiusMult + 0.5))
		end
	end

	function utility.connect(event, callback, registry)
		local connection = event:Connect(callback)
		table.insert(registry or connections, connection)
		return connection
	end

	function utility.leave(object, callback)
		local connection = object.MouseLeave:Connect(callback)
		object.InputEnded:Connect(function(input)
			if input.UserInputType == environment.Enum.UserInputType.Touch then
				environment.task.delay(0.12, callback)
			end
		end)
		return connection
	end

	function utility.setRadius(radius)
		utility.radiusMult = environment.math.clamp(radius, 0, 2)
		services.refresh.run("radius", utility.radiusOne, function()
			for object in utility.cornerReg do
				if object.Parent then
					utility.radiusOne(object)
				end
			end
		end)
	end

	function utility.stroke(parent, color, thickness, transparency, mode)
		return utility.new("UIStroke", {
			Color = color or environment.Color3.new(1, 1, 1), Thickness = thickness or 1,
			Transparency = transparency or 0, ApplyStrokeMode = mode or environment.Enum.ApplyStrokeMode.Border,
			Parent = parent,
		})
	end

	function utility.pad(parent, top, right, bottom, left)
		return utility.new("UIPadding", {
			PaddingTop = environment.UDim.new(0, top or 0),
			PaddingRight = environment.UDim.new(0, right or top or 0),
			PaddingBottom = environment.UDim.new(0, bottom or top or 0),
			PaddingLeft = environment.UDim.new(0, left or right or top or 0), Parent = parent,
		})
	end

	function utility.list(parent, padding, direction, horizontal, vertical)
		return utility.new("UIListLayout", {
			Padding = environment.UDim.new(0, padding or 0),
			FillDirection = direction or environment.Enum.FillDirection.Vertical,
			HorizontalAlignment = horizontal or environment.Enum.HorizontalAlignment.Left,
			VerticalAlignment = vertical or environment.Enum.VerticalAlignment.Top,
			SortOrder = environment.Enum.SortOrder.LayoutOrder, Parent = parent,
		})
	end

	function utility.shadow(parent, transparency, blur, offset, spread)
		local ok, shadow = environment.pcall(function()
			return utility.new("UIShadow", {
				Color = environment.Color3.new(0, 0, 0), Transparency = transparency or 0.5,
				BlurRadius = environment.UDim.new(0, blur or 12), Offset = environment.UDim2.fromOffset(0, offset or 2),
				Spread = environment.UDim2.fromOffset(spread or 0, spread or 0), Parent = parent,
			})
		end)

		return ok and shadow or nil
	end

	function utility.clamp(value, minimum, maximum)
		if value < minimum then
			return minimum
		end

		if value > maximum then
			return maximum
		end

		return value
	end

	function utility.round(value, decimals)
		local multiplier = 10 ^ (decimals or 0)
		return environment.math.floor(value * multiplier + 0.5) / multiplier
	end

	function utility.fmt(value, decimals)
		decimals = decimals or 0

		if decimals <= 0 then
			return environment.tostring(environment.math.floor(value + 0.5))
		end

		return environment.string.format("%." .. decimals .. "f", value)
	end

	function utility.textWidth(text, font, size)
		local ok, bounds = environment.pcall(function()
			local params = environment.Instance.new("GetTextBoundsParams")
			params.Text = environment.tostring(text)
			params.Font = font
			params.Size = size
			params.Width = 10000
			return services.textService:GetTextBoundsAsync(params)
		end)

		if ok and bounds then
			return bounds.X
		end

		return #environment.tostring(text) * size * 0.5
	end

	function utility.hostGui()
		local gui

		environment.pcall(function()
			if environment.gethui then
				gui = environment.gethui()
			end
		end)

		if environment.typeof(gui) ~= "Instance" then
			environment.pcall(function()
				gui = environment.game:GetService("CoreGui")
			end)
			local ok = environment.pcall(function()
				local folder = environment.Instance.new("Folder")
				folder.Parent = gui
				folder:Destroy()
			end)

			if not ok then
				gui = nil
			end
		end

		if environment.typeof(gui) ~= "Instance" and services.player then
			local ok2, playerGui = environment.pcall(function() return services.player:WaitForChild("PlayerGui") end)
			if ok2 then gui = playerGui end
		end

		return gui
	end

	function utility.protect(gui)
		environment.pcall(function()
			if environment.syn and environment.syn.protect_gui then
				environment.syn.protect_gui(gui)
			end
		end)
		environment.pcall(function()
			if environment.protectgui then
				environment.protectgui(gui)
			end
		end)
	end

	function utility.lighten(color, amount)
		local hue, saturation, value = color:ToHSV()
		return environment.Color3.fromHSV(hue, environment.math.max(0, saturation - amount * 0.35),
			environment.math.min(1, value + amount))
	end

	function utility.darken(color, amount)
		local hue, saturation, value = color:ToHSV()
		return environment.Color3.fromHSV(hue, saturation, environment.math.max(0, value - amount))
	end

	function utility.mouse()
		return services.inputService:GetMouseLocation() - environment.game:GetService("GuiService"):GetGuiInset()
	end

	function utility.isClick(input)
		return input.UserInputType == environment.Enum.UserInputType.MouseButton1
			or input.UserInputType == environment.Enum.UserInputType.Touch
	end

	function utility.isMove(input)
		return input.UserInputType == environment.Enum.UserInputType.MouseMovement
			or input.UserInputType == environment.Enum.UserInputType.Touch
	end

	function utility.sameMove(input, started)
		if started and started.UserInputType == environment.Enum.UserInputType.Touch then
			return input == started
		end

		if started then
			return input.UserInputType == environment.Enum.UserInputType.MouseMovement
		end

		return utility.isMove(input)
	end

	function utility.sameEnd(input, started)
		if started and started.UserInputType == environment.Enum.UserInputType.Touch then
			return input == started
		end

		return utility.isClick(input)
	end

	function utility.at(input)
		if input and input.UserInputType == environment.Enum.UserInputType.Touch then
			return environment.Vector2.new(input.Position.X, input.Position.Y)
		end

		return utility.mouse()
	end

	return utility
end

function ZecUtility._sweepEntry(environment, object, registry, parents, detached)
	local ok, attached = environment.pcall(ZecUtility._isAttached, object, parents)

	if ok and attached then
		detached[object] = nil
		return
	end

	if detached[object] then
		registry[object] = nil
		detached[object] = nil
		return
	end

	detached[object] = true
end

function ZecUtility._isAttached(object, parents)
	local parent = object.Parent

	if parent == nil then
		return false
	end

	local attached = parents[parent]

	if attached == nil then
		attached = object:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
		parents[parent] = attached
	end

	return attached
end

local ZecMotion = {}

function ZecMotion.create(environment, tweenService, utility)
	local easing = environment.Enum.EasingStyle
	local direction = environment.Enum.EasingDirection
	local tweenInfo = environment.TweenInfo.new
	local motion = {
		enabled = true,
		Presets = {
			Quick = tweenInfo(0.15, easing.Quint, direction.Out),
			Base = tweenInfo(0.25, easing.Quint, direction.Out),
			Slow = tweenInfo(0.4, easing.Quint, direction.Out),
			Pop = tweenInfo(0.35, easing.Back, direction.Out),
			PopSmall = tweenInfo(0.22, easing.Back, direction.Out),
			Exit = tweenInfo(0.18, easing.Quint, direction.In),
			Linear = tweenInfo(0.2, easing.Linear),
			Spin = tweenInfo(1.2, easing.Quint, direction.InOut, -1),
		},
	}

	function motion.tween(object, preset, properties)
		if environment.typeof(object) ~= "Instance" then
			return nil
		end

		if environment.type(preset) == "string" then
			preset = motion.Presets[preset] or motion.Presets.Base
		end

		if motion.enabled then
			local ok, tween = environment.pcall(tweenService.Create, tweenService, object, preset, properties)

			if ok and tween then
				tween:Play()
				return tween
			end
		end

		for property, value in environment.pairs(properties) do
			environment.pcall(function()
				object[property] = value
			end)
		end

		return nil
	end

	function motion.ripple(object, color, usePointer)
		if not motion.enabled or environment.typeof(object) ~= "Instance" then
			return
		end

		local position = object.AbsolutePosition
		local size = object.AbsoluteSize
		local origin = size / 2

		if usePointer then
			local mouse = utility.mouse()
			origin = environment.Vector2.new(
				utility.clamp(mouse.X - position.X, 0, size.X),
				utility.clamp(mouse.Y - position.Y, 0, size.Y)
			)
		end

		local diameter = environment.math.max(size.X, size.Y) * 1.6
		local ripple = utility.new("Frame", {
			Name = "Ripple", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromOffset(origin.X, origin.Y), Size = environment.UDim2.fromOffset(4, 4),
			BackgroundColor3 = color or environment.Color3.new(1, 1, 1),
			BackgroundTransparency = 0.8, ZIndex = object.ZIndex + 5, Parent = object,
		})

		utility.corner(ripple, environment.UDim.new(1, 0))
		motion.tween(ripple, tweenInfo(0.45, easing.Quad, direction.Out), {
			Size = environment.UDim2.fromOffset(diameter, diameter), BackgroundTransparency = 1,
		})
		environment.task.delay(0.5, function()
			ripple:Destroy()
		end)
	end

	return motion
end

local ZecRefresh = {}

function ZecRefresh.create(environment, windows)
	local refresh = {gen = 0, names = {}, full = {}, busy = 0, budget = 0.003}

	function refresh.run(name, apply, fallback)
		refresh.gen += 1
		refresh.names[name] = (refresh.names[name] or 0) + 1
		local generation = refresh.names[name]
		local roots = {}

		for _, window in environment.ipairs(windows or {}) do
			if not window.Destroyed and window.Gui and window.Gui.Parent then
				table.insert(roots, window.Gui)
			end
		end

		if #roots == 0 then
			if fallback then
				fallback()
			end

			return
		end

		refresh.busy += 1
		environment.task.spawn(function()
			local started = environment.os.clock()

			for _, root in environment.ipairs(roots) do
				local objects = root:GetDescendants()

				for index = 1, #objects do
					if refresh.names[name] ~= generation then
						refresh.busy -= 1
						return
					end

					apply(objects[index])

					if index % 40 == 0 and environment.os.clock() - started > refresh.budget then
						environment.task.wait()
						started = environment.os.clock()
					end
				end
			end

			refresh.busy -= 1
		end)
	end

	function refresh.sync(root)
		if not root then
			return
		end

		local objects = root:GetDescendants()
		objects[#objects + 1] = root

		for _, apply in environment.ipairs(refresh.full) do
			for _, object in environment.ipairs(objects) do
				apply(object)
			end
		end
	end

	return refresh
end

local ZecTheme = {}

local ZEC_BASES = {
	{"Light", {Background = "e8eaef", Sidebar = "f5f6f9", Surface = "ffffff", Surface2 = "eef0f4",
		Elevated = "ffffff", Line = "d8dce6", Text = "171a21", Muted = "5c6373", Faint = "9aa1b0"}},
	{"Midnight", {Background = "0c0d10", Sidebar = "0f1014", Surface = "14161b", Surface2 = "1b1e25",
		Elevated = "22252d", Line = "1f2229", Text = "eceef3", Muted = "8a8f9e", Faint = "575c69"}},
	{"Graphite", {Background = "111214", Sidebar = "141517", Surface = "1a1b1e", Surface2 = "232427",
		Elevated = "2b2d31", Line = "2a2c30", Text = "f0f1f3", Muted = "9a9da4", Faint = "62656c"}},
	{"Amoled", {Background = "000000", Sidebar = "040405", Surface = "0b0c0e", Surface2 = "111216",
		Elevated = "181a1f", Line = "16181c", Text = "f2f3f6", Muted = "8f94a1", Faint = "545965"}},
	{"Deep Sea", {Background = "090d13", Sidebar = "0b1119", Surface = "101823", Surface2 = "162131",
		Elevated = "1d2b3e", Line = "1a2433", Text = "e8eef8", Muted = "8794ab", Faint = "55627a"}},
	{"Plum", {Background = "0e0b12", Sidebar = "110d16", Surface = "17121d", Surface2 = "1f1927",
		Elevated = "271f32", Line = "221b2b", Text = "efe9f6", Muted = "9a8fa8", Faint = "625870"}},
	{"Forest", {Background = "0b0f0d", Sidebar = "0d1210", Surface = "121815", Surface2 = "19211d",
		Elevated = "202a25", Line = "1c241f", Text = "e9f0ec", Muted = "8a9a92", Faint = "56645d"}},
	{"Halloween", {Background = "0d0b0a", Sidebar = "100e0c", Surface = "161311", Surface2 = "1e1a17",
		Elevated = "27221e", Line = "241f1b", Text = "f5eee6", Muted = "a39a90", Faint = "675e55"}},
}

function ZecTheme.create(environment, utility, refresh)
	local fromHex = environment.Color3.fromHex
	local bases = {}

	for _, base in ZEC_BASES do
		table.insert(bases, {base[1], table.clone(base[2])})
	end

	local theme = {
		registry = utility.newReg(), listeners = {}, Bases = bases, base = "Light",
		Presets = {
			Crimson = fromHex("d64458"), Ember = fromHex("ff7a3d"), Gold = fromHex("f5b94a"),
			Mint = fromHex("3ddc97"), Ocean = fromHex("3d9bff"), Violet = fromHex("8b6cff"),
			Rose = fromHex("ff5fa2"), Ice = fromHex("7fe0ff"),
		},
	}

	theme.tokens = {
		Background = fromHex("e8eaef"), Sidebar = fromHex("f5f6f9"), Surface = fromHex("ffffff"),
		Surface2 = fromHex("eef0f4"), Elevated = fromHex("ffffff"), Line = fromHex("d8dce6"),
		Text = fromHex("171a21"), Muted = fromHex("5c6373"), Faint = fromHex("9aa1b0"),
		Accent = theme.Presets.Crimson, OnAccent = fromHex("ffffff"), Success = fromHex("3ddc97"),
		Warning = fromHex("f5b94a"), Danger = fromHex("f0506e"), Glass = fromHex("ffffff"),
	}

	function theme.resolve(role)
		if environment.typeof(role) == "Color3" then
			return role
		end

		if environment.type(role) == "function" then
			return role(theme.tokens)
		end

		return theme.tokens[role] or theme.tokens.Text
	end

	function theme.bind(object, property, role)
		if environment.typeof(object) ~= "Instance" then
			return object
		end

		local properties = theme.registry[object]

		if not properties then
			properties = {}
			theme.registry[object] = properties
		end

		properties[property] = role
		environment.pcall(function()
			object[property] = theme.resolve(role)
		end)
		return object
	end

	function theme.applyOne(object, filter)
		local properties = theme.registry[object]

		if not properties then
			return
		end

		for property, role in environment.pairs(properties) do
			if not filter or filter(role) then
				local ok, value = environment.pcall(theme.resolve, role)

				if ok and value ~= nil then
					environment.pcall(function()
						object[property] = value
					end)
				end
			end
		end
	end

	local function apply(filter, name)
		refresh.run("theme:" .. environment.tostring(name or "all"), function(object)
			theme.applyOne(object, filter)
		end, function()
			for object in environment.pairs(theme.registry) do
				if object.Parent then
					theme.applyOne(object, filter)
				end
			end
		end)
	end

	function theme.set(role, color)
		if environment.typeof(color) ~= "Color3" then
			return
		end

		theme.tokens[role] = color
		apply(function(value) return value == role or environment.type(value) == "function" end, "one:" .. environment.tostring(role))

		for _, listener in environment.ipairs(theme.listeners) do
			environment.pcall(listener, role, color)
		end
	end

	function theme.setMany(colors)
		for role, color in environment.pairs(colors) do
			if environment.typeof(color) == "Color3" then
				theme.tokens[role] = color
			end
		end

		local names = {}

		for role in environment.pairs(colors) do
			table.insert(names, environment.tostring(role))
		end

		table.sort(names)
		apply(function(role)
			return environment.type(role) == "function" or environment.type(role) == "string" and colors[role] ~= nil
		end, "many:" .. table.concat(names, ","))

		for _, listener in environment.ipairs(theme.listeners) do
			for role, color in environment.pairs(colors) do
				environment.pcall(listener, role, color)
			end
		end
	end

	function theme.setBase(name)
		for _, base in environment.ipairs(theme.Bases) do
			if base[1] == name then
				local colors = {}

				for role, value in environment.pairs(base[2]) do
					colors[role] = fromHex(value)
				end

				theme.setMany(colors)
				theme.base = name
				return true
			end
		end

		return false
	end

	function theme.panelFrom(color)
		local hue, saturation, value = color:ToHSV()
		saturation = environment.math.min(saturation, 0.9)
		value = environment.math.clamp(value, 0.025, 0.3)

		local function panel(offset, multiplier)
			return environment.Color3.fromHSV(hue, environment.math.clamp(saturation * (multiplier or 1), 0, 1),
				environment.math.clamp(value + offset, 0, 1))
		end

		return {
			Background = panel(0), Sidebar = panel(0.014), Surface = panel(0.042), Surface2 = panel(0.08, 0.92),
			Elevated = panel(0.112, 0.86), Line = panel(0.096, 0.9),
			Text = environment.Color3.fromHSV(hue, saturation * 0.07, 0.95),
			Muted = environment.Color3.fromHSV(hue, saturation * 0.16, 0.62),
			Faint = environment.Color3.fromHSV(hue, saturation * 0.18, 0.41),
		}
	end

	function theme.onChange(listener)
		table.insert(theme.listeners, listener)
	end

	function theme.accentSoft(amount)
		return function(tokens) return tokens.Surface2:Lerp(tokens.Accent, amount) end
	end

	return theme
end


local ZecFont = {}

function ZecFont.create(environment, utility, refresh)
	local cache = {}
	local font = {
		name = "Builder Sans", id = "BuilderSans",
		Families = {
			{"Builder Sans", "BuilderSans"}, {"Montserrat", "Montserrat"}, {"Nunito", "Nunito"},
			{"Roboto", "Roboto"}, {"Ubuntu", "Ubuntu"}, {"Titillium Web", "TitilliumWeb"},
			{"Josefin Sans", "JosefinSans"}, {"Jura", "Jura"}, {"Source Sans", "SourceSansPro"},
			{"Oswald", "Oswald"}, {"Roboto Mono", "RobotoMono"}, {"Michroma", "Michroma"},
		},
	}

	function font.get(weight, style)
		weight = weight or environment.Enum.FontWeight.Medium
		style = style or environment.Enum.FontStyle.Normal
		local key = font.id .. "|" .. weight.Name .. "|" .. style.Name

		if not cache[key] then
			local path = "rbxasset://fonts/families/" .. font.id .. ".json"
			local ok, value = environment.pcall(environment.Font.new, path, weight, style)
			cache[key] = ok and value or environment.Font.fromEnum(environment.Enum.Font.GothamMedium)
		end

		return cache[key]
	end

	function font.Regular() return font.get(environment.Enum.FontWeight.Regular) end
	function font.Medium() return font.get(environment.Enum.FontWeight.Medium) end
	function font.Semi() return font.get(environment.Enum.FontWeight.SemiBold) end
	function font.Bold() return font.get(environment.Enum.FontWeight.Bold) end
	function font.Heavy() return font.get(environment.Enum.FontWeight.ExtraBold) end

	function font.fontOne(object)
		local settings = utility.textReg[object]

		if settings then
			environment.pcall(function()
				object.FontFace = font.get(settings.weight, settings.style)
			end)
		end
	end

	function font.sizeOne(object)
		local settings = utility.textReg[object]

		if settings then
			environment.pcall(function()
				object.TextSize = environment.math.max(8, environment.math.floor(settings.size * utility.textScale + 0.5))
			end)
		end
	end

	function font.setFamily(name)
		for _, family in environment.ipairs(font.Families) do
			if family[1] == name or family[2] == name then
				font.name = family[1]
				font.id = family[2]
				refresh.run("font", font.fontOne, function()
					for object in environment.pairs(utility.textReg) do
						if object.Parent then
							font.fontOne(object)
						end
					end
				end)
				return true
			end
		end

		return false
	end

	function font.setScale(scale)
		utility.textScale = environment.math.clamp(scale, 0.8, 1.3)
		refresh.run("textsize", font.sizeOne, function()
			for object in environment.pairs(utility.textReg) do
				if object.Parent then
					font.sizeOne(object)
				end
			end
		end)
	end

	return font
end

local ZecIcons = {}

do -- Keep module-private locals out of the main chunk's register budget.

local ICON_NAMES = [=[align-vertical-distribute-center,chevron-down,list-restart,table-cells-split,gavel,dna-off,refresh-ccw-dot,venus,bean,circle-question-mark,folder-code,bolt,heater,feather,align-horizontal-distribute-center,grip-vertical,pill-bottle,person-standing,badge-swiss-franc,between-horizontal-end,file-braces-corner,rotate-cw,house-plus,bus-front,shield-ellipsis,between-vertical-end,globe-lock,tags,concierge-bell,bookmark-minus,plant-pot,file-down,picture-in-picture,messages-square,scissors,file-check-corner,phone-call,anchor,hand-helping,text-wrap,birdhouse,wifi-off,cloud-alert,message-square,cloud-download,folder-plus,cctv-off,notebook-dot,mirror-round,user-round,pointer,between-horizontal-start,chevrons-up-down,brush,message-circle-more,parentheses,book-up-2,flame,chevrons-up,square-dashed,square-mouse-pointer,superscript,signal,wifi-cog,hexagon,navigation-2-off,eye-off,arrows-up-from-line,file-code-corner,square-centerline-dashed-horizontal,panels-right-bottom,scaling,hash,arrow-left-from-line,ship,ticket-percent,calendar-clock,x,non-binary,voicemail,presentation,tree-palm,badge,captions-off,align-vertical-justify-center,download,mouse-right,lens-convex,shrimp-off,focus,diamond-percent,arrow-big-up,volume-x,mouse-pointer-click,face-slightly-smiling-plus,hard-drive,grid-2x2-x,package-minus,cloud,pipette,corner-left-down,badge-cent,cloud-lightning,user-round-pen,arrow-left-to-line,book-open-text,monitor-cloud,parking-meter,cat,heart-handshake,dam,trees,ham,circle-pause,chess-king,bean-off,clef-alto,separator-horizontal,ambulance,globe-code,citrus,phone-missed,calendar-off,chart-column,battery-medium,square-minus,star-check,decimals-arrow-left,folder-output,menu,bangladeshi-taka,image-down,terminal,building-complex-plus,circle-dot-dashed,medal,cake-slice,git-graph,armchair,tickets,qr-code,copy,goal,book-bookmark,trending-down,creative-commons,layers-arrow-down,ev-charger,user-star,road,nfc,align-center-horizontal,car,notebook-tabs,ear,videotape,sun-moon,chart-scatter,podium,toolbox,calendar,calendar-cog,gallery-horizontal,clipboard-x,list-sort-ascending,book-open,circle-pile,rectangle-ellipsis,badge-plus,badge-info,file-headphone,bow-arrow,clipboard-pen-line,user-round-key,folder-search,utensils-crossed,arrow-up,arrow-up-from-dot,align-vertical-justify-start,layers-minus,pause,shrub,flag,biceps-flexed,align-horizontal-distribute-end,donut,calendar-plus-2,move-vertical,file-pen-line,badge-russian-ruble,radius,pilcrow,corner-left-up,georgian-lari,cable,book-user,square-arrow-down,circle-plus,view,cctv,circle-arrow-left,square-off,octagon-alert,panel-bottom-dashed,book-a,align-end-vertical,thumbs-up,globe,rabbit,layers-plus,door-stairwell,banknote-arrow-down,message-square-off,dice-4,message-circle-x,folder-x,message-circle-warning,map,move,arrow-up-left,award,arrow-down-wide-narrow,unfold-horizontal,lens-concave,zoom-out,motorbike,music-4,zoom-in,shield-x,file-volume,disc-3,file-signal,columns-4,archive-x,zodiac-virgo,square-dashed-kanban,mouse-pointer-2,clock-arrow-up,clock-fading,pencil-sparkles,library-big,vegan,star-plus,file-check,clef-bass,message-circle-plus,user-key,credit-card-plus,zodiac-pisces,fast-forward,user-pen,chess-knight,wifi-pen,files,send-to-back,alarm-clock,microscope,zodiac-libra,zodiac-leo,zodiac-gemini,shopping-basket,send,smartphone,square-dashed-bottom,zodiac-aries,zodiac-aquarius,land-plot,wind-arrow-down,germ-off,brush-cleaning,skip-back,x-line-top,book-audio,octagon-minus,file-scan,cupcake,midi-port,message-square-dashed,shield-check,worm,chevrons-left,workflow,umbrella,skip-forward,clipboard-copy,map-pin-off,arrow-up-from-line,circle-chevron-up,wine-off,wine,circle-small,align-vertical-space-between,lamp-desk,circle-arrow-up,zap,beaker,timeline,panel-left-right-dashed,wifi-sync,paintbrush,sliders-vertical,broccoli,wifi-high,wifi,chevron-up,triangles-centerline-dashed-horizontal,whistle,pen-tool,database-check,wheat-off,form,pencil-ruler,dna,arrow-big-down-dash,chart-area,bug-off,wheat,weight-tilde,card-sim,weight,server-crash,map-pin-search,flask-round,eye-dashed,webcam-off,ellipse,spell-check,webcam,waypoints,popcorn,blocks,waves-vertical,layer-arrow-up,microchip,waves-ladder,badge-minus,cloud-sun,circle,shield-alert,waves-horizontal,phone-incoming,map-minus,waves-arrow-down,watch,separator-vertical,washing-machine,heart-minus,scan-square,ampersands,wand-sparkles,user-search,magnet,fence,wallpaper,square-user-round,wallet-minimal,wallet-cards,sunrise,strikethrough,calendar-days,folder-bookmark,wallet,banknote-arrow-up,layout-arrow-right,vote,dollar-sign,message-square-quote,volume-off,ruler-dimension-line,volume-1,list-minus,cloud-hail,volume,eye-closed,app-window-mac,volleyball,ellipsis,copy-check,clock-arrow-right,satellite,bookmark-plus,virus,folder-key,coffee,circle-power,ligature,hourglass,tickets-plane,folder-git,video,bomb,layers-2,battery-full,sparkle,line-dot-bottom-vertical,chart-gantt,folder-tree,command,badge-dollar-sign,align-start-vertical,briefcase-conveyor-belt,message-circle-question-mark,vibrate,bluetooth-off,venus-and-mars,square-square,cannabis,equal-approximately-not,book,grip-horizontal,circle-minus,audio-waveform,moon-star,arrow-down-narrow-wide,ghost,database-backup,wand,receipt-turkish-lira,vector-polygon,calendar-minus-2,copy-minus,vault,folder-input,book-image,badge-x,mouse-left,tag-plus,shirt,van,server-off,move-up,message-circle-dashed,utensils,plug-2,users-round,chess-rook,brackets,calendar-heart,list-ordered,users,star-x,mic-off,user-x,arrow-big-left,square-split-horizontal,triangle-alert,user-round-x,clover,sun-snow,sofa,user-round-search,handbag,funnel-x,map-pin,clock-2,calendar-fold,fish-off,baby,database-x,fold-vertical,user-round-group,hop,face-angry,user-round-cog,cigarette,calendar-chevrons-right,user-round-check,user-round-arrow-left,diamond-plus,refrigerator,file-chart-column,triangle-dashed,git-pull-request-closed,badge-check,user-minus,user-lock,layers-arrow-up,plug-zap,heading-4,chess-queen,graduation-cap,grid-3x2,zodiac-sagittarius,square-dashed-x-corner,square-dashed-bottom-code,clock-7,ethernet-port,scan-text,user-group,shower-head,equal-not,user-cog,move-down,clock-arrow-down,ticket-slash,ruler,settings-2,user,circle-user-round,usb-c-port,layers,list-filter,map-pin-check,egg-off,upload,cog,dog,unplug,swords,spotlight,panel-right-dashed,signal-zero,paper-bag,truck-electric,unlink,check-line,university,bubbles,bot,chart-bar-increasing,ungroup,playing-card,air-vent,unfold-vertical,dot,ice-cream-cone,mouth,file-symlink,clipboard-paste,chevron-last,book-heart,undo-2,circle-parking,globe-check,cloud-check,panel-left,circle-chevron-right,undo,underline,squares-unite,arrow-down-up,git-fork,forward,brain-circuit,between-vertical-start,database,panel-right,umbrella-off,type-outline,flower,log-out,git-branch-plus,clipboard-minus,file-text,trending-up,fire-extinguisher,fan,table-rows-split,milk-off,tv-minimal,cloud-upload,banknote,turntable,message-circle-dashed-check,drumstick,turkish-lira,calendar-search,tube-lotion,line-dot-top-vertical,bell-ring,circle-chevron-left,truck,arrow-down,arrow-up-down,folder-dot,trophy,case-lower,whole-word,monitor,disc-2,trending-up-down,folder-cog,user-shield,triangle,tv-minimal-play,circle-stop,align-vertical-space-around,switch-camera,tree-deciduous,square-chart-gantt,arrow-big-down,circle-parking-off,calendar-x-2,user-plus,move-diagonal-2,bandage,gallery-horizontal-end,panel-top-dashed,transgender,chess-bishop,tram-front,train-front-tunnel,train-front,refresh-cw-off,audio-lines,traffic-cone,tractor,toothbrush,tower-control,rocket,fish,ear-off,touchpad-off,save-check,touchpad,torus,printer,megaphone-off,tornado,arrow-big-right,section,file-clock,toothbrush-sparkles,toy-brick,square-chevron-down,dice-1,drill,app-window,robot-vacuum,hand-metal,tool-case,spell-check-2,toilet,squirrel,list-plus,toggle-left,rotate-ccw-key,timer-reset,chart-pie,paw-print,timer,copy-slash,wind,ticket-x,layout-panel-left,moon,circle-percent,ticket-minus,circle-arrow-out-down-right,square-x,italic,chart-column-increasing,layout-freeform,step-forward,message-square-diff,a-arrow-down,broom-sparkles,sticker,tic-tac-toe,move-left,thermometer-sun,thermometer-snowflake,thermometer,theater,import,badge-turkish-lira,square-terminal,file-music,logs,beef,faucet,file-user,text-quote,square-radical,lightbulb,image-upscale,book-type,text-cursor-input,signpost-big,text-cursor,cloudy,helicopter,square-percent,text-align-justify,navigation-off,arrow-left,car-taxi-front,text-align-end,mouth-off,chevrons-right-left,text-align-center,test-tubes,test-tube-diagonal,brick-wall-fire,square-stack,tent,square-dimensions,face-slightly-smiling,align-end-horizontal,layer-arrow-down,equal,megaphone,calendar-x,telescope,ice-cream-bowl,egg,tangent,save-off,ship-cargo,circle-pound-sterling,video-off,japanese-yen,tally-3,tag,tally-1,library,file-terminal,circle-chevron-down,accessibility,route,square-library,amphora,hourglass-cog,tally-2,tablets,tablet-smartphone,building-complex,remove-formatting,sheet,circle-check-big,table-properties,table-of-contents,map-pinned,corner-down-left,circuit-board,table-columns-split,table-cells-merge,table-2,table,folder-open-dot,book-dashed,syringe,lasso,bluetooth,tree-pine,receipt-indian-rupee,swiss-franc,shield-plus,sunset,sun-medium,sun-dim,can-soda,flask-conical,power,funnel,square-star,folder-sync,monitor-pc,zodiac-ophiuchus,subscript,stretch-vertical,arrow-up-narrow-wide,fishing-hook,stretch-horizontal,maximize-2,stone,frame,calendar-arrow-down,clock-12,star-minus,heart,sticky-note-x,images,lollipop,book-text,chart-no-axes-column-increasing,lamp-floor,file-plus-corner,image,equal-approximately,badge-euro,bike,angle,gap-vertical,sticky-note-check,sticky-note,stethoscope,step-back,star-off,option,banknote-check,scroll-text,server-plus,repeat,star,stamp,toggle-right,file-x,ferris-wheel,camera-off,squircle,search-slash,repeat-off,squares-exclude,square-user,group,square-text,battery,mic-audio-lines,tent-tree,square-split-vertical,rectangle-horizontal,spade,square-slash,screen-share-off,bitcoin,square-scissors,battery-plus,database-search,square-round-corner,file-diff,joystick,square-plus,square-play,spline-pointer,square-pilcrow,axis-3d,square-pi,message-square-share,binoculars,square-pause,calendar-range,square-parking,rose,euro,mail-minus,square-m,square-kanban,square-function,pyramid,clipboard-pen,bottle-wine,alarm-clock-off,square-equal,list,square-dot,square-arrow-right,dome,badge-pound-sterling,bookmark-check,square-divide,wrench-off,shopping-bag,a-arrow-up,clock-check,shrink,chevrons-down,vibrate-off,face-grinning,zodiac-cancer,square-code,file-code,square-chevron-up,carton-off,credit-card-reader,paintbrush-vertical,cassette-tape,battery-low,square-chevron-left,receipt-japanese-yen,signpost,snail,calendar-arrow-up,landmark,fish-symbol,trash-off,loader,bold,dice-2,file-type,clipboard-clock,beer,lectern,square-centerline-dashed-vertical,square-bottom-dashed-scissors,square-bookmark,binary,move-diagonal,square-asterisk,door-closed,square-arrow-up-right,layout-template,rows-4,piano,square-arrow-right-exit,bookmark-off,hand-heart,square-arrow-right-enter,scan-qr-code,message-square-check,square-arrow-out-up-right,square-arrow-out-up-left,monitor-play,brain,square-arrow-out-down-left,server-cog,square-arrow-down-right,key,clock-11,gap-horizontal,ticket-plus,arrow-up-0-1,bell-electric,square,heading,book-open-check,panel-top-close,lasso-select,sprout,spray-can,sport-shoe,shield-off,bus,search-alert,audio-lines-x,chart-no-axes-gantt,file-spreadsheet,percent,clipboard-list,speech,contact-round,speaker,keyboard-off,sparkles,file-badge,battery-warning,mail-question-mark,arrow-down-from-line,briefcase,biohazard,rectangle-circle,braces,scale-3d,panel-top-bottom-dashed,mail-x,square-dashed-mouse-pointer,square-sparkles,lock-open,file-play,pizza,list-indent-decrease,arrow-up-wide-narrow,soup,clock-5,solar-panel,rotate-ccw,align-horizontal-justify-center,soap-dispenser-droplet,antenna,memory-stick,scan-eye,snowflake,square-check,heart-plus,smartphone-nfc,map-pin-minus-inside,git-merge,gallery-vertical-end,square-dashed-plus,hand-coins,zodiac-capricorn,wifi-low,sliders-horizontal,clock,file-pen,git-compare-arrows,cloud-sun-rain,align-horizontal-justify-start,power-off,mail-badge,skull,calendar-plus,siren,arrow-down-z-a,bath,signature,unlink-2,signal-medium,shopping-cart-minus,folder-check,signal-low,book-key,ribbon,microwave,calculator,gallery-vertical,sigma,shuffle,square-dashed-text,map-pin-pen,move-up-left,shrimp,folder-heart,hard-drive-upload,monitor-speaker,shopping-cart-plus,arrow-up-a-z,package,square-dashed-top-solid,ship-wheel,shield-user,shield-question-mark,swatch-book,receipt-cent,spool,folder-archive,folder-symlink,can,ban,message-square-x,paint-roller,git-pull-request-draft,archive,shield-lock,shield-keyhole,shield-half,circle-slash-2,shield-cog-corner,cake,cloud-rain,chart-bar,shield-cog,wrench,shield-ban,shield,shelving-unit,flag-triangle-right,shell,gamepad-directional,bell,share,shapes,music-3,chart-bar-big,user-check,proportions,settings,plane,webhook-off,carrot,square-arrow-left,file-cog,circle-dashed,server,send-horizontal,search-x,germ,squares-subtract,search-code,dices,split,list-sort-descending,search,forklift,scroll,alarm-clock-minus,heart-x,eraser,square-sigma,screen-share,bluetooth-connected,rotate-ccw-square,chart-no-axes-column,cannabis-off,folder-kanban,lighthouse,mars-stroke,roller-coaster,school,scan-search,file-box,pickaxe,paint-bucket,glass-water,mic,glasses,piggy-bank,scan-face,cuboid,cloud-off,check-check,activity,axe,plane-takeoff,scan-box,cloud-rain-wind,scan-barcode,scan,copy-x,file-axis-3d,radical,chart-column-decreasing,play-off,bug-play,align-vertical-distribute-start,save-plus,waves-arrow-up,tally-5,headset,save,saudi-riyal,circle-divide,satellite-dish,sandwich,salad,life-buoy,sailboat,external-link,volume-2,battery-charging,russian-ruble,square-arrow-up-left,brick-wall-shield,footprints,rows-3,building,rows-2,router,route-off,tag-x,book-alert,link-2,astroid,bell-minus,image-up,closed-caption,drum,arrow-up-z-a,sun,rotate-cw-fading-clock,rotate-cw-clock,file-key,rotate-ccw-clock,rotate-3d,scissors-line-dashed,house-wifi,robot-arm,rewind,ticket-check,combine,reply,replace-all,mountain,mars,picture-in-picture-2,radio-off,flower-2,replace,squares-intersect,repeat-2,repeat-1,keyboard-music,star-half,playing-cards-fan,code-xml,pencil-line,mails,brain-cog,tablet,regex,pi,trash,book-down,hdmi-port,trailer,case-upper,circle-fading-arrow-up,refresh-cw,croissant,phone,computer,barcode,pin,redo,bed,circle-arrow-right,divide,grape,rectangle-vertical,party-popper,file-chart-pie,rectangle-goggles,file-x-corner,dice-6,receipt-swiss-franc,blender,receipt-russian-ruble,zap-off,square-check-big,receipt-euro,receipt,ratio,laptop-minimal,rat,rainbow,map-pin-minus,omega,chart-spline,message-square-more,radio-receiver,chart-candlestick,radio,arrow-down-a-z,radiation,radar,move-horizontal,file-sliders,quote,square-exclamation-point,cup-soda,puzzle,projector,sword,printer-check,map-pin-x,earth,slice,dice-3,milk,mouse-pointer-ban,crown,circle-slash,circle-star,rotate-cw-square,atom,package-x,bed-double,pound-sterling,circle-dot,file-exclamation-point,hand-fist,message-circle-code,folder-git-2,message-square-code,popsicle,towel-rack,layout-grid,arrow-big-left-dash,plus,dumbbell,plug,playing-cards,houses,scale,play,flashlight,panel-top-open,plane-landing,pin-off,notebook,redo-2,pill,square-menu,pilcrow-left,monitor-smartphone,laptop,scan-line,clock-4,square-arrow-up,book-minus,file-question-mark,chevrons-left-right,phone-off,save-pen,arrow-down-to-line,phone-forwarded,refresh-ccw,venetian-mask,calendar-check-2,phi,spline,banknote-x,git-pull-request-create-arrow,pentagon,circle-check,pencil-off,caravan,pen-off,pen-line,hand-platter,pc-case,timer-off,arrow-big-right-dash,bed-single,parasol,paperclip,backpack,calendar-minus,panels-left-bottom,panel-top,panel-right-open,mic-signal,arrow-down-right,panel-right-close,letters,wifi-zero,panel-left-open,panel-left-dashed,map-pin-plus,hard-drive-download,image-off,panel-bottom-close,panel-bottom,panda,engine,square-chevron-right,mail-search,package-search,bone-fracture,package-plus,package-open,crop,package-2,lambda,ampersand,ad,shopping-cart,align-vertical-justify-end,origami,alarm-smoke,orbit,file-input,clock-8,hand-grab,cloud-cog,blend,hd,radio-tower,list-tree,droplet,line-squiggle,eye,octagon-pause,square-dashed-x,banana,gpu,message-square-heart,nut-off,circle-equal,face-slightly-frowning,nut,notepad-text-dashed,notepad-text,text-initial,arrow-up-right,maximize,leafy-green,message-square-dot,file-chart-line,columns-3-cog,newspaper,network,minimize-2,nepali-rupee,navigation-2,cone,navigation,file-image,music-2,palette,barrel,gallery-thumbnails,move-up-right,cpu,move-right,thumbs-down,merge,hamburger,move-down-right,hat-glasses,code,move-down-left,move-3d,mail-check,mouse-pointer,carton,mouse-off,kanban,bone,apple,rocking-chair,bot-off,circle-arrow-out-down-left,database-arrow-down,folder,circle-arrow-out-up-left,mop,cable-car,arrow-down-left,square-activity,message-square-text,cigarette-off,monitor-up,message-circle,circle-arrow-out-up-right,car-battery,monitor-stop,fold-horizontal,shovel,calendar-1,cloud-moon,square-arrow-out-down-right,monitor-pause,clock-plus,circle-euro,cloud-snow,anvil,arrow-big-up-dash,monitor-off,log-in,monitor-dot,monitor-cog,monitor-check,list-checks,chevrons-down-up,clipboard-plus,circle-x,list-end,minus,list-collapse,chevrons-right,audio-lines-off,message-square-reply,corner-down-right,milestone,summary,lamp-wall-down,mic-vocal,layout-arrow-down,ellipsis-vertical,globe-off,square-stop,arrow-up-1-0,align-horizontal-justify-end,scan-heart,align-vertical-distribute-end,heart-crack,airplay,case-sensitive,messages-circle,message-square-warning,monitor-x,bell-check,database-minus,square-pen,message-square-plus,message-square-lock,dice-5,octagon,ticket,folder-lock,message-circle-off,briefcase-plus,bookmark,message-circle-heart,utility-pole,message-circle-check,chart-bar-decreasing,database-plus,calendar-sync,funnel-plus,store,circle-arrow-down,notebook-pen,egg-fried,compass,keyboard,corner-right-up,map-pin-x-inside,printer-3d,user-round-plus,panel-left-close,crosshair,pilcrow-right,user-round-minus,mailbox,indian-rupee,mail-plus,mail-pen,bell-off,mail-clock,mouse-pointer-2-off,drone,slash,credit-card-x,aperture,arrow-right-left,mail,vector-square,circle-gauge,circle-alert,check,text-search,arrow-down-to-dot,monitor-down,lock-keyhole-open,chef-hat,lock-keyhole,lock,file-archive,signal-high,inbox,locate-fixed,locate,image-play,align-horizontal-space-between,loader-pinwheel,calendar-check,database-zap,droplets,loader-circle,broom,corner-right-down,layout-list,file-search,list-video,alarm-clock-plus,circle-dollar-sign,usb,house,receipt-pound-sterling,list-music,list-indent-increase,id-card,mouse,minimize,list-clock,list-chevrons-up-down,galaxy,list-chevrons-down-up,book-x,mirror-rectangular,list-check,link-2-off,link,headphone-off,asterisk,line-style,octagon-x,languages,line-dot-right-horizontal,alarm-clock-check,guitar,dock,beer-off,scooter,square-parking-off,notebook-text,arrow-right-to-line,clef-treble,tally-4,zodiac-taurus,leaf,door-open,flag-triangle-left,grid-3x3,file,layout-panel-top,pocket-knife,book-copy,castle,car-front,clock-alert,reply-all,cloud-moon-rain,clipboard-type,layout-dashboard,list-todo,printer-x,bird,list-start,lamp-wall-up,a-large-small,lamp-ceiling,lamp,map-plus,key-square,file-chart-column-increasing,kayak,database-arrow-up,arrow-right-from-line,flame-kindling,square-power,iv-bag,bring-to-front,iteration-cw,iteration-ccw,bell-plus,inspection-panel,info,infinity,folders,mail-warning,image-plus,image-minus,id-card-lanyard,bridge,chart-line,file-lock,cast,circle-fading-plus,clock-10,undo-dot,target,list-filter-plus,house-plug,drama,house-heart,baseline,martini,contrast,hotel,candy-off,hospital,book-check,heart-off,book-lock,highlighter,briefcase-medical,calendars,text-align-start,heart-zec,hop-off,warehouse,sticky-notes,drafting-compass,save-all,file-braces,heading-6,heading-5,heading-3,heading-2,fishing-rod,book-headphones,credit-card,heading-1,haze,hard-hat,shredder,panel-bottom-open,door-closed-package,eject,credit-card-check,balloon,map-pin-plus-inside,bookmark-x,badge-question-mark,pen,hand,candy-cane,hammer,grip,gamepad-2,file-type-corner,grid-2x2-check,grid-2x2,globe-x,shield-minus,circle-off,dessert,eclipse,church,git-pull-request-create,cylinder,badge-japanese-yen,columns-3,receipt-text,git-merge-conflict,git-compare,git-commit-vertical,git-commit-horizontal,file-output,disc-album,circle-ellipsis,arrow-down-0-1,captions,git-branch,gift,philippine-peso,badge-alert,gem,folder-pen,cross,gauge,chevron-right,sticky-note-minus,square-arrow-down-left,share-2,gamepad,fullscreen,fuel,folder-up,folder-search-2,folder-root,chess-pawn,folder-open,briefcase-business,folder-minus,message-circle-reply,cloud-sync,triangle-right,folder-clock,folder-closed,mop-sparkles,type,webhook,flask-conical-off,align-horizontal-distribute-start,flashlight-off,flag-off,pointer-off,turtle,camera,fingerprint-pattern,film,git-pull-request,bluetooth-searching,arrow-up-to-line,squircle-dashed,clock-3,badge-percent,face-expressionless,file-video-camera,file-up,grid-2x2-plus,file-stack,box,file-search-corner,clock-1,file-heart,house-cog,space,file-minus-corner,file-minus,file-digit,corner-up-left,clock-6,zodiac-scorpio,key-round,headphones,tv,factory,face-neutral,rss,expand,at-sign,map-pin-check-inside,sticky-note-off,music,handshake,earth-lock,circle-user,copy-plus,droplet-off,virus-off,line-dot-left-horizontal,disc,diff,search-check,clipboard-check,columns-2,diamond-minus,clipboard,align-center-vertical,diameter,delete,club,cloud-fog,mosque,currency,map-pin-house,package-check,chevron-first,pencil,boxes,list-x,copyright,copyleft,corner-up-right,cookie,clock-arrow-left,container,contact,badge-indian-rupee,construction,redo-dot,component,align-start-horizontal,chart-column-stacked,file-plus,git-pull-request-arrow,coins,decimals-arrow-right,bell-dot,folder-down,cloud-drizzle,cloud-backup,align-horizontal-space-around,door-closed-locked,clock-9,diamond,blinds,clapperboard,circle-play,book-search,git-branch-minus,circle-dashed-check,recycle,mountain-snow,luggage,chevrons-left-right-ellipsis,bot-message-square,phone-outgoing,smartphone-charging,chevron-left,train-track,cherry,chart-bar-stacked,sticky-note-plus,chart-no-axes-column-decreasing,chart-network,chart-column-big,chart-no-axes-combined,metronome,triangles-centerline-dashed-vertical,arrow-down-1-0,credit-card-minus,candy,arrow-left-right,lightbulb-off,panels-top-left,beef-off,locate-off,bug,test-tube,brick-wall,cooking-pot,boom-box,book-up,book-plus,laptop-minimal-check,mail-open,park,baggage-claim,variable,arrow-right,archive-restore]=]
local ICON_POSITIONS = [=[1,175,0;1,650,0;1,850,250;2,150,0;1,250,700;1,600,225;1,575,800;2,225,225;1,50,350;1,675,25;1,500,425;1,50,400;1,75,925;1,825,50;1,50,75;1,175,800;1,375,925;1,850,450;1,325,50;1,100,325;1,650,225;1,950,475;1,725,300;1,425,125;1,650,850;1,50,375;1,550,425;2,50,125;1,25,725;1,300,200;1,825,500;1,300,575;1,500,800;1,950,225;1,525,925;1,500,375;1,775,525;1,100,100;1,900,100;2,200,50;1,325,125;2,100,400;1,175,550;1,175,975;1,75,650;1,100,825;1,225,375;1,525,700;1,500,675;2,225,200;1,500,825;1,75,350;1,325,325;1,50,475;1,775,375;1,600,675;1,450,50;1,900,25;1,300,350;1,775,900;1,775,925;2,50,50;1,750,800;2,175,325;1,25,975;1,750,475;1,250,600;1,250,75;1,425,450;1,925,725;1,725,550;1,875,575;1,650,350;1,100,175;1,800,725;2,250,25;1,100,450;2,225,300;1,550,675;2,0,450;1,350,975;2,25,300;1,250,125;1,50,525;1,100,75;1,275,550;1,525,675;1,775,300;1,550,975;1,700,225;1,150,650;1,150,100;2,375,100;1,575,625;1,75,775;1,700,300;1,300,675;1,775,475;1,475,275;1,950,375;1,350,425;1,250,100;1,750,0;2,325,100;1,50,225;1,75,400;1,450,725;1,550,725;1,250,350;1,250,750;1,575,225;2,350,0;1,75,900;1,125,550;1,100,525;1,75,325;1,350,350;1,650,825;1,200,0;1,575,400;1,400,300;1,700,600;1,525,50;1,550,75;1,200,200;1,800,900;1,950,875;1,300,500;1,150,775;1,950,200;1,100,275;1,525,500;2,0,200;1,500,50;1,425,250;1,200,925;1,325,225;1,875,100;1,75,150;2,100,175;1,775,575;1,475,300;1,450,525;1,375,100;2,325,25;1,175,600;1,300,750;1,375,475;2,150,275;1,750,650;1,575,650;1,0,100;1,550,50;1,475,750;1,850,0;2,100,350;2,50,25;1,300,325;1,550,775;2,200,100;1,325,250;1,75,475;1,500,450;1,25,675;1,825,275;1,50,425;1,75,600;1,775,600;1,25,325;1,125,225;1,250,625;1,50,450;1,125,575;2,375,50;1,25,900;2,25,400;1,275,50;1,125,175;1,50,125;1,250,800;1,500,775;1,925,625;1,0,900;1,0,425;1,25,100;1,450,375;1,500,75;1,900,325;1,0,875;1,350,25;1,525,825;1,400,900;1,325,450;1,200,750;1,350,200;1,400,100;1,950,675;1,25,650;2,75,375;1,200,400;1,150,500;1,750,950;1,300,925;1,450,800;1,450,25;1,75,50;2,50,200;1,475,500;1,725,625;1,225,825;1,325,500;1,75,300;1,375,775;1,0,800;1,625,525;1,875,75;1,650,500;1,350,775;1,875,350;1,75,225;1,25,300;1,175,100;2,50,325;1,800,275;2,250,300;1,775,425;1,800,425;2,275,275;1,900,625;1,400,500;1,700,125;1,700,200;1,175,575;1,125,100;2,300,250;1,950,725;1,625,575;1,325,400;1,275,450;1,950,350;1,725,350;2,300,150;1,850,975;1,475,400;1,325,375;1,725,425;2,150,250;1,100,675;2,400,150;1,875,0;2,75,325;1,75,550;2,75,425;1,300,600;1,700,775;1,50,50;1,750,425;2,450,100;2,475,75;2,50,475;1,725,800;1,675,800;1,825,750;1,975,700;2,125,400;2,150,375;1,575,475;2,450,75;1,175,775;1,75,450;1,625,925;2,250,275;1,400,75;1,275,950;1,775,125;1,650,150;1,700,475;1,525,625;1,725,775;2,325,200;1,400,250;2,350,175;2,175,200;1,600,950;1,225,475;1,600,525;1,100,200;1,550,125;2,400,125;2,375,150;1,600,100;1,0,175;1,700,350;1,0,650;2,175,350;1,100,300;2,75,200;1,300,950;2,50,450;1,550,700;1,900,675;1,150,375;2,150,350;2,475,50;1,525,125;2,150,200;2,225,275;1,375,900;1,475,325;2,275,225;1,750,200;1,975,325;1,575,250;1,50,175;1,175,425;1,0,525;2,250,250;2,325,175;1,500,100;2,300,200;1,575,900;1,500,625;1,775,150;1,275,575;2,425,75;1,650,200;1,875,725;2,400,100;2,450,50;1,475,850;1,200,250;2,475,25;1,350,700;1,775,400;2,0,475;1,75,275;1,550,200;1,450,250;1,775,725;2,25,450;1,725,575;1,750,375;2,75,400;2,100,375;1,625,850;2,125,350;1,225,775;1,650,800;1,150,50;2,200,275;2,200,225;1,250,850;1,800,75;2,225,250;1,875,900;2,275,200;2,300,175;2,100,0;2,0,25;1,50,500;1,600,325;2,250,225;1,50,325;1,150,900;2,325,150;1,500,325;1,325,825;2,400,75;1,750,675;2,450,25;1,950,150;1,0,725;2,350,125;1,300,550;1,225,0;2,475,0;1,600,250;1,600,175;1,350,375;1,575,850;1,250,250;2,25,425;1,275,650;1,325,425;1,700,0;1,650,425;1,825,200;2,125,150;1,375,550;2,125,325;1,25,425;1,325,725;1,250,150;1,600,975;1,550,525;1,525,100;1,925,25;1,125,625;1,200,150;1,0,150;1,275,250;1,700,450;2,175,275;1,150,300;2,250,200;1,800,950;1,75,500;1,550,300;1,350,150;1,200,775;1,225,450;1,50,275;1,900,300;1,0,250;1,125,825;1,500,300;2,175,300;1,850,525;2,350,100;1,575,0;1,575,200;2,375,75;1,325,600;1,200,275;1,275,100;1,700,500;2,125,50;1,775,750;2,425,25;1,550,925;1,925,300;1,825,325;2,0,425;1,675,650;2,75,350;1,0,625;1,500,25;1,0,550;1,900,200;2,50,375;1,975,875;1,875,300;2,125,300;1,250,0;1,850,900;2,250,100;2,250,175;1,425,325;2,25,50;1,725,850;2,275,150;1,800,200;1,600,350;1,425,700;1,625,100;1,25,525;1,200,700;1,325,25;1,375,425;1,650,275;2,400,25;1,925,100;1,200,650;2,425,0;1,225,425;1,125,425;2,0,400;2,25,375;1,125,675;1,475,900;1,575,300;2,225,125;1,775,200;1,225,125;2,100,300;2,125,275;1,275,775;1,650,675;1,450,550;1,25,600;1,400,575;1,250,725;2,375,175;1,825,850;1,675,975;1,500,225;1,425,425;1,625,825;2,175,225;1,600,925;1,500,350;2,200,200;1,300,900;1,400,325;2,200,75;1,725,700;1,975,525;2,100,325;1,525,175;2,275,125;1,200,850;1,125,950;1,700,425;1,725,125;2,300,100;1,300,450;1,525,300;2,325,75;2,75,50;1,725,875;1,950,325;1,775,775;1,675,600;2,75,275;2,350,50;1,225,400;2,400,0;1,25,500;1,100,400;1,100,500;2,0,375;1,750,575;1,75,0;2,25,350;1,300,525;1,600,425;1,450,750;1,600,300;1,150,550;1,600,50;1,225,250;2,125,250;1,150,525;1,600,375;1,125,600;1,275,975;1,575,100;2,75,300;2,150,225;1,900,900;1,200,75;1,900,75;1,725,225;1,475,50;1,25,400;1,325,475;1,900,375;2,200,175;2,250,125;1,725,200;1,350,750;1,50,900;1,175,525;1,550,350;2,275,75;1,225,675;1,0,850;2,50,100;1,650,525;2,300,75;1,500,250;1,400,0;2,375,0;1,850,300;1,50,775;2,0,350;1,425,150;2,25,325;1,475,600;1,150,275;1,600,75;2,50,300;1,125,150;1,150,150;1,450,475;2,100,250;1,400,200;2,200,300;1,925,275;1,725,100;2,300,50;1,475,450;2,175,250;2,175,175;2,325,50;1,550,150;1,25,150;2,125,0;2,50,275;1,875,775;1,25,200;1,175,500;1,375,200;2,50,350;1,400,800;1,125,250;1,525,425;1,825,450;2,125,200;1,125,500;2,150,175;2,225,100;2,200,125;1,525,850;1,75,250;2,275,50;2,300,25;2,150,150;2,0,300;1,675,725;1,150,750;1,0,825;2,75,225;1,500,925;2,50,250;2,100,200;1,900,450;1,175,950;2,125,175;1,200,50;1,750,725;1,450,425;2,175,125;2,325,0;1,800,850;1,75,725;1,200,625;1,200,25;1,700,700;1,875,125;2,225,75;1,900,700;2,250,50;1,825,975;1,875,225;2,300,0;1,525,875;2,25,250;1,325,300;1,475,800;2,0,275;1,525,250;2,425,100;2,175,100;1,950,125;1,875,325;1,100,575;2,275,0;1,100,550;1,825,950;1,150,875;1,600,25;1,100,950;1,900,950;1,500,650;1,0,0;1,125,400;1,975,900;2,25,225;1,250,950;2,125,125;2,150,100;2,100,150;2,175,75;1,300,725;1,300,75;1,925,850;1,50,825;1,325,775;1,375,50;1,850,25;1,450,450;2,250,0;1,750,975;1,600,475;1,375,650;1,475,25;2,50,175;1,700,850;2,25,200;1,450,300;1,50,950;1,900,825;2,100,125;1,700,525;1,25,250;1,575,25;2,125,100;1,475,725;1,375,275;2,150,75;2,175,50;2,225,0;1,400,125;1,775,975;2,25,175;1,750,925;1,50,800;1,100,25;1,375,675;1,475,375;1,150,975;1,350,225;2,75,125;1,625,400;1,700,150;2,125,75;1,475,950;1,850,675;1,0,675;2,150,300;1,50,975;2,200,0;2,75,100;2,25,150;1,700,375;1,575,325;1,625,50;1,50,0;1,900,525;1,875,825;1,125,75;1,850,175;2,0,175;2,150,25;2,0,150;1,475,75;1,425,950;1,850,650;1,675,0;2,75,75;2,100,50;1,400,725;1,400,375;1,425,275;2,125,25;2,0,125;2,25,100;2,25,125;1,200,725;1,300,175;2,50,75;1,400,650;1,100,350;2,0,325;1,375,975;2,0,100;1,975,550;2,75,25;2,75,0;2,0,50;1,225,350;1,800,125;1,375,950;1,575,375;1,975,800;1,950,0;1,300,875;2,425,125;2,50,0;2,25,0;1,50,250;1,125,775;2,0,0;1,250,875;1,950,975;1,700,250;1,225,325;1,650,75;1,900,925;1,100,900;1,950,950;1,325,700;1,300,800;1,500,0;1,425,200;1,675,375;1,850,50;1,350,675;1,525,325;1,175,175;1,450,0;1,75,125;1,300,650;1,950,925;1,925,975;1,875,975;1,925,925;1,875,950;1,900,350;1,25,350;1,950,525;1,525,950;1,925,475;1,950,900;1,975,850;2,275,25;1,350,550;1,775,100;1,275,300;1,850,950;1,825,650;1,950,450;1,975,825;1,850,925;1,125,850;1,900,875;1,125,275;1,900,275;2,50,150;1,825,925;1,725,650;1,625,950;1,900,850;1,475,975;1,300,150;1,950,800;1,175,225;1,400,400;1,975,775;1,350,525;1,975,75;1,800,925;1,825,900;1,850,750;1,850,875;1,350,0;1,875,850;1,275,875;1,400,50;1,950,775;1,450,125;1,975,750;1,600,800;1,400,450;1,150,950;1,850,850;1,900,800;1,925,775;1,800,550;1,100,600;1,75,425;1,100,0;1,975,725;1,650,450;1,700,975;1,750,875;1,475,350;1,0,350;1,325,175;1,725,950;2,300,225;1,750,775;1,25,0;1,300,425;1,950,600;1,475,175;2,200,250;1,150,700;2,100,425;1,700,950;1,400,475;1,725,925;1,450,150;1,75,700;1,575,675;1,325,275;1,225,175;1,775,875;1,975,400;1,675,875;1,800,775;1,200,350;1,550,500;1,175,725;2,100,225;1,575,525;1,75,375;1,50,750;1,500,400;1,250,450;1,325,100;1,825,250;1,900,750;1,950,700;1,975,675;1,425,25;1,375,825;1,650,975;1,375,450;1,700,925;1,900,175;1,800,625;1,575,725;1,775,850;1,275,225;1,925,75;1,800,825;1,700,750;1,575,575;1,825,800;1,850,775;1,275,900;1,425,100;1,900,725;1,600,875;1,975,650;1,850,200;1,675,50;1,325,625;2,225,50;1,225,75;1,250,175;1,800,975;1,375,625;1,100,375;1,850,425;1,425,625;1,675,925;1,700,900;1,750,850;1,525,975;1,400,150;1,900,575;1,100,225;1,350,275;1,650,250;1,875,425;1,200,500;1,925,675;1,750,25;1,950,650;1,800,250;1,975,625;1,700,175;1,150,250;1,925,200;1,50,200;1,200,325;1,375,75;1,800,575;1,525,0;1,925,525;1,875,400;1,850,275;1,925,750;1,875,875;1,425,675;1,875,25;1,925,400;1,100,975;1,325,0;1,675,900;1,550,175;1,700,875;1,475,925;1,150,0;1,750,825;1,50,150;1,975,175;1,800,650;1,775,800;1,825,825;1,175,825;1,850,725;1,650,475;1,825,150;1,450,500;1,900,775;1,0,975;2,75,450;2,125,375;1,925,650;1,225,500;1,900,0;1,950,25;1,575,175;1,100,50;1,400,925;1,225,875;1,575,975;1,475,100;1,650,900;1,150,125;1,300,100;1,725,825;2,375,25;1,800,750;1,700,825;1,575,350;1,825,725;1,175,300;1,775,625;1,725,450;1,275,275;1,425,525;1,875,675;1,900,650;1,875,800;1,575,550;1,975,250;1,975,575;1,350,575;1,725,275;1,225,950;1,675,850;1,175,125;1,650,600;1,850,825;1,825,700;1,925,600;1,950,575;2,25,75;1,425,925;1,775,825;1,625,300;1,0,925;1,200,375;1,175,200;1,200,950;1,600,650;1,700,275;1,100,125;1,575,925;1,600,900;1,625,875;1,650,50;1,700,800;1,300,250;1,625,125;1,50,550;1,675,825;2,275,250;1,750,750;1,875,650;1,800,700;1,25,875;1,825,675;1,375,575;1,125,300;1,875,625;1,925,575;1,825,400;1,150,450;2,225,175;1,850,500;1,950,550;1,850,475;2,375,125;1,475,125;1,925,700;1,375,500;1,500,175;1,500,975;1,725,750;1,800,675;1,150,800;1,925,875;1,850,625;1,775,50;1,800,800;1,800,300;1,775,700;1,775,175;1,925,550;1,0,75;1,125,875;1,450,400;1,925,825;1,975,500;1,175,275;1,500,900;1,400,225;1,100,475;1,300,625;1,575,500;1,325,800;1,625,775;1,575,875;1,675,775;1,675,200;1,550,750;1,625,625;1,650,325;1,800,375;1,625,350;1,475,825;1,775,675;1,700,100;1,675,75;1,250,375;1,25,25;1,0,325;1,875,450;1,825,625;1,650,100;1,850,600;1,600,850;1,500,275;1,725,150;1,650,700;1,625,0;1,800,525;1,550,0;1,125,50;1,975,475;2,50,425;2,150,50;1,300,700;1,950,500;1,550,875;1,475,200;1,600,825;1,625,800;1,650,775;1,675,400;1,675,750;1,325,525;2,425,50;1,275,125;1,700,725;1,725,900;1,375,150;1,800,150;1,825,600;1,450,100;1,850,575;1,875,550;1,925,500;2,100,75;1,425,50;1,375,700;1,200,125;1,225,200;1,400,625;1,200,525;1,75,750;1,300,25;2,0,75;1,425,975;1,450,950;1,150,725;1,550,850;1,575,825;1,550,900;1,700,325;1,725,675;1,800,600;2,0,250;1,150,600;1,825,575;1,900,500;1,725,475;1,300,825;1,525,775;1,625,725;1,750,175;1,875,525;1,950,850;1,975,425;1,400,975;1,825,225;1,925,900;1,725,600;1,375,375;1,325,950;1,775,350;1,450,75;2,175,0;1,450,925;1,600,700;2,75,250;1,275,200;1,550,450;2,250,75;1,350,250;1,300,375;1,500,875;1,0,775;1,625,675;1,50,700;1,375,25;1,975,350;1,600,775;1,425,0;1,25,625;1,625,200;1,375,600;1,700,675;1,525,750;1,525,350;1,750,625;1,375,525;1,800,25;1,900,475;1,250,200;1,925,450;2,200,325;1,850,800;1,400,950;1,825,550;1,450,900;1,475,575;1,475,875;1,500,850;1,625,500;1,925,325;1,275,350;1,400,750;1,600,750;1,25,575;1,550,800;1,75,175;1,675,675;1,700,650;1,275,925;1,675,225;1,750,600;1,950,750;1,675,125;1,825,525;1,875,475;2,100,25;1,950,400;1,450,675;1,800,50;1,950,625;1,25,775;1,625,550;1,600,600;1,725,75;1,625,75;1,575,125;1,975,450;1,150,175;1,675,575;1,25,375;1,425,900;1,400,275;1,275,600;1,975,25;1,875,275;1,400,525;1,550,600;1,450,875;2,25,275;1,75,975;1,0,225;1,600,725;1,25,800;1,625,700;1,700,625;1,650,375;1,900,550;1,775,550;1,850,75;1,800,475;1,900,425;1,325,975;1,425,800;1,650,725;1,350,950;1,825,875;1,450,850;1,250,925;1,450,600;1,725,725;1,575,150;1,675,950;1,125,350;1,800,100;1,425,225;1,675,625;1,450,975;1,225,50;1,750,550;1,550,825;2,275,175;1,175,375;1,825,475;1,825,775;1,0,375;1,750,225;1,900,400;1,650,25;1,300,975;1,525,75;1,400,875;1,425,850;1,850,150;1,450,825;2,50,225;1,225,25;1,0,400;1,625,650;1,650,625;1,300,50;1,550,25;1,750,525;1,775,500;1,925,350;1,850,325;1,275,0;1,975,300;1,750,325;2,25,475;1,325,925;1,350,900;1,525,600;1,750,250;1,475,550;1,475,775;1,400,850;1,500,750;1,575,275;1,750,900;1,900,225;1,700,550;1,0,450;1,725,525;1,750,500;1,800,0;1,825,425;1,750,300;1,175,25;1,0,50;1,650,875;1,75,100;1,850,400;1,25,75;1,875,375;1,175,700;1,475,250;1,950,50;1,100,625;1,275,175;1,575,425;1,575,775;1,725,375;1,125,700;1,450,625;1,225,625;1,250,975;1,800,875;1,150,225;1,425,550;1,450,700;1,350,875;1,350,325;1,100,750;1,325,900;1,400,825;1,375,850;2,0,225;1,25,275;1,225,900;1,850,225;1,475,675;1,550,325;1,225,525;1,600,625;1,625,600;1,600,575;1,650,575;1,725,500;1,0,750;1,675,550;1,200,675;1,850,375;1,525,725;1,350,50;1,475,475;1,950,275;1,200,575;1,225,975;2,75,175;1,925,225;1,50,925;1,325,875;1,625,375;1,350,400;1,350,850;1,425,775;1,200,900;1,550,650;1,425,175;1,675,525;1,950,100;1,475,0;1,175,50;1,650,750;1,125,375;1,125,525;1,550,250;1,850,100;1,75,575;1,825,375;1,375,175;1,25,225;1,650,950;1,250,900;1,250,400;1,975,225;1,600,550;1,50,600;1,0,575;1,200,975;1,675,250;1,625,900;1,250,300;1,700,50;1,875,750;1,325,850;1,250,475;1,325,350;1,600,150;1,25,175;1,175,75;1,350,825;1,375,725;1,400,775;1,425,750;1,475,700;1,300,775;1,500,150;1,75,625;1,475,225;1,175,900;1,550,625;1,200,875;1,350,300;1,125,200;1,300,850;1,375,400;1,675,500;2,25,25;1,650,400;1,825,350;1,175,875;1,625,225;1,525,450;1,950,825;1,200,100;1,125,25;1,750,700;1,150,25;1,275,725;1,50,25;1,375,225;1,975,200;1,225,925;1,950,250;1,300,125;1,450,350;1,925,800;1,350,800;1,425,725;1,825,0;1,950,300;2,150,125;1,250,675;1,750,400;1,225,300;1,200,300;1,800,350;2,450,0;1,900,250;1,125,475;1,425,375;1,400,175;1,625,325;1,975,975;1,175,475;1,500,725;1,750,100;1,100,650;1,775,275;1,275,500;1,475,650;1,975,375;2,300,125;1,375,875;1,750,50;1,425,875;2,350,75;1,800,325;1,250,775;1,950,175;1,975,150;1,200,225;1,175,925;1,650,550;1,175,650;1,975,600;1,50,725;1,0,200;1,300,0;1,825,300;2,325,125;1,250,425;1,200,450;1,200,425;2,225,25;1,250,25;1,375,800;1,475,625;1,175,450;1,450,650;1,400,700;1,750,125;1,850,700;1,275,750;1,550,550;1,500,600;1,450,575;1,50,100;1,600,500;1,150,400;1,350,450;1,100,725;1,625,475;1,100,425;1,300,475;1,975,100;1,725,175;1,700,400;1,75,25;1,450,225;2,250,150;1,675,350;1,950,425;1,925,175;1,975,125;1,550,475;1,500,700;1,575,600;1,225,850;1,250,825;1,550,400;1,275,800;1,375,125;1,525,650;1,325,750;1,400,675;1,350,725;1,350,650;1,225,100;1,425,650;1,975,275;1,525,525;1,500,575;1,25,50;1,100,875;1,550,275;1,350,75;1,500,950;1,725,975;1,450,775;1,275,25;1,300,400;2,175,25;2,325,225;1,875,200;1,350,475;1,50,850;1,225,750;1,325,575;1,925,150;1,575,750;1,325,150;1,275,325;1,600,0;1,425,300;1,850,550;1,725,25;1,50,650;1,125,925;1,750,350;1,925,425;1,350,100;1,775,325;1,625,425;1,0,25;1,725,325;1,600,450;1,375,750;1,875,175;1,600,275;1,925,125;1,525,275;1,0,275;1,925,0;1,775,950;1,75,950;1,175,350;1,100,925;1,125,900;1,175,250;1,175,850;1,200,825;1,225,800;1,825,125;1,875,250;1,425,600;1,500,525;1,575,450;1,325,200;1,500,125;1,125,750;1,300,300;1,275,400;1,700,25;2,100,275;2,100,100;1,150,925;1,750,275;1,225,600;1,775,250;1,325,75;1,275,850;1,675,100;1,875,150;1,150,425;1,900,125;1,350,125;1,200,800;1,150,325;1,975,50;1,250,275;1,300,275;2,75,150;1,150,850;1,950,75;2,150,325;1,975,950;1,250,575;1,525,900;1,625,250;1,400,600;1,425,575;1,475,525;1,500,500;1,100,800;1,250,225;1,25,750;1,525,475;1,600,400;1,675,325;1,575,950;1,425,825;1,400,425;1,675,175;1,150,625;1,200,175;1,550,575;1,225,275;1,375,0;1,350,925;1,825,175;1,175,400;1,25,950;1,150,825;1,400,550;1,525,375;1,350,625;1,275,700;1,500,475;1,550,950;1,200,475;1,225,575;1,775,75;1,275,375;1,725,250;1,600,200;1,100,250;1,200,550;1,875,500;1,850,125;1,925,50;1,975,0;1,0,950;1,25,850;1,675,150;1,375,300;1,125,125;1,25,550;1,25,925;1,100,850;1,800,500;1,275,75;1,225,725;1,125,800;1,775,25;1,275,675;1,550,100;1,925,950;1,625,975;1,900,600;1,350,600;1,650,300;1,675,275;1,900,50;1,50,875;1,75,850;1,50,575;1,175,750;1,300,225;1,225,700;1,675,475;1,525,225;2,200,150;1,550,375;1,525,400;1,850,350;2,225,150;2,350,150;1,825,100;1,0,125;1,875,50;1,75,825;1,525,800;2,350,25;1,250,325;1,250,650;1,275,625;1,675,300;1,125,325;1,0,300;1,875,925;1,600,125;1,50,300;1,175,675;1,425,475;1,475,425;1,325,650;1,625,275;1,25,475;1,750,150;1,725,0;1,225,650;1,800,225;1,650,925;1,100,775;1,75,800;1,325,550;1,250,525;1,525,200;2,350,200;1,900,150;1,325,675;2,275,100;1,25,825;1,125,725;1,775,650;1,350,500;1,175,150;1,725,400;1,900,975;1,775,450;1,775,225;1,825,25;1,500,200;1,550,225;1,150,675;2,50,400;1,525,550;1,650,175;1,750,75;1,875,600;1,275,425;1,250,500;1,175,625;1,0,700;1,125,0;1,200,600;1,250,550;1,400,350;1,25,700;1,800,400;1,625,175;1,675,450;1,800,450;1,625,25;1,925,375;1,0,500;1,675,425;1,425,350;1,450,325;1,225,550;1,650,125;1,375,350;1,700,75;1,725,50;1,150,200;1,775,0;1,625,750;1,75,675;1,25,125;1,575,50;1,825,75;1,800,175;1,275,475;1,275,525;1,275,150;1,425,500;1,50,675;1,150,575;1,75,75;1,425,400;1,450,275;1,100,700;1,225,225;1,375,325;1,50,625;1,0,475;1,75,875;1,525,150;1,675,700;1,750,450;1,275,825;1,450,200;1,150,350;1,650,650;1,875,700;1,575,75;2,175,150;1,150,475;1,75,525;1,975,925;1,450,175;1,475,150;1,0,600;1,375,250;1,925,250;2,125,225;1,100,150;1,125,650;1,125,450;1,75,200;1,625,450;1,700,575;1,400,25;1,525,575;1,525,25;2,200,25;1,350,175;1,625,150;1,175,325;1,425,75;1,25,450;1,500,550;1,125,975;1,575,700;1,225,150;2,400,50;1,250,50;1,150,75]=]
local ICON_URLS = {"rbxassetid://104502745253902", "rbxassetid://89421818506275"}
local ICON_ALIASES = {
	["trash-2"] = "trash", gear = "settings", grid = "grid-3x3", ["person-running"] = "footprints",
	["alert-triangle"] = "triangle-alert", ["alert-circle"] = "circle-alert", ["check-circle"] = "circle-check",
	["check-circle-2"] = "circle-check-big", ["x-circle"] = "circle-x", ["help-circle"] = "circle-question-mark",
	["more-horizontal"] = "ellipsis", ["more-vertical"] = "ellipsis-vertical", edit = "pencil", ["edit-2"] = "pencil",
	["edit-3"] = "pencil-line", home = "house", unlock = "lock-open", ["bar-chart"] = "chart-bar",
	["bar-chart-2"] = "chart-bar", ["loader-2"] = "loader-circle", sliders = "sliders-horizontal", filter = "funnel",
	["wand-2"] = "wand-sparkles", ["play-circle"] = "circle-play", ["pause-circle"] = "circle-pause",
	["stop-circle"] = "circle-stop", ["user-circle"] = "circle-user", ["plus-circle"] = "circle-plus",
	["minus-circle"] = "circle-minus", ["pie-chart"] = "chart-pie", ["line-chart"] = "chart-line",
	["shield-close"] = "shield-x", ["sort-asc"] = "arrow-up-narrow-wide", ["sort-desc"] = "arrow-down-wide-narrow",
	verified = "badge-check", ["file-warning"] = "file-exclamation-point",
}

function ZecIcons.create(environment)
	local icons = {module = nil, tried = false, waiting = {}}
	local size = environment.Vector2.new(24, 24)

	function icons.load()
		if icons.module then
			return icons.module
		end

		icons.tried = true
		local indexes = {}

		for index, name in environment.ipairs(environment.string.split(ICON_NAMES, ",")) do
			indexes[name] = index
		end

		local positions = environment.string.split(ICON_POSITIONS, ";")
		icons.module = {GetAsset = function(name)
			local index = indexes[name] or indexes[ICON_ALIASES[name] or ""]
			local position = index and positions[index]

			if not position then
				return nil
			end

			local values = environment.string.split(position, ",")
			return {
				IconName = name, Url = ICON_URLS[environment.tonumber(values[1])], ImageRectSize = size,
				ImageRectOffset = environment.Vector2.new(environment.tonumber(values[2]), environment.tonumber(values[3])),
			}
		end}

		local waiting = icons.waiting
		icons.waiting = {}

		for _, callback in environment.ipairs(waiting) do
			environment.pcall(callback)
		end

		return icons.module
	end

	function icons.resolve(name)
		if not name or name == "" then
			return nil
		end

		if environment.type(name) == "number" or environment.tostring(name):match("^%d+$") then
			return {Url = "rbxassetid://" .. environment.tostring(name),
				ImageRectOffset = environment.Vector2.zero, ImageRectSize = environment.Vector2.zero}
		end

		if environment.tostring(name):match("^rbx") then
			return {Url = environment.tostring(name), ImageRectOffset = environment.Vector2.zero,
				ImageRectSize = environment.Vector2.zero}
		end

		if not icons.module then
			icons.load()
		end

		if not icons.module then
			return nil
		end

		local ok, asset = environment.pcall(icons.module.GetAsset, name)

		if ok and environment.type(asset) == "table" then
			return asset
		end

		return nil
	end

	function icons.apply(object, name)
		if environment.typeof(object) ~= "Instance" then
			return
		end

		if not icons.module then
			icons.load()
		end

		local asset = icons.resolve(name)

		if asset then
			object.Image = asset.Url
			object.ImageRectOffset = asset.ImageRectOffset or environment.Vector2.zero
			object.ImageRectSize = asset.ImageRectSize or environment.Vector2.zero
			object.Visible = true
		end
	end

	return icons
end

end -- ZecIcons private scope

local ZecStore = {}

function ZecStore.create(environment, json)
	local store = {}

	function store.new(path)
		local state = {path = path, data = {}, dirty = false}

		environment.pcall(function()
			if path and environment.isfile and environment.readfile and environment.isfile(path) then
				local data = json:JSONDecode(environment.readfile(path))

				if environment.type(data) == "table" then
					state.data = data
				end
			end
		end)

		function state.get(key, default)
			local value = state.data[key]

			if value == nil then
				return default
			end

			return value
		end

		function state.set(key, value)
			if state.data[key] == value then
				return
			end

			state.data[key] = value
			state.save()
		end

		function state.save()
			if state.dirty then
				return
			end

			state.dirty = true
			environment.task.delay(0.6, function()
				state.dirty = false
				environment.pcall(function()
					if not path or not environment.writefile then
						return
					end

					if environment.isfolder and environment.makefolder then
						if not environment.isfolder("ZecUI") then
							environment.makefolder("ZecUI")
						end

						if not environment.isfolder("ZecUI/zec") then
							environment.makefolder("ZecUI/zec")
						end
					end

					environment.writefile(path, json:JSONEncode(state.data))
				end)
			end)
		end

		return state
	end

	return store
end

local ZecSound = {}

function ZecSound.create(environment)
	local sound = {
		volume = 0.5, enabled = true, cache = {}, folder = "ZecUI/zec",
		specs = {
			click = {dur = 0.07, tones = {{f0 = 1900, f1 = 1300, decay = 70, amp = 0.55},
				{f0 = 3800, f1 = 2600, decay = 120, amp = 0.18}}, noise = 0.05},
			hover = {dur = 0.035, tones = {{f0 = 2600, f1 = 2400, decay = 160, amp = 0.22}}},
			on = {dur = 0.12, tones = {{f0 = 880, f1 = 880, decay = 40, amp = 0.4},
				{f0 = 1320, f1 = 1320, decay = 40, amp = 0.4, start = 0.045}}},
			off = {dur = 0.12, tones = {{f0 = 1320, f1 = 1320, decay = 40, amp = 0.35},
				{f0 = 880, f1 = 880, decay = 40, amp = 0.35, start = 0.045}}},
			open = {dur = 0.22, tones = {{f0 = 520, f1 = 980, glide = 0.5, decay = 16, amp = 0.35},
				{f0 = 1040, f1 = 1960, glide = 0.5, decay = 22, amp = 0.12}}},
			close = {dur = 0.18, tones = {{f0 = 980, f1 = 520, glide = 0.6, decay = 20, amp = 0.3}}},
			notify = {dur = 0.45, tones = {{f0 = 1175, f1 = 1175, decay = 9, amp = 0.3},
				{f0 = 1568, f1 = 1568, decay = 9, amp = 0.28, start = 0.09}}},
			tick = {dur = 0.025, tones = {{f0 = 3200, f1 = 3000, decay = 220, amp = 0.16}}},
		},
	}

	function sound.asset(name)
		if sound.cache[name] ~= nil then
			return sound.cache[name]
		end

		sound.cache[name] = false
		local ok, asset = environment.pcall(function()
			if not environment.writefile or not environment.getcustomasset then
				return nil
			end

			if environment.isfolder and environment.makefolder then
				if not environment.isfolder("ZecUI") then
					environment.makefolder("ZecUI")
				end

				if not environment.isfolder(sound.folder) then
					environment.makefolder(sound.folder)
				end
			end

			local path = sound.folder .. "/" .. name .. ".wav"

			if not (environment.isfile and environment.isfile(path)) then
				local samples = ZecSound._samples(environment, sound.specs[name])
				environment.writefile(path, ZecSound._wave(environment, samples))
			end

			return environment.getcustomasset(path)
		end)

		if ok and asset then
			sound.cache[name] = asset
		end

		return sound.cache[name]
	end

	function sound.play(name, volume)
		if not sound.enabled or sound.volume <= 0 then
			return
		end

		local asset = sound.asset(name)

		if not asset or not sound.host then
			return
		end

		local instance = environment.Instance.new("Sound")
		instance.SoundId = asset
		instance.Volume = sound.volume * (volume or 1)
		instance.Parent = sound.host
		instance:Play()

		environment.task.delay(1, function()
			instance:Destroy()
		end)
	end

	function sound.preload()
		environment.task.spawn(function()
			for name in environment.pairs(sound.specs) do
				environment.pcall(sound.asset, name)
			end
		end)
	end

	return sound
end

function ZecSound._samples(environment, specification)
	local count = environment.math.floor(22050 * specification.dur)
	local samples = table.create(count)
	local phases = {}

	for index = 1, count do
		local time = (index - 1) / 22050
		local progress = time / specification.dur
		local value = 0

		for toneIndex, tone in environment.ipairs(specification.tones) do
			local frequency = tone.f0 + (tone.f1 - tone.f0) * environment.math.min(1, progress / (tone.glide or 1))
			phases[toneIndex] = (phases[toneIndex] or 0) + 6.283185307179586 * frequency / 22050
			local envelope = environment.math.exp(-time * (tone.decay or 30))
				* environment.math.min(1, time / (tone.attack or 0.002))

			if tone.start and time < tone.start then
				envelope = 0
			end

			if tone.start and time >= tone.start then
				local elapsed = time - tone.start
				envelope = environment.math.exp(-elapsed * (tone.decay or 30))
					* environment.math.min(1, elapsed / (tone.attack or 0.002))
			end

			value += environment.math.sin(phases[toneIndex]) * envelope * (tone.amp or 0.5)
		end

		if specification.noise then
			value += (environment.math.random() * 2 - 1) * specification.noise * environment.math.exp(-time * 90)
		end

		samples[index] = value
	end

	return samples
end

function ZecSound._wave(environment, samples)
	local count = #samples
	local header = {
		"RIFF", environment.string.pack("<I4", 36 + count * 2), "WAVE", "fmt ",
		environment.string.pack("<I4I2I2I4I4I2I2", 16, 1, 1, 22050, 44100, 2, 16),
		"data", environment.string.pack("<I4", count * 2),
	}
	local encoded = table.create(count)

	for index, sample in samples do
		local value = environment.math.floor(environment.math.clamp(sample, -1, 1) * 32767)
		encoded[index] = environment.string.pack("<i2", value)
	end

	return table.concat(header) .. table.concat(encoded)
end

local ZecTexture = {}

do -- Keep module-private locals out of the main chunk's register budget.

local CRC32_TABLE
local TEXTURE_BUCKETS = {3, 5, 7, 9, 12, 15, 19, 24, 30, 38}

function ZecTexture.encode(environment, width, height, pixel)
	local buffer = environment.buffer
	local bit32 = environment.bit32
	local math = environment.math
	local string = environment.string
	local stride = width * 4 + 1
	local image = buffer.create(stride * height)
	local offset = 0

	for row = 0, height - 1 do
		buffer.writeu8(image, offset, 0)
		offset += 1

		for column = 0, width - 1 do
			local red, green, blue, alpha = pixel(column, row)
			buffer.writeu8(image, offset, math.clamp(math.floor(red + 0.5), 0, 255))
			buffer.writeu8(image, offset + 1, math.clamp(math.floor(green + 0.5), 0, 255))
			buffer.writeu8(image, offset + 2, math.clamp(math.floor(blue + 0.5), 0, 255))
			buffer.writeu8(image, offset + 3, math.clamp(math.floor(alpha + 0.5), 0, 255))
			offset += 4
		end
	end

	local size = buffer.len(image)
	local first, second = 1, 0

	for index = 0, size - 1 do
		first = (first + buffer.readu8(image, index)) % 65521
		second = (second + first) % 65521
	end

	local blocks = {"x\1"}
	offset = 0

	while offset < size do
		local length = math.min(65535, size - offset)
		local last = offset + length >= size and 1 or 0
		table.insert(blocks, string.char(last) .. string.pack("<I2I2", length, bit32.bxor(length, 65535)))
		table.insert(blocks, buffer.readstring(image, offset, length))
		offset += length
	end

	table.insert(blocks, string.pack(">I4", second * 65536 + first))
	local header = string.pack(">I4I4", width, height) .. "\8\6\0\0\0"

	return "\137PNG\13\10\26\10"
		.. ZecTexture._chunk(environment, "IHDR", header)
		.. ZecTexture._chunk(environment, "IDAT", table.concat(blocks))
		.. ZecTexture._chunk(environment, "IEND", "")
end

function ZecTexture.resolve(utility, kind, radius, buckets)
	buckets = buckets or TEXTURE_BUCKETS
	local scaled = radius * utility.radiusMult
	local distance = math.huge
	local bucket = buckets[1]

	for _, candidate in buckets do
		local current = math.abs(math.log(math.max(scaled, 0.5) / candidate))

		if current < distance then
			distance = current
			bucket = candidate
		end
	end

	return kind .. "@" .. bucket, math.max(scaled / bucket, 0.3)
end

function ZecTexture._chunk(environment, kind, data)
	local string = environment.string
	return string.pack(">I4", #data) .. kind .. data .. string.pack(">I4", ZecTexture._checksum(environment, kind .. data))
end

function ZecTexture._checksum(environment, data)
	local bit32 = environment.bit32
	local buffer = environment.buffer

	if not CRC32_TABLE then
		CRC32_TABLE = table.create(256)

		for index = 0, 255 do
			local value = index

			for _ = 1, 8 do
				if bit32.band(value, 1) == 1 then
					value = bit32.bxor(3988292384, bit32.rshift(value, 1))
					continue
				end

				value = bit32.rshift(value, 1)
			end

			CRC32_TABLE[index] = value
		end
	end

	local bytes = buffer.fromstring(data)
	local checksum = 4294967295

	for index = 0, buffer.len(bytes) - 1 do
		local lookup = bit32.band(bit32.bxor(checksum, buffer.readu8(bytes, index)), 255)
		checksum = bit32.bxor(CRC32_TABLE[lookup], bit32.rshift(checksum, 8))
	end

	return bit32.bxor(checksum, 4294967295)
end

function ZecTexture.specifications(environment)
	local math = environment.math
	local pill = {x = 48, y = 24, width = 48, height = 24, radius = 24}
	local shadow = {x = 48, y = 48, width = 16, height = 16, radius = 10}
	local meshA = {{0.12, 0.18, 0.42, 0.55, 1}, {0.62, 0.05, 0.32, 0.4, 0.6},
		{0.88, 0.72, 0.4, 0.55, 0.9}, {0.35, 0.95, 0.5, 0.35, 0.55}}
	local meshB = {{0.85, 0.15, 0.36, 0.5, 0.95}, {0.2, 0.85, 0.45, 0.5, 0.85}, {0.55, 0.5, 0.3, 0.3, 0.35}}

	local function meshPixel(spots, x, y)
		local horizontal, vertical = (x + 0.5) / 256, (y + 0.5) / 160
		local strength = 0

		for _, spot in environment.ipairs(spots) do
			local dx, dy = (horizontal - spot[1]) / spot[3], (vertical - spot[2]) / spot[4]
			strength += spot[5] * math.exp(-(dx * dx + dy * dy))
		end

		strength = math.clamp(strength, 0, 1)
		local edge = ZecTexture._smooth(0, 0.2, horizontal) * ZecTexture._smooth(0, 0.2, 1 - horizontal)
			* ZecTexture._smooth(0, 0.2, vertical) * ZecTexture._smooth(0, 0.2, 1 - vertical)
		return 255, 255, 255, 255 * strength ^ 1.15 * edge
	end

	return {
		grain = {w = 128, h = 128, tile = true, px = function()
			return function(x, y)
				local noise = ZecTexture._noise(x, y, 3.3) * 0.7 + ZecTexture._noise(x * 0.5, y * 0.5, 9.1) * 0.3
				return 255, 255, 255, noise * noise * 64
			end
		end},
		discord = {w = 128, h = 104, px = function()
			-- Vrai logo Discord : path officiel rasterise hors-ligne, alpha 128x104 en base64
			local DATA = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP2+P"
				.. "TwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE+Pbz8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD0+Pz//////fAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAA3/////+/j08PAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAA/j8////////////9fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAF/////////////Pjy8A"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE+f7///"
				.. "/////////////98AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA3////////////////++fTwAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP5/v/////////////////////18AAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAF//////////////////////758vAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAPb9//////////////////////////3wAAAB8/P29/f39/r7+/r39/f39vPz8PAAAA3///////"
				.. "///////////////////fbw8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/n///"
				.. "////////////////////////////v9//////////////////////////////37///////////////////////////////58vAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPv///////////////////////////////////"
				.. "//////////////////////////////////////////////////////////////////+/DwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAK//////////////////////////////////////////////////////////////////"
				.. "//////////////////////////////////////+PAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAA/////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "//////////8/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD9//////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////////98PAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB/////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////38AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAH///////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////////y8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC/////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////vwAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAT///////////////////////////////////////////////"
				.. "////////////////////////////////////////////////////////////////////TwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAADf////////////////////////////////////////////////////////////////////////////"
				.. "///////////////////////////////////////fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAX///////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "//////////9/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/v////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////////+8PAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAf///////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////38AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AA/v////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////7w8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAf///////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////fwAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/v////////////////////////////////////////////////////////"
				.. "///////////////////////////////////////////////////////////////////vDwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAX///////////////////////////////////////////////////////////////////////////////////////"
				.. "//////////////////////////////////////9/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADf////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////98AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAX///////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////////18AAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAC/////////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////////////////////////////////zwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH///////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////LwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACP////////////////////////////////////"
				.. "//////////////////////////////////////////////////////////////////////////////////////////////+fAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAO//////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////+8PAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AABf////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////18AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAK//////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "////////rwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP////////////////////////////////////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////HwAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAF//////////////////////////////////////////////////////////////////////////////////////"
				.. "//////////////////////////////////////////////////9fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAr///////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////68AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA//////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////////////////////w8AAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAT///////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////////////////////////////////////////////XwAAAAAAAAAAAAAAAAAAAAAAAAAAAACf////"
				.. "///////////////////////////////////fby8AAAA/f9//////////////////////////////////////748/AAAAL2/P////"
				.. "//////////////////////////////////+fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAN//////////////////////////////////"
				.. "///vbwAAAAAAAAAAAH///////////////////////////////////48PAAAAAAAAAABf7///////////////////////////////"
				.. "/////+8AAAAAAAAAAAAAAAAAAAAAAAAAAAAf////////////////////////////////////7y8AAAAAAAAAAAAAAC/v////////"
				.. "//////////////////////9fAAAAAAAAAAAAAAAfz////////////////////////////////////y8AAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAF///////////////////////////////////+8vAAAAAAAAAAAAAAAAAC//////////////////////////////XwAAAAAA"
				.. "AAAAAAAAAAAP7///////////////////////////////////bwAAAAAAAAAAAAAAAAAAAAAAAAAAn///////////////////////"
				.. "////////////TwAAAAAAAAAAAAAAAAAAAH///////////////////////////48AAAAAAAAAAAAAAAAAAAA/////////////////"
				.. "//////////////////+fAAAAAAAAAAAAAAAAAAAAAAAAAADf/////////////////////////////////78AAAAAAAAAAAAAAAAA"
				.. "AAAAAN/////////////////////////vDwAAAAAAAAAAAAAAAAAAAACf/////////////////////////////////98AAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAD///////////////////////////////////TwAAAAAAAAAAAAAAAAAAAAAAX///////////////////////"
				.. "/38AAAAAAAAAAAAAAAAAAAAAAC///////////////////////////////////w8AAAAAAAAAAAAAAAAAAAAAAAA/////////////"
				.. "/////////////////////+8AAAAAAAAAAAAAAAAAAAAAAAAP////////////////////////HwAAAAAAAAAAAAAAAAAAAAAAAM//"
				.. "////////////////////////////////PwAAAAAAAAAAAAAAAAAAAAAAAH//////////////////////////////////rwAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAC//////////////////////98AAAAAAAAAAAAAAAAAAAAAAAAAj///////////////////////////////"
				.. "//9/AAAAAAAAAAAAAAAAAAAAAAAAn/////////////////////////////////9/AAAAAAAAAAAAAAAAAAAAAAAAAJ//////////"
				.. "////////////vwAAAAAAAAAAAAAAAAAAAAAAAABv/////////////////////////////////68AAAAAAAAAAAAAAAAAAAAAAAC/"
				.. "/////////////////////////////////28AAAAAAAAAAAAAAAAAAAAAAAAAf/////////////////////+PAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAD//////////////////////////////////zwAAAAAAAAAAAAAAAAAAAAAAAP//////////////////////////////"
				.. "////TwAAAAAAAAAAAAAAAAAAAAAAAAB//////////////////////38AAAAAAAAAAAAAAAAAAAAAAAAAP///////////////////"
				.. "////////////////AAAAAAAAAAAAAAAAAAAAAAAP//////////////////////////////////9/AAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AH//////////////////////rwAAAAAAAAAAAAAAAAAAAAAAAABP//////////////////////////////////8fAAAAAAAAAAAA"
				.. "AAAAAAAAAD///////////////////////////////////48AAAAAAAAAAAAAAAAAAAAAAAAAv/////////////////////+/AAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAH///////////////////////////////////z8AAAAAAAAAAAAAAAAAAAAAX///////////////////"
				.. "////////////////zwAAAAAAAAAAAAAAAAAAAAAAAADv//////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAr///////"
				.. "////////////////////////////XwAAAAAAAAAAAAAAAAAAAAB/////////////////////////////////////HwAAAAAAAAAA"
				.. "AAAAAAAAAAAAP////////////////////////08AAAAAAAAAAAAAAAAAAAAAAA////////////////////////////////////9/"
				.. "AAAAAAAAAAAAAAAAAAAAAH////////////////////////////////////9/AAAAAAAAAAAAAAAAAAAAAACf////////////////"
				.. "////////vwAAAAAAAAAAAAAAAAAAAAAAX////////////////////////////////////38AAAAAAAAAAAAAAAAAAAAAv///////"
				.. "/////////////////////////////+8fAAAAAAAAAAAAAAAAAAAAL///////////////////////////PwAAAAAAAAAAAAAAAAAA"
				.. "AA/v////////////////////////////////////vwAAAAAAAAAAAAAAAAAAAAC/////////////////////////////////////"
				.. "/78AAAAAAAAAAAAAAAAAAA/P///////////////////////////fDwAAAAAAAAAAAAAAAAAAn///////////////////////////"
				.. "//////////+/AAAAAAAAAAAAAAAAAAAAAL///////////////////////////////////////58AAAAAAAAAAAAAAAAAn///////"
				.. "///////////////////////PDwAAAAAAAAAAAAAAAF///////////////////////////////////////78AAAAAAAAAAAAAAAAA"
				.. "AAAAz////////////////////////////////////////58PAAAAAAAAAAAAD6/////////////////////////////////PHwAA"
				.. "AAAAAAAAAACP////////////////////////////////////////3wAAAAAAAAAAAAAAAAAAAAD/////////////////////////"
				.. "/////////////////99fAAAAAAAAD1/v///////////////////////////////////vfw8AAAAAAABPz///////////////////"
				.. "////////////////////////AAAAAAAAAAAAAAAAAAAAAP/////////////////////////////////////////////vr39/f6/v"
				.. "/////////////////////////////////////////79/f3+f3/////////////////////////////////////////////8AAAAA"
				.. "AAAAAAAAAAAAAAAA////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////wAAAAAAAAAAAAAAAAAAAAD/////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////////////////AAAAAAAAAAAAAAAAAAAAAP//////////////////////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "//////8AAAAAAAAAAAAAAAAAAAAA////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////wAAAAAAAAAAAAAAAAAAAAD/"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "////////////////////////////////////////////////AAAAAAAAAAAAAAAAAAAAAP//////////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "//////////////////8AAAAAAAAAAAAAAAAAAAAA////////////////////////////////////////////////////////////"
				.. "/////////////////////////////////////////////////////////////////////////////////////////wAAAAAAAAAA"
				.. "AAAAAAAAAADf////////////////////////////////////////////////////////////////////////////////////////"
				.. "///////////////////////////////////////////////////////////fAAAAAAAAAAAAAAAAAAAAAL//////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "/////////////////////////////78AAAAAAAAAAAAAAAAAAAAAv///////////////////////////////////////////////"
				.. "////////////////////////////////////////////////////////////////////////////////////////////////////"
				.. "vwAAAAAAAAAAAAAAAAAAAAC///////////////////////////////////+v3///////////////////////////////////////"
				.. "/////////////////////////////////9+v//////////////////////////////////+/AAAAAAAAAAAAAAAAAAAAAI//////"
				.. "///////////////////////////vXwAAT7//////////////////////////////////////////////////////////////////"
				.. "/68/AABv/////////////////////////////////38AAAAAAAAAAAAAAAAAAAAAT////////////////////////////////68P"
				.. "AAAAAB9/3///////////////////////////////////////////////////////////338fAAAAAA/f////////////////////"
				.. "////////////TwAAAAAAAAAAAAAAAAAAAAAAL8///////////////////////////////+9/DwAAAAAAL4/f////////////////"
				.. "///////////////////////////////////fjy8AAAAAAA9/7///////////////////////////////zy8AAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAD4/////////////////////////////////fXw8AAAAAAAAvb6//////////////////////////////////////////"
				.. "/79vLwAAAAAAAA9/7////////////////////////////////48PAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD/f////////////////"
				.. "////////////////738PAAAAAAAAAAAvb5/P/////////////////////////////8+fbz8AAAAAAAAAAB9/7///////////////"
				.. "/////////////////98/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA9///////////////////////////////////+fPwAAAAAA"
				.. "AAAAAAAAHz9vf4+/v7+/v7+/v7+/n39vPy8AAAAAAAAAAAAAAD+f//////////////////////////////////9/DwAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAvv/////////////////////////////////9/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAn/////////////////////////////////+/LwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "X9//////////////////////////////7w8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAf7///////"
				.. "///////////////////////fXwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD3/v////////////////////////"
				.. "//9/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB////////////////////////////vfwAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA9/7///////////////////////3w8AAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/v///////////////////////vfw8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAPf+////////////////////9PAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAF/////////////////////vfw8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD3/f////"
				.. "////////////vwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAL/////////////////ffw8A"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABfv////////////+8fAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH+////////////+/XwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH4/v////////bwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAb////////++PHwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAABPn+///78AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAv///759P"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD0+fDwAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAfn08AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
				.. "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=="
			local lookup, alpha = {}, {}
			do
				local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
				for i = 1, #chars do lookup[string.sub(chars, i, i)] = i - 1 end
			end
			local acc, accbits, oi = 0, 0, 0
			for i = 1, #DATA do
				local c = string.sub(DATA, i, i)
				if c ~= "=" then
					acc = acc * 64 + lookup[c]
					accbits += 6
					if accbits >= 8 then
						accbits -= 8
						oi += 1
						alpha[oi] = math.floor(acc / (2 ^ accbits)) % 256
						acc %= 2 ^ accbits
					end
				end
			end
			return function(x, y)
				return 255, 255, 255, alpha[y * 128 + x + 1] or 0
			end
		end},
		glow = {w = 256, h = 256, px = function()
			return function(x, y)
				local distance = math.sqrt(((x + 0.5) / 128 - 1) ^ 2 + ((y + 0.5) / 128 - 1) ^ 2)
				return 255, 255, 255, math.max(0, 1 - distance) ^ 2.3 * 255
			end
		end},
		vignette = {w = 256, h = 256, px = function()
			return function(x, y)
				local dx, dy = (x + 0.5) / 128 - 1, (y + 0.5) / 128 - 1
				return 0, 0, 0, ZecTexture._smooth(0.45, 1.35, math.sqrt(dx * dx * 0.8 + dy * dy)) * 255
			end
		end},
		knob = {w = 128, h = 128, px = function()
			return function(x, y)
				local dx, dy = x + 0.5 - 64, y + 0.5 - 64
				local distance = math.sqrt(dx * dx + dy * dy)
				local alpha = math.clamp(63 - distance + 0.5, 0, 1)
				local brightness = (1 - 0.2 * ((dy + 63) / 126)) * (1 - 0.14 * math.clamp((distance - 52) / 11, 0, 1))
				local glowX, glowY = (dx + 14) / 34, (dy + 30) / 22
				local highlight = math.max(0, 1 - (glowX * glowX + glowY * glowY))
				brightness = math.min(1, brightness + 0.1 * highlight ^ 1.5)
				return 255 * brightness, 255 * brightness, 255 * brightness, 255 * alpha
			end
		end},
		pillfill = {w = 96, h = 48, px = function()
			return function(x, y)
				return 255, 255, 255, 255 * ZecTexture._coverage(ZecTexture._distance(x + 0.5, y + 0.5, pill))
			end
		end},
		trackshade = {w = 96, h = 48, px = function()
			return function(x, y)
				local distance = ZecTexture._distance(x + 0.5, y + 0.5, pill)
				local inside, coverage, vertical = -distance, ZecTexture._coverage(distance), (y + 0.5) / 48
				local gradient = math.clamp(1.15 - 1.6 * vertical, 0, 1)
				local alpha = 0.55 * (1 - ZecTexture._smooth(0, 11, inside)) * gradient
					+ 0.16 * (1 - ZecTexture._smooth(0, 5, inside))
				alpha = math.clamp(alpha, 0, 0.7)
				local shade = 0.1 * (1 - ZecTexture._smooth(0, 5, inside)) * math.clamp((vertical - 0.5) * 3, 0, 1)
				local combined = alpha + shade * (1 - alpha)
				local color = combined > 0 and 255 * shade * (1 - alpha) / combined or 0
				return color, color, color, 255 * combined * coverage
			end
		end},
		dots = {w = 24, h = 24, tile = true, px = function()
			return function(x, y)
				local distance = math.sqrt((x + 0.5 - 12) ^ 2 + (y + 0.5 - 12) ^ 2)
				return 255, 255, 255, 255 * math.clamp(1.25 - distance, 0, 1)
			end
		end},
		grid = {w = 40, h = 40, tile = true, px = function()
			return function(x, y) return 255, 255, 255, (x == 0 or y == 0) and 255 or 0 end
		end},
		diag = {w = 20, h = 20, tile = true, px = function()
			return function(x, y)
				local position = (x + y) % 10 / 10
				return 255, 255, 255, 255 * (1 - ZecTexture._smooth(0.12, 0.3, math.abs(position - 0.06) * 2))
			end
		end},
		crosses = {w = 32, h = 32, tile = true, px = function()
			return function(x, y)
				local dx, dy = math.abs(x + 0.5 - 16), math.abs(y + 0.5 - 16)
				local alpha = (dx < 0.9 and dy < 4.2 or dy < 0.9 and dx < 4.2) and 255 or 0
				return 255, 255, 255, alpha
			end
		end},
		scan = {w = 4, h = 4, tile = true, px = function()
			return function(_, y) return 255, 255, 255, y == 0 and 255 or 0 end
		end},
		stripes = {w = 32, h = 32, tile = true, px = function()
			return function(x, y)
				local brightness = math.sin((x + y) / 16 * 3.141592653589793 * 2) * 0.5 + 0.5
				return 255, 255, 255, 255 * brightness * brightness
			end
		end},
		checker = {w = 16, h = 16, tile = true, px = function()
			return function(x, y)
				local brightness = (math.floor(x / 8) + math.floor(y / 8)) % 2 == 0 and 74 or 52
				return brightness, brightness, brightness + 4, 255
			end
		end},
		meshA = {w = 256, h = 160, px = function() return function(x, y) return meshPixel(meshA, x, y) end end},
		meshB = {w = 256, h = 160, px = function() return function(x, y) return meshPixel(meshB, x, y) end end},
		shadow9 = {w = 96, h = 96, slice = environment.Rect.new(40, 40, 56, 56), px = function()
			return function(x, y)
				local distance = ZecTexture._distance(x + 0.5, y + 0.5, shadow)
				return 0, 0, 0, 255 * (1 / (1 + math.exp(distance / 4.6))) * 0.9
			end
		end},
	}
end

function ZecTexture._smooth(minimum, maximum, value)
	local progress = math.clamp((value - minimum) / (maximum - minimum), 0, 1)
	return progress * progress * (3 - 2 * progress)
end

function ZecTexture._distance(x, y, shape)
	local dx = math.abs(x - shape.x) - (shape.width - shape.radius)
	local dy = math.abs(y - shape.y) - (shape.height - shape.radius)
	local outsideX, outsideY = math.max(dx, 0), math.max(dy, 0)
	return math.sqrt(outsideX * outsideX + outsideY * outsideY) + math.min(math.max(dx, dy), 0) - shape.radius
end

function ZecTexture._coverage(distance)
	return math.clamp(0.5 - distance, 0, 1)
end

function ZecTexture._noise(x, y, seed)
	local value = math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453
	return value - math.floor(value)
end

function ZecTexture._radiusSpecification(environment, kind, radius)
	local padding = radius + 4
	local size = math.max(64, 2 * padding + 24)
	local center = size / 2
	local scale = size / 64
	local shape = {x = center, y = center, width = center, height = center, radius = radius}
	local rim = {x = center, y = center, width = center - 0.6, height = center - 0.6, radius = radius}

	local renderers = {
		rim9 = function(x, y)
			local distance = ZecTexture._distance(x + 0.5, y + 0.5, rim)
			local edge = math.clamp(1 - math.abs(distance + 0.5) / 1.05, 0, 1)
			local vertical = 0.95 - 0.86 * ZecTexture._smooth(0, size, y + 0.5)
			local horizontal = 0.75 + 0.25 * (1 - math.abs(x + 0.5 - center) / center)
			return 255, 255, 255, 255 * edge * vertical * horizontal
		end,
		gloss9 = function(x, y)
			local distance = ZecTexture._distance(x + 0.5, y + 0.5, shape)
			local coverage = ZecTexture._coverage(distance)
			local top = 1 - ZecTexture._smooth(0, 34 * scale, y + 0.5)
			local edge = (1 - ZecTexture._smooth(0, 2.4, -distance)) * top
			return 255, 255, 255, 255 * (0.2 * top + 0.16 * edge) * coverage
		end,
		tile9 = function(x, y)
			local distance = ZecTexture._distance(x + 0.5, y + 0.5, shape)
			local coverage = ZecTexture._coverage(distance)
			local brightness = 1 - 0.24 * ZecTexture._smooth(0, size, y + 0.5)
			brightness = math.min(1, brightness + 0.16 * (1 - ZecTexture._smooth(0, 3.2, y + 0.5)))
				* (1 - 0.1 * (1 - ZecTexture._smooth(0, 3, -distance)) * ZecTexture._smooth(size * 0.47, size, y + 0.5))
			return 255 * brightness, 255 * brightness, 255 * brightness, 255 * coverage
		end,
		plate9 = function(x, y)
			local distance = ZecTexture._distance(x + 0.5, y + 0.5, shape)
			local brightness = 1 - 0.1 * ZecTexture._smooth(0, size, y + 0.5)
			return 255 * brightness, 255 * brightness, 255 * brightness, 255 * ZecTexture._coverage(distance)
		end,
	}

	local pixel = renderers[kind] or renderers.plate9
	return {w = size, h = size, slice = environment.Rect.new(padding, padding, size - padding, size - padding),
		px = function() return pixel end}
end

function ZecTexture.create(environment, utility, refresh)
	local texture = {
		cache = {}, folder = "ZecUI/zec/tex", version = "v10", specs = ZecTexture.specifications(environment),
		buckets = table.clone(TEXTURE_BUCKETS), kinds = {rim9 = 14, gloss9 = 14, tile9 = 15, plate9 = 14},
		tracked = utility.newReg(),
	}

	function texture.resolve(kind, radius)
		return ZecTexture.resolve(utility, kind, radius, texture.buckets)
	end

	function texture.get(name)
		if texture.cache[name] ~= nil then
			return texture.cache[name] or nil
		end

		texture.cache[name] = false
		local specification = texture.specs[name]

		if not specification then
			local kind, radius = environment.string.match(name, "^(%a+%d)@(%d+)$")

			if kind and texture.kinds[kind] then
				specification = ZecTexture._radiusSpecification(environment, kind, environment.tonumber(radius))
				texture.specs[name] = specification
			end
		end

		if not specification then
			return nil
		end

		local ok, asset = environment.pcall(function()
			if not environment.writefile or not environment.getcustomasset or not environment.buffer then
				return nil
			end

			if environment.isfolder and environment.makefolder then
				for _, folder in {"ZecUI", "ZecUI/zec", texture.folder} do
					if not environment.isfolder(folder) then
						environment.makefolder(folder)
					end
				end
			end

			local path = texture.folder .. "/" .. environment.string.gsub(name, "@", "_r") .. "_" .. texture.version .. ".png"

			if not (environment.isfile and environment.isfile(path)) then
				environment.writefile(path, ZecTexture.encode(environment, specification.w, specification.h, specification.px()))
			end

			return environment.getcustomasset(path)
		end)

		if ok and asset then
			texture.cache[name] = asset
		end

		return texture.cache[name] or nil
	end

	function texture.image(parent, kind, properties)
		properties = properties or {}
		local trackedKind = texture.kinds[kind] and kind or nil
		local base, name, sliceScale

		if trackedKind then
			base = texture.kinds[trackedKind] * (properties.SliceScale or 0.5)
			name, sliceScale = texture.resolve(trackedKind, base)
		end

		name = name or kind
		local asset = texture.get(name)

		if not asset then
			return nil
		end

		local specification = texture.specs[name]
		local image = environment.Instance.new("ImageLabel")
		image.Name = properties.Name or "Tex_" .. kind
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = asset

		if specification.slice then
			image.ScaleType = environment.Enum.ScaleType.Slice
			image.SliceCenter = specification.slice
			image.SliceScale = sliceScale or properties.SliceScale or 0.5
		end

		if not specification.slice and specification.tile then
			image.ScaleType = environment.Enum.ScaleType.Tile
			image.TileSize = environment.UDim2.fromOffset(specification.w, specification.h)
		end

		for key, value in environment.pairs(properties) do
			if key ~= "Name" and key ~= "SliceScale" and key ~= "Parent" then
				image[key] = value
			end
		end

		image.Parent = parent

		if trackedKind then
			texture.tracked[image] = {kind = trackedKind, base = base}
		end

		return image
	end

	function texture.retarget(image)
		local tracked = texture.tracked[image]

		if not tracked then
			return
		end

		local name, scale = texture.resolve(tracked.kind, tracked.base)
		local asset = texture.get(name)
		local specification = texture.specs[name]

		if asset and specification then
			image.Image = asset
			image.SliceCenter = specification.slice
			image.SliceScale = scale
		end
	end

	function texture.setRadius()
		refresh.run("texradius", texture.retarget, function()
			for image in environment.pairs(texture.tracked) do
				texture.retarget(image)
			end
		end)
	end

	function texture.cleanup()
		environment.pcall(function()
			if not environment.listfiles or not environment.delfile or not environment.isfolder
				or not environment.isfolder(texture.folder) then
				return
			end

			for _, path in environment.ipairs(environment.listfiles(texture.folder)) do
				if path:match("_v%d+%.png$") and not path:match("_" .. texture.version .. "%.png$") then
					environment.pcall(environment.delfile, path)
				end
			end
		end)
	end

	function texture.preload()
		if texture.preloading then
			return
		end

		texture.preloading = true
		texture.cleanup()
		environment.task.spawn(function()
			for name in environment.pairs(texture.specs) do
				environment.pcall(texture.get, name)
				environment.task.wait()
			end

			for kind in environment.pairs(texture.kinds) do
				for _, radius in environment.ipairs(texture.buckets) do
					environment.pcall(texture.get, kind .. "@" .. radius)
					environment.task.wait()
				end
			end
		end)
	end

	table.insert(refresh.full, texture.retarget)
	return texture
end

end -- ZecTexture private scope

local ZecWidgets = {}

function ZecWidgets.install(environment, zec)
	local utility = zec.U
	local theme = zec.Theme
	local font = zec.Font
	local icons = zec.Icons
	local textures = zec.Tex

	function zec.label(options)
		local label = utility.new("TextLabel", {
			BackgroundTransparency = 1, FontFace = options.Font or font.Medium(), TextSize = options.Size or 14,
			Text = options.Text or "", TextXAlignment = options.AlignX or environment.Enum.TextXAlignment.Left,
			TextYAlignment = options.AlignY or environment.Enum.TextYAlignment.Center,
			TextTruncate = options.Truncate and environment.Enum.TextTruncate.AtEnd or environment.Enum.TextTruncate.None,
			TextWrapped = options.Wrap or false, RichText = options.Rich or false,
			Size = options.Box or environment.UDim2.new(1, 0, 0, 18), Position = options.Pos or environment.UDim2.new(),
			AnchorPoint = options.Anchor or environment.Vector2.zero, AutomaticSize = options.Auto or environment.Enum.AutomaticSize.None,
			ZIndex = options.Z or 1, Name = options.Name or "Label", Parent = options.Parent,
		})
		theme.bind(label, "TextColor3", options.Color or "Text")
		return label
	end

	function zec.icon(options)
		local size = options.Size or 18
		local icon = utility.new("ImageLabel", {
			BackgroundTransparency = 1, Size = environment.UDim2.fromOffset(size, size),
			Position = options.Pos or environment.UDim2.new(), AnchorPoint = options.Anchor or environment.Vector2.zero,
			Visible = false, ZIndex = options.Z or 1, Name = options.Name or "Icon", Parent = options.Parent,
		})
		theme.bind(icon, "ImageColor3", options.Color or "Text")
		icons.apply(icon, options.Icon)
		return icon
	end

	function zec.tile(parent, options)
		local image = textures.image(parent, options.Tex or "tile9", {
			Name = options.Name or "Tile", Size = options.Size or environment.UDim2.fromOffset(30, 30),
			Position = options.Pos or environment.UDim2.new(), AnchorPoint = options.Anchor or environment.Vector2.zero,
			SliceScale = options.SliceScale or 0.5, ImageTransparency = options.Alpha or 0, ZIndex = options.Z or 1,
		})

		if image then
			theme.bind(image, "ImageColor3", options.Color or "Accent")
			return image, true
		end

		local frame = utility.new("Frame", {
			Name = options.Name or "Tile", Size = options.Size or environment.UDim2.fromOffset(30, 30),
			Position = options.Pos or environment.UDim2.new(), AnchorPoint = options.Anchor or environment.Vector2.zero,
			BorderSizePixel = 0, BackgroundTransparency = options.Alpha or 0, ZIndex = options.Z or 1, Parent = parent,
		})
		utility.corner(frame, options.Radius or environment.math.floor(15 * (options.SliceScale or 0.5) + 0.5))
		theme.bind(frame, "BackgroundColor3", options.Color or "Accent")
		return frame, false
	end

	function zec.keyName(key)
		if environment.typeof(key) ~= "EnumItem" then return "None" end
		if key.EnumType == environment.Enum.UserInputType then
			if key == environment.Enum.UserInputType.MouseButton1 then return "MB1" end
			if key == environment.Enum.UserInputType.MouseButton2 then return "MB2" end
			if key == environment.Enum.UserInputType.MouseButton3 then return "MB3" end
			return "None"
		end
		local names = {LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl", LeftAlt = "LAlt",
			RightAlt = "RAlt", Backquote = "`", Return = "Enter", F13 = "MB4", F14 = "MB5"}
		return names[key.Name] or key.Name
	end

	function zec.keyHeld(key)
		if environment.typeof(key) ~= "EnumItem" then return false end
		local ok, held = environment.pcall(function()
			if key.EnumType == environment.Enum.UserInputType then return zec.Services.UserInputService:IsMouseButtonPressed(key) end
			return zec.Services.UserInputService:IsKeyDown(key)
		end)
		return ok and held or false
	end

	function zec.bindHit(window, event, key, processed)
		if environment.typeof(key) ~= "EnumItem" then return false end
		if key.EnumType == environment.Enum.UserInputType then
			if event.UserInputType ~= key or processed then return false end
			if window and window.PointerOverUI and window:PointerOverUI() then return false end
			return true
		end
		return event.UserInputType == environment.Enum.UserInputType.Keyboard and event.KeyCode == key
	end

	function zec.bindChip(window, parent, key, onChanged, order)
		local chip = utility.new("TextButton", {Name = "Bind", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = environment.UDim2.fromOffset(36, 26), LayoutOrder = order or 5, ZIndex = 3, Parent = parent})
		local base = utility.new("Frame", {Name = "Base", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0,
			BackgroundColor3 = environment.Color3.fromRGB(6, 7, 10), ZIndex = 3, Parent = chip})
		utility.corner(base, 7)
		local white = environment.Color3.new(1, 1, 1)
		local baseStroke = utility.stroke(base, white, 1, 0.9)
		theme.bind(baseStroke, "Color", "Glass")
		local face = utility.new("Frame", {Name = "Face", Size = environment.UDim2.new(1, 0, 0, 23), BorderSizePixel = 0, ZIndex = 4, Parent = chip})
		theme.bind(face, "BackgroundColor3", "Elevated")
		utility.corner(face, 7)
		utility.new("UIGradient", {Color = environment.ColorSequence.new(white, environment.Color3.fromRGB(196, 199, 208)), Rotation = 90, Parent = face})
		local faceStroke = utility.stroke(face, white, 1, 0.82)
		theme.bind(faceStroke, "Color", "Glass")
		local label = zec.label({Parent = face, Text = "", Font = font.Semi(), Size = 12, Box = environment.UDim2.fromScale(1, 1),
			AlignX = environment.Enum.TextXAlignment.Center, Color = "Muted", Z = 5})
		local bind = {Key = key, Chip = chip}
		local listening, pulse, hovering = false, nil, false
		local function update()
			local text = environment.typeof(bind.Key) == "EnumItem" and zec.keyName(bind.Key) or "—"
			chip.Size = environment.UDim2.fromOffset(math.max(34, math.floor((utf8.len(text) or #text) * 7.4 + 18)), 26)
			label.Text = text
		end
		update()
		local function stop()
			listening = false
			environment.task.defer(function() if not listening then window.Listening = false end end)
			if pulse then pulse:Cancel(); pulse = nil end
			zec.paint(faceStroke, "Color", "Glass", "Quick")
			zec.Motion.tween(faceStroke, "Quick", {Transparency = hovering and 0.6 or 0.82})
			zec.paint(baseStroke, "Color", "Glass", "Quick")
			zec.Motion.tween(baseStroke, "Quick", {Transparency = 0.9})
			zec.paint(label, "TextColor3", bind.Key and "Text" or "Faint", "Quick")
			update()
		end
		zec.paint(label, "TextColor3", bind.Key and "Text" or "Faint", environment.TweenInfo.new(0))
		bind.Set = function(value, silent)
			bind.Key = value
			if listening then update() else stop() end
			if not silent then zec.safe(onChanged, value) end
		end
		chip.MouseEnter:Connect(function()
			hovering = true
			if not listening then zec.Motion.tween(faceStroke, "Quick", {Transparency = 0.6}) end
		end)
		utility.leave(chip, function()
			hovering = false
			if not listening then zec.Motion.tween(faceStroke, "Quick", {Transparency = 0.82}) end
			zec.Motion.tween(face, "Quick", {Position = environment.UDim2.fromOffset(0, 0), Size = environment.UDim2.new(1, 0, 0, 23)})
		end)
		chip.MouseButton1Down:Connect(function() zec.Motion.tween(face, "Quick", {Position = environment.UDim2.fromOffset(0, 2), Size = environment.UDim2.new(1, 0, 0, 21)}) end)
		chip.MouseButton1Up:Connect(function() zec.Motion.tween(face, "PopSmall", {Position = environment.UDim2.fromOffset(0, 0), Size = environment.UDim2.new(1, 0, 0, 23)}) end)
		chip.MouseButton2Click:Connect(function()
			if listening or bind.Key == nil or environment.os.clock() - (bind.BoundAt or 0) < 0.3 then return end
			zec.Sound.play("tick")
			bind.Key = nil
			stop()
			zec.safe(onChanged, nil)
		end)
		chip.MouseButton1Click:Connect(function()
			if listening or environment.os.clock() - (bind.BoundAt or 0) < 0.3 then return end
			zec.Sound.play("click")
			listening = true
			label.Text = zec.tr("Press") .. " …"
			chip.Size = environment.UDim2.fromOffset(66, 26)
			zec.paint(label, "TextColor3", "Accent", "Quick")
			zec.paint(faceStroke, "Color", "Accent", "Quick")
			zec.paint(baseStroke, "Color", "Accent", "Quick")
			zec.Motion.tween(baseStroke, "Quick", {Transparency = 0.55})
			local info = environment.TweenInfo.new(0.55, environment.Enum.EasingStyle.Sine, environment.Enum.EasingDirection.InOut, -1, true)
			pulse = zec.Services.TweenService:Create(faceStroke, info, {Transparency = 0.15})
			pulse:Play()
			environment.task.defer(function() window.Listening = true end)
		end)
		utility.connect(zec.Services.UserInputService.InputBegan, function(event)
			if not listening or not window.Listening then return end
			local value
			if event.UserInputType == environment.Enum.UserInputType.Keyboard then
				if event.KeyCode == environment.Enum.KeyCode.Escape then stop(); return end
				if event.KeyCode == environment.Enum.KeyCode.Backspace or event.KeyCode == environment.Enum.KeyCode.Delete then
					bind.Key = nil
					stop()
					zec.safe(onChanged, nil)
					return
				end
				value = event.KeyCode
			end
			if event.UserInputType == environment.Enum.UserInputType.Touch then stop(); return end
			if event.UserInputType == environment.Enum.UserInputType.MouseButton1 or event.UserInputType == environment.Enum.UserInputType.MouseButton2
				or event.UserInputType == environment.Enum.UserInputType.MouseButton3 then
				value = event.UserInputType
				bind.BoundAt = environment.os.clock()
			end
			if value then
				bind.Key = value
				stop()
				zec.Sound.play("tick")
				zec.safe(onChanged, value)
			end
		end, window.Conns)
		return bind
	end

	function zec.field(parent, options)
		local field = utility.new(options.Class or "Frame", {Name = options.Name or "Field", Size = options.Size,
			BorderSizePixel = 0, LayoutOrder = options.Order or 10, ZIndex = options.Z or 2, Parent = parent})
		if options.Class == "TextButton" then field.Text, field.AutoButtonColor = "", false end
		theme.bind(field, "BackgroundColor3", "Elevated")
		utility.corner(field, options.Radius or 8)
		local white = environment.Color3.new(1, 1, 1)
		utility.new("UIGradient", {Color = environment.ColorSequence.new(white, environment.Color3.fromRGB(190, 193, 202)), Rotation = 90, Parent = field})
		local stroke = utility.stroke(field, white, 1, 0.84)
		theme.bind(stroke, "Color", "Glass")
		return field, stroke
	end

	function zec.paint(object, property, role, preset)
		local properties = theme.registry[object]

		if not properties then
			properties = {}
			theme.registry[object] = properties
		end

		properties[property] = role
		zec.Motion.tween(object, preset or "Base", {[property] = theme.resolve(role)})
	end
end

local ZecSection = {}
local ZecTab = {}
local ZecWindow = {}

local BACKGROUND_PATTERNS = {
	Grid = {tex = "grid", alpha = 0.955}, Dots = {tex = "dots", alpha = 0.9},
	Diagonal = {tex = "diag", alpha = 0.965}, Crosses = {tex = "crosses", alpha = 0.93},
	Scanlines = {tex = "scan", alpha = 0.955},
}

function ZecWindow.initialize(environment, zec, options)
	options = options or {}
	local window = setmetatable({}, zec.WindowClass)
	window.Tabs = {}
	window.TabList = {}
	window.Groups = {}
	window.Conns = {}
	window.Popups = {}
	window.Floats = {}
	window.Key = options.Key or environment.Enum.KeyCode.RightControl
	window.Size = options.Size or environment.Vector2.new(860, 620)
	window.MinSize = options.MinSize or environment.Vector2.new(660, 420)
	window.IsOpen = false
	window.FloatZ = 10
	window.Initial = environment.string.sub(environment.tostring(options.Initial or environment.string.sub(options.Title or "N", 1, 1)), 1, 3)
	window.LogoAsset = options.Logo
	window.LogoGlow = options.LogoGlow

	table.insert(zec.Windows, window)
	zec.U.startSweep()

	local guiName = options.GuiName or "ZecUI"
	local state = zec.Store.new(options.StateFile or "ZecUI/zec/ui_" .. guiName .. ".json")
	window.State = state
	window.StateDefaults = environment.type(options.StateDefaults) == "table" and options.StateDefaults or nil
	ZecWindow._mergeDefaults(environment, zec.Services.HttpService, state, options.StateDefaults)

	local savedSize = state.get("size", nil)

	if environment.type(savedSize) == "table" and environment.tonumber(savedSize[1]) and environment.tonumber(savedSize[2]) then
		window.Size = environment.Vector2.new(
			environment.math.max(window.MinSize.X, environment.tonumber(savedSize[1])),
			environment.math.max(window.MinSize.Y, environment.tonumber(savedSize[2]))
		)
	end

	ZecWindow._applyTheme(environment, zec.Theme, window, state, options)
	zec.U.setRadius(environment.tonumber(state.get("radius", options.Radius or 1)) or 1)
	zec.Font.setFamily(state.get("font", options.Font or "Builder Sans"))
	zec.Font.setScale(environment.tonumber(state.get("textScale", 1)) or 1)
	zec.Sound.enabled = state.get("sounds", true) ~= false
	zec.Sound.volume = environment.tonumber(state.get("volume", 0.5)) or 0.5
	zec.Motion.enabled = state.get("motion", true) ~= false

	window.DefaultScale = environment.math.clamp(environment.tonumber(options.Scale) or 1, 0.6, 1.5)
	window.UserScale = environment.math.clamp(environment.tonumber(state.get("scale", window.DefaultScale)) or window.DefaultScale, 0.6, 1.5)
	window.BlurEnabled = state.get("blur", options.Blur == true) == true
	window.BgStyle = state.get("bgStyle", options.Background or "Aurora")
	window.CardStyle = state.get("cardStyle", options.CardStyle or "Glass")
	window.BgIntensity = environment.math.clamp(environment.tonumber(state.get("bgIntensity", 1)) or 1, 0, 1.5)
	window.Opacity = environment.math.clamp(environment.tonumber(state.get("opacity", 0.93)) or 0.93, 0.5, 1) -- fond legerement transparent par defaut
	window.TooltipsOn = state.get("tooltips", true) ~= false
	window.LauncherOn = state.get("launcher", options.Launcher ~= false) ~= false
	window.BaseSize = window.Size
	window.AutoFit = state.get("autoFit", options.AutoFit ~= false) ~= false
	window.ScaleHooks = {}
	window.ScreenFactor = 1
	window.OverlayScale = 1

	local forceTouch = false
	environment.pcall(function()
		forceTouch = environment.getgenv().ZEC_FORCE_TOUCH == true
	end)

	local input = zec.Services.UserInputService
	window.IsTouch = forceTouch or input.TouchEnabled and not input.KeyboardEnabled

	if window.IsTouch then
		window.LauncherOn = true
	end

	local touchSize = state.get("touchSize", nil)

	if window.IsTouch and environment.type(touchSize) == "table"
		and environment.tonumber(touchSize[1]) and environment.tonumber(touchSize[2]) then
		window.TouchSize = environment.Vector2.new(environment.tonumber(touchSize[1]), environment.tonumber(touchSize[2]))
	end

	return window
end

function ZecWindow.createRoot(environment, zec, window, options)
	local utility = zec.U
	local textures = zec.Tex
	local guiName = options.GuiName or "ZecUI"

	zec.Icons.load()
	zec.Sound.preload()
	textures.preload()

	local gui = utility.new("ScreenGui", {
		Name = guiName, IgnoreGuiInset = true, ResetOnSpawn = false,
		ZIndexBehavior = environment.Enum.ZIndexBehavior.Sibling, DisplayOrder = 999999,
	})
	utility.protect(gui)
	gui.Parent = options.Parent or utility.hostGui()
	window.Gui = gui

	local parking = utility.new("ScreenGui", {Name = guiName .. "_Parked", Enabled = false, ResetOnSpawn = false})
	utility.protect(parking)
	parking.Parent = gui.Parent
	window.Parking = parking
	zec.Sound.host = gui

	local position = environment.UDim2.fromScale(0.5, 0.5)
	local saved = window.State.get(window.IsTouch and "touchPos" or "winPos", nil)

	if environment.type(saved) == "table" and environment.tonumber(saved[1]) and environment.tonumber(saved[2]) then
		position = environment.UDim2.new(0.5, environment.math.floor(environment.tonumber(saved[1])),
			0.5, environment.math.floor(environment.tonumber(saved[2])))
	end

	local root = utility.new("Frame", {
		Name = "Root", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = position,
		Size = environment.UDim2.fromOffset(window.Size.X, window.Size.Y),
		BackgroundTransparency = 1, Visible = false, ZIndex = 1, Parent = gui,
	})
	window.Root = root
	window.Scale = utility.new("UIScale", {Parent = root})
	window.WindowShadow = textures.image(root, "shadow9", {
		Name = "WindowShadow", Position = environment.UDim2.fromOffset(-40, -30),
		Size = environment.UDim2.new(1, 80, 1, 90), SliceScale = 1.2, ImageTransparency = 0.45, ZIndex = 0,
	})

	local canvas = utility.new("CanvasGroup", {
		Name = "Window", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0,
		GroupTransparency = 1, BackgroundTransparency = 1 - window.Opacity, ZIndex = 1, Parent = root,
	})
	zec.Theme.bind(canvas, "BackgroundColor3", "Background")
	utility.corner(canvas, 14)
	window.Win = canvas
end

function ZecWindow.createContent(environment, zec, window, options)
	local utility, theme, textures = zec.U, zec.Theme, zec.Tex
	local gui, canvas = window.Gui, window.Win
	window:_buildBackdrop()
	window:_buildSidebar(options)

	local width = window.SidebarWidth
	local main = utility.new("Frame", {
		Name = "Main", Position = environment.UDim2.fromOffset(width, 0), Size = environment.UDim2.new(1, -width, 1, 0),
		BackgroundTransparency = 1, ZIndex = 1, Parent = canvas,
	})
	window.Main = main
	local header = utility.new("Frame", {
		Name = "Header", Size = environment.UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, Parent = main,
	})
	window.Header = header
	window.HeaderTitle = zec.label({Parent = header, Text = "", Font = zec.Font.Bold(), Size = 21,
		Pos = environment.UDim2.fromOffset(24, 13), Box = environment.UDim2.new(1, -110, 0, 26), Truncate = true})
	window.HeaderDesc = zec.label({Parent = header, Text = "", Font = zec.Font.Medium(), Size = 12,
		Pos = environment.UDim2.fromOffset(24, 39), Box = environment.UDim2.new(1, -110, 0, 14), Color = "Muted", Truncate = true})

	local line = utility.new("Frame", {Name = "Line", Position = environment.UDim2.fromOffset(20, 63), Size = environment.UDim2.new(1, -40, 0, 1),
		BorderSizePixel = 0, BackgroundTransparency = 0.88, Parent = header})
	theme.bind(line, "BackgroundColor3", "Glass")
	local keypoint = environment.NumberSequenceKeypoint.new
	utility.new("UIGradient", {Transparency = environment.NumberSequence.new({keypoint(0, 1), keypoint(0.15, 0), keypoint(0.85, 0), keypoint(1, 1)}), Parent = line})
	window:_buildClose(header)
	window.Body = utility.new("Frame", {Name = "Body", Position = environment.UDim2.fromOffset(0, 64), Size = environment.UDim2.new(1, 0, 1, -64),
		BackgroundTransparency = 1, ClipsDescendants = true, Parent = main})

	local resize = utility.new("TextButton", {Name = "Resize", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		AnchorPoint = environment.Vector2.new(1, 1), Position = environment.UDim2.new(1, -5, 1, -5), Size = environment.UDim2.fromOffset(18, 18), ZIndex = 40, Parent = canvas})
	for column = 0, 2 do
		for row = 0, 2 - column do
			local dot = utility.new("Frame", {Size = environment.UDim2.fromOffset(2, 2), Position = environment.UDim2.fromOffset(13 - column * 4, 13 - row * 4),
				BorderSizePixel = 0, ZIndex = 40, Parent = resize})
			theme.bind(dot, "BackgroundColor3", "Faint")
			utility.corner(dot, environment.UDim.new(1, 0))
		end
	end

	local rim = textures.image(canvas, "rim9", {Name = "WindowRim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 1, ImageTransparency = 0.55, ZIndex = 45})
	if rim then
		theme.bind(rim, "ImageColor3", "Glass")
	end

	window.FloatLayer = utility.new("Frame", {Name = "Floats", BackgroundTransparency = 1, Size = environment.UDim2.fromScale(1, 1), ZIndex = 5, Visible = true, Parent = gui})
	window.FloatScale = utility.new("UIScale", {Parent = window.FloatLayer})
	window.PopLayer = utility.new("Frame", {Name = "Popups", BackgroundTransparency = 1, Size = environment.UDim2.fromScale(1, 1), ZIndex = 20, Parent = gui})
	window.PopScale = utility.new("UIScale", {Parent = window.PopLayer})
	window.Overlay = window.PopLayer
	local catcher = utility.new("TextButton", {Name = "Catcher", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = environment.UDim2.fromScale(1, 1), Visible = false, ZIndex = 1, Parent = window.PopLayer})
	catcher.MouseButton1Click:Connect(function() window:ClosePopups() end)
	catcher.MouseButton2Click:Connect(function() window:ClosePopups() end)
	window.Catcher = catcher
	window:_drag(header)
	window:_drag(window.BrandFrame)
	window:_resize(resize)

	if window.IsTouch then
		resize.Size = environment.UDim2.fromOffset(30, 30)
		resize.Position = environment.UDim2.new(1, -4, 1, -4)
		resize.BackgroundTransparency = 0.35
		theme.bind(resize, "BackgroundColor3", "Elevated")
		utility.corner(resize, 9)
		for _, child in ipairs(resize:GetChildren()) do
			if child:IsA("Frame") then
				child.Size = environment.UDim2.fromOffset(3, 3)
				child.Position = environment.UDim2.fromOffset(child.Position.X.Offset + 8, child.Position.Y.Offset + 8)
				theme.bind(child, "BackgroundColor3", "Text")
			end
		end
	end

	local toasts = utility.new("Frame", {Name = "Toasts", AnchorPoint = environment.Vector2.new(1, 1), Position = environment.UDim2.new(1, -18, 1, -20),
		Size = environment.UDim2.new(0, 300, 1, -40), BackgroundTransparency = 1, ZIndex = 30, Parent = gui})
	window.ToastScale = utility.new("UIScale", {Parent = toasts})
	window.Toasts = toasts
	window.ToastList = {}
	local tip = utility.new("Frame", {Name = "Tooltip", Size = environment.UDim2.fromOffset(10, 28), AutomaticSize = environment.Enum.AutomaticSize.X,
		BorderSizePixel = 0, Visible = false, ZIndex = 200, Parent = gui})
	theme.bind(tip, "BackgroundColor3", "Elevated")
	utility.corner(tip, 8)
	local tipRim = textures.image(tip, "rim9", {Position = environment.UDim2.fromOffset(-11, 0), Size = environment.UDim2.new(1, 22, 1, 0),
		SliceScale = 0.57, ImageTransparency = 0.5, ZIndex = 201})
	if tipRim then
		theme.bind(tipRim, "ImageColor3", "Glass")
	else
		theme.bind(utility.stroke(tip, environment.Color3.new(1, 1, 1), 1, 0.88), "Color", "Glass")
	end
	utility.pad(tip, 0, 11, 0, 11)
	window.TipLabel = zec.label({Parent = tip, Text = "", Font = zec.Font.Medium(), Size = 12, Box = environment.UDim2.new(0, 0, 1, 0),
		Auto = environment.Enum.AutomaticSize.X, Z = 202, Color = "Text"})
	window.Tip = tip
	local tipScale = utility.new("UIScale", {Parent = tip})
	window:OnScreenScale(function(value)
		if not tip.Parent then
			return false
		end

		tipScale.Scale = value
	end)
end

function ZecWindow.create(environment, zec, options)
	options = options or {}
	local window = ZecWindow.initialize(environment, zec, options)
	ZecWindow.createRoot(environment, zec, window, options)
	ZecWindow.createContent(environment, zec, window, options)
	window:_launcher(options)
	window:_input()
	window:_autoScale()
	environment.pcall(function() window:_buildDecor() end)
	window:_applyBackground()
	zec.Theme.onChange(function(role)
		if role ~= "Accent" or window.CardStyle ~= "Tinted" or window.Destroyed then return end
		for _, tab in ipairs(window.TabList) do
			for _, section in ipairs(tab.Sections) do
				environment.pcall(function() window:_applyCardStyle(section) end)
			end
		end
	end)
	if window._initCards then window:_initCards() end
	local key = window.State.get("menuKey", nil)
	if type(key) == "string" and environment.Enum.KeyCode[key] then window.Key = environment.Enum.KeyCode[key] end
	window:_syncFooter()
	if window.SetWatermark and window.State.get("watermark", false) == true then window:SetWatermark(true) end
	if window.SetKeybindList and window.State.get("keybindList", window.IsTouch == true) == true then window:SetKeybindList(true) end
	window:_buildSystemTabs(options)
	if options.Intro ~= false and (options.Intro or options.LoadingTitle or options.LoadingSubtitle or options.LoadingDuration) then window:_startIntro(options) end
	return window
end

function ZecWindow._mergeDefaults(environment, json, state, defaults)
	if environment.type(defaults) ~= "table" then
		return
	end

	for key, value in environment.pairs(defaults) do
		if state.data[key] ~= nil then
			continue
		end

		if environment.type(value) == "table" then
			local ok, copied = environment.pcall(function()
				return json:JSONDecode(json:JSONEncode(value))
			end)
			state.data[key] = ok and copied or value
			continue
		end

		state.data[key] = value
	end
end

function ZecWindow._applyTheme(environment, theme, window, state, options)
	if state.get("windLightMigration", nil) ~= true then
		state.data.windLightMigration = true
		state.data.base, state.data.panel = nil, nil
		window.PanelColor = nil
		environment.pcall(function() state.save() end)
	end

	local accent = state.get("accent", nil)

	if environment.type(accent) == "string" then
		environment.pcall(function()
			theme.set("Accent", environment.Color3.fromHex(accent))
		end)
	end

	if environment.type(accent) ~= "string" and options.Accent then
		theme.set("Accent", options.Accent)
	end

	local base = state.get("base", options.Base or "Light")

	if base == "Wind Light" then base = "Light" end -- ancien nom de la base claire (swap era)
	theme.setBase(base)
	if base == "Light" and environment.type(accent) ~= "string" and not options.Accent then
		theme.set("Accent", theme.Presets.Ocean) -- Ocean sur Light : le rouge ne va pas avec le clair
	end

	local panel = state.get("panel", nil)

	if environment.type(panel) ~= "string" then
		return
	end

	local ok, color = environment.pcall(environment.Color3.fromHex, panel)

	if ok and environment.typeof(color) == "Color3" then
		window.PanelColor = color
		theme.setMany(theme.panelFrom(color))
		theme.base = "Custom"
	end
end

function ZecWindow.keybindSnapshot(environment, window)
	local entries, rows, seen = {}, {}, {}
	local bound, activeCount = 0, 0

	for _, entry in window.KeybindEntries or {} do
		local ok, alive = true, true
		if entry.alive then ok, alive = pcall(entry.alive) end
		if ok and alive == false then continue end
		table.insert(entries, entry)
	end
	window.KeybindEntries = entries

	for index, entry in entries do
		local keyOk, key = pcall(entry.key)
		if not keyOk or environment.typeof(key) ~= "EnumItem" then key = nil end
		local nameOk, value = pcall(entry.name)
		local name = nameOk and tostring(value) or ""
		local captured = window.KbCap and window.KbCap.entry == entry
		local identity = window.IsTouch and name or name .. "|" .. (key and tostring(key) or (window.KbEdit and "" or "-"))
		local show = false
		if window.IsTouch then show = type(entry.toggle) == "function" and name ~= "" and not seen[identity] end
		if not window.IsTouch then
			show = captured or key ~= nil and not seen[identity] or window.KbEdit and entry.set ~= nil and name ~= "" and not seen[identity]
		end
		if not show then continue end

		seen[identity] = true
		local activeOk, active = pcall(entry.active)
		active = activeOk and not not active
		local hasKey = key ~= nil or window.IsTouch
		if hasKey then
			bound += 1
			if active then activeCount += 1 end
		end
		table.insert(rows, {entry = entry, name = name, key = key, on = active, order = (hasKey and 0 or 100000) + index})
	end
	return rows, activeCount, bound
end

function ZecWindow.createClass(environment, zec)
	local class = {}
	class.__index = class
	class.HEADER = 64
	class.BackgroundStyles = {"Halloween", "Aurora", "Grid", "Dots", "Diagonal", "Crosses", "Scanlines", "Noise", "Plain"}
	class.HalloweenAccent = "ff7a1a"
	class.HalloweenEmber = environment.Color3.fromRGB(150, 46, 14)
	class.HalloweenArt = {
		pattern = "rbxthumb://type=Asset&id=103789687660312&w=420&h=420",
		web = "rbxthumb://type=Asset&id=18223787274&w=420&h=420",
		flock = "rbxthumb://type=Asset&id=79966766029610&w=420&h=420",
		bat = "rbxthumb://type=Asset&id=9461132204&w=420&h=420",
		pumpkin = "rbxthumb://type=Asset&id=6955343878&w=420&h=420",
		moon = "rbxthumb://type=Asset&id=5385993191&w=420&h=420",
		sheet = "rbxthumb://type=Asset&id=71103752828050&w=420&h=420",
		pumpkinA = "rbxthumb://type=Asset&id=1103904516&w=420&h=420",
		pumpkinB = "rbxthumb://type=Asset&id=110396402211452&w=420&h=420",
		witchMoon = "rbxthumb://type=Asset&id=4019375628&w=420&h=420",
		spider = "rbxthumb://type=Asset&id=79296253808483&w=420&h=420",
		fog = "rbxthumb://type=Asset&id=4770542480&w=420&h=420",
	}

	class.SIDEBAR_EXPANDED = 228
	class.SIDEBAR_COLLAPSED = 64
	class.Densities = {"Comfortable", "Compact"}

	function class.applyDensity(window)
		if window.Density == "Compact" then
			window.RowH, window.CapH, window.TileS, window.LabelX = 36, 25, 26, 40
			return
		end

		window.Density = "Comfortable"
		window.RowH, window.CapH, window.TileS, window.LabelX = 44, 32, 33, 50
	end

	function class._ensureGroup(window)
		if window.CurGroup then
			return window.CurGroup
		end

		local group = {Key = "_", Tabs = {}, Collapsed = false}
		table.insert(window.Groups, group)
		window.CurGroup = group
		return group
	end

	function class._styleTab(window, tab, selected, animated)
		if not tab.Row then
			return
		end

		local tween = zec.Motion.tween
		local preset = animated and "Base" or environment.TweenInfo.new(0)
		if selected then
			zec.paint(tab.Tile, tab.TileProp, "Accent", preset)
			tween(tab.Tile, preset, {[tab.TileAlphaProp] = 0})
			zec.paint(tab.IconImg, "ImageColor3", "OnAccent", preset)
			zec.paint(tab.Label, "TextColor3", "Text", preset)
			tween(tab.Bg, preset, {BackgroundTransparency = window.SidebarCollapsed and 1 or 0.42})
			zec.paint(tab.BgStroke, "Color", "Accent", preset)
			tween(tab.BgStroke, preset, {Transparency = window.SidebarCollapsed and 1 or 0.72})
			if tab.Glow then tween(tab.Glow, preset, {ImageTransparency = 0.5}) end
			return
		end

		zec.paint(tab.Tile, tab.TileProp, "Elevated", preset)
		local transparency = tab.Hover and 0.05 or 0.4
		if window.SidebarCollapsed then transparency = 1 end
		tween(tab.Tile, preset, {[tab.TileAlphaProp] = transparency})
		zec.paint(tab.IconImg, "ImageColor3", tab.Hover and "Text" or "Muted", preset)
		zec.paint(tab.Label, "TextColor3", tab.Hover and "Text" or "Muted", preset)
		tween(tab.Bg, preset, {BackgroundTransparency = tab.Hover and 0.6 or 1})
		tween(tab.BgStroke, preset, {Transparency = 1})
		if tab.Glow then tween(tab.Glow, preset, {ImageTransparency = 1}) end
	end

	function class._layoutTabRow(window, tab, y, hidden, animated, height)
		local row = tab.Row
		tab.TargetY = y
		tab.RowToken = (tab.RowToken or 0) + 1
		local token = tab.RowToken
		local position = environment.UDim2.fromOffset(8, y)
		local size = environment.UDim2.new(1, -16, 0, height)
		if not animated then
			row.Position = position
			row.Size = size
			row.GroupTransparency = hidden and 1 or 0
			row.Visible = not hidden
			return
		end

		if not hidden then row.Visible = true end
		local info = environment.TweenInfo.new(0.34, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
		zec.Motion.tween(row, info, {Position = position, Size = size, GroupTransparency = hidden and 1 or 0})
		if hidden then
			environment.task.delay(0.36, function()
				if tab.RowToken == token then row.Visible = false end
			end)
		end
	end

	function class._layoutTabs(window, animated)
		if not window.TabCanvas then
			return
		end

		animated = zec.Motion.enabled and animated or false
		local collapsed = window.SidebarCollapsed
		local height = collapsed and 36 or window.RowH
		local labels = window.GroupLabels ~= false
		local y = 4
		local firstGroup
		for _, group in ipairs(window.Groups) do
			if group.Row then firstGroup = group; break end
		end

		local orderedGroups = {}
		for _, group in ipairs(window.Groups) do
			if not group.System then table.insert(orderedGroups, group) end
		end
		for _, group in ipairs(window.Groups) do
			if group.System then table.insert(orderedGroups, group) end
		end
		for _, group in ipairs(orderedGroups) do
			if group.Row and not labels then
				group.Row.Visible = false
				group.Row.Position = environment.UDim2.fromOffset(8, y)
				group.Row.Size = environment.UDim2.new(1, -16, 0, 0)
			end
			if group.Row and labels then
				group.Row.Visible = true
				local captionHeight = collapsed and (group == firstGroup and 6 or 12) or window.CapH
				group.Row.Position = environment.UDim2.fromOffset(8, y)
				local size = environment.UDim2.new(1, -16, 0, captionHeight)
				if animated then
					local info = environment.TweenInfo.new(0.34, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
					zec.Motion.tween(group.Row, info, {Position = environment.UDim2.fromOffset(8, y), Size = size})
				else
					group.Row.Size = size
				end
				y += captionHeight
			end

			local hidden = group.Collapsed and not collapsed and labels
			local groupY = y
			for _, tab in ipairs(group.Tabs) do
				if tab ~= window.DraggingTab then
					window:_layoutTabRow(tab, hidden and groupY or y, hidden, animated, height)
				end
				if not hidden then y += height + 2 end
			end
			if #group.Tabs > 0 and not hidden and labels then y += 4 end
		end
		window.TabCanvas.Size = environment.UDim2.new(1, 0, 0, y + 6)
	end

	function class.SetGroupLabels(window, enabled)
		enabled = enabled ~= false
		if enabled == (window.GroupLabels ~= false) then
			return
		end

		window.GroupLabels = enabled
		window.State.set("groupLabels", enabled)
		if enabled and not window.SidebarCollapsed then
			for _, group in ipairs(window.Groups) do
				if group.Row then
					group.Label.TextTransparency, group.Chev.ImageTransparency = 1, 1
					zec.Motion.tween(group.Label, "Base", {TextTransparency = 0})
					zec.Motion.tween(group.Chev, "Base", {ImageTransparency = 0})
				end
			end
		end
		window:_layoutTabs(true)
		if window.OnGroupLabels then environment.pcall(window.OnGroupLabels, enabled) end
	end

	function class.SetGroupCollapsed(window, group, collapsed)
		if type(group) == "string" then
			for _, item in ipairs(window.Groups) do
				if item.Key == group then group = item; break end
			end
		end
		if type(group) ~= "table" then return end

		group.Collapsed = collapsed and true or false
		local groups = window.State.get("groups", {})
		if type(groups) ~= "table" then groups = {} end
		groups[group.Key] = group.Collapsed or nil
		window.State.data.groups = groups
		window.State.save()
		if group.Chev then zec.Motion.tween(group.Chev, "Base", {Rotation = group.Collapsed and -90 or 0}) end
		window:_layoutTabs(true)
	end

	function class._revealTab(window, tab)
		local scroll, row = window.TabScroll, tab and tab.Row
		if not scroll or not row then return end

		local top = row.Position.Y.Offset
		local bottom = top + row.Size.Y.Offset
		local height = scroll.AbsoluteWindowSize.Y / math.max(window.Scale.Scale, 0.1)
		local current = scroll.CanvasPosition.Y
		local target = current
		if top - 6 < current then
			target = math.max(0, top - 6)
		end
		if top - 6 >= current and bottom + 6 > current + height then
			target = bottom + 6 - height
		end
		if math.abs(target - current) < 1 then return end
		zec.Motion.tween(scroll, "Base", {CanvasPosition = environment.Vector2.new(0, target)})
	end

	function class.SetDensity(window, density)
		if not table.find(class.Densities, density) then return end
		window.Density = density
		window.State.set("density", density)
		class.applyDensity(window)
		if not window.SidebarCollapsed then
			for _, group in ipairs(window.Groups) do
				for _, tab in ipairs(group.Tabs) do
					local size = window.TileS
					zec.Motion.tween(tab.Tile, "Base", {Size = environment.UDim2.fromOffset(size, size)})
					zec.Motion.tween(tab.Label, "Base", {Position = environment.UDim2.fromOffset(window.LabelX, 0), Size = environment.UDim2.new(1, -(window.LabelX + 10), 1, 0)})
					if tab.Glow then zec.Motion.tween(tab.Glow, "Base", {Position = environment.UDim2.new(0, 6 + size / 2, 0.5, 0)}) end
				end
			end
		end
		window:_layoutTabs(true)
	end

	function class.SetSidebarWidth(window, width, immediate)
		zec.trace("SetSidebarWidth")
		local maximum = math.min(340, math.max(188, (window.Size and window.Size.X or 860) - 420))
		width = math.clamp(tonumber(width) or 228, 188, maximum)
		window.ExpandedWidth = width
		if not immediate then window.State.set("sidebarWidth", math.floor(width + 0.5)) end
		if window.OnSidebarWidth then environment.pcall(window.OnSidebarWidth, width) end
		if window.SidebarCollapsed then return end

		window.SidebarWidth = width
		local info = immediate and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.25, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
		zec.Motion.tween(window.Sidebar, info, {Size = environment.UDim2.new(0, width, 1, 0)})
		window.Main.Size = environment.UDim2.new(1, -width, 1, 0)
		zec.Motion.tween(window.Main, info, {Position = environment.UDim2.fromOffset(width, 0)})
		zec.Motion.tween(window.SidebarEdge, info, {Position = environment.UDim2.new(0, width, 0, 0)})
	end

	function class.SetSidebarCollapsed(window, collapsed, immediate)
		collapsed = collapsed and true or false
		if collapsed == window.SidebarCollapsed and not immediate then return end

		window.SidebarCollapsed = collapsed
		window.State.set("sidebarCollapsed", collapsed)
		local width = collapsed and 64 or window.ExpandedWidth
		window.SidebarWidth = width
		local tween = zec.Motion.tween
		local info = immediate and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.38, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
		local fade = immediate and environment.TweenInfo.new(0) or "Base"
		tween(window.Sidebar, info, {Size = environment.UDim2.new(0, width, 1, 0)})
		window.Main.Size = environment.UDim2.new(1, -width, 1, 0)
		tween(window.Main, info, {Position = environment.UDim2.fromOffset(width, 0)})
		tween(window.SidebarEdge, info, {Position = environment.UDim2.new(0, width, 0, 0)})
		window.SidebarEdge.Visible = not collapsed

		local logoX, logoY, searchY, tabTop, footerHeight = 16, 14, 68, 112, 50
		if collapsed then logoX, logoY, searchY, tabTop, footerHeight = 14, 10, 52, 92, 44 end
		if window.UserPanelOn and not collapsed then footerHeight += 56 end
		if not collapsed then footerHeight += 38 end
		tween(window.LogoButton, info, {Position = environment.UDim2.fromOffset(logoX, logoY)})
		tween(window.SearchField.Parent, info, {Position = environment.UDim2.fromOffset(0, searchY)})
		tween(window.TabClip, info, {Position = environment.UDim2.fromOffset(0, tabTop), Size = environment.UDim2.new(1, 0, 1, -(tabTop + footerHeight + 2))})
		tween(window.Footer, info, {Size = environment.UDim2.new(1, 0, 0, footerHeight)})
		if window.DiscordButton then tween(window.DiscordButton, info, {Position = environment.UDim2.fromOffset(12, footerHeight - (collapsed and 44 or 50) - 34)}) end
		tween(window.TitleLabel, fade, {TextTransparency = collapsed and 1 or 0})
		tween(window.SubtitleLabel, fade, {TextTransparency = collapsed and 1 or 0})
		tween(window.FooterText, fade, {TextTransparency = collapsed and 1 or 0})
		tween(window.FooterChip, info, {AnchorPoint = collapsed and environment.Vector2.new(0.5, 0.5) or environment.Vector2.new(1, 0.5),
			Position = collapsed and environment.UDim2.new(0.5, 0, 0.5, 1) or environment.UDim2.new(1, -14, 1, -25)})
		window.FoldButton.Visible = not collapsed
		if window.UserPanel then window.UserPanel.Visible = not collapsed end
		if window.DiscordButton then window.DiscordButton.Visible = not collapsed end
		window.SearchField.Parent.Visible = true
		window.SearchField.Visible = not collapsed
		window.SearchTile.Visible = collapsed

		local firstGroup
		for _, group in ipairs(window.Groups) do
			if group.Row then firstGroup = group; break end
		end
		for _, group in ipairs(window.Groups) do
			if group.Row then
				tween(group.Label, fade, {TextTransparency = collapsed and 1 or 0})
				tween(group.Chev, fade, {ImageTransparency = collapsed and 1 or 0})
				tween(group.Line, fade, {BackgroundTransparency = collapsed and (firstGroup == group and 1 or 0.88) or 1})
			end
			for _, tab in ipairs(group.Tabs) do
				local size = collapsed and 32 or window.TileS
				local x = collapsed and 8 or 6
				tab.BgGrad.Enabled, tab.StrokeGrad.Enabled = not collapsed, not collapsed
				tween(tab.Tile, info, {Size = environment.UDim2.fromOffset(size, size), Position = environment.UDim2.new(0, x, 0.5, 0)})
				local iconSize = collapsed and 17 or 16
				tween(tab.IconImg, info, {Size = environment.UDim2.fromOffset(iconSize, iconSize)})
				window:_styleTab(tab, window.Current == tab, not immediate)
				tween(tab.Label, fade, {TextTransparency = collapsed and 1 or 0})
				if tab.Glow then tween(tab.Glow, info, {Position = environment.UDim2.new(0, x + size / 2, 0.5, 0)}) end
				if tab.Badge and collapsed then
					tween(tab.Badge, info, {Size = environment.UDim2.fromOffset(10, 10), Position = environment.UDim2.new(0, x + size - 2, 0.5, -size / 2 + 4)})
					tween(tab.BadgeLabel, fade, {TextTransparency = 1})
					tween(tab.BadgeRing, fade, {Transparency = 0})
				end
				if tab.Badge and not collapsed then
					tween(tab.Badge, info, {Size = environment.UDim2.fromOffset(tab.BadgeWidth, 18), Position = environment.UDim2.new(1, -9, 0.5, 0)})
					tween(tab.BadgeLabel, fade, {TextTransparency = 0})
					tween(tab.BadgeRing, fade, {Transparency = 1})
				end
			end
		end
		window:_layoutTabs(not immediate)
		if window.OnSidebarChanged then environment.pcall(window.OnSidebarChanged, collapsed) end
	end

	function class.ToggleSidebar(window)
		window:SetSidebarCollapsed(not window.SidebarCollapsed)
	end

	function class._buildSidebar(window, options)
		local state, utility, theme = window.State, zec.U, zec.Theme
		local collapsed = state.get("sidebarCollapsed", nil)
		if collapsed == nil then
			local camera = environment.workspace.CurrentCamera
			collapsed = camera ~= nil and camera.ViewportSize.X < 760
		end

		window.SidebarCollapsed = collapsed == true
		window.Density = state.get("density", options.Density or "Comfortable")
		class.applyDensity(window)
		window.GroupLabels = state.get("groupLabels", true) ~= false
		window.UserPanelOn = options.UserPanel == true
		window.DefaultSidebarWidth = math.clamp(tonumber(options.SidebarWidth) or 228, 188, 340)
		window.ExpandedWidth = math.clamp(tonumber(state.get("sidebarWidth", window.DefaultSidebarWidth)) or window.DefaultSidebarWidth, 188, 340)
		window.SidebarWidth = window.SidebarCollapsed and 64 or window.ExpandedWidth
		local sidebar = utility.new("Frame", {Name = "Sidebar", Size = environment.UDim2.new(0, window.SidebarWidth, 1, 0), BorderSizePixel = 0,
			BackgroundTransparency = 0.3 + (1 - window.Opacity) * 0.7, ClipsDescendants = true, ZIndex = 2, Parent = window.Win})
		theme.bind(sidebar, "BackgroundColor3", "Sidebar")
		window.Sidebar = sidebar
		local edge = utility.new("Frame", {Name = "Edge", AnchorPoint = environment.Vector2.new(1, 0), Position = environment.UDim2.fromScale(1, 0),
			Size = environment.UDim2.new(0, 1, 1, 0), BorderSizePixel = 0, BackgroundTransparency = 0.84, ZIndex = 3, Parent = sidebar})
		theme.bind(edge, "BackgroundColor3", "Glass")
		local keypoint = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({keypoint(0, 1), keypoint(0.1, 0), keypoint(0.9, 0), keypoint(1, 1)}), Rotation = 90, Parent = edge})
		local brand = utility.new("Frame", {Name = "Brand", Size = environment.UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, ZIndex = 3, Parent = sidebar})
		window.BrandFrame = brand
		local logo = utility.new("TextButton", {Name = "Logo", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = environment.UDim2.fromOffset(window.SidebarCollapsed and 14 or 16, window.SidebarCollapsed and 10 or 14),
			Size = environment.UDim2.fromOffset(36, 36), ZIndex = 4, Parent = brand})
		window.LogoButton = logo
		local glow = zec.Tex.image(logo, "glow", {Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(96, 96), ImageTransparency = 0.6, ZIndex = 4})
		if glow and options.Logo then glow.Visible = false end
		if glow and not options.Logo then theme.bind(glow, "ImageColor3", "Accent") end
		if options.Logo then
			utility.new("ImageLabel", {Name = "Mark", BackgroundTransparency = 1, Size = environment.UDim2.fromOffset(42, 42),
				Position = environment.UDim2.fromOffset(-3, -3), Image = options.Logo, ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 6, Parent = logo})
		else
			zec.tile(logo, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", Z = 5})
			zec.label({Parent = logo, Text = tostring(options.Initial or string.sub(options.Title or "N", 1, 1)), Font = zec.Font.Heavy(), Size = 19,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 6})
		end

		local titleX = options.Logo and 66 or 60
		window.TitleLabel = zec.label({Parent = brand, Text = options.Title or "Zec", Font = zec.Font.Bold(), Size = 17,
			Pos = environment.UDim2.fromOffset(titleX, 16), Box = environment.UDim2.new(1, -(titleX + 44), 0, 19), Truncate = true, Z = 4})
		window.SubtitleLabel = zec.label({Parent = brand, Text = options.Subtitle or "", Font = zec.Font.Medium(), Size = 11,
			Pos = environment.UDim2.fromOffset(titleX, 36), Box = environment.UDim2.new(1, -(titleX + 44), 0, 14), Color = "Muted", Truncate = true, Z = 4})
		if window.SidebarCollapsed then window.TitleLabel.TextTransparency, window.SubtitleLabel.TextTransparency = 1, 1 end

		window:_sidebarResize()
		window:_sidebarFold()
		window:_sidebarSearch(options)
		window:_sidebarTabs()
		window:_sidebarFooter(options)
		if window.UserPanelOn then window:_userPanel(options) end
	end

	function class._sidebarResize(window)
		local utility, theme = zec.U, zec.Theme
		local edge = utility.new("TextButton", {Name = "SidebarEdge", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = environment.Vector2.new(0.5, 0), Position = environment.UDim2.new(0, window.SidebarWidth, 0, 0), Size = environment.UDim2.new(0, 10, 1, 0),
			Visible = not window.SidebarCollapsed, ZIndex = 42, Parent = window.Win})
		local line = utility.new("Frame", {Name = "Line", AnchorPoint = environment.Vector2.new(0.5, 0), Position = environment.UDim2.fromScale(0.5, 0),
			Size = environment.UDim2.new(0, 2, 1, 0), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 43, Parent = edge})
		theme.bind(line, "BackgroundColor3", "Accent")
		local point = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 1), point(0.18, 0), point(0.82, 0), point(1, 1)}), Rotation = 90, Parent = line})
		window.SidebarEdge = edge
		local dragging, startX, startWidth, lastClick, press = false, 0, 0, 0, nil
		edge.MouseEnter:Connect(function()
			if not dragging then zec.Motion.tween(line, "Quick", {BackgroundTransparency = 0.45}) end
			window:ShowTip("Drag to resize")
		end)
		utility.leave(edge, function()
			if not dragging then zec.Motion.tween(line, "Quick", {BackgroundTransparency = 1}) end
			window:HideTip()
		end)
		edge.InputBegan:Connect(function(event)
			if not utility.isClick(event) or window.SidebarCollapsed then return end
			window:HideTip()
			if environment.os.clock() - lastClick < 0.35 then
				lastClick = 0
				window:SetSidebarWidth(window.DefaultSidebarWidth)
				return
			end
			lastClick = environment.os.clock()
			dragging, startX, startWidth, press = true, event.Position.X, window.SidebarWidth, event
			zec.Motion.tween(line, "Quick", {BackgroundTransparency = 0.05})
		end)
		local input = zec.Services.UserInputService
		utility.connect(input.InputChanged, function(event)
			if not dragging or not utility.sameMove(event, press) then return end
			window:SetSidebarWidth(startWidth + (event.Position.X - startX) / math.max(window.Scale.Scale, 0.1), true)
		end, window.Conns)
		utility.connect(input.InputEnded, function(event)
			if not dragging or not utility.sameEnd(event, press) then return end
			dragging = false
			zec.Motion.tween(line, "Base", {BackgroundTransparency = 1})
			window.State.set("sidebarWidth", math.floor(window.ExpandedWidth + 0.5))
		end, window.Conns)
	end

	function class._sidebarFold(window)
		local utility, theme = zec.U, zec.Theme
		local fold = utility.new("TextButton", {Name = "Fold", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = environment.Vector2.new(1, 0), Position = environment.UDim2.new(1, -12, 0, 19), Size = environment.UDim2.fromOffset(28, 28), ZIndex = 5, Parent = window.BrandFrame})
		local face, isImage = zec.tile(fold, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Elevated", Alpha = 0.35, Z = 5})
		local icon = zec.icon({Parent = fold, Icon = "panel-left-close", Size = 15, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 6})
		fold.MouseEnter:Connect(function()
			zec.Motion.tween(face, "Quick", {[isImage and "ImageColor3" or "BackgroundColor3"] = theme.resolve("Elevated")})
			zec.Motion.tween(icon, "Quick", {ImageColor3 = theme.resolve("Text")})
			window:ShowTip("Collapse sidebar")
		end)
		utility.leave(fold, function()
			zec.Motion.tween(icon, "Quick", {ImageColor3 = theme.resolve("Muted")})
			window:HideTip()
		end)
		fold.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			window:HideTip()
			window:SetSidebarCollapsed(true)
		end)
		window.FoldButton = fold
		window.LogoButton.MouseButton1Click:Connect(function()
			if window.SidebarCollapsed then
				zec.Sound.play("click")
				window:SetSidebarCollapsed(false)
			end
		end)
		window.LogoButton.MouseEnter:Connect(function()
			if window.SidebarCollapsed then window:ShowTip("Expand sidebar") end
		end)
		utility.leave(window.LogoButton, function() window:HideTip() end)
	end

	function class._sidebarSearch(window, options)
		local utility, theme = zec.U, zec.Theme
		local holder = utility.new("Frame", {Name = "SearchHolder", Position = environment.UDim2.fromOffset(0, window.SidebarCollapsed and 52 or 68),
			Size = environment.UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, ZIndex = 3, Parent = window.Sidebar})
		local field = utility.new("Frame", {Name = "Search", Position = environment.UDim2.fromOffset(12, 3), Size = environment.UDim2.new(1, -24, 0, 34), BorderSizePixel = 0, ZIndex = 3, Parent = holder})
		theme.bind(field, "BackgroundColor3", "Elevated")
		utility.corner(field, 10)
		local white = environment.Color3.new(1, 1, 1)
		utility.new("UIGradient", {Color = environment.ColorSequence.new(white, environment.Color3.fromRGB(190, 193, 202)), Rotation = 90, Parent = field})
		local stroke = utility.stroke(field, white, 1, 0.86)
		theme.bind(stroke, "Color", "Glass")
		zec.icon({Parent = field, Icon = "search", Size = 15, Pos = environment.UDim2.new(0, 11, 0.5, 0), Anchor = environment.Vector2.new(0, 0.5), Color = "Faint", Z = 4})
		local box = utility.new("TextBox", {Name = "Box", BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(34, 0), Size = environment.UDim2.new(1, -44, 1, 0),
			FontFace = zec.Font.Medium(), TextSize = 13, PlaceholderText = options.SearchText or "Search", Text = "", ClearTextOnFocus = false,
			TextXAlignment = environment.Enum.TextXAlignment.Left, ZIndex = 4, Parent = field})
		theme.bind(box, "TextColor3", "Text")
		theme.bind(box, "PlaceholderColor3", "Faint")
		window.SearchBox, window.SearchField = box, field
		field.Visible = not window.SidebarCollapsed
		window.FoldButton.Visible = not window.SidebarCollapsed
		box.Focused:Connect(function()
			zec.paint(stroke, "Color", "Accent", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.35})
		end)
		box.FocusLost:Connect(function()
			zec.paint(stroke, "Color", "Glass", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.86})
		end)
		box:GetPropertyChangedSignal("Text"):Connect(function() window:Search(box.Text) end)
		box.Focused:Connect(function()
			if string.find(box.Text, "%S") and not window.SearchPop then window:Search(box.Text) end
		end)
		box.FocusLost:Connect(function(enter, event)
			local popup = window.SearchPop
			if enter and popup and popup.Items and popup.Items[popup.Sel or 1] then
				window:_searchJump(popup.Items[popup.Sel or 1])
			end
			if not enter and event and event.KeyCode == environment.Enum.KeyCode.Escape then box.Text = "" end
		end)
		utility.connect(zec.Services.UserInputService.InputBegan, function(event)
			local popup = window.SearchPop
			if not popup then return end
			local key = event.KeyCode
			if (key == environment.Enum.KeyCode.Down or key == environment.Enum.KeyCode.Up) and box:IsFocused() then
				window:_searchSelect((popup.Sel or 1) + (key == environment.Enum.KeyCode.Down and 1 or -1))
				return
			end
			local inputType = event.UserInputType
			if inputType ~= environment.Enum.UserInputType.MouseButton1 and inputType ~= environment.Enum.UserInputType.Touch then return end
			local mouse = utility.mouse()
			local function contains(object)
				if not object or not object.Parent then return false end
				local position, size = object.AbsolutePosition, object.AbsoluteSize
				return mouse.X >= position.X and mouse.X <= position.X + size.X and mouse.Y >= position.Y and mouse.Y <= position.Y + size.Y
			end
			if not contains(popup.Frame) and not contains(field) then window:_searchClose() end
		end, window.Conns)

		local tile = utility.new("TextButton", {Name = "SearchTile", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = environment.Vector2.new(0.5, 0), Position = environment.UDim2.new(0.5, 0, 0, 3), Size = environment.UDim2.fromOffset(40, 34),
			Visible = window.SidebarCollapsed, ZIndex = 3, Parent = holder})
		local face = utility.new("Frame", {Name = "Face", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 3, Parent = tile})
		theme.bind(face, "BackgroundColor3", "Elevated")
		utility.corner(face, 10)
		local icon = zec.icon({Parent = tile, Icon = "search", Size = 17, Pos = environment.UDim2.fromScale(0.5, 0.5), Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 4})
		tile.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			window:SetSidebarCollapsed(false)
			environment.task.delay(0.2, function() box:CaptureFocus() end)
		end)
		tile.MouseEnter:Connect(function()
			zec.Motion.tween(face, "Quick", {BackgroundTransparency = 0.55})
			zec.paint(icon, "ImageColor3", "Text", "Quick")
			window:ShowTip("Search")
		end)
		utility.leave(tile, function()
			zec.Motion.tween(face, "Quick", {BackgroundTransparency = 1})
			zec.paint(icon, "ImageColor3", "Muted", "Quick")
			window:HideTip()
		end)
		window.SearchTile = tile
	end

	function class._sidebarTabs(window)
		local utility, theme = zec.U, zec.Theme
		local tabTop = window.SidebarCollapsed and 92 or 112
		local foot = (window.SidebarCollapsed and 44 or 50) + ((not window.SidebarCollapsed and window.UserPanelOn) and 56 or 0) + ((not window.SidebarCollapsed) and 38 or 0)
		local clip = utility.new("CanvasGroup", {Name = "TabsClip", Position = environment.UDim2.fromOffset(0, tabTop),
			Size = environment.UDim2.new(1, 0, 1, -(tabTop + foot + 2)), BackgroundTransparency = 1, ZIndex = 3, Parent = window.Sidebar})
		window.TabClip = clip
		local scroll = utility.new("ScrollingFrame", {Name = "Tabs", Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 0, ScrollBarImageTransparency = 1, CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y,
			ScrollingDirection = environment.Enum.ScrollingDirection.Y, ZIndex = 3, Parent = clip})
		theme.bind(scroll, "ScrollBarImageColor3", "Faint")
		local gradient = utility.new("UIGradient", {Rotation = 90, Parent = clip})
		local function updateGradient()
			if window.Scaling then
				window:_scalingDefer(updateGradient)
				return
			end
			local height = clip.AbsoluteSize.Y
			if height < 60 then return end
			local top = math.clamp(scroll.CanvasPosition.Y / 10, 0, 1)
			local bottom = math.clamp((scroll.AbsoluteCanvasSize.Y - scroll.CanvasPosition.Y - scroll.AbsoluteWindowSize.Y) / 10, 0, 1)
			local inset = math.min(18 / height, 0.25)
			local point = environment.NumberSequenceKeypoint.new
			gradient.Transparency = environment.NumberSequence.new({point(0, top * 0.92), point(inset, 0), point(1 - inset, 0), point(1, bottom * 0.92)})
		end
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateGradient)
		scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateGradient)
		scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateGradient)
		environment.task.defer(updateGradient)
		local canvas = utility.new("Frame", {Name = "Canvas", Size = environment.UDim2.new(1, 0, 0, 10), BackgroundTransparency = 1, Parent = scroll})
		window.TabScroll, window.TabCanvas, window.TabListFrame = scroll, canvas, canvas
	end

	function class._sidebarFooter(window, options)
		local utility, theme = zec.U, zec.Theme
		local footH = (window.SidebarCollapsed and 44 or 50) + ((not window.SidebarCollapsed and window.UserPanelOn) and 56 or 0) + ((not window.SidebarCollapsed) and 38 or 0)
		local rowH = window.SidebarCollapsed and 44 or 50
		window.FootTotalH = footH
		local footer = utility.new("Frame", {Name = "Footer", AnchorPoint = environment.Vector2.new(0, 1), Position = environment.UDim2.fromScale(0, 1),
			Size = environment.UDim2.new(1, 0, 0, footH), BackgroundTransparency = 1, ZIndex = 3, Parent = window.Sidebar})
		local line = utility.new("Frame", {Name = "Line", Position = environment.UDim2.fromOffset(14, 0), Size = environment.UDim2.new(1, -28, 0, 1),
			BorderSizePixel = 0, BackgroundTransparency = 0.88, ZIndex = 3, Parent = footer})
		theme.bind(line, "BackgroundColor3", "Glass")
		local point = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 1), point(0.2, 0), point(0.8, 0), point(1, 1)}), Parent = line})
		window.FooterText = zec.label({Parent = footer, Text = tostring(options.Footer or ""), Font = zec.Font.Medium(), Size = 11,
			Pos = environment.UDim2.fromOffset(18, footH - rowH + 1), Box = environment.UDim2.new(1, -96, 0, rowH - 2), Color = "Faint", Truncate = true, Z = 4, Name = "Version"})
		local chip = utility.new("TextButton", {Name = "KeyChip", Text = "", AutoButtonColor = false, AnchorPoint = environment.Vector2.new(1, 0.5),
			Position = environment.UDim2.new(1, -14, 1, -rowH / 2), Size = environment.UDim2.fromOffset(34, 22), BackgroundTransparency = 1, ZIndex = 4, Parent = footer})
		zec.tile(chip, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Elevated", Alpha = 0.2, SliceScale = 0.45, Z = 4})
		local rim = zec.Tex.image(chip, "rim9", {Name = "Rim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.45, ImageTransparency = 0.6, ZIndex = 6})
		if rim then theme.bind(rim, "ImageColor3", "Glass") end
		window.FooterKey = zec.label({Parent = chip, Text = "", Font = zec.Font.Semi(), Size = 11, Box = environment.UDim2.fromScale(1, 1),
			AlignX = environment.Enum.TextXAlignment.Center, Color = "Muted", Z = 7, Name = "Key"})
		window.FooterKey:GetPropertyChangedSignal("TextBounds"):Connect(function()
			chip.Size = environment.UDim2.fromOffset(math.max(30, math.ceil(window.FooterKey.TextBounds.X) + 18), 22)
		end)
		window.FooterChip, window.Footer = chip, footer
		chip.Visible = not window.IsTouch
		-- Bouton Discord obligatoire (branding de la library, lien immuable)
		local discordButton = utility.new("TextButton", {Name = "DiscordButton", Text = "", AutoButtonColor = false,
			BackgroundColor3 = environment.Color3.new(1, 1, 1), Position = environment.UDim2.fromOffset(12, footH - rowH - 34),
			Size = environment.UDim2.new(1, -24, 0, 32), ZIndex = 4, Parent = footer})
		utility.corner(discordButton, 16)
		utility.new("UIGradient", {Rotation = 90, Color = environment.ColorSequence.new(
			environment.Color3.fromRGB(80, 85, 155), environment.Color3.fromRGB(45, 48, 102)), Parent = discordButton})
		local discordStroke = utility.stroke(discordButton, environment.Color3.fromRGB(150, 155, 214), 1, 0.45)
		zec.Tex.image(discordButton, "discord", {Name = "Logo", AnchorPoint = environment.Vector2.new(1, 0.5),
			Position = environment.UDim2.new(0.5, -7, 0.5, 0), Size = environment.UDim2.fromOffset(32, 26),
			ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 5})
		zec.label({Parent = discordButton, Text = "Discord", Font = zec.Font.Semi(), Size = 14,
			Anchor = environment.Vector2.new(0, 0.5), Pos = environment.UDim2.new(0.5, 7, 0.5, 0),
			Box = environment.UDim2.fromOffset(72, 20), AlignX = environment.Enum.TextXAlignment.Left,
			Color = function() return environment.Color3.new(1, 1, 1) end, Z = 5, Name = "Label"})
		discordButton.MouseEnter:Connect(function() if discordStroke then zec.Motion.tween(discordStroke, "Quick", {Transparency = 0.15}) end end)
		utility.leave(discordButton, function() if discordStroke then zec.Motion.tween(discordStroke, "Quick", {Transparency = 0.45}) end end)
		discordButton.MouseButton1Click:Connect(function()
			local link = "https://discord.gg/nqVTXUeDHk" -- immuable : branding obligatoire de la library
			local copied = false
			environment.pcall(function()
				if environment.setclipboard then environment.setclipboard(link); copied = true
				elseif environment.toclipboard then environment.toclipboard(link); copied = true
				elseif environment.syn and environment.syn.write_clipboard then environment.syn.write_clipboard(link); copied = true end
			end)
			zec.Sound.play("click")
			window:Notify({Title = "Discord", Text = copied and "Invite link copied!" or link, Kind = "info", Duration = 4})
		end)
		window.DiscordButton = discordButton
		discordButton.Visible = not window.SidebarCollapsed
		window:_sidebarKey(chip, rim)
		local input = zec.Services.UserInputService
		utility.connect(input.InputChanged, function(event)
			if utility.sameMove(event, window.PressInput) then window:_reorderMove() end
		end, window.Conns)
		utility.connect(input.InputEnded, function(event)
			if utility.sameEnd(event, window.PressInput) then window:_reorderEnd() end
		end, window.Conns)
	end


	function class._userPanel(window, options)
		local utility, theme = zec.U, zec.Theme
		local players = zec.Services and zec.Services.Players or nil
		local lp = players and players.LocalPlayer or nil
		local footH = window.FootTotalH or ((window.SidebarCollapsed and 44 or 50) + ((not window.SidebarCollapsed and window.UserPanelOn) and 56 or 0) + ((not window.SidebarCollapsed) and 38 or 0))
		local panel = utility.new("Frame", {Name = "UserPanel", Position = environment.UDim2.new(0, 8, 1, -footH),
			Size = environment.UDim2.new(1, -16, 0, 52), BackgroundTransparency = 1, ZIndex = 3, Parent = window.Sidebar})
		window.UserPanel = panel
		zec.tile(panel, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Surface", Alpha = 0.35, Z = 3})

		local avatar = utility.new("Frame", {Name = "Avatar", Position = environment.UDim2.fromOffset(8, 8),
			Size = environment.UDim2.fromOffset(36, 36), BackgroundTransparency = 1, ZIndex = 4, Parent = panel})
		window.UserPanelAvatar = avatar
		zec.tile(avatar, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", Z = 4})
		local displayName = lp and type(lp.DisplayName) == "string" and lp.DisplayName or nil
		local userName = lp and type(lp.Name) == "string" and lp.Name or nil
		local initial = string.sub(displayName or userName or tostring(options.Title or "Z"), 1, 1)
		zec.label({Parent = avatar, Text = initial, Font = zec.Font.Heavy(), Size = 16,
			Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 5})
		local thumbnail = nil
		if lp and players then
			local ok, url = environment.pcall(function()
				return players:GetUserThumbnailAsync(lp.UserId, environment.Enum.ThumbnailType.HeadShot, environment.Enum.ThumbnailSize.Size100x100)
			end)
			if ok and type(url) == "string" and url ~= "" then thumbnail = url end
		end
		if thumbnail then
			local image = utility.new("ImageLabel", {Name = "Thumb", BackgroundTransparency = 1,
				Position = environment.UDim2.fromOffset(8, 8), Size = environment.UDim2.fromOffset(36, 36),
				Image = thumbnail, ScaleType = environment.Enum.ScaleType.Crop, ZIndex = 5, Parent = panel})
			utility.corner(image, 18)
		end

		window.UserPanelName = zec.label({Parent = panel, Text = displayName or userName or "", Font = zec.Font.Bold(), Size = 13,
			Pos = environment.UDim2.fromOffset(56, 9), Box = environment.UDim2.new(1, -66, 0, 18), Truncate = true, Z = 4})
		window.UserPanelUser = zec.label({Parent = panel, Text = userName and ("@" .. userName) or "", Font = zec.Font.Regular(), Size = 11, Color = "Muted",
			Pos = environment.UDim2.fromOffset(56, 28), Box = environment.UDim2.new(1, -66, 0, 16), Truncate = true, Z = 4})
		panel.Visible = not window.SidebarCollapsed
	end

	function class._sidebarKey(window, chip, rim)
		local listening, pulse, lastStop = false, nil, 0
		local function stop()
			listening = false
			lastStop = environment.os.clock()
			if pulse then
				pulse:Cancel()
				pulse = nil
			end
			if rim then
				zec.paint(rim, "ImageColor3", "Glass", "Quick")
				zec.Motion.tween(rim, "Quick", {ImageTransparency = 0.6})
			end
			zec.paint(window.FooterKey, "TextColor3", "Muted", "Quick")
			window:_syncFooter()
			environment.task.defer(function()
				if not listening then window.Listening = false end
			end)
		end
		chip.MouseEnter:Connect(function()
			if listening then return end
			zec.paint(window.FooterKey, "TextColor3", "Text", "Quick")
			if rim then zec.Motion.tween(rim, "Quick", {ImageTransparency = 0.35}) end
		end)
		zec.U.leave(chip, function()
			if listening then return end
			zec.paint(window.FooterKey, "TextColor3", "Muted", "Quick")
			if rim then zec.Motion.tween(rim, "Quick", {ImageTransparency = 0.6}) end
		end)
		chip.MouseButton1Click:Connect(function()
			if listening or environment.os.clock() - lastStop < 0.3 then return end
			zec.Sound.play("click")
			listening = true
			window.FooterKey.Text = "…"
			zec.paint(window.FooterKey, "TextColor3", "Accent", "Quick")
			if rim then
				zec.paint(rim, "ImageColor3", "Accent", "Quick")
				rim.ImageTransparency = 0.5
				local info = environment.TweenInfo.new(0.55, environment.Enum.EasingStyle.Sine, environment.Enum.EasingDirection.InOut, -1, true)
				pulse = zec.Services.TweenService:Create(rim, info, {ImageTransparency = 0.05})
				pulse:Play()
			end
			environment.task.defer(function()
				if listening then window.Listening = true end
			end)
		end)
		zec.U.connect(zec.Services.UserInputService.InputBegan, function(event)
			if not listening or not window.Listening then return end
			if event.UserInputType == environment.Enum.UserInputType.Keyboard then
				local key = event.KeyCode
				if key == environment.Enum.KeyCode.Escape or key == environment.Enum.KeyCode.Unknown then
					stop()
					return
				end
				window:SetKey(key)
				zec.Sound.play("tick")
				stop()
				return
			end
			if zec.U.isClick(event) or event.UserInputType == environment.Enum.UserInputType.MouseButton2 then stop() end
		end, window.Conns)
	end

	function class.Tab(window, options)
		if type(options) == "string" then options = {Name = options} end
		options = options or {}
		local tab = setmetatable({}, zec.TabClass)
		tab.Window = window
		tab.Name = options.Name or "Tab " .. (#window.TabList + 1)
		tab.Title = options.Title or tab.Name
		tab.Desc = options.Desc or ""
		tab.Icon = options.Icon
		tab.Rows, tab.Sections, tab.Pages, tab.Loads = {}, {}, {}, {}
		tab.Columns = options.Columns or 2
		window.Tabs[tab.Name] = tab
		table.insert(window.TabList, tab)
		window:_addTabRow(tab, options)
		tab.Frame = zec.U.new("CanvasGroup", {Name = tab.Name, Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			Visible = false, Parent = window.Parking or window.Body})
		tab.RefreshGen = zec.Refresh.gen
		tab.PageHost = zec.U.new("Frame", {Name = "Pages", Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tab.Frame})
		return tab
	end

	function class.SelectTab(window, tab)
		zec.trace("SelectTab")
		if type(tab) == "string" then tab = window.Tabs[tab] end
		if not tab or tab == window.Current then return end
		local previous = window.Current
		window.Current = tab
		window:ClosePopups()
		if tab.Group and tab.Group.Collapsed and not window.SidebarCollapsed then window:SetGroupCollapsed(tab.Group, false) end
		if previous then
			window:_styleTab(previous, false, true)
			local frame = previous.Frame
			zec.Motion.tween(frame, "Quick", {GroupTransparency = 1, Position = environment.UDim2.fromOffset(-14, 0)})
			environment.task.delay(0.16, function()
				if window.Current ~= previous then
					frame.Visible = false
					if window.Parking then
						frame.Parent = window.Parking
						previous.RefreshGen = zec.Refresh.gen
					end
				end
			end)
		end
		window:_styleTab(tab, true, true)
		window:_revealTab(tab)
		local frame = tab.Frame
		if frame.Parent ~= window.Body then
			frame.Parent = window.Body
			if tab.RefreshGen ~= zec.Refresh.gen then
				zec.Refresh.sync(frame)
				tab.RefreshGen = zec.Refresh.gen
			end
		end
		frame.Visible = true
		frame.GroupTransparency = 1
		frame.Position = environment.UDim2.fromOffset(18, 0)
		zec.Motion.tween(frame, "Base", {GroupTransparency = 0, Position = environment.UDim2.fromOffset(0, 0)})
		environment.task.delay(0.2, function()
			if window.Current == tab then tab:_balanceActive() end
		end)
		window.HeaderTitle.Text = tab.Title
		window.HeaderDesc.Text = tab.Desc or ""
		if window.OnTabChanged then environment.pcall(window.OnTabChanged, tab) end
	end

	function class.TabGroup(window, name)
		name = tostring(name or "")
		local saved = window.State.get("groups", {})
		local group = {Key = name, Tabs = {}, Collapsed = type(saved) == "table" and saved[name] == true}
		local utility, theme = zec.U, zec.Theme
		local row = utility.new("Frame", {Name = "Group_" .. name, Size = environment.UDim2.new(1, -16, 0, window.CapH),
			Position = environment.UDim2.fromOffset(8, 0), BackgroundTransparency = 1, Parent = window.TabCanvas})
		local hit = utility.new("TextButton", {Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = environment.UDim2.fromScale(1, 1), ZIndex = 4, Parent = row})
		group.Row = row
		group.Label = zec.label({Parent = row, Text = name, Font = zec.Font.Bold(), Size = 11, Pos = environment.UDim2.fromOffset(10, 2),
			Box = environment.UDim2.new(1, -36, 1, -2), Color = "Faint", Z = 2, Name = "Caption"})
		group.Chev = zec.icon({Parent = row, Icon = "chevron-down", Size = 13, Pos = environment.UDim2.new(1, -10, 0.5, 1),
			Anchor = environment.Vector2.new(1, 0.5), Color = "Faint", Z = 2})
		group.Line = utility.new("Frame", {Name = "Divider", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(22, 2), BorderSizePixel = 0, BackgroundTransparency = 1, Parent = row})
		theme.bind(group.Line, "BackgroundColor3", "Glass")
		utility.corner(group.Line, environment.UDim.new(1, 0))
		if group.Collapsed then group.Chev.Rotation = -90 end
		hit.MouseEnter:Connect(function()
			zec.paint(group.Label, "TextColor3", "Muted", "Quick")
			zec.paint(group.Chev, "ImageColor3", "Muted", "Quick")
		end)
		utility.leave(hit, function()
			zec.paint(group.Label, "TextColor3", "Faint", "Quick")
			zec.paint(group.Chev, "ImageColor3", "Faint", "Quick")
		end)
		hit.MouseButton1Click:Connect(function()
			if window.SidebarCollapsed then return end
			zec.Sound.play("tick")
			window:SetGroupCollapsed(group, not group.Collapsed)
		end)
		table.insert(window.Groups, group)
		window.CurGroup = group
		for index = #window.Groups, 1, -1 do
			local candidate = window.Groups[index]
			if candidate.System then
				table.remove(window.Groups, index)
				table.insert(window.Groups, candidate)
			end
		end
		if window.SidebarCollapsed then
			local first
			for _, item in ipairs(window.Groups) do
				if item.Row then first = item; break end
			end
			group.Label.TextTransparency, group.Chev.ImageTransparency, group.Line.BackgroundTransparency = 1, 1, first == group and 1 or 0.88
		end
		window:_layoutTabs(false)
		return group.Label
	end

	function class._addTabRow(window, tab, options)
		local group = window:_ensureGroup()
		tab.Group = group
		local collapsed = window.SidebarCollapsed
		local utility, theme = zec.U, zec.Theme
		local row = utility.new("CanvasGroup", {Name = tab.Name, Size = environment.UDim2.new(1, -16, 0, collapsed and 36 or window.RowH),
			Position = environment.UDim2.fromOffset(8, 0), BackgroundTransparency = 1, Parent = window.TabCanvas})
		tab.Row = row
		utility.corner(row, 12)
		local background = utility.new("Frame", {Name = "Bg", Position = environment.UDim2.fromOffset(1, 1), Size = environment.UDim2.new(1, -2, 1, -2),
			BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Parent = row})
		theme.bind(background, "BackgroundColor3", "Elevated")
		utility.corner(background, 11)
		local stroke = utility.stroke(background, environment.Color3.new(1, 1, 1), 1, 1)
		theme.bind(stroke, "Color", "Accent")
		tab.Bg, tab.BgStroke = background, stroke
		local point = environment.NumberSequenceKeypoint.new
		tab.BgGrad = utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 0), point(0.5, 0.12), point(1, 0.92)}), Enabled = not collapsed, Parent = background})
		tab.StrokeGrad = utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 0), point(0.4, 0.35), point(0.85, 1), point(1, 1)}), Enabled = not collapsed, Parent = stroke})
		local size = collapsed and 32 or window.TileS
		local x = collapsed and 8 or 6
		local glow = zec.Tex.image(row, "glow", {Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.new(0, x + size / 2, 0.5, 0), Size = environment.UDim2.new(0, 72, 1, 0), ImageTransparency = 1, ZIndex = 1})
		if glow then theme.bind(glow, "ImageColor3", "Accent") end
		tab.Glow = glow
		local tile, isImage = zec.tile(row, {Name = "Tile", Size = environment.UDim2.fromOffset(size, size), Pos = environment.UDim2.new(0, x, 0.5, 0),
			Anchor = environment.Vector2.new(0, 0.5), Color = "Elevated", Alpha = collapsed and 1 or 0.4, Z = 2})
		tab.Tile = tile
		tab.TileProp = isImage and "ImageColor3" or "BackgroundColor3"
		tab.TileAlphaProp = isImage and "ImageTransparency" or "BackgroundTransparency"
		tab.IconImg = zec.icon({Parent = tile, Icon = options.Icon, Size = 18, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 3})
		tab.Label = zec.label({Parent = row, Text = tab.Name, Font = zec.Font.Semi(), Size = 14, Pos = environment.UDim2.fromOffset(window.LabelX, 0),
			Box = environment.UDim2.new(1, -(window.LabelX + 10), 1, 0), Color = "Muted", Truncate = true, Z = 2})
		if collapsed then tab.Label.TextTransparency = 1 end
		if options.Badge then
			local text = tostring(options.Badge)
			local width = math.max(20, #text * 6.4 + 12)
			local badge = utility.new("Frame", {Name = "Badge", AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -9, 0.5, 0),
				Size = environment.UDim2.fromOffset(width, 18), BorderSizePixel = 0, ZIndex = 3, Parent = row})
			theme.bind(badge, "BackgroundColor3", "Accent")
			utility.corner(badge, environment.UDim.new(1, 0))
			tab.BadgeLabel = zec.label({Parent = badge, Text = text, Font = zec.Font.Bold(), Size = 10, Box = environment.UDim2.fromScale(1, 1),
				AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 4})
			tab.Badge, tab.BadgeWidth = badge, width
			tab.BadgeRing = utility.stroke(badge, environment.Color3.new(1, 1, 1), 2, collapsed and 0 or 1)
			theme.bind(tab.BadgeRing, "Color", "Sidebar")
			if collapsed then
				badge.Size = environment.UDim2.fromOffset(10, 10)
				badge.Position = environment.UDim2.new(0, x + size - 2, 0.5, -size / 2 + 4)
				tab.BadgeLabel.TextTransparency = 1
			end
		end

		local hit = utility.new("TextButton", {Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = environment.UDim2.fromScale(1, 1), ZIndex = 8, Parent = row})
		tab.Hit = hit
		window:_tabRowInput(tab)
		local order = window.State.get("tabOrder", {})
		local saved = type(order) == "table" and order[group.Key] or nil
		local function rank(name)
			if type(saved) ~= "table" then return math.huge end
			return table.find(saved, name) or math.huge
		end
		local target = rank(tab.Name)
		local index = #group.Tabs + 1
		if target ~= math.huge then
			for position, other in ipairs(group.Tabs) do
				if rank(other.Name) > target then index = position; break end
			end
		end
		table.insert(group.Tabs, index, tab)
		window:_layoutTabs(false)
	end

	function class._tabRowInput(window, tab)
		local hit, utility = tab.Hit, zec.U
		local function tileTransparency(hover)
			if window.SidebarCollapsed then return 1 end
			return hover and 0.05 or 0.4
		end
		hit.MouseEnter:Connect(function()
			tab.Hover = true
			if window.DraggingTab then return end
			if window.Current ~= tab then
				zec.Motion.tween(tab.Bg, "Quick", {BackgroundTransparency = 0.6})
				zec.paint(tab.Label, "TextColor3", "Text", "Quick")
				zec.Motion.tween(tab.Tile, "Quick", {[tab.TileAlphaProp] = tileTransparency(true)})
				zec.paint(tab.IconImg, "ImageColor3", "Text", "Quick")
			end
			zec.Sound.play("hover", 0.4)
			if window.SidebarCollapsed then window:ShowTip(tab.Name) end
		end)
		utility.leave(hit, function()
			tab.Hover = false
			window:HideTip()
			if window.DraggingTab == tab then return end
			if window.Current ~= tab then
				zec.Motion.tween(tab.Bg, "Quick", {BackgroundTransparency = 1})
				zec.paint(tab.Label, "TextColor3", "Muted", "Quick")
				zec.Motion.tween(tab.Tile, "Quick", {[tab.TileAlphaProp] = tileTransparency(false)})
				zec.paint(tab.IconImg, "ImageColor3", "Muted", "Quick")
			end
		end)
		hit.InputBegan:Connect(function(event)
			if event.UserInputType ~= environment.Enum.UserInputType.MouseButton1 and event.UserInputType ~= environment.Enum.UserInputType.Touch then return end
			window.PressTab = tab
			window.PressTime = environment.os.clock()
			window.PressInput = event
			window.PressAt = utility.at(event)
		end)
		hit.MouseButton1Click:Connect(function()
			if window.DraggingTab or environment.os.clock() - (window.LastDragEnd or 0) < 0.3 then return end
			if window.Current ~= tab then zec.Sound.play("click", 0.8) end
			window:SelectTab(tab)
		end)
	end

	class.CardStyles = {"Glass", "Frosted", "Tinted", "Flat"}

	function class._applyCardStyle(window, section)
		local style, card = window.CardStyle or "Glass", section.Card
		if not card then return end
		local white = environment.Color3.new(1, 1, 1)
		local accent = zec.Theme.resolve("Accent")
		local first, second, transparency, gloss, grain = white, environment.Color3.fromRGB(208, 210, 218), 0.03, 0.9, 0.94
		if style == "Flat" then
			card.BackgroundTransparency = 0
			section.CardGrad.Color = environment.ColorSequence.new(white)
			if section.Gloss then section.Gloss.ImageTransparency = 1 end
			if section.Grain then section.Grain.ImageTransparency = 1 end
			return
		end
		if style == "Frosted" then
			second, transparency, gloss, grain = environment.Color3.fromRGB(220, 222, 230), 0.32, 0.72, 0.9
		end
		if style == "Tinted" then
			first, second, gloss = white:Lerp(accent, 0.05), white:Lerp(accent, 0.34), 0.88
		end
		card.BackgroundTransparency = transparency
		section.CardGrad.Color = environment.ColorSequence.new(first, second)
		if section.Gloss then section.Gloss.ImageTransparency = gloss end
		if section.Grain then section.Grain.ImageTransparency = grain end
	end

	function class.SetCardStyle(window, style)
		zec.trace("SetCardStyle")
		if not table.find(class.CardStyles, style) then return end
		window.CardStyle = style
		window.State.set("cardStyle", style)
		for _, tab in ipairs(window.TabList) do
			for _, section in ipairs(tab.Sections) do window:_applyCardStyle(section) end
		end
	end

	function class._nextZ(window)
		window.FloatZ += 1
		return window.FloatZ
	end

	function class._initCards(window)
		local input = zec.Services.UserInputService
		zec.U.connect(input.InputChanged, function(event)
			if window.CardPress and zec.U.sameMove(event, window.CardPress.input) then window:_cardMove() end
		end, window.Conns)
		zec.U.connect(input.InputEnded, function(event)
			if zec.U.sameEnd(event, window.CardPress and window.CardPress.input) then window:_cardEnd() end
		end, window.Conns)
	end

	function class._cardPress(window, section, input)
		window.CardPress = {sec = section, at = zec.U.at(input), t = environment.os.clock(), input = input}
		if section.Floating then section.Wrap.ZIndex = window:_nextZ() end
	end

	function class._cardMove(window)
		local press = window.CardPress
		if not press then return end
		local section, position = press.sec, zec.U.at(press.input)
		local scale = math.max(window.FloatScale.Scale, 0.1)
		if not window.CardDrag then
			local distance = (position - press.at).Magnitude
			if section.Floating and distance < 4 then return end
			if not section.Floating then
				if window.IsTouch and environment.os.clock() - press.t < 0.35 then
					if distance >= 10 then window.CardPress = nil end
					return
				end
				if distance < 12 or environment.os.clock() - press.t < 0.08 then return end
				window:FloatSection(section, (section.Card.AbsolutePosition - window.FloatLayer.AbsolutePosition) / scale)
				zec.Sound.play("click", 0.8)
			end
			local origin = (section.Wrap.AbsolutePosition - window.FloatLayer.AbsolutePosition) / scale
			window.CardDrag = {sec = section, grab = (position - window.FloatLayer.AbsolutePosition) / scale - origin, fresh = not section.WasFloating}
			window:HideTip()
			zec.Motion.tween(section.Shadow, "Quick", {ImageTransparency = 0.25})
		end
		local drag = window.CardDrag
		local target = (position - window.FloatLayer.AbsolutePosition) / scale - drag.grab
		local area, size = window.FloatLayer.AbsoluteSize / scale, section.Wrap.AbsoluteSize / scale
		target = environment.Vector2.new(math.clamp(target.X, 8 - size.X + 80, area.X - 80), math.clamp(target.Y, 4, area.Y - 40))
		section.Wrap.Position = environment.UDim2.fromOffset(target.X, target.Y)
		if section.Slot and section.SlotStroke then
			local slot = section.Slot.AbsolutePosition + section.Slot.AbsoluteSize / 2
			local card = section.Wrap.AbsolutePosition + environment.Vector2.new(section.Wrap.AbsoluteSize.X / 2, math.min(section.Wrap.AbsoluteSize.Y / 2, 40))
			local near = window.IsOpen and section.Tab == window.Current and (slot - card).Magnitude < 110 * scale
			if near ~= section.NearSlot then
				section.NearSlot = near
				zec.Motion.tween(section.SlotStroke, "Quick", {Transparency = near and 0.2 or 0.86})
				if section.SlotGlow then zec.Motion.tween(section.SlotGlow, "Quick", {ImageTransparency = near and 0.7 or 1}) end
			end
		end
	end

	function class._cardEnd(window)
		window.CardPress = nil
		local drag = window.CardDrag
		if not drag then return end
		window.CardDrag = nil
		window.LastCardDrag = environment.os.clock()
		local section = drag.sec
		zec.Motion.tween(section.Shadow, "Base", {ImageTransparency = 0.3})
		if section.NearSlot then
			section.NearSlot = false
			window:DockSection(section)
			return
		end
		local position, floats = section.Wrap.Position, window.State.get("floats", {})
		if type(floats) ~= "table" then floats = {} end
		floats[section.Key] = {math.floor(position.X.Offset), math.floor(position.Y.Offset)}
		window.State.data.floats = floats
		window.State.save()
	end

	function class.FloatSection(window, section, position)
		zec.trace("FloatSection")
		if section.Floating or window.Destroyed then return end
		local wrap, utility, theme = section.Wrap, zec.U, zec.Theme
		local scale = math.max(window.FloatScale.Scale, 0.1)
		local size = wrap.AbsoluteSize / scale
		local slot = utility.new("Frame", {Name = "Slot", Size = environment.UDim2.new(1, 0, 0, math.max(44, size.Y)),
			LayoutOrder = wrap.LayoutOrder, BackgroundTransparency = 1, Parent = wrap.Parent})
		local ghost = utility.new("Frame", {Name = "Ghost", Size = environment.UDim2.new(1, -4, 1, -4), Position = environment.UDim2.fromOffset(2, 2),
			BorderSizePixel = 0, BackgroundTransparency = 0.6, Parent = slot})
		theme.bind(ghost, "BackgroundColor3", "Surface")
		utility.corner(ghost, 14)
		section.SlotStroke = utility.stroke(ghost, environment.Color3.new(1, 1, 1), 1, 0.86)
		theme.bind(section.SlotStroke, "Color", "Accent")
		section.SlotGlow = zec.Tex.image(slot, "glow", {Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.new(1, 60, 1, 60), ImageTransparency = 1})
		if section.SlotGlow then theme.bind(section.SlotGlow, "ImageColor3", "Accent") end
		zec.icon({Parent = ghost, Icon = "picture-in-picture-2", Size = 20, Pos = environment.UDim2.fromScale(0.5, 0.42),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Faint"})
		local caption = zec.label({Parent = ghost, Text = zec.tr("Floating · drag back to dock"), Font = zec.Font.Medium(), Size = 12,
			Pos = environment.UDim2.fromScale(0, 0.42), Box = environment.UDim2.new(1, 0, 0, 16), AlignX = environment.Enum.TextXAlignment.Center, Color = "Faint"})
		caption.Position = environment.UDim2.new(0, 0, 0.42, 16)
		section.Slot = slot
		wrap.Parent = window.FloatLayer
		wrap.Size = environment.UDim2.new(0, math.floor(size.X), 0, math.floor(size.Y))
		position = position or (wrap.AbsolutePosition - window.FloatLayer.AbsolutePosition) / scale
		wrap.Position = environment.UDim2.fromOffset(position.X, position.Y)
		wrap.ZIndex = window:_nextZ()
		section.Floating, section.WasFloating = true, true
		table.insert(window.Floats, section)
		if section.Shadow then section.Shadow.ImageTransparency = 0.3 end
		if section.Rim then section.Rim.ImageTransparency = 0.3 end
		local dock = utility.new("TextButton", {Name = "Dock", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = environment.UDim2.fromOffset(24, 24), LayoutOrder = 9, ZIndex = 7, Parent = section.Accessory})
		zec.tile(dock, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Elevated", Alpha = 0.3, Z = 7})
		local icon = zec.icon({Parent = dock, Icon = "undo-2", Size = 13, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 8})
		dock.MouseEnter:Connect(function()
			zec.paint(icon, "ImageColor3", "Text", "Quick")
			window:ShowTip("Return to window")
		end)
		utility.leave(dock, function()
			zec.paint(icon, "ImageColor3", "Muted", "Quick")
			window:HideTip()
		end)
		dock.MouseButton1Click:Connect(function()
			window:HideTip()
			zec.Sound.play("click")
			window:DockSection(section)
		end)
		section.DockButton = dock
		section:_refreshVisibility()
		local floats = window.State.get("floats", {})
		if type(floats) ~= "table" then floats = {} end
		floats[section.Key] = {math.floor(position.X), math.floor(position.Y)}
		window.State.data.floats = floats
		window.State.save()
		window:_refreshTabState(section.Tab)
	end

	function class.FloatTab(window, tab, position)
		zec.trace("FloatTab")
		if type(tab) == "string" then tab = window.Tabs[tab] end
		if not tab or window.Destroyed then return end
		local scale = math.max(window.FloatScale.Scale, 0.1)
		local area = window.FloatLayer.AbsoluteSize / scale
		local origin = environment.Vector2.new(math.max(12, position.X), math.max(12, position.Y))
		local parked = window.Parking and tab.Frame.Parent == window.Parking
		if parked then
			tab.Frame.Visible = false
			tab.Frame.Parent = window.Body
			if tab.RefreshGen ~= zec.Refresh.gen then
				zec.Refresh.sync(tab.Frame)
				tab.RefreshGen = zec.Refresh.gen
			end
		end
		local x, y = origin.X, origin.Y
		local right, rowHeight = math.min(origin.X + 640, area.X - 24), 0
		for _, section in ipairs(tab.Sections) do
			if section.Floating or section.Hidden then continue end
			local size = section.Wrap.AbsoluteSize / math.max(window.Scale.Scale, 0.1)
			if x + size.X > right and x > origin.X then
				x, y, rowHeight = origin.X, y + rowHeight + 14, 0
			end
			window:FloatSection(section, environment.Vector2.new(math.clamp(x, 8, math.max(8, area.X - size.X - 8)), math.clamp(y, 8, math.max(8, area.Y - 80))))
			x += size.X + 14
			rowHeight = math.max(rowHeight, size.Y)
		end
		if parked and window.Current ~= tab then tab.Frame.Parent = window.Parking end
		window:_refreshTabState(tab)
	end

	function class.DockTab(window, tab)
		zec.trace("DockTab")
		if type(tab) == "string" then tab = window.Tabs[tab] end
		if not tab then return end
		for _, section in ipairs(tab.Sections) do
			if section.Floating then window:DockSection(section) end
		end
		window:_refreshTabState(tab)
	end

	function class._refreshTabState(window, tab)
		if not tab or not tab.PageHost then return end
		local total, floating = 0, 0
		for _, section in ipairs(tab.Sections) do
			if not section.Hidden then
				total += 1
				if section.Floating then floating += 1 end
			end
		end
		local empty = total > 0 and floating == total
		if empty and not tab.EmptyState then
			local utility, theme = zec.U, zec.Theme
			local frame = utility.new("Frame", {Name = "Popped", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.45),
				Size = environment.UDim2.fromOffset(240, 150), BackgroundTransparency = 1, ZIndex = 3, Parent = tab.PageHost})
			local glow = zec.Tex.image(frame, "glow", {AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.35),
				Size = environment.UDim2.fromOffset(200, 200), ImageTransparency = 0.86, ZIndex = 2})
			if glow then theme.bind(glow, "ImageColor3", "Accent") end
			zec.icon({Parent = frame, Icon = "picture-in-picture-2", Size = 30, Pos = environment.UDim2.new(0.5, 0, 0, 28),
				Anchor = environment.Vector2.new(0.5, 0.5), Color = "Faint", Z = 4})
			zec.label({Parent = frame, Text = zec.tr("Panels are floating"), Font = zec.Font.Semi(), Size = 14, Pos = environment.UDim2.fromOffset(0, 56),
				Box = environment.UDim2.new(1, 0, 0, 20), AlignX = environment.Enum.TextXAlignment.Center, Color = "Muted", Z = 4, Name = "Caption"})
			local dock = utility.new("TextButton", {Name = "DockAll", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				AnchorPoint = environment.Vector2.new(0.5, 0), Position = environment.UDim2.new(0.5, 0, 0, 92), Size = environment.UDim2.fromOffset(150, 34), ZIndex = 4, Parent = frame})
			zec.tile(dock, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", SliceScale = 0.6, Z = 4})
			local rim = zec.Tex.image(dock, "rim9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.64, ImageTransparency = 0.6, ZIndex = 6})
			if rim then theme.bind(rim, "ImageColor3", "Glass") end
			zec.label({Parent = dock, Text = zec.tr("Dock all"), Font = zec.Font.Semi(), Size = 13, Box = environment.UDim2.fromScale(1, 1),
				AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 7, Name = "Caption"})
			local scale = utility.new("UIScale", {Parent = dock})
			dock.MouseEnter:Connect(function() zec.Motion.tween(scale, "Quick", {Scale = 1.05}) end)
			utility.leave(dock, function() zec.Motion.tween(scale, "Quick", {Scale = 1}) end)
			dock.MouseButton1Click:Connect(function() zec.Sound.play("click"); window:DockTab(tab) end)
			tab.EmptyState = frame
		end
		if tab.EmptyState then tab.EmptyState.Visible = empty end
		for _, section in ipairs(tab.Sections) do
			if section.Slot then section.Slot.Visible = not empty end
		end
	end

	function class.DockSection(window, section)
		zec.trace("DockSection")
		if not section.Floating then return end
		section.Floating = false
		local index = table.find(window.Floats, section)
		if index then table.remove(window.Floats, index) end
		local wrap, slot = section.Wrap, section.Slot
		if slot and slot.Parent then
			wrap.LayoutOrder = slot.LayoutOrder
			wrap.Parent = slot.Parent
			slot:Destroy()
		end
		section.Slot, section.SlotStroke, section.SlotGlow = nil, nil, nil
		wrap.Position = environment.UDim2.new()
		wrap.Size = environment.UDim2.new(1, 0, 0, wrap.AbsoluteSize.Y / math.max(window.Scale.Scale, 0.1))
		wrap.ZIndex = 1
		if section.DockButton then section.DockButton:Destroy(); section.DockButton = nil end
		if section.Shadow then zec.Motion.tween(section.Shadow, "Base", {ImageTransparency = 0.62}) end
		if section.Rim then section.Rim.ImageTransparency = 0.5 end
		environment.task.defer(function() if section._sync then section._sync() end end)
		section:_refreshVisibility()
		local floats = window.State.get("floats", {})
		if type(floats) == "table" then
			floats[section.Key] = nil
			window.State.data.floats = floats
			window.State.save()
		end
		window:_refreshTabState(section.Tab)
	end

	function class._reorderPosition(window)
		return (zec.U.at(window.PressInput).Y - window.TabCanvas.AbsolutePosition.Y) / math.max(window.Scale.Scale, 0.1)
	end

	function class._reorderMove(window)
		local tab = window.PressTab
		if not tab and not window.DraggingTab then return end
		if not window.DraggingTab then
			local position = zec.U.at(window.PressInput)
			if window.IsTouch and environment.os.clock() - (window.PressTime or 0) < 0.35 then
				if (position - window.PressAt).Magnitude >= 9 then window.PressTab = nil end
				return
			end
			if (position - window.PressAt).Magnitude < 9 then return end
			window.DraggingTab = tab
			window.DragOffset = window:_reorderPosition() - (tab.TargetY or 0)
			tab.Row.ZIndex = 10
			window:HideTip()
			zec.Motion.tween(tab.Bg, "Quick", {BackgroundTransparency = 0.25})
			zec.paint(tab.BgStroke, "Color", "Accent", "Quick")
			zec.Motion.tween(tab.BgStroke, "Quick", {Transparency = 0.35})
			if tab.Glow then zec.Motion.tween(tab.Glow, "Quick", {ImageTransparency = 0.5}) end
			zec.Sound.play("tick")
		end

		tab = window.DraggingTab
		if not tab then return end
		window:_tabPopFeedback(tab)
		local group = tab.Group
		local height = window.SidebarCollapsed and 36 or window.RowH
		local first = group.Tabs[1] and group.Tabs[1].TargetY or 0
		local last = first + math.max(0, #group.Tabs - 1) * (height + 2)
		local y = math.clamp(window:_reorderPosition() - window.DragOffset, first - 8, last + 8)
		tab.Row.Position = environment.UDim2.fromOffset(8, y)
		local center, cursor, target = y + height / 2, first, 1
		for _, other in ipairs(group.Tabs) do
			if other ~= tab then
				if center > cursor + height / 2 then target += 1 end
				cursor += height + 2
			end
		end
		target = math.clamp(target, 1, #group.Tabs)
		local current = table.find(group.Tabs, tab)
		if current and current ~= target then
			table.remove(group.Tabs, current)
			table.insert(group.Tabs, target, tab)
			window:_layoutTabs(true)
			zec.Sound.play("tick", 0.6)
		end
	end

	function class._tabPopFeedback(window, tab)
		local position = zec.U.at(window.PressInput)
		local edge = window.Sidebar.AbsolutePosition.X + window.Sidebar.AbsoluteSize.X
		local intent = position.X > edge + 46 * math.max(window.Scale.Scale, 0.1) and #tab.Sections > 0
		if not window.TabGhost then
			local utility, theme = zec.U, zec.Theme
			local frame = utility.new("CanvasGroup", {Name = "TabGhost", AnchorPoint = environment.Vector2.new(0.5, 0.5), Size = environment.UDim2.fromOffset(160, 44),
				BorderSizePixel = 0, GroupTransparency = 1, Visible = false, ZIndex = 400, Parent = window.FloatLayer})
			theme.bind(frame, "BackgroundColor3", "Elevated")
			utility.corner(frame, 14)
			local rim = zec.Tex.image(frame, "rim9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 1, ImageTransparency = 0.3, ZIndex = 402})
			if rim then
				theme.bind(rim, "ImageColor3", "Accent")
			else
				theme.bind(utility.stroke(frame, environment.Color3.new(1, 1, 1), 1, 0.4), "Color", "Accent")
			end
			local shadow = zec.Tex.image(window.FloatLayer, "shadow9", {Name = "TabGhostShadow", AnchorPoint = environment.Vector2.new(0.5, 0.5),
				Size = environment.UDim2.fromOffset(220, 100), SliceScale = 1, ImageTransparency = 1, Visible = false, ZIndex = 399})
			zec.tile(frame, {Name = "Tile", Size = environment.UDim2.fromOffset(28, 28), Pos = environment.UDim2.fromOffset(8, 8), Color = "Accent", Z = 401})
			window.TabGhost = {Frame = frame, Shadow = shadow,
				Icon = zec.icon({Parent = frame, Icon = "layout-panel-top", Size = 15, Pos = environment.UDim2.fromOffset(22, 22),
					Anchor = environment.Vector2.new(0.5, 0.5), Color = "OnAccent", Z = 403}),
				Label = zec.label({Parent = frame, Text = "", Font = zec.Font.Semi(), Size = 13, Pos = environment.UDim2.fromOffset(44, 0),
					Box = environment.UDim2.new(1, -52, 1, 0), Truncate = true, Z = 403})}
		end

		local ghost = window.TabGhost
		local offset = (position - window.FloatLayer.AbsolutePosition) / math.max(window.FloatScale.Scale, 0.1)
		ghost.Frame.Position = environment.UDim2.fromOffset(offset.X + 96, offset.Y)
		if ghost.Shadow then ghost.Shadow.Position = environment.UDim2.fromOffset(offset.X + 96, offset.Y + 6) end
		if intent == window.TabPopIntent then return end
		window.TabPopIntent = intent
		ghost.Label.Text = tab.Label and tab.Label.Text or tab.Name
		if tab.IconImg and tab.IconImg.Image ~= "" then
			ghost.Icon.Image, ghost.Icon.ImageRectOffset, ghost.Icon.ImageRectSize = tab.IconImg.Image, tab.IconImg.ImageRectOffset, tab.IconImg.ImageRectSize
			ghost.Icon.Visible = true
		end
		if intent then
			ghost.Frame.Visible = true
			if ghost.Shadow then ghost.Shadow.Visible = true end
			zec.Sound.play("click", 0.7)
		end
		zec.Motion.tween(ghost.Frame, "Base", {GroupTransparency = intent and 0 or 1})
		if ghost.Shadow then zec.Motion.tween(ghost.Shadow, "Base", {ImageTransparency = intent and 0.45 or 1}) end
		zec.Motion.tween(tab.Row, "Quick", {GroupTransparency = intent and 0.45 or 0})
		if not intent then
			environment.task.delay(0.2, function()
				if not window.TabPopIntent then
					ghost.Frame.Visible = false
					if ghost.Shadow then ghost.Shadow.Visible = false end
				end
			end)
		end
	end

	function class._reorderEnd(window)
		local tab = window.DraggingTab
		window.PressTab = nil
		if not tab then return end
		window.DraggingTab = nil
		window.LastDragEnd = environment.os.clock()
		if window.TabPopIntent then
			window.TabPopIntent = false
			local ghost = window.TabGhost
			if ghost then
				zec.Motion.tween(ghost.Frame, "Quick", {GroupTransparency = 1})
				if ghost.Shadow then zec.Motion.tween(ghost.Shadow, "Quick", {ImageTransparency = 1}) end
				environment.task.delay(0.2, function()
					ghost.Frame.Visible = false
					if ghost.Shadow then ghost.Shadow.Visible = false end
				end)
			end
			zec.Motion.tween(tab.Row, "Quick", {GroupTransparency = 0})
			local position = (zec.U.at(window.PressInput) - window.FloatLayer.AbsolutePosition) / math.max(window.FloatScale.Scale, 0.1)
			window:FloatTab(tab, position - environment.Vector2.new(80, 20))
		end
		tab.Row.ZIndex = 1
		window:_styleTab(tab, window.Current == tab, true)
		window:_layoutTabs(true)
		local order = {}
		for _, group in ipairs(window.Groups) do
			local names = {}
			for _, item in ipairs(group.Tabs) do table.insert(names, item.Name) end
			order[group.Key] = names
		end
		window.State.data.tabOrder = order
		window.State.save()
		if window.OnTabOrder then environment.pcall(window.OnTabOrder, order) end
	end

	function class._buildBackdrop(window)
		local utility, textures, theme = zec.U, zec.Tex, zec.Theme
		local backdrop = utility.new("Frame", {
			Name = "Backdrop", Size = environment.UDim2.fromScale(1, 1),
			BackgroundTransparency = 1, ZIndex = 0, Parent = window.Win,
		})
		window.Backdrop = backdrop
		local layers = {}

		layers.meshA = textures.image(backdrop, "meshA", {
			Name = "MeshA", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.25, 0.18),
			Size = environment.UDim2.fromScale(1.5, 1.5), ImageTransparency = 0.84, ZIndex = 0,
		})

		if layers.meshA then
			theme.bind(layers.meshA, "ImageColor3", "Accent")
		end

		layers.meshB = textures.image(backdrop, "meshB", {
			Name = "MeshB", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.85, 0.9),
			Size = environment.UDim2.fromScale(1.4, 1.4), ImageTransparency = 0.9, ZIndex = 0,
		})

		if layers.meshB then
			theme.bind(layers.meshB, "ImageColor3", function(tokens)
				return tokens.Accent:Lerp(environment.Color3.fromRGB(80, 110, 255), 0.55)
			end)
		end

		layers.auraA = textures.image(backdrop, "glow", {
			Name = "AuraA", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromOffset(60, 10),
			Size = environment.UDim2.fromOffset(640, 540), ImageTransparency = 0.84, ZIndex = 0,
		})

		if layers.auraA then
			theme.bind(layers.auraA, "ImageColor3", "Accent")
		end

		layers.auraB = textures.image(backdrop, "glow", {
			Name = "AuraB", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(1, 40, 1, 60),
			Size = environment.UDim2.fromOffset(660, 480), ImageTransparency = 0.9, ZIndex = 0,
		})

		if layers.auraB then
			theme.bind(layers.auraB, "ImageColor3", function(tokens)
				return window.BgStyle == "Halloween" and class.HalloweenEmber or tokens.Accent
			end)
		end

		layers.pattern = utility.new("ImageLabel", {
			Name = "Pattern", BackgroundTransparency = 1, BorderSizePixel = 0, Size = environment.UDim2.fromScale(1, 1),
			ImageTransparency = 1, ZIndex = 0, Parent = backdrop,
		})
		theme.bind(layers.pattern, "ImageColor3", function(tokens)
			return window.BgStyle == "Halloween" and environment.Color3.new(1, 1, 1) or tokens.Glass
		end)

		layers.hwMoon = utility.new("ImageLabel", {
			Name = "HwMoon", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.new(1, -96, 0, 92), Size = environment.UDim2.fromOffset(250, 250),
			Image = class.HalloweenArt.moon, ImageColor3 = environment.Color3.fromRGB(255, 186, 120),
			ImageTransparency = 1, Visible = false, ZIndex = 0, Parent = backdrop,
		})
		layers.hwWeb = utility.new("ImageLabel", {
			Name = "HwWeb", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = environment.Vector2.new(1, 0),
			Position = environment.UDim2.fromScale(1, 0), Size = environment.UDim2.fromOffset(200, 200),
			Image = class.HalloweenArt.web, ImageTransparency = 1, Visible = false, ZIndex = 0, Parent = backdrop,
		})
		layers.hwWeb2 = utility.new("ImageLabel", {
			Name = "HwWeb2", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = environment.Vector2.new(1, 1),
			Position = environment.UDim2.fromScale(1, 1), Size = environment.UDim2.fromOffset(140, 140), Rotation = 90,
			Image = class.HalloweenArt.web, ImageTransparency = 1, Visible = false, ZIndex = 0, Parent = backdrop,
		})

		layers.hwBats = {}

		for index = 1, 3 do
			layers.hwBats[index] = utility.new("ImageLabel", {
				Name = "HwBat" .. index, BackgroundTransparency = 1, BorderSizePixel = 0,
				AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromOffset(-200, 60),
				Size = environment.UDim2.fromOffset(62 - index * 10, 62 - index * 10), Image = class.HalloweenArt.sheet,
				ImageRectSize = environment.Vector2.new(105, 105), ImageColor3 = environment.Color3.fromRGB(8, 6, 6),
				ImageTransparency = 1, Visible = false, ZIndex = 0, Parent = backdrop,
			})
		end

		layers.vignette = textures.image(backdrop, "vignette", {
			Name = "Vignette", Size = environment.UDim2.fromScale(1, 1), ImageTransparency = 0.3, ZIndex = 0,
		})
		layers.grain = textures.image(backdrop, "grain", {
			Name = "Grain", Size = environment.UDim2.fromScale(1, 1), ImageTransparency = 0.82, ZIndex = 0,
		})
		window.BgLayers = layers

		local state = {layers = layers, backdrop = backdrop}
		environment.task.spawn(function()
			window:_animateBackdrop(state)
		end)
	end

	function class._animateBackdrop(window, state)
		local layers = state.layers
		local elapsed, nextBats = 0, 6

		while not window.Destroyed do
			environment.task.wait(0.08)
			local isHalloween = window.BgStyle == "Halloween"

			if not window.IsOpen or not zec.Motion.enabled or (window.BgStyle ~= "Aurora" and not isHalloween) then
				continue
			end

			elapsed += 0.08

			if layers.auraA then
				layers.auraA.Position = environment.UDim2.fromOffset(60 + environment.math.sin(elapsed * 0.35) * 34,
					10 + environment.math.cos(elapsed * 0.27) * 22)
			end

			if layers.auraB then
				layers.auraB.Position = environment.UDim2.new(1, 40 + environment.math.cos(elapsed * 0.22) * 38,
					1, 60 + environment.math.sin(elapsed * 0.31) * 24)
			end

			if layers.meshA then
				layers.meshA.Position = environment.UDim2.fromScale(0.25 + environment.math.sin(elapsed * 0.11) * 0.06,
					0.18 + environment.math.cos(elapsed * 0.09) * 0.05)
			end

			if layers.meshB then
				layers.meshB.Position = environment.UDim2.fromScale(0.85 + environment.math.cos(elapsed * 0.1) * 0.06,
					0.9 + environment.math.sin(elapsed * 0.12) * 0.05)
			end

			if isHalloween and layers.hwBats and elapsed >= nextBats then
				nextBats = elapsed + 16 + environment.math.random() * 12
				window:_launchBats(state)
			end
		end
	end

	function class._launchBats(window, state)
		local layers = state.layers
		local scale = environment.math.max(window.Scale.Scale, 0.05)
		local width = state.backdrop.AbsoluteSize.X / scale
		local height = state.backdrop.AbsoluteSize.Y / scale
		local top = 40 + environment.math.random() * environment.math.max(height * 0.3, 1)
		local isRightward = environment.math.random() < 0.5
		local started = environment.os.clock()

		for index, bat in environment.ipairs(layers.hwBats) do
			local vertical = (index - 1) * 22 + environment.math.random() * 10
			local offset = (index - 1) * 46
			bat.ImageRectSize = environment.Vector2.new(isRightward and 105 or -105, 105)
			bat.Position = environment.UDim2.fromOffset(isRightward and -80 - offset or width + 80 + offset, top + vertical)
			bat.Rotation = isRightward and -8 or 8
			bat.ImageTransparency = 0.3
			bat.Visible = true
			zec.Motion.tween(bat, environment.TweenInfo.new(7.5, environment.Enum.EasingStyle.Linear), {
				Position = environment.UDim2.fromOffset(isRightward and width + 80 + offset or -80 - offset,
					top + vertical - 50 - environment.math.random() * 30),
			})
		end

		if window.HwFlap then
			environment.pcall(function()
				window.HwFlap:Disconnect()
			end)
		end

		window.HwFlap = zec.Services.RunService.RenderStepped:Connect(function()
			local elapsed = environment.os.clock() - started

			if elapsed > 7.8 or window.Destroyed or window.BgStyle ~= "Halloween" then
				if window.HwFlap then
					window.HwFlap:Disconnect()
					window.HwFlap = nil
				end

				for _, bat in environment.ipairs(layers.hwBats) do
					bat.Visible = false
				end
				return
			end

			for index, bat in environment.ipairs(layers.hwBats) do
				local frame = environment.math.floor(elapsed * (15 + index * 2) + index * 5) % 16
				bat.ImageRectOffset = environment.Vector2.new(frame % 4 * 105 + (isRightward and 0 or 105),
					environment.math.floor(frame / 4) * 105)
			end
		end)
	end

	function class._buildDecor(window)
		local art, decor, utility = class.HalloweenArt, {bats = {}}, zec.U
		local glow = zec.Tex.get("glow") or ""
		local function image(properties, parent)
			properties.BackgroundTransparency = 1
			properties.BorderSizePixel = 0
			properties.Parent = parent
			return utility.new("ImageLabel", properties)
		end
		decor.back = utility.new("Frame", {Name = "HwBack", BackgroundTransparency = 1, Size = environment.UDim2.fromScale(1, 1), ZIndex = 0, Visible = false, Parent = window.Backdrop})
		decor.web = image({Name = "Web", AnchorPoint = environment.Vector2.new(1, 0), Position = environment.UDim2.fromScale(1, 0),
			Size = environment.UDim2.fromOffset(128, 128), Image = art.web, ImageTransparency = 0.5}, decor.back)
		decor.moonGlow = image({Name = "MoonGlow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(1, -178, 0, 33),
			Size = environment.UDim2.fromOffset(120, 120), Image = glow, ImageColor3 = environment.Color3.fromRGB(255, 214, 130), ImageTransparency = 0.8}, decor.back)
		decor.moon = image({Name = "Moon", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(1, -178, 0, 33),
			Size = environment.UDim2.fromOffset(46, 46), Image = art.witchMoon, ImageTransparency = 0.08}, decor.back)
		decor.bats[1] = image({Name = "MoonBat", AnchorPoint = environment.Vector2.new(0.5, 0.5), Size = environment.UDim2.fromOffset(20, 20),
			Image = art.sheet, ImageRectSize = environment.Vector2.new(105, 105), ImageColor3 = environment.Color3.fromRGB(10, 6, 6)}, decor.back)
		decor.side = utility.new("Frame", {Name = "HwSide", BackgroundTransparency = 1, Size = environment.UDim2.fromScale(1, 1),
			ZIndex = 5, Visible = false, Parent = window.Footer or window.Backdrop})
		decor.pkGlow = image({Name = "PumpkinGlow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(0, 76, 0.5, 0),
			Size = environment.UDim2.fromOffset(96, 64), Image = glow, ImageColor3 = environment.Color3.fromRGB(255, 118, 24), ImageTransparency = 0.66, ZIndex = 5}, decor.side)
		decor.pkA = image({Name = "PumpkinA", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(0, 68, 0.5, 0),
			Size = environment.UDim2.fromOffset(28, 28), Image = art.pumpkinA, ZIndex = 6}, decor.side)
		decor.pkB = image({Name = "PumpkinB", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(0, 92, 0.5, 2),
			Size = environment.UDim2.fromOffset(30, 30), Image = art.pumpkinB, ZIndex = 6}, decor.side)
		window.HwDecor = decor
		local started = false
		decor.start = function()
			if started then return end
			started = true
			local info = environment.TweenInfo.new(3.4, environment.Enum.EasingStyle.Sine, environment.Enum.EasingDirection.InOut, -1, true)
			zec.Motion.tween(decor.moonGlow, info, {ImageTransparency = 0.88, Size = environment.UDim2.fromOffset(104, 104)})
		end
		local start, pumpkin = environment.os.clock(), 0.66
		window.HwDecorConn = zec.Services.RunService.RenderStepped:Connect(function(delta)
			if window.Destroyed then
				if window.HwDecorConn then window.HwDecorConn:Disconnect(); window.HwDecorConn = nil end
				return
			end
			if not window.IsOpen or not decor.back.Visible then return end
			local sideVisible = not window.SidebarCollapsed
			if decor.side.Visible ~= sideVisible then decor.side.Visible = sideVisible end
			if not zec.Motion.enabled then return end
			local elapsed, factor = environment.os.clock() - start, math.clamp(delta * 12, 0, 1)
			local noise = math.noise(elapsed * 2.7, 0.31) + math.noise(elapsed * 7.3, 1.7) * 0.4
			pumpkin += (0.62 - noise * 0.2 - pumpkin) * factor
			decor.pkGlow.ImageTransparency = math.clamp(pumpkin, 0.4, 0.9)
			local bat, angle = decor.bats[1], elapsed * 0.9
			local flipped = -math.sin(angle) < 0
			bat.Position = environment.UDim2.new(1, -178 + math.cos(angle) * 40, 0, 30 + math.sin(angle) * 12)
			bat.ImageRectSize = environment.Vector2.new(flipped and -105 or 105, 105)
			local frame = math.floor(elapsed * 18) % 16
			bat.ImageRectOffset = environment.Vector2.new(frame % 4 * 105 + (flipped and 105 or 0), math.floor(frame / 4) * 105)
		end)
	end

	function class._applyBackground(window)
		local layers = window.BgLayers

		if not layers then
			return
		end

		local style, intensity = window.BgStyle, window.BgIntensity
		local isHalloween = style == "Halloween"
		local isAurora = style == "Aurora" or isHalloween
		local function transparency(value)
			return environment.math.clamp(1 - (1 - value) * intensity, 0, 1)
		end

		if layers.meshA then
			layers.meshA.ImageTransparency = transparency(isAurora and 0.84 or 0.965)
		end

		if layers.meshB then
			layers.meshB.ImageTransparency = transparency(isAurora and 0.9 or 0.975)
		end

		if isHalloween and layers.meshA then
			layers.meshA.ImageTransparency = transparency(0.965)
		end

		if isHalloween and layers.meshB then
			layers.meshB.ImageTransparency = transparency(0.98)
		end

		if layers.auraA then
			local value = isAurora and (isHalloween and 0.93 or 0.84)
			layers.auraA.ImageTransparency = transparency(value or 0.9)
		end

		if layers.auraB then
			local value = isAurora and (isHalloween and 0.92 or 0.9)
			layers.auraB.ImageTransparency = transparency(value or 0.94)
			layers.auraB.ImageColor3 = isHalloween and class.HalloweenEmber or zec.Theme.tokens.Accent
		end

		if window.HwDrift then
			environment.pcall(function() window.HwDrift:Cancel() end)
			window.HwDrift = nil
		end

		for _, layer in environment.ipairs({"hwMoon", "hwWeb", "hwWeb2"}) do
			if layers[layer] then
				layers[layer].Visible = false
			end
		end

		if window.HwDecor then
			window.HwDecor.back.Visible = isHalloween
			window.HwDecor.side.Visible = isHalloween and not window.SidebarCollapsed

			if isHalloween and window.HwDecor.start then
				window.HwDecor.start()
			end
		end

		if layers.hwBats and not isHalloween then
			for _, bat in environment.ipairs(layers.hwBats) do
				bat.Visible = false
			end
		end

		window:_applyPattern(style, transparency)

		if layers.grain then
			layers.grain.ImageTransparency = transparency(style == "Noise" and 0.55 or 0.82)
		end
	end

	function class._applyPattern(window, style, transparency)
		local pattern = window.BgLayers.pattern
		local settings = BACKGROUND_PATTERNS[style]

		if not settings then
			pattern.ImageTransparency = 1
			return
		end

		pattern.Size = environment.UDim2.fromScale(1, 1)
		pattern.Position = environment.UDim2.fromOffset(0, 0)
		pattern.ImageColor3 = zec.Theme.tokens.Glass or pattern.ImageColor3
		local asset = zec.Tex.get(settings.tex)

		if asset then
			local specification = zec.Tex.specs[settings.tex]
			pattern.Image = asset
			pattern.ScaleType = environment.Enum.ScaleType.Tile
			pattern.TileSize = environment.UDim2.fromOffset(specification.w, specification.h)
			pattern.ImageTransparency = transparency(settings.alpha)
		end
	end

	function class.SetBackground(window, style)
		zec.trace("SetBackground")

		for _, candidate in environment.ipairs(class.BackgroundStyles) do
			if candidate == style then
				window.BgStyle = style
				window.State.set("bgStyle", style)
				window:_applyBackground()
				return
			end
		end
	end

	function class.SetBackgroundIntensity(window, value)
		zec.trace("SetBackgroundIntensity")
		window.BgIntensity = environment.math.clamp(environment.tonumber(value) or 1, 0, 1.5)
		window.State.set("bgIntensity", window.BgIntensity)
		window:_applyBackground()
	end

	function class.SetOpacity(window, value)
		zec.trace("SetOpacity")
		window.Opacity = environment.math.clamp(environment.tonumber(value) or 1, 0.5, 1)
		window.State.set("opacity", window.Opacity)
		window.Win.BackgroundTransparency = 1 - window.Opacity

		if window.Sidebar then
			window.Sidebar.BackgroundTransparency = 0.3 + (1 - window.Opacity) * 0.7
		end
	end

	function class.SetCornerRadius(window, value)
		zec.trace("SetCornerRadius")
		local radius = environment.math.clamp(environment.tonumber(value) or 1, 0, 2)
		window.State.set("radius", radius)
		zec.U.setRadius(radius)
		zec.Tex.setRadius()
	end

	function class.SetFont(window, value)
		zec.trace("SetFont")

		if zec.Font.setFamily(value) then
			window.State.set("font", zec.Font.name)
		end
	end

	function class.SetTextScale(window, value)
		zec.trace("SetTextScale")
		local scale = environment.math.clamp(environment.tonumber(value) or 1, 0.8, 1.3)
		window.State.set("textScale", scale)
		zec.Font.setScale(scale)
	end

	function class.SetSounds(window, value)
		zec.Sound.enabled = value and true or false
		window.State.set("sounds", zec.Sound.enabled)
	end

	function class.SetVolume(window, value)
		zec.Sound.volume = environment.math.clamp(environment.tonumber(value) or 0.5, 0, 1)
		window.State.set("volume", zec.Sound.volume)
	end

	function class.SetMotion(window, value)
		zec.Motion.enabled = value and true or false
		window.State.set("motion", zec.Motion.enabled)
	end

	function class.SetTooltips(window, value)
		window.TooltipsOn = value and true or false
		window.State.set("tooltips", window.TooltipsOn)

		if not window.TooltipsOn then
			window:HideTip()
		end
	end

	function class.SetLauncher(window, value)
		window.LauncherOn = (value or window.IsTouch) and true or false
		window.State.set("launcher", window.LauncherOn)

		if window.Launcher then
			window.Launcher.Visible = window.LauncherOn and not (window.IsTouch and window.IsOpen)
		end
	end

	function class.SetAccent(window, color)
		zec.trace("SetAccent")

		if environment.typeof(color) ~= "Color3" then
			return
		end

		zec.Theme.set("Accent", color)
		window.State.set("accent", color:ToHex())
	end

	function class.SetBase(window, base)
		zec.trace("SetBase")
		if zec.Theme.setBase(base) then
			window.State.set("base", base)
			window.State.set("panel", nil)
			window.PanelColor = nil
		end
	end

	function class.IsHalloween(window)
		return zec.Theme.base == "Halloween" and window.BgStyle == "Halloween"
	end

	function class.SetHalloween(window, enabled)
		zec.trace("SetHalloween")
		local state, theme = window.State, zec.Theme
		if enabled then
			if not window:IsHalloween() then
				state.set("preHw", {base = theme.base ~= "Halloween" and theme.base or nil,
					panel = window.PanelColor and window.PanelColor:ToHex() or nil,
					accent = theme.tokens.Accent and theme.tokens.Accent:ToHex() or nil,
					bgStyle = window.BgStyle ~= "Halloween" and window.BgStyle or nil})
			end
			window:SetBase("Halloween")
			window:SetAccent(environment.Color3.fromHex(class.HalloweenAccent))
			window:SetBackground("Halloween")
		else
			local saved = state.get("preHw", nil)
			if type(saved) ~= "table" then saved = window.HalloweenFallback or {} end
			window:SetBase(saved.base and saved.base ~= "Custom" and saved.base ~= "Halloween" and saved.base or "Light")
			if saved.panel then environment.pcall(function() window:SetPanelColor(environment.Color3.fromHex(saved.panel)) end) end
			if saved.accent then environment.pcall(function() window:SetAccent(environment.Color3.fromHex(saved.accent)) end) end
			window:SetBackground(saved.bgStyle and saved.bgStyle ~= "Halloween" and saved.bgStyle or "Aurora")
		end
		state.set("hwOn", enabled and true or false)
		if window.AppearanceRefs then environment.pcall(function() window:SyncAppearance() end) end
	end

	function class.SetPanelColor(window, color)
		zec.trace("SetPanelColor")
		if environment.typeof(color) ~= "Color3" then return end
		window.PanelColor = color
		window.State.set("panel", color:ToHex())
		zec.Theme.base = "Custom"
		if window._panelQueued then return end
		window._panelQueued = true
		environment.task.delay(0.06, function()
			window._panelQueued = false
			if window.PanelColor and not window.Destroyed then
				zec.Theme.setMany(zec.Theme.panelFrom(window.PanelColor))
				zec.Theme.base = "Custom"
			end
		end)
	end


	local function cloneProfileValue(value, seen)
		if type(value) ~= "table" then return value end
		seen = seen or {}
		if seen[value] then return seen[value] end
		local out = {}
		seen[value] = out
		for key, item in pairs(value) do
			if type(key) == "string" or type(key) == "number" then
				local itemType = type(item)
				if itemType == "table" then
					out[key] = cloneProfileValue(item, seen)
				elseif itemType == "string" or itemType == "number" or itemType == "boolean" then
					out[key] = item
				end
			end
		end
		return out
	end

	function class.SaveProfile(window, name)
		if type(name) ~= "string" then return false end
		name = string.gsub(name, "^%s*(.-)%s*$", "%1")
		if name == "" then return false end
		local snapshot = {}
		for key, value in pairs(window.State.data) do
			if key ~= "__profiles" then snapshot[key] = cloneProfileValue(value) end
		end
		local profiles = window.State.data.__profiles
		if type(profiles) ~= "table" then profiles = {} end
		profiles[name] = snapshot
		window.State.data.__profiles = profiles
		window.State.save()
		return true
	end

	function class.ListProfiles(window)
		local names = {}
		local profiles = window.State.data.__profiles
		if type(profiles) == "table" then
			for name in pairs(profiles) do
				if type(name) == "string" then table.insert(names, name) end
			end
		end
		table.sort(names)
		return names
	end

	function class.DeleteProfile(window, name)
		local profiles = window.State.data.__profiles
		if type(profiles) ~= "table" or type(name) ~= "string" or profiles[name] == nil then return false end
		profiles[name] = nil
		window.State.data.__profiles = profiles
		window.State.save()
		return true
	end

	function class.LoadProfile(window, name)
		if type(name) ~= "string" then return false end
		local profiles = window.State.data.__profiles
		if type(profiles) ~= "table" or type(profiles[name]) ~= "table" then return false end
		local snapshot = cloneProfileValue(profiles[name])
		local data = window.State.data
		for key in pairs(data) do
			if key ~= "__profiles" then data[key] = nil end
		end
		for key, value in pairs(snapshot) do data[key] = value end
		window.State.save()

		-- reapplique l'apparence depuis les donnees restaurees
		if data.base then environment.pcall(function() window:SetBase(data.base) end) end
		if data.panel then environment.pcall(function() window:SetPanelColor(environment.Color3.fromHex(data.panel)) end) end
		if data.accent then environment.pcall(function() window:SetAccent(environment.Color3.fromHex(data.accent)) end) end
		environment.pcall(function() window:SetCornerRadius(tonumber(data.radius) or 1) end)
		if data.font then environment.pcall(function() window:SetFont(data.font) end) end
		environment.pcall(function() window:SetTextScale(tonumber(data.textScale) or 1) end)
		environment.pcall(function() window:SetScale(tonumber(data.scale) or window.DefaultScale) end)
		environment.pcall(function() window:SetAutoFit(data.autoFit ~= false) end)
		environment.pcall(function() window:SetBlur(data.blur == true) end)
		if data.bgStyle then environment.pcall(function() window:SetBackground(data.bgStyle) end) end
		environment.pcall(function() window:SetBackgroundIntensity(tonumber(data.bgIntensity) or 1) end)
		if data.cardStyle then environment.pcall(function() window:SetCardStyle(data.cardStyle) end) end
		if data.density then environment.pcall(function() window:SetDensity(data.density) end) end
		environment.pcall(function() window:SetSidebarWidth(tonumber(data.sidebarWidth) or window.DefaultSidebarWidth) end)
		environment.pcall(function() window:SetOpacity(tonumber(data.opacity) or 0.93) end)
		if window.SetGroupLabels then environment.pcall(function() window:SetGroupLabels(data.groupLabels ~= false) end) end
		if window.SetTooltips then environment.pcall(function() window:SetTooltips(data.tooltips ~= false) end) end
		if window.SetLauncher then environment.pcall(function() window:SetLauncher(data.launcher ~= false) end) end
		if window.SetWatermark and data.watermark ~= nil then environment.pcall(function() window:SetWatermark(data.watermark == true) end) end
		if window.SetKeybindList and data.keybindList ~= nil then environment.pcall(function() window:SetKeybindList(data.keybindList == true) end) end
		return true
	end

	function class.OpenProfiles(window)
		local utility, theme = zec.U, zec.Theme
		local backdrop = utility.new("TextButton", {Name = "ProfilesBackdrop", Text = "", AutoButtonColor = false,
			Size = environment.UDim2.fromScale(1, 1), BackgroundColor3 = environment.Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45, ZIndex = 60, Parent = window.PopLayer})
		local card = utility.new("CanvasGroup", {Name = "Profiles", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.new(0, 480, 0, 420),
			BackgroundTransparency = 0, GroupTransparency = 1, ZIndex = 61, Parent = window.PopLayer})
		theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 14)
		local stroke = utility.stroke(card, environment.Color3.new(1, 1, 1), 1, 1)
		theme.bind(stroke, "Color", "Glass")
		utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(205, 207, 214)), Rotation = 90, Parent = card})

		local handle = {Destroyed = false, Frame = card, Backdrop = backdrop}
		local function close()
			if handle.Destroyed then return end
			handle.Destroyed = true
			zec.Motion.tween(card, "Quick", {GroupTransparency = 1})
			zec.Motion.tween(backdrop, "Quick", {BackgroundTransparency = 1})
			environment.task.delay(0.25, function()
				environment.pcall(function() card:Destroy() end)
				environment.pcall(function() backdrop:Destroy() end)
			end)
		end
		handle.Destroy = close
		handle.Close = close

		zec.label({Parent = card, Text = "Config profiles", Font = zec.Font.Bold(), Size = 16,
			Pos = environment.UDim2.fromOffset(20, 16), Box = environment.UDim2.new(1, -40, 0, 22), Z = 62})
		local input = utility.new("TextBox", {Name = "ProfileName", PlaceholderText = "Profile name...", Text = "",
			FontFace = zec.Font.Semi(), TextSize = 13, ClearTextOnFocus = false,
			TextXAlignment = environment.Enum.TextXAlignment.Left,
			Size = environment.UDim2.new(1, -160, 0, 36), Position = environment.UDim2.fromOffset(20, 52),
			ZIndex = 62, Parent = card})
		theme.bind(input, "BackgroundColor3", "Surface2")
		theme.bind(input, "TextColor3", "Text")
		theme.bind(input, "PlaceholderColor3", "Muted")
		utility.corner(input, 10)
		utility.new("UIPadding", {PaddingLeft = environment.UDim.new(0, 10), PaddingRight = environment.UDim.new(0, 10), Parent = input})

		local saveButton = utility.new("TextButton", {Name = "Save", Text = "", AutoButtonColor = false,
			AnchorPoint = environment.Vector2.new(1, 0), Position = environment.UDim2.new(1, -20, 0, 52),
			Size = environment.UDim2.new(0, 110, 0, 36), ZIndex = 62, Parent = card})
		theme.bind(saveButton, "BackgroundColor3", "Accent")
		utility.corner(saveButton, 10)
		zec.label({Parent = saveButton, Text = "Save", Font = zec.Font.Semi(), Size = 13,
			Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 63})

		local list = utility.new("ScrollingFrame", {Name = "List", Position = environment.UDim2.fromOffset(20, 104),
			Size = environment.UDim2.new(1, -40, 1, -172), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y,
			ScrollingDirection = environment.Enum.ScrollingDirection.Y, ZIndex = 62, Parent = card})
		theme.bind(list, "ScrollBarImageColor3", "Faint")
		utility.list(list, 8, environment.Enum.FillDirection.Vertical, environment.Enum.HorizontalAlignment.Left, environment.Enum.VerticalAlignment.Top)

		local function profileButton(parent, text, color, x, callback)
			local button = utility.new("TextButton", {Name = "Action", Text = "", AutoButtonColor = false,
				AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, x, 0.5, 0),
				Size = environment.UDim2.new(0, 80, 0, 28), BackgroundTransparency = 1, ZIndex = 63, Parent = parent})
			zec.label({Parent = button, Text = text, Font = zec.Font.Semi(), Size = 12, Color = color,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Z = 64})
			utility.connect(button.MouseButton1Click, callback, window.Conns)
			return button
		end

		local function refresh()
			for _, child in ipairs(list:GetChildren()) do
				if child.Name == "ProfileRow" then environment.pcall(function() child:Destroy() end) end
			end
			local names = window:ListProfiles()
			if #names == 0 then
				zec.label({Parent = list, Name = "ProfileRow", Text = "No profiles yet. Save the current configuration above.",
					Font = zec.Font.Regular(), Size = 12, Color = "Muted", Wrap = true,
					Box = environment.UDim2.new(1, -8, 0, 36), Z = 62})
				return
			end
			for index, name in ipairs(names) do
				local row = utility.new("Frame", {Name = "ProfileRow", Size = environment.UDim2.new(1, -8, 0, 36),
					BackgroundTransparency = 1, LayoutOrder = index, ZIndex = 62, Parent = list})
				zec.tile(row, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Surface2", Alpha = 0.5, Z = 62})
				zec.label({Parent = row, Text = name, Font = zec.Font.Semi(), Size = 13,
					Pos = environment.UDim2.fromOffset(12, 0), Box = environment.UDim2.new(1, -178, 0, 36), Truncate = true, Z = 63})
				profileButton(row, "Load", "Accent", -84, function()
					if window:LoadProfile(name) then
						window:Notify({Title = "Profile loaded", Text = name, Kind = "success", Duration = 3})
					end
				end)
				profileButton(row, "Delete", "Danger", -12, function()
					window:DeleteProfile(name)
					refresh()
				end)
			end
		end

		utility.connect(saveButton.MouseButton1Click, function()
			local name = string.gsub(input.Text or "", "^%s*(.-)%s*$", "%1")
			if name == "" then return end
			if window:SaveProfile(name) then
				input.Text = ""
				refresh()
				window:Notify({Title = "Profile saved", Text = name, Kind = "success", Duration = 3})
			end
		end, window.Conns)

		local closeButton = utility.new("TextButton", {Name = "Close", Text = "", AutoButtonColor = false,
			AnchorPoint = environment.Vector2.new(1, 1), Position = environment.UDim2.new(1, -20, 1, -16),
			Size = environment.UDim2.new(0, 110, 0, 36), ZIndex = 62, Parent = card})
		theme.bind(closeButton, "BackgroundColor3", "Surface2")
		utility.corner(closeButton, 10)
		zec.label({Parent = closeButton, Text = "Close", Font = zec.Font.Semi(), Size = 13,
			Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "Text", Z = 63})
		utility.connect(closeButton.MouseButton1Click, function() close() end, window.Conns)
		utility.connect(backdrop.MouseButton1Click, function() close() end, window.Conns)

		refresh()
		window:OpenPopup({close = close})
		zec.Motion.tween(card, "Quick", {GroupTransparency = 0})
		zec.Motion.tween(cardScale, "Pop", {Scale = 1})
		return handle
	end

	function class.ResetAppearance(window)
		local keys = {"accent", "radius", "font", "textScale", "scale", "autoFit", "blur", "bgStyle", "bgIntensity", "opacity", "tooltips",
			"launcher", "base", "cardStyle", "density", "watermark", "keybindList", "sidebarWidth", "panel"}
		for _, key in ipairs(keys) do window.State.data[key] = nil end
		window.State.save()
		window.PanelColor = nil
		local defaults = window.StateDefaults
		if type(defaults) == "table" then
			if defaults.base then window:SetBase(defaults.base) end
			if defaults.panel then environment.pcall(function() window:SetPanelColor(environment.Color3.fromHex(defaults.panel)) end) end
			if defaults.accent then environment.pcall(function() window:SetAccent(environment.Color3.fromHex(defaults.accent)) end) end
			window:SetCornerRadius(tonumber(defaults.radius) or 1)
			if defaults.font then window:SetFont(defaults.font) end
			window:SetTextScale(tonumber(defaults.textScale) or 1)
			window:SetScale(tonumber(defaults.scale) or window.DefaultScale)
			window:SetAutoFit(defaults.autoFit ~= false)
			window:SetBlur(defaults.blur == true)
			if defaults.bgStyle then window:SetBackground(defaults.bgStyle) end
			window:SetBackgroundIntensity(tonumber(defaults.bgIntensity) or 1)
			if defaults.cardStyle then window:SetCardStyle(defaults.cardStyle) end
			if defaults.density then window:SetDensity(defaults.density) end
			window:SetSidebarWidth(tonumber(defaults.sidebarWidth) or window.DefaultSidebarWidth)
			window:SetOpacity(tonumber(defaults.opacity) or 0.93)
			if defaults.groupLabels ~= nil and window.SetGroupLabels then window:SetGroupLabels(defaults.groupLabels) end
			if window.SetTooltips then window:SetTooltips(defaults.tooltips ~= false) end
			if defaults.launcher ~= nil and window.SetLauncher then window:SetLauncher(defaults.launcher) end
			window.State.save()
			if window.OnReset then environment.pcall(window.OnReset) end
			return
		end
		zec.Theme.setBase("Light")
		zec.Theme.set("Accent", zec.Theme.Presets.Ocean)
		window:SetCornerRadius(1)
		window:SetFont("Builder Sans")
		window:SetTextScale(1)
		window:SetScale(window.DefaultScale)
		window:SetAutoFit(true)
		window:SetBlur(false)
		window:SetBackground("Aurora")
		window:SetBackgroundIntensity(1)
		window:SetCardStyle("Glass")
		window:SetDensity("Comfortable")
		window:SetSidebarWidth(window.DefaultSidebarWidth)
		window:SetOpacity(0.93)
		for _, key in ipairs({"accent", "radius", "font", "textScale", "scale", "blur", "bgStyle", "bgIntensity", "opacity"}) do window.State.data[key] = nil end
		window.State.save()
		if window.OnReset then environment.pcall(window.OnReset) end
	end

	function class._buildClose(window, header)
		local utility, textures, theme = zec.U, zec.Tex, zec.Theme
		local button = utility.new("TextButton", {
			Name = "Close", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -20, 0, 31),
			Size = environment.UDim2.fromOffset(34, 34), ZIndex = 5, Parent = header,
		})
		local scale = utility.new("UIScale", {Parent = button})
		local glow = textures.image(button, "glow", {
			Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(84, 84), ImageTransparency = 1, ZIndex = 4,
		})

		if glow then
			theme.bind(glow, "ImageColor3", "Danger")
		end

		local face, isImage = zec.tile(button, {
			Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Elevated", Alpha = 0.05, SliceScale = 0.6, Z = 5,
		})
		local rim = textures.image(button, "rim9", {
			Name = "Rim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.64, ImageTransparency = 0.72, ZIndex = 7,
		})

		if rim then
			theme.bind(rim, "ImageColor3", "Glass")
		end

		local icon = zec.icon({
			Parent = button, Icon = "x", Size = 16, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 8,
		})
		local colorProperty = isImage and "ImageColor3" or "BackgroundColor3"
		local tween = zec.Motion.tween

		button.MouseEnter:Connect(function()
			tween(face, "Quick", {[colorProperty] = theme.resolve("Danger")})
			tween(icon, "Quick", {ImageColor3 = environment.Color3.new(1, 1, 1)})

			if glow then
				tween(glow, "Quick", {ImageTransparency = 0.72})
			end

			tween(scale, "Quick", {Scale = 1.06})
			zec.Sound.play("hover", 0.6)
			window:ShowTip("Close")
		end)

		utility.leave(button, function()
			tween(face, "Quick", {[colorProperty] = theme.resolve("Elevated")})
			tween(icon, "Quick", {ImageColor3 = theme.resolve("Muted")})

			if glow then
				tween(glow, "Quick", {ImageTransparency = 1})
			end

			tween(scale, "Quick", {Scale = 1})
			window:HideTip()
		end)

		button.MouseButton1Down:Connect(function()
			tween(scale, "Quick", {Scale = 0.9})
		end)
		button.MouseButton1Up:Connect(function()
			tween(scale, "PopSmall", {Scale = 1.06})
		end)
		button.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			window:HideTip()
			window:Close()
		end)
		window.CloseButton = button

		if window.IsTouch then
			button.Size = environment.UDim2.fromOffset(42, 42)
			button.Position = environment.UDim2.new(1, -16, 0, 31)
			icon.Size = environment.UDim2.fromOffset(19, 19)

			if glow then
				glow.Size = environment.UDim2.fromOffset(70, 70)
			end

			local hitPad = utility.new("TextButton", {
				Name = "HitPad", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
				Size = environment.UDim2.fromOffset(56, 56), ZIndex = 9, Parent = button,
			})
			hitPad.MouseButton1Down:Connect(function() tween(scale, "Quick", {Scale = 0.9}) end)
			hitPad.MouseButton1Up:Connect(function() tween(scale, "PopSmall", {Scale = 1}) end)
			hitPad.MouseButton1Click:Connect(function()
				zec.Sound.play("click")
				window:HideTip()
				window:Close()
			end)
		end

		theme.onChange(function(role)
			if role == "Elevated" or role == "Danger" then
				environment.pcall(function()
					face[colorProperty] = theme.resolve("Elevated")
				end)
			end
		end)
	end

	function class.AddHeaderButton(window, options)
		options = options or {}
		local header = window.CloseButton and window.CloseButton.Parent

		if not header then
			return nil
		end

		window.HeaderButtons = window.HeaderButtons or {}
		local index = #window.HeaderButtons + 1
		local buttonSize = window.IsTouch and 42 or 34
		local spacing = buttonSize + 8
		local margin = window.IsTouch and 16 or 20
		local utility, textures, theme = zec.U, zec.Tex, zec.Theme
		local hoverColor = options.HoverColor or theme.resolve("Accent")
		local button = utility.new("TextButton", {
			Name = options.Name or "HeaderButton", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -(margin + spacing * index), 0, 31),
			Size = environment.UDim2.fromOffset(buttonSize, buttonSize), ZIndex = 5, Parent = header,
		})
		local scale = utility.new("UIScale", {Parent = button})
		local glowSize = window.IsTouch and 70 or 84
		local glow = textures.image(button, "glow", {
			Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(glowSize, glowSize), ImageTransparency = 1, ZIndex = 4,
		})

		if glow then
			glow.ImageColor3 = hoverColor
		end

		local face, isImage = zec.tile(button, {
			Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Elevated", Alpha = 0.05, SliceScale = 0.6, Z = 5,
		})
		local rim = textures.image(button, "rim9", {
			Name = "Rim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.64, ImageTransparency = 0.72, ZIndex = 7,
		})

		if rim then
			theme.bind(rim, "ImageColor3", "Glass")
		end

		local icon

		if options.Image then
			local width = options.ImageSize and options.ImageSize.X or 18
			local height = options.ImageSize and options.ImageSize.Y or 14

			if window.IsTouch then
				width = environment.math.floor(width * 1.2 + 0.5)
				height = environment.math.floor(height * 1.2 + 0.5)
			end

			icon = utility.new("ImageLabel", {
				Name = "Icon", BackgroundTransparency = 1, Image = options.Image,
				AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
				Size = environment.UDim2.fromOffset(width, height), ScaleType = environment.Enum.ScaleType.Fit,
				ImageColor3 = theme.resolve("Muted"), ZIndex = 8, Parent = button,
			})
		end

		if not options.Image then
			icon = zec.icon({
				Parent = button, Icon = options.Icon or "circle", Size = window.IsTouch and 19 or 16,
				Pos = environment.UDim2.fromScale(0.5, 0.5), Anchor = environment.Vector2.new(0.5, 0.5),
				Color = "Muted", Z = 8,
			})
		end

		local colorProperty = isImage and "ImageColor3" or "BackgroundColor3"
		local isHovered = false
		local tween = zec.Motion.tween

		button.MouseEnter:Connect(function()
			isHovered = true
			tween(face, "Quick", {[colorProperty] = hoverColor})
			tween(icon, "Quick", {ImageColor3 = environment.Color3.new(1, 1, 1)})

			if glow then
				tween(glow, "Quick", {ImageTransparency = 0.72})
			end

			tween(scale, "Quick", {Scale = 1.06})
			zec.Sound.play("hover", 0.6)

			if options.Tip then
				window:ShowTip(options.Tip)
			end
		end)

		utility.leave(button, function()
			isHovered = false
			tween(face, "Quick", {[colorProperty] = theme.resolve("Elevated")})
			tween(icon, "Quick", {ImageColor3 = theme.resolve("Muted")})

			if glow then
				tween(glow, "Quick", {ImageTransparency = 1})
			end

			tween(scale, "Quick", {Scale = 1})
			window:HideTip()
		end)

		button.MouseButton1Down:Connect(function() tween(scale, "Quick", {Scale = 0.9}) end)
		button.MouseButton1Up:Connect(function() tween(scale, "PopSmall", {Scale = 1.06}) end)
		button.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			window:HideTip()

			if options.Callback then
				environment.task.spawn(options.Callback)
			end
		end)

		theme.onChange(function(role)
			if isHovered then
				return
			end

			if role == "Elevated" or role == "Muted" then
				environment.pcall(function()
					face[colorProperty] = theme.resolve("Elevated")
					icon.ImageColor3 = theme.resolve("Muted")
				end)
			end
		end)

		table.insert(window.HeaderButtons, button)
		return button
	end

	function class._acrylicStep(window)
		local part, mesh = window.AcrylicPart, window.AcrylicMesh
		local camera = environment.workspace.CurrentCamera
		if not part or not mesh or not camera then
			return
		end

		if part.Parent ~= camera then
			part.Parent = camera
		end

		local root = window.Root
		local position, size = root.AbsolutePosition, root.AbsoluteSize
		if not root.Visible or size.X < 8 or size.Y < 8 then
			mesh.Scale = environment.Vector3.zero
			return
		end

		local margin = math.floor(14 * (zec.U.radiusMult or 1) * math.max(window.Scale.Scale, 0.1) * 0.3 + 0.5) + 2
		local inset = environment.Vector2.zero
		if window.Gui and not window.Gui.IgnoreGuiInset then
			environment.pcall(function()
				inset = environment.game:GetService("GuiService"):GetGuiInset()
			end)
		end

		local viewport, cameraFrame = camera.ViewportSize, camera.CFrame
		local halfHeight = math.tan(math.rad(camera.FieldOfView) * 0.5)
		local halfWidth = halfHeight * viewport.X / math.max(viewport.Y, 1)
		local function project(x, y)
			local horizontal = (x + inset.X) / math.max(viewport.X, 1) * 2 - 1
			local vertical = 1 - (y + inset.Y) / math.max(viewport.Y, 1) * 2
			local point = environment.Vector3.new(horizontal * halfWidth, vertical * halfHeight, -1) * 0.001
			return cameraFrame:PointToWorldSpace(point)
		end

		local topLeft = project(position.X + margin, position.Y + margin)
		local topRight = project(position.X + size.X - margin, position.Y + margin)
		local bottomRight = project(position.X + size.X - margin, position.Y + size.Y - margin)
		part.CFrame = environment.CFrame.fromMatrix((topLeft + bottomRight) / 2, cameraFrame.XVector.Unit, cameraFrame.YVector.Unit, cameraFrame.ZVector.Unit)
		mesh.Scale = environment.Vector3.new((topRight - topLeft).Magnitude, (topRight - bottomRight).Magnitude, 0)
	end

	function class._blur(window, enabled)
		local runService = zec.Services.RunService
		window.AcrylicToken = (window.AcrylicToken or 0) + 1
		local token = window.AcrylicToken

		if enabled and window.BlurEnabled and not window.Destroyed then
			local camera = environment.workspace.CurrentCamera
			if not camera then
				return
			end

			if not (window.AcrylicDof and window.AcrylicDof.Parent) then
				window.AcrylicDof = zec.U.new("DepthOfFieldEffect", {
					Name = "ZecDepth", FarIntensity = 0, FocusDistance = 51.6, InFocusRadius = 50, NearIntensity = 0,
					Parent = zec.Services.Lighting,
				})
			end

			if not (window.AcrylicPart and window.AcrylicPart.Parent) then
				local part = environment.Instance.new("Part")
				part.Name = "ZecGlass"
				part.Material = environment.Enum.Material.Glass
				part.Transparency = 0.98
				part.Color = environment.Color3.new(0, 0, 0)
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Size = environment.Vector3.new(1, 1, 0)

				local mesh = environment.Instance.new("SpecialMesh")
				mesh.MeshType = environment.Enum.MeshType.Brick
				mesh.Scale = environment.Vector3.zero
				mesh.Parent = part
				part.Parent = camera
				window.AcrylicPart = part
				window.AcrylicMesh = mesh
			end

			if not window.AcrylicBound then
				window.AcrylicBound = "ZecAcrylic_" .. tostring(window.Gui and window.Gui.Name or "Zec")
				environment.pcall(function()
					runService:UnbindFromRenderStep(window.AcrylicBound)
				end)
				runService:BindToRenderStep(window.AcrylicBound, environment.Enum.RenderPriority.Camera.Value + 1, function()
					window:_acrylicStep()
				end)
			end

			zec.Motion.tween(window.AcrylicDof, "Slow", {NearIntensity = 1})
			return
		end

		if window.AcrylicDof then
			zec.Motion.tween(window.AcrylicDof, "Quick", {NearIntensity = 0})
		end

		local function cleanup()
			if window.AcrylicToken ~= token then
				return
			end

			if window.AcrylicBound then
				local binding = window.AcrylicBound
				window.AcrylicBound = nil
				environment.pcall(function()
					runService:UnbindFromRenderStep(binding)
				end)
			end

			if window.AcrylicPart then
				environment.pcall(function()
					window.AcrylicPart:Destroy()
				end)
				window.AcrylicPart = nil
				window.AcrylicMesh = nil
			end

			if window.AcrylicDof then
				environment.pcall(function()
					window.AcrylicDof:Destroy()
				end)
				window.AcrylicDof = nil
			end
		end

		if window.Destroyed then
			cleanup()
			return
		end

		environment.task.delay(0.22, cleanup)
	end

	function class.SetBlur(window, enabled)
		zec.trace("SetBlur")
		window.BlurEnabled = enabled and true or false
		window.State.set("blur", window.BlurEnabled)
		if window.IsOpen then
			window:_blur(window.BlurEnabled)
		end
	end

	function class._launcher(window, options)
		local utility, textures, theme = zec.U, zec.Tex, zec.Theme
		local saved = window.State.get("launcherPos", nil)
		local position = environment.UDim2.fromOffset(16, 70)
		if type(saved) == "table" and tonumber(saved[1]) and tonumber(saved[2]) then
			position = environment.UDim2.fromOffset(saved[1], saved[2])
		end

		local button = utility.new("TextButton", {
			Name = "Launcher", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = position, Size = environment.UDim2.fromOffset(150, 42), Visible = window.LauncherOn, ZIndex = 25, Parent = window.Gui,
		})
		local scale = utility.new("UIScale", {Parent = button})
		window.LauncherBase = 1
		local shadow = textures.image(button, "shadow9", {
			Name = "Shadow", Position = environment.UDim2.fromOffset(-22, -14), Size = environment.UDim2.new(1, 44, 1, 46),
			SliceScale = 1, ImageTransparency = 0.5, ZIndex = 24,
		})
		local card = utility.new("Frame", {
			Name = "Card", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
			BorderSizePixel = 0, BackgroundTransparency = 0.04, ZIndex = 26, Parent = button,
		})
		theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 14)
		utility.new("UIGradient", {
			Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(206, 208, 216)),
			Rotation = 90, Parent = card,
		})

		local glow = textures.image(card, "glow", {
			Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.new(0, 22, 0.5, 0),
			Size = environment.UDim2.fromOffset(120, 90), ImageTransparency = 0.85, ZIndex = 26,
		})
		if glow then
			if options.Logo and options.LogoGlow then
				glow.ImageColor3 = options.LogoGlow
			else
				theme.bind(glow, "ImageColor3", "Accent")
			end
		end

		textures.image(card, "gloss9", {Name = "Gloss", Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.79, ImageTransparency = 0.9, ZIndex = 27})
		local rim = textures.image(card, "rim9", {Name = "Rim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.79, ImageTransparency = 0.45, ZIndex = 34})
		if rim then
			theme.bind(rim, "ImageColor3", "Glass")
		else
			theme.bind(utility.stroke(card, environment.Color3.new(1, 1, 1), 1, 0.85), "Color", "Glass")
		end

		local row = utility.new("Frame", {
			Name = "Row", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
			BackgroundTransparency = 1, ZIndex = 28, Parent = card,
		})
		utility.pad(row, 0, 7, 0, 6)
		utility.list(row, 9, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Left, environment.Enum.VerticalAlignment.Center)
		local logo = utility.new("Frame", {Name = "Logo", Size = environment.UDim2.fromOffset(30, 30), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 28, Parent = row})
		if options.Logo then
			utility.new("ImageLabel", {
				Name = "Mark", BackgroundTransparency = 1, AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
				Size = environment.UDim2.fromOffset(34, 34), Image = options.Logo, ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 29, Parent = logo,
			})
		else
			zec.tile(logo, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", SliceScale = 0.5, Z = 28})
			zec.label({Parent = logo, Text = tostring(options.Initial or string.sub(options.Title or "N", 1, 1)), Font = zec.Font.Heavy(), Size = 15,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 30})
		end

		local title = zec.label({Parent = row, Text = tostring(options.Title or "Zec"), Font = zec.Font.Bold(), Size = 14,
			Box = environment.UDim2.new(0, 0, 1, 0), Auto = environment.Enum.AutomaticSize.X, Z = 29, Name = "Title"})
		title.LayoutOrder = 2
		local key
		if not window.IsTouch then
			local keyFrame = utility.new("Frame", {Name = "Key", Size = environment.UDim2.fromOffset(0, 20), AutomaticSize = environment.Enum.AutomaticSize.X,
				BorderSizePixel = 0, BackgroundTransparency = 0.45, LayoutOrder = 3, ZIndex = 29, Parent = row})
			theme.bind(keyFrame, "BackgroundColor3", "Elevated")
			utility.corner(keyFrame, 6)
			utility.pad(keyFrame, 0, 7, 0, 7)
			theme.bind(utility.stroke(keyFrame, environment.Color3.new(1, 1, 1), 1, 0.88), "Color", "Glass")
			key = zec.label({Parent = keyFrame, Text = zec.keyName and zec.keyName(window.Key) or window.Key.Name, Font = zec.Font.Semi(), Size = 11,
				Box = environment.UDim2.new(0, 0, 1, 0), Auto = environment.Enum.AutomaticSize.X, Color = "Muted", Z = 30})
		end

		local orb = utility.new("Frame", {Name = "Orb", Size = environment.UDim2.fromOffset(28, 28), BorderSizePixel = 0,
			BackgroundTransparency = 0.35, LayoutOrder = 4, ZIndex = 29, Parent = row})
		theme.bind(orb, "BackgroundColor3", "Elevated")
		utility.corner(orb, environment.UDim.new(1, 0))
		local orbStroke = utility.stroke(orb, environment.Color3.new(1, 1, 1), 1, 0.85)
		theme.bind(orbStroke, "Color", "Glass")
		local chevron = zec.icon({Parent = orb, Icon = "chevron-down", Size = 15, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 30})
		window.LauncherParts = {btn = button, card = card, orb = orb, orbStroke = orbStroke, chev = chevron, glow = glow,
			rim = rim, key = key, scale = scale, shadow = shadow}

		local function updateWidth()
			local width = math.ceil(card.AbsoluteSize.X / math.max(scale.Scale, 0.1))
			if width > 0 and button.Size.X.Offset ~= width then
				button.Size = environment.UDim2.fromOffset(width, 42)
			end
		end
		card:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateWidth)
		environment.task.defer(updateWidth)
		local isDragging = window:_launcherInput(button, title)
		window.Launcher = button
		window:OnScreenScale(function(value)
			if not button.Parent then
				return false
			end

			window.LauncherBase = value
			if not isDragging() then
				scale.Scale = value
			end
			environment.task.defer(function()
				environment.pcall(window._clampLauncher, window)
			end)
		end)
		window:_launcherState(false, true)
		utility.connect(window.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
			environment.task.defer(function()
				environment.pcall(window._clampLauncher, window)
			end)
		end, window.Conns)
		environment.task.spawn(function()
			environment.task.wait(1)
			while button.Parent and not window.Destroyed do
				environment.pcall(window._clampLauncher, window)
				if window.IsTouch and not window.IsOpen and not button.Visible then
					button.Visible = true
				end
				environment.task.wait(2)
			end
		end)
	end

	function class._launcherInput(window, button, title)
		local utility, parts = zec.U, window.LauncherParts
		local tween = zec.Motion.tween
		local easing = environment.Enum.EasingStyle
		local direction = environment.Enum.EasingDirection
		local press = environment.TweenInfo.new(0.1, easing.Quad, direction.Out)
		local release = environment.TweenInfo.new(0.34, easing.Quint, direction.Out)
		local dragging, moved, start, position, input

		button.InputBegan:Connect(function(event)
			if not utility.isClick(event) then
				return
			end

			start, position, input = event.Position, button.Position, event
			dragging = true
			moved = false
			tween(parts.scale, press, {Scale = window.LauncherBase * 0.95})
		end)
		utility.connect(zec.Services.UserInputService.InputChanged, function(event)
			if not dragging or not utility.sameMove(event, input) then
				return
			end

			local delta = event.Position - start
			if delta.Magnitude > 6 then
				moved = true
			end
			if moved then
				local area = window:_launcherArea()
				local x = math.clamp(position.X.Offset + delta.X, 4, math.max(4, area.X - button.AbsoluteSize.X - 4))
				local y = math.clamp(position.Y.Offset + delta.Y, 4, math.max(4, area.Y - button.AbsoluteSize.Y - 4))
				button.Position = environment.UDim2.fromOffset(x, y)
			end
		end, window.Conns)
		utility.connect(zec.Services.UserInputService.InputEnded, function(event)
			if not dragging or not utility.sameEnd(event, input) then
				return
			end

			dragging = false
			tween(parts.scale, release, {Scale = window.LauncherBase})
			if moved then
				window.State.set("launcherPos", {math.floor(button.Position.X.Offset), math.floor(button.Position.Y.Offset)})
				return
			end

			zec.Sound.play("click")
			window:Toggle()
		end, window.Conns)
		button.MouseEnter:Connect(function()
			if parts.rim then tween(parts.rim, "Quick", {ImageTransparency = 0.2}) end
			if parts.shadow then tween(parts.shadow, "Quick", {ImageTransparency = 0.35}) end
			if not dragging then tween(parts.scale, "Quick", {Scale = window.LauncherBase * 1.03}) end
			zec.paint(title, "TextColor3", "Text", "Quick")
			if not window.IsOpen then zec.paint(parts.chev, "ImageColor3", "Text", "Quick") end
		end)
		utility.leave(button, function()
			if parts.rim then tween(parts.rim, "Quick", {ImageTransparency = 0.45}) end
			if parts.shadow then tween(parts.shadow, "Quick", {ImageTransparency = 0.5}) end
			if not dragging then tween(parts.scale, release, {Scale = window.LauncherBase}) end
			if not window.IsOpen then zec.paint(parts.chev, "ImageColor3", "Muted", "Quick") end
		end)

		return function() return dragging end
	end

	function class._launcherArea(window)
		local size = window.Gui and window.Gui.AbsoluteSize
		if not size or size.X < 120 or size.Y < 120 then
			local camera = environment.workspace.CurrentCamera
			return camera and camera.ViewportSize or environment.Vector2.new(1280, 720)
		end

		return size
	end

	function class._clampLauncher(window)
		local launcher = window.Launcher
		if not launcher or not launcher.Parent then
			return
		end

		local area = window:_launcherArea()
		if area.X < 120 or area.Y < 120 then
			return
		end

		local width, height = launcher.AbsoluteSize.X, launcher.AbsoluteSize.Y
		if width < 1 or height < 1 then
			width, height = 150, 42
		end

		local position = launcher.Position
		local x = math.floor(math.clamp(position.X.Offset, 4, math.max(4, area.X - width - 4)))
		local y = math.floor(math.clamp(position.Y.Offset, 4, math.max(4, area.Y - height - 4)))
		if x ~= position.X.Offset or y ~= position.Y.Offset or position.X.Scale ~= 0 or position.Y.Scale ~= 0 then
			launcher.Position = environment.UDim2.fromOffset(x, y)
			environment.pcall(function()
				window.State.set("launcherPos", {x, y})
			end)
		end
	end

	function class._launcherState(window, isOpen, instant)
		local parts = window.LauncherParts
		if not parts then
			return
		end

		local easing = environment.Enum.EasingStyle
		local direction = environment.Enum.EasingDirection
		local info = instant and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.35, easing.Quint, direction.Out)
		local tween = zec.Motion.tween

		tween(parts.chev, info, {Rotation = isOpen and 180 or 0})
		zec.paint(parts.chev, "ImageColor3", isOpen and "Accent" or "Muted", info)
		zec.paint(parts.orb, "BackgroundColor3", isOpen and "Accent" or "Elevated", info)
		tween(parts.orb, info, {BackgroundTransparency = isOpen and 0.8 or 0.35})
		zec.paint(parts.orbStroke, "Color", isOpen and "Accent" or "Glass", info)
		tween(parts.orbStroke, info, {Transparency = isOpen and 0.45 or 0.85})

		if parts.glow then
			tween(parts.glow, info, {ImageTransparency = isOpen and 0.62 or 0.85})
		end
	end

	function class._input(window)
		local input = zec.Services.UserInputService
		zec.U.connect(input.InputBegan, function(event)
			if window.Destroyed or window.Listening then
				return
			end

			if event.KeyCode == window.Key and window.Key ~= environment.Enum.KeyCode.Unknown and not input:GetFocusedTextBox() then
				window:Toggle()
			end
		end, window.Conns)
		zec.U.connect(zec.Services.RunService.RenderStepped, function()
			if not window.Tip.Visible then
				return
			end

			local mouse = input:GetMouseLocation()
			local viewport = environment.workspace.CurrentCamera.ViewportSize
			local size = window.Tip.AbsoluteSize
			local x = math.min(mouse.X + 14, viewport.X - size.X - 6)
			local y = math.min(mouse.Y + 18, viewport.Y - size.Y - 6)
			window.Tip.Position = environment.UDim2.fromOffset(x, y)
		end, window.Conns)
	end

	function class._syncFooter(window)
		local key = zec.keyName and zec.keyName(window.Key) or window.Key.Name
		if window.FooterKey then
			window.FooterKey.Text = key
		end
		if window.LauncherParts and window.LauncherParts.key then
			window.LauncherParts.key.Text = key
		end
		if window.SidebarCollapsed and window.FooterText then
			window.FooterText.TextTransparency = 1
			window.FooterChip.AnchorPoint = environment.Vector2.new(0.5, 0.5)
			window.FooterChip.Position = environment.UDim2.new(0.5, 0, 0.5, 1)
		end
	end

	function class.Notify(window, options)
		if type(options) == "string" then options = {Title = options} end
		options = options or {}
		local kinds = {
			info = {token = "Accent", icon = "bell"}, success = {token = "Success", icon = "circle-check"},
			warning = {token = "Warning", icon = "triangle-alert"}, danger = {token = "Danger", icon = "circle-x"},
			error = {token = "Danger", icon = "circle-x"},
		}
		local kind = kinds[string.lower(tostring(options.Kind or options.Type or "info"))] or kinds.info
		local duration = math.max(tonumber(options.Duration) or 4, 0.5)
		local utility, theme, textures = zec.U, zec.Theme, zec.Tex
		local new, tween = utility.new, zec.Motion.tween
		local udim, vector, enum = environment.UDim2, environment.Vector2, environment.Enum
		local white = environment.Color3.new(1, 1, 1)
		local enter = environment.TweenInfo.new(0.38, enum.EasingStyle.Quint, enum.EasingDirection.Out)
		local exit = environment.TweenInfo.new(0.22, enum.EasingStyle.Quint, enum.EasingDirection.In)

		if not window.ToastLayout then
			window.ToastLayout = utility.list(window.Toasts, 8, enum.FillDirection.Vertical, enum.HorizontalAlignment.Right, enum.VerticalAlignment.Bottom)
		end
		window.ToastOrder = (window.ToastOrder or 0) + 1
		local toast = new("Frame", {Name = "Toast", Size = udim.new(1, 0, 0, 0), BackgroundTransparency = 1,
			LayoutOrder = window.ToastOrder, Parent = window.Toasts})
		local slide = new("Frame", {Name = "Slide", Position = udim.fromOffset(40, 0), Size = udim.new(1, 0, 0, 52), BackgroundTransparency = 1, Parent = toast})
		local shadow = textures.image(slide, "shadow9", {Name = "Shadow", Position = udim.fromOffset(-22, -14),
			Size = udim.new(1, 44, 1, 46), SliceScale = 1, ImageTransparency = 1, ZIndex = 0})
		local card = new("CanvasGroup", {Name = "Card", Size = udim.new(1, 0, 0, 52), BorderSizePixel = 0, GroupTransparency = 1, Parent = slide})
		theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 12)
		new("UIGradient", {Color = environment.ColorSequence.new(white, environment.Color3.fromRGB(214, 216, 224)), Rotation = 90, Parent = card})
		textures.image(card, "gloss9", {Name = "Gloss", Size = udim.fromScale(1, 1), SliceScale = 0.86, ImageTransparency = 0.92, ZIndex = 1})
		local tint = textures.image(card, "glow", {Name = "Tint", AnchorPoint = vector.new(0.5, 0.5), Position = udim.new(0, 30, 0.5, 0),
			Size = udim.fromOffset(150, 110), ImageTransparency = 0.86, ZIndex = 1})
		if tint then theme.bind(tint, "ImageColor3", kind.token) end
		local rim = textures.image(card, "rim9", {Name = "Rim", Size = udim.fromScale(1, 1), SliceScale = 0.86, ImageTransparency = 0.5, ZIndex = 9})
		if rim then
			theme.bind(rim, "ImageColor3", "Glass")
		else
			theme.bind(utility.stroke(card, white, 1, 0.88), "Color", "Glass")
		end
		local badge = new("Frame", {Name = "Badge", AnchorPoint = vector.new(0, 0.5), Position = udim.new(0, 13, 0.5, 0),
			Size = udim.fromOffset(30, 30), BorderSizePixel = 0, BackgroundTransparency = 0.84, ZIndex = 3, Parent = card})
		theme.bind(badge, "BackgroundColor3", kind.token)
		utility.corner(badge, environment.UDim.new(1, 0))
		theme.bind(utility.stroke(badge, white, 1, 0.62), "Color", kind.token)
		zec.icon({Parent = badge, Icon = options.Icon or kind.icon, Size = 15, Pos = udim.fromScale(0.5, 0.5),
			Anchor = vector.new(0.5, 0.5), Color = kind.token, Z = 4})
		local body = new("Frame", {Name = "Body", AnchorPoint = vector.new(0, 0.5), Position = udim.new(0, 54, 0.5, 0),
			Size = udim.new(1, -86, 0, 0), AutomaticSize = enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 3, Parent = card})
		utility.pad(body, 11, 0, 11, 0)
		utility.list(body, 2)
		zec.label({Parent = body, Text = options.Title or zec.tr("Notification"), Font = zec.Font.Semi(), Size = 14,
			Box = udim.new(1, 0, 0, 17), Truncate = true, Z = 4, Name = "Title"})
		if options.Text and options.Text ~= "" then
			zec.label({Parent = body, Text = options.Text, Font = zec.Font.Regular(), Size = 12, Box = udim.new(1, 0, 0, 0),
				Auto = enum.AutomaticSize.Y, Wrap = true, Rich = true, Color = "Muted", Z = 4, Name = "Text"}).LayoutOrder = 1
		end
		local close = new("TextButton", {Name = "Close", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			AnchorPoint = vector.new(1, 0.5), Position = udim.new(1, -8, 0.5, 0), Size = udim.fromOffset(22, 22), ZIndex = 11, Parent = card})
		local face = new("Frame", {Name = "Face", Size = udim.fromScale(1, 1), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 11, Parent = close})
		theme.bind(face, "BackgroundColor3", "Elevated")
		utility.corner(face, 7)
		local closeIcon = zec.icon({Parent = close, Icon = "x", Size = 12, Pos = udim.fromScale(0.5, 0.5), Anchor = vector.new(0.5, 0.5), Color = "Muted", Z = 12})
		closeIcon.ImageTransparency = 1
		local timer = new("Frame", {Name = "Timer", AnchorPoint = vector.new(0, 1), Position = udim.fromScale(0, 1),
			Size = udim.new(1, 0, 0, 2), BorderSizePixel = 0, BackgroundTransparency = 0.35, ZIndex = 8, Parent = card})
		theme.bind(timer, "BackgroundColor3", kind.token)
		local hit = new("TextButton", {Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = udim.fromScale(1, 1), ZIndex = 10, Parent = card})

		local function resizeCard()
			local height = math.ceil(body.AbsoluteSize.Y / math.max(window.ToastScale.Scale, 0.1))
			if height > 0 then
				local size = udim.new(1, 0, 0, math.max(52, height))
				card.Size, slide.Size = size, size
			end
		end
		body:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeCard)
		environment.task.defer(resizeCard)
		local dismissed, hovered = false, false
		local function dismiss()
			if dismissed then return end
			dismissed = true
			tween(slide, exit, {Position = udim.fromOffset(60, 0)})
			tween(card, exit, {GroupTransparency = 1})
			if shadow then tween(shadow, exit, {ImageTransparency = 1}) end
			environment.task.delay(0.2, function()
				tween(toast, "Base", {Size = udim.new(1, 0, 0, 0)})
				environment.task.delay(0.28, function() toast:Destroy() end)
			end)
		end
		hit.MouseButton1Click:Connect(function()
			if options.OnClick then environment.task.spawn(options.OnClick) end
			dismiss()
		end)
		close.MouseButton1Click:Connect(dismiss)
		local function hover(value)
			hovered = value
			tween(closeIcon, "Quick", {ImageTransparency = value and 0.1 or 1})
			tween(face, "Quick", {BackgroundTransparency = value and 0.35 or 1})
			if rim then tween(rim, "Quick", {ImageTransparency = value and 0.3 or 0.5}) end
		end
		hit.MouseEnter:Connect(function() hover(true) end)
		utility.leave(hit, function() hover(false) end)
		close.MouseEnter:Connect(function()
			hover(true)
			tween(closeIcon, "Quick", {ImageColor3 = theme.resolve("Text")})
		end)
		utility.leave(close, function() tween(closeIcon, "Quick", {ImageColor3 = theme.resolve("Muted")}) end)
		local function resizeToast(animated)
			if dismissed then return end
			local height = slide.AbsoluteSize.Y / math.max(window.ToastScale.Scale, 0.1)
			local size = udim.new(1, 0, 0, height)
			if animated then tween(toast, "Base", {Size = size}) else toast.Size = size end
		end
		slide:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() resizeToast(false) end)
		environment.task.defer(function()
			environment.task.wait()
			resizeToast(true)
			tween(slide, enter, {Position = udim.fromOffset(0, 0)})
			tween(card, enter, {GroupTransparency = 0})
			if shadow then tween(shadow, enter, {ImageTransparency = 0.45}) end
			local remaining = duration
			while not dismissed and remaining > 0 do
				local elapsed = environment.task.wait()
				if not hovered then remaining -= elapsed end
				timer.Size = udim.new(math.clamp(remaining / duration, 0, 1), 0, 0, 2)
			end
			dismiss()
		end)
		if options.Sound ~= false then zec.Sound.play("notify") end
		return {Dismiss = dismiss}
	end

	function class.RegisterKeybind(window, entry)
		window.KeybindEntries = window.KeybindEntries or {}
		table.insert(window.KeybindEntries, entry)
		window:_kbDirty()
	end

	function class._kbDirty(window)
		if window.KbPending or window.Destroyed then return end
		window.KbPending = true
		environment.task.defer(function()
			window.KbPending = false
			if window.KeybindFrame and not window.Destroyed then window:_kbRebuild() end
		end)
	end

	function class._kbCancel(window)
		if not window.KbCap then return end
		window.KbCap = nil
		environment.task.defer(function() if not window.KbCap then window.Listening = false end end)
	end

	function class._kbCapture(window, row)
		if window.KbCap == row then return end
		window:_kbCancel()
		window.KbCap = row
		row.keyButton.Text = "…"
		environment.task.defer(function() if window.KbCap == row then window.Listening = true end end)
	end

	function class._kbInput(window, input)
		local row = window.KbCap
		if not row or not window.Listening then return end

		local kind = input.UserInputType
		local key
		if kind == environment.Enum.UserInputType.Keyboard then
			if input.KeyCode == environment.Enum.KeyCode.Escape then window:_kbCancel(); window:_kbRebuild(); return end
			if input.KeyCode == environment.Enum.KeyCode.Backspace or input.KeyCode == environment.Enum.KeyCode.Delete then
				zec.Sound.play("tick")
				pcall(row.entry.set, nil)
				window:_kbCancel()
				window:_kbRebuild()
				return
			end
			if input.KeyCode ~= environment.Enum.KeyCode.Unknown then key = input.KeyCode end
		end
		if kind == environment.Enum.UserInputType.MouseButton2 or kind == environment.Enum.UserInputType.MouseButton3 then
			window.KbBoundAt = environment.os.clock()
			key = kind
		end
		if kind == environment.Enum.UserInputType.MouseButton1 or kind == environment.Enum.UserInputType.Touch then
			window.KbBoundAt = environment.os.clock()
			window:_kbCancel()
			window:_kbRebuild()
			return
		end
		if not key then return end

		zec.Sound.play("tick")
		pcall(row.entry.set, key)
		window:_kbCancel()
		window:_kbRebuild()
	end

	function class._kbRow(window, entry)
		local utility = zec.U
		local row = {entry = entry}
		row.frame = utility.new("TextButton", {Name = "Entry", Text = "", AutoButtonColor = false, Size = environment.UDim2.new(1, 0, 0, 26),
			BackgroundColor3 = environment.Color3.new(1, 1, 1), BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 8, Parent = window.KeybindList})
		utility.corner(row.frame, 10)
		row.label = utility.new("TextLabel", {Name = "Name", Text = "", BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(9, 0),
			Size = environment.UDim2.new(1, -86, 1, 0), FontFace = zec.Font.Semi(), TextSize = 11, TextXAlignment = environment.Enum.TextXAlignment.Left,
			TextTruncate = environment.Enum.TextTruncate.AtEnd, ZIndex = 9, Parent = row.frame})
		row.switch = utility.new("TextLabel", {Name = "Switch", Text = "", BackgroundTransparency = 1, AnchorPoint = environment.Vector2.new(1, 0.5),
			Position = environment.UDim2.new(1, -8, 0.5, 0), Size = environment.UDim2.fromOffset(20, 18), FontFace = zec.Font.Bold(), TextSize = 10,
			ZIndex = 9, Parent = row.frame})
		row.keyButton = utility.new("TextButton", {Name = "Key", Text = "—", AutoButtonColor = false, AnchorPoint = environment.Vector2.new(1, 0.5),
			Position = environment.UDim2.new(1, -30, 0.5, 0), Size = environment.UDim2.fromOffset(48, 18), BackgroundColor3 = environment.Color3.new(1, 1, 1),
			BackgroundTransparency = 0.88, BorderSizePixel = 0, FontFace = zec.Font.Bold(), TextSize = 10, TextColor3 = environment.Color3.new(1, 1, 1),
			ZIndex = 10, Parent = row.frame})
		utility.corner(row.keyButton, 4)
		row.keyButton.Visible = not window.IsTouch
		row.frame.MouseButton1Click:Connect(function()
			if window.KbCap or type(entry.toggle) ~= "function" then return end
			pcall(entry.toggle)
			window:_kbDirty()
		end)
		row.keyButton.MouseButton1Click:Connect(function()
			if type(entry.set) ~= "function" or window.KbCap == row or environment.os.clock() - (window.KbBoundAt or 0) < 0.3 then return end
			zec.Sound.play("click")
			window:_kbCapture(row)
		end)
		row.keyButton.MouseButton2Click:Connect(function()
			if type(entry.set) ~= "function" or window.KbCap or environment.os.clock() - (window.KbBoundAt or 0) < 0.3 then return end
			zec.Sound.play("tick")
			pcall(entry.set, nil)
			window:_kbRebuild()
		end)
		return row
	end

	function class._kbRebuild(window, immediate)
		if not window.KeybindFrame or window.Destroyed then return end

		local rows, onCount, bindCount = ZecWindow.keybindSnapshot(environment, window)
		local present = {}
		for _, item in rows do
			local row = window.KbRows[item.entry]
			if not row then row = window:_kbRow(item.entry); window.KbRows[item.entry] = row end
			present[item.entry] = true
			row.key = item.key
			if row.frame.LayoutOrder ~= item.order then row.frame.LayoutOrder = item.order end
			if row.label.Text ~= item.name then row.label.Text = item.name end
			if row.on ~= item.on then
				row.on = item.on
				row.label.TextColor3 = item.on and environment.Color3.new(1, 1, 1) or environment.Color3.fromRGB(200, 203, 214)
				row.frame.BackgroundColor3 = item.on and zec.Theme.resolve("Accent") or environment.Color3.new(1, 1, 1)
				row.frame.BackgroundTransparency = item.on and 0.2 or 0.92
				row.switch.Text = type(item.entry.toggle) == "function" and (item.on and "●" or "○") or ""
				row.switch.TextColor3 = item.on and zec.Theme.resolve("Accent") or environment.Color3.fromRGB(200, 203, 214)
			end
			if window.KbCap ~= row then
				local text = item.key and zec.keyName(item.key) or "—"
				if row.keyButton.Text ~= text then row.keyButton.Text = text end
			end
		end
		for entry, row in window.KbRows do
			if present[entry] then continue end
			if window.KbCap == row then window:_kbCancel() end
			row.frame:Destroy()
			window.KbRows[entry] = nil
		end

		window.KbEmpty.Visible = #rows == 0
		local count = tostring(onCount) .. "/" .. tostring(bindCount)
		if window.KbCountLabel.Text ~= count then window.KbCountLabel.Text = count end
		window.KeybindList.Visible = not window.KbFold
		local listHeight = #rows > 0 and #rows * 26 + (#rows - 1) * 3 or 18
		local height = window.KbFold and 32 or 32 + math.min(5 + listHeight + 6, 280)
		if window.KbHeight == height then return end
		window.KbHeight = height
		local size = environment.UDim2.fromOffset(190, height)
		if immediate or not window.KeybindFrame.Visible then window.KeybindFrame.Size = size; return end
		zec.Motion.tween(window.KeybindFrame, "Base", {Size = size})
	end

	function class._overlayBehavior(window, frame, handle, positionKey)
		local utility, input = zec.U, zec.Services.UserInputService
		local scale = utility.new("UIScale", {Parent = frame})
		local function clamp()
			local camera = environment.workspace.CurrentCamera
			if not camera or not frame.Parent or frame.AbsoluteSize.X <= 0 or frame.AbsoluteSize.Y <= 0 then return end
			local viewport, position = camera.ViewportSize, frame.Position
			local left = math.clamp(position.X.Offset, 4, math.max(4, viewport.X - frame.AbsoluteSize.X - 4))
			local top = math.clamp(position.Y.Offset, 4, math.max(4, viewport.Y - frame.AbsoluteSize.Y - 4))
			if left ~= position.X.Offset or top ~= position.Y.Offset then frame.Position = environment.UDim2.fromOffset(left, top) end
		end
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() environment.task.defer(clamp) end)
		frame:GetPropertyChangedSignal("Visible"):Connect(function() if frame.Visible then environment.task.defer(clamp) end end)
		window:OnScreenScale(function(value)
			if not frame.Parent then return false end
			scale.Scale = value
			environment.task.defer(clamp)
		end)
		local drag, origin, start
		handle.InputBegan:Connect(function(event)
			if not utility.isClick(event) then return end
			drag, origin, start = event, event.Position, frame.Position
			local connection
			connection = event.Changed:Connect(function()
				if event.UserInputState ~= environment.Enum.UserInputState.End then return end
				drag = nil
				connection:Disconnect()
				window.State.set(positionKey, {math.floor(frame.Position.X.Offset), math.floor(frame.Position.Y.Offset)})
			end)
		end)
		utility.connect(input.InputChanged, function(event)
			if not drag or not utility.sameMove(event, drag) then return end
			local delta = event.Position - origin
			frame.Position = environment.UDim2.fromOffset(start.X.Offset + delta.X, start.Y.Offset + delta.Y)
			clamp()
		end, window.Conns)
	end

	function class._buildKeybindList(window)
		local utility, input = zec.U, zec.Services.UserInputService
		local saved = window.State.get("keybindPos", nil)
		local x, y = 16, 190
		if type(saved) == "table" and tonumber(saved[1]) and tonumber(saved[2]) then x, y = tonumber(saved[1]), tonumber(saved[2]) end
		local frame = utility.new("Frame", {Name = "KeybindList", Position = environment.UDim2.fromOffset(x, y), Size = environment.UDim2.fromOffset(190, 62),
			BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = window.Gui})
		local card = utility.new("Frame", {Name = "Card", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0,
			BackgroundTransparency = 0.04, ClipsDescendants = true, ZIndex = 6, Parent = frame})
		zec.Theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 11)
		local head = utility.new("Frame", {Name = "Head", Active = true, Size = environment.UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, ZIndex = 7, Parent = card})
		utility.new("TextLabel", {Name = "Title", Text = zec.tr("Keybinds"), BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(11, 0),
			Size = environment.UDim2.new(1, -95, 1, 0), TextColor3 = environment.Color3.new(1, 1, 1), TextXAlignment = environment.Enum.TextXAlignment.Left,
			FontFace = zec.Font.Bold(), TextSize = 13, ZIndex = 8, Parent = head})
		local count = utility.new("TextLabel", {Name = "Count", Text = "0/0", BackgroundTransparency = 1, Position = environment.UDim2.new(1, -100, 0, 0),
			Size = environment.UDim2.fromOffset(40, 32), TextColor3 = environment.Color3.new(1, 1, 1), FontFace = zec.Font.Bold(), TextSize = 10, ZIndex = 8, Parent = head})
		local edit = utility.new("TextButton", {Name = "Edit", Text = "✎", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = environment.UDim2.new(1, -55, 0, 0), Size = environment.UDim2.fromOffset(22, 32), TextColor3 = environment.Color3.new(1, 1, 1),
			FontFace = zec.Font.Bold(), TextSize = 14, Visible = not window.IsTouch, ZIndex = 9, Parent = head})
		local fold = utility.new("TextButton", {Name = "Fold", Text = "⌃", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = environment.UDim2.new(1, -30, 0, 0), Size = environment.UDim2.fromOffset(22, 32), TextColor3 = environment.Color3.new(1, 1, 1),
			FontFace = zec.Font.Bold(), TextSize = 14, ZIndex = 9, Parent = head})
		local list = utility.new("ScrollingFrame", {Name = "List", Position = environment.UDim2.fromOffset(0, 32), Size = environment.UDim2.new(1, 0, 1, -32),
			BackgroundTransparency = 1, ScrollBarThickness = 2, ScrollingDirection = environment.Enum.ScrollingDirection.Y,
			CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y, ZIndex = 7, Parent = card})
		utility.list(list, 3)
		utility.pad(list, 5, 6, 6, 5)
		local empty = utility.new("TextLabel", {Name = "Empty", Text = "—", Size = environment.UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
			FontFace = zec.Font.Medium(), TextSize = 11, TextColor3 = environment.Color3.fromRGB(155, 158, 168), LayoutOrder = 1000000, ZIndex = 8, Parent = list})
		window.KeybindFrame, window.KeybindList, window.KbRows = frame, list, {}
		window.KbEmpty, window.KbCountLabel = empty, count
		window.KbEdit, window.KbFold = false, window.State.get("keybindFold", false) == true
		fold.Text = window.KbFold and "⌄" or "⌃"
		zec.Theme.onChange(function(role)
			if role ~= "Accent" or window.Destroyed then return end
			for _, row in window.KbRows do row.on = nil end
			window:_kbDirty()
		end)
		edit.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			window:_kbCancel()
			window.KbEdit = not window.KbEdit
			if window.KbEdit and window.KbFold then window.KbFold = false; window.State.set("keybindFold", false); fold.Text = "⌃" end
			window:_kbRebuild()
		end)
		fold.MouseButton1Click:Connect(function()
			zec.Sound.play("tick")
			window:_kbCancel()
			window.KbFold = not window.KbFold
			if window.KbFold then window.KbEdit = false end
			window.State.set("keybindFold", window.KbFold)
			fold.Text = window.KbFold and "⌄" or "⌃"
			window:_kbRebuild()
		end)

		window:_overlayBehavior(frame, head, "keybindPos")
		utility.connect(input.InputBegan, function(event) window:_kbInput(event) end, window.Conns)
		local elapsed = 0
		utility.connect(zec.Services.RunService.Heartbeat, function(delta)
			if window.Destroyed or not frame.Visible then return end
			elapsed += delta
			if elapsed < 0.08 then return end
			elapsed = 0
			window:_kbRebuild(true)
		end, window.Conns)
	end

	function class.SetKeybindList(window, enabled)
		enabled = not not enabled
		window.State.set("keybindList", enabled)
		if enabled then
			if not window.KeybindFrame then window:_buildKeybindList() end
			window.KeybindFrame.Visible = true
			window.KbHeight = nil
			window:_kbRebuild(true)
			return
		end
		if window.KeybindFrame then window:_kbCancel(); window.KeybindFrame.Visible = false end
	end

	function class.SetWatermarkTitle(window, title)
		window.WatermarkTitleText = title
		local label = window.WatermarkTitle
		if not label then return end

		if title then
			label.AutomaticSize = environment.Enum.AutomaticSize.None
			label.Size = environment.UDim2.new(0, 38, 1, 0)
			label.TextXAlignment = environment.Enum.TextXAlignment.Center
			label.Text = title
			return
		end
		label.Size = environment.UDim2.new(0, 0, 1, 0)
		label.AutomaticSize = environment.Enum.AutomaticSize.X
		label.TextXAlignment = environment.Enum.TextXAlignment.Left
		label.Text = tostring(window.TitleLabel and window.TitleLabel.Text or "Zec")
	end

	function class._buildWatermark(window)
		local utility, theme = zec.U, zec.Theme
		local saved = window.State.get("watermarkPos", nil)
		local x, y = 16, 16
		if type(saved) == "table" and tonumber(saved[1]) and tonumber(saved[2]) then x, y = tonumber(saved[1]), tonumber(saved[2]) end
		local frame = utility.new("Frame", {Name = "Watermark", Position = environment.UDim2.fromOffset(x, y), Size = environment.UDim2.fromOffset(0, 34),
			AutomaticSize = environment.Enum.AutomaticSize.X, BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = window.Gui})
		local card = utility.new("Frame", {Name = "Card", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
			BorderSizePixel = 0, BackgroundTransparency = 0.04, Active = true, ZIndex = 6, Parent = frame})
		theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 12)
		local row = utility.new("Frame", {Name = "Row", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
			BackgroundTransparency = 1, ZIndex = 7, Parent = card})
		utility.pad(row, 0, 12, 0, 8)
		utility.list(row, 10, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Left, environment.Enum.VerticalAlignment.Center)
		local logo = utility.new("Frame", {Name = "Logo", Size = environment.UDim2.fromOffset(22, 22), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 7, Parent = row})
		if window.LogoAsset then
			utility.new("ImageLabel", {Name = "Mark", BackgroundTransparency = 1, AnchorPoint = environment.Vector2.new(0.5, 0.5),
				Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.fromOffset(26, 26), Image = window.LogoAsset,
				ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 8, Parent = logo})
		end
		if not window.LogoAsset then
			zec.label({Parent = logo, Text = tostring(window.Initial or "N"), Font = zec.Font.Heavy(), Size = 11,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 9})
		end
		local title = zec.label({Parent = row, Name = "Title", Text = tostring(window.TitleLabel and window.TitleLabel.Text or "Zec"),
			Font = zec.Font.Bold(), Size = 13, Box = environment.UDim2.new(0, 0, 1, 0), Auto = environment.Enum.AutomaticSize.X, Z = 8})
		title.LayoutOrder = 2
		window.WatermarkTitle = title
		if window.WatermarkTitleText then window:SetWatermarkTitle(window.WatermarkTitleText) end

		local function separator(order)
			local line = utility.new("Frame", {Name = "Sep", Size = environment.UDim2.fromOffset(1, 14), BorderSizePixel = 0,
				BackgroundTransparency = 0.82, LayoutOrder = order, ZIndex = 8, Parent = row})
			theme.bind(line, "BackgroundColor3", "Glass")
		end
		local function stat(order, icon, suffix, width)
			local group = utility.new("Frame", {Name = "Stat", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
				BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 8, Parent = row})
			utility.list(group, 5, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Left, environment.Enum.VerticalAlignment.Center)
			local picture = zec.icon({Parent = group, Icon = icon, Size = 14, Color = "Muted", Z = 8})
			picture.LayoutOrder = 1
			local value = zec.label({Parent = group, Name = "Value", Text = "--", Font = zec.Font.Bold(), Size = 13,
				Box = environment.UDim2.new(0, width, 1, 0), AlignX = environment.Enum.TextXAlignment.Right, Color = "Text", Z = 8})
			value.LayoutOrder = 2
			local label = zec.label({Parent = group, Name = "Suffix", Text = suffix, Font = zec.Font.Medium(), Size = 10,
				Box = environment.UDim2.new(0, 0, 1, 0), Auto = environment.Enum.AutomaticSize.X, Color = "Faint", Z = 8})
			label.LayoutOrder = 3
			return {icon = picture, value = value}
		end
		separator(3)
		local fps = stat(4, "gauge", "FPS", 28)
		separator(5)
		local ping = stat(6, "wifi", "MS", 30)
		window:_overlayBehavior(frame, card, "watermarkPos")
		window.WatermarkFrame = frame
		if saved == nil then
			environment.task.defer(function()
				local camera = environment.workspace.CurrentCamera
				if camera and card.AbsoluteSize.X > 0 then frame.Position = environment.UDim2.fromOffset(math.floor(camera.ViewportSize.X - card.AbsoluteSize.X - 16), 16) end
			end)
		end

		local frames, started = 0, environment.os.clock()
		utility.connect(zec.Services.RunService.RenderStepped, function()
			local now = environment.os.clock()
			if not frame.Visible then frames, started = 0, now; return end
			frames += 1
			local elapsed = now - started
			if elapsed < 0.5 then return end

			local value = math.floor(frames / elapsed + 0.5)
			frames, started = 0, now
			fps.value.Text = tostring(value)
			local fpsTone = value >= 55 and "Success" or (value >= 30 and "Warning" or "Danger")
			if fps.tone ~= fpsTone then
				fps.tone = fpsTone
				zec.paint(fps.icon, "ImageColor3", fpsTone, "Base")
				zec.paint(fps.value, "TextColor3", fpsTone, "Base")
			end
			local latency
			pcall(function() latency = zec.Services.Players.LocalPlayer:GetNetworkPing() * 1000 end)
			if not latency then pcall(function() latency = environment.game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end) end
			if not latency then ping.value.Text = "--"; return end

			value = math.floor(latency + 0.5)
			ping.value.Text = tostring(value)
			local pingTone = value <= 90 and "Success" or (value <= 180 and "Warning" or "Danger")
			if ping.tone ~= pingTone then
				ping.tone = pingTone
				zec.paint(ping.icon, "ImageColor3", pingTone, "Base")
				zec.paint(ping.value, "TextColor3", pingTone, "Base")
			end
		end, window.Conns)
	end

	function class.SetWatermark(window, enabled)
		enabled = not not enabled
		window.State.set("watermark", enabled)
		if enabled then
			if not window.WatermarkFrame then window:_buildWatermark() end
			window.WatermarkFrame.Visible = true
			return
		end
		if window.WatermarkFrame then window.WatermarkFrame.Visible = false end
	end

	function class.OnKeyChanged(window, callback)
		window.KeyListeners = window.KeyListeners or {}
		table.insert(window.KeyListeners, callback)
	end

	function class.SetKey(window, key)
		if environment.typeof(key) ~= "EnumItem" or key.EnumType ~= environment.Enum.KeyCode then
			return
		end

		window.Key = key
		window.State.set("menuKey", key.Name)
		window:_syncFooter()
		for _, callback in ipairs(window.KeyListeners or {}) do
			environment.task.spawn(environment.pcall, callback, key)
		end
	end

	function class.SetTitle(window, title, subtitle)
		if title then
			window.TitleLabel.Text = title
		end
		if subtitle then
			window.SubtitleLabel.Text = subtitle
		end
	end

	function class.ShowTip(window, text)
		if not text or text == "" or not window.TooltipsOn or window.IsTouch then
			return
		end

		window.TipToken = (window.TipToken or 0) + 1
		local token = window.TipToken
		environment.task.delay(0.35, function()
			if window.TipToken ~= token or window.Destroyed then
				return
			end

			window.TipLabel.Text = zec.tr(text)
			window.Tip.Visible = true
			window.Tip.BackgroundTransparency = 1
			window.TipLabel.TextTransparency = 1
			zec.Motion.tween(window.Tip, "Quick", {BackgroundTransparency = 0})
			zec.Motion.tween(window.TipLabel, "Quick", {TextTransparency = 0})
		end)
	end

	function class.HideTip(window)
		window.TipToken = (window.TipToken or 0) + 1
		window.Tip.Visible = false
	end

	function class._launcherPoint(window)
		local launcher = window.Launcher
		if not launcher or not launcher.Visible or not launcher.Parent or not zec.Motion.enabled then
			return nil
		end

		local point = launcher.AbsolutePosition + launcher.AbsoluteSize / 2 - window.Gui.AbsolutePosition
		return environment.UDim2.fromOffset(math.floor(point.X), math.floor(point.Y))
	end

	function class._scalingDefer(window, callback)
		window.ScaleDeferred = window.ScaleDeferred or {}
		window.ScaleDeferred[callback] = true
	end

	function class._endScaling(window)
		window.Scaling = false
		local deferred = window.ScaleDeferred
		window.ScaleDeferred = nil

		if deferred then
			for callback in pairs(deferred) do
				environment.pcall(callback)
			end
		end
	end

	function class._stopGenie(window)
		for _, key in ipairs({"GeniePos", "GenieScale"}) do
			if window[key] then
				environment.pcall(function()
					window[key]:Cancel()
				end)
				window[key] = nil
			end
		end
	end





	function class._startIntro(window, options)
		if window.IntroActive or window.Destroyed then
			return
		end

		local cfg = type(options.Intro) == "table" and options.Intro or {}
		local title = tostring(cfg.Title or options.Title or "Zec")
		local subtitle = tostring(cfg.Subtitle or options.LoadingSubtitle or options.Subtitle or "")
		local wait = environment.math.clamp(environment.tonumber(cfg.Duration or options.LoadingDuration) or 2.2, 0.1, 10)
		local utility = zec.U
		local logoImage = cfg.Logo or options.Logo

		local intro = utility.new("CanvasGroup", {Name = "Intro", Size = environment.UDim2.fromScale(1, 1),
			BackgroundTransparency = 1, GroupTransparency = 0, ZIndex = 90, Parent = window.Gui})
		local frame = utility.new("Frame", {Name = "IntroFrame", Size = environment.UDim2.fromScale(1, 1),
			BackgroundColor3 = environment.Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
			ZIndex = 91, Parent = intro})
		window.Intro, window.IntroFrame, window.IntroActive = intro, frame, true
		zec.Theme.bind(frame, "BackgroundColor3", "Background")
		window.IntroToken = (window.IntroToken or 0) + 1
		local token = window.IntroToken

		-- halo plein ecran (texture glow de la library, teinte accent ou LogoGlow)
		local glow = zec.Tex.image(frame, "glow", {Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.fromScale(1, 1),
			ImageTransparency = 1, ZIndex = 91})
		if glow then
			if options.LogoGlow then
				glow.ImageColor3 = options.LogoGlow
			else
				zec.Theme.bind(glow, "ImageColor3", "Accent")
			end
		end
		window.IntroGlow = glow

		-- logo : image fournie (Intro.Logo / Logo), sinon tuile accent + initiale
		local logo = utility.new("CanvasGroup", {Name = "Logo", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.fromOffset(750, 750),
			BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 92, Parent = frame})
		if logoImage then
			utility.new("ImageLabel", {Name = "Mark", BackgroundTransparency = 1, Size = environment.UDim2.fromScale(1, 1),
				Image = tostring(logoImage), ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 93, Parent = logo})
		else
			local face = zec.tile(logo, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", Z = 92})
			if face then utility.new("UIGradient", {Name = "Shade", Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(148, 148, 156)), Rotation = 45, Parent = face}) end
			zec.label({Parent = logo, Text = string.sub(tostring(options.Initial or string.sub(title, 1, 1)), 1, 3), Font = zec.Font.Heavy(), Size = 64,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 93})
		end
		window.IntroLogo = logo

		local text = utility.new("TextLabel", {Name = "IntroText", AnchorPoint = environment.Vector2.new(0.5, 0),
			Position = environment.UDim2.new(0.5, 0, 0.7, 0), Size = environment.UDim2.new(1, 0, 0, 110),
			BackgroundTransparency = 1, Text = subtitle ~= "" and (title .. "\n" .. subtitle) or title,
			FontFace = zec.Font.Medium(), TextSize = 26,
			TextColor3 = environment.Color3.new(1, 1, 1), TextTransparency = 1,
			TextYAlignment = environment.Enum.TextYAlignment.Top, ZIndex = 93, Parent = frame})
		window.IntroText = text
		zec.Theme.bind(text, "TextColor3", "Text")

		zec.Motion.tween(frame, environment.TweenInfo.new(0.55, environment.Enum.EasingStyle.Quint,
			environment.Enum.EasingDirection.Out), {BackgroundTransparency = 0.5})
		environment.task.delay(0.5, function()
			if window.IntroToken ~= token then return end
			zec.Motion.tween(logo, environment.TweenInfo.new(0.75, environment.Enum.EasingStyle.Quint,
				environment.Enum.EasingDirection.Out), {GroupTransparency = 0, Size = environment.UDim2.fromOffset(200, 200)})
			environment.task.delay(0.25, function()
				if window.IntroToken ~= token then return end
				if glow then
					zec.Motion.tween(glow, environment.TweenInfo.new(5), {ImageTransparency = 0.2})
				end
				environment.task.delay(1.5, function()
					if window.IntroToken ~= token then return end
					zec.Motion.tween(text, environment.TweenInfo.new(1.5, environment.Enum.EasingStyle.Quint,
						environment.Enum.EasingDirection.Out), {TextTransparency = 0})
				end)
			end)
		end)

		local skip = utility.new("TextButton", {Name = "Skip", Text = "", AutoButtonColor = false,
			Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 95, Parent = intro})
		utility.connect(skip.MouseButton1Click, function() window:FinishIntro() end, window.Conns)
		window.IntroSkip = skip
		environment.task.delay(0.5 + 0.25 + wait, function()
			if window.IntroToken == token then window:FinishIntro() end
		end)
	end

	function class.FinishIntro(window)
		if not window.IntroActive then
			return
		end

		window.IntroActive = false
		window.IntroToken = (window.IntroToken or 0) + 1
		local token = window.IntroToken
		local intro, frame, glow, logo, text = window.Intro, window.IntroFrame, window.IntroGlow, window.IntroLogo, window.IntroText
		window.Intro, window.IntroFrame, window.IntroGlow, window.IntroLogo, window.IntroText = nil, nil, nil, nil, nil
		if window.IntroSkip then
			environment.pcall(function() window.IntroSkip:Destroy() end)
			window.IntroSkip = nil
		end
		if not intro then
			if not window.Destroyed and not window.IsOpen then window:Open() end
			return
		end

		local easing, direction = environment.Enum.EasingStyle, environment.Enum.EasingDirection
		if glow then
			zec.Motion.tween(glow, environment.TweenInfo.new(3, easing.Quint, direction.InOut), {Size = environment.UDim2.new(2, 0, 2, 0)})
		end
		if logo then
			zec.Motion.tween(logo, environment.TweenInfo.new(0.75, easing.Quint, direction.InOut), {GroupTransparency = 1})
		end
		if text then
			zec.Motion.tween(text, environment.TweenInfo.new(0.75, easing.Quint, direction.Out), {TextTransparency = 1})
		end
		if frame then
			zec.Motion.tween(frame, environment.TweenInfo.new(1.5, easing.Quint, direction.InOut), {BackgroundTransparency = 1})
		end
		environment.task.delay(0.1, function()
			if glow then
				zec.Motion.tween(glow, environment.TweenInfo.new(1, easing.Quint, direction.InOut), {ImageTransparency = 1})
			end
		end)
		if not window.Destroyed and not window.IsOpen then
			window:Open()
		end
		environment.task.delay(3.2, function()
			environment.pcall(function() intro:Destroy() end)
		end)
	end

	function class._buildSystemTabs(window, options)
		local utility, theme = zec.U, zec.Theme
		local previousGroup = window.CurGroup
		window:TabGroup("System")
		local systemGroup = window.CurGroup
		if systemGroup then
			systemGroup.System = true
		end

		local function dropdownOptions(list)
			local out = {}
			for _, name in ipairs(list) do
				table.insert(out, {code = name, label = name})
			end
			return out
		end
		local function clamped(key, default, lo, hi)
			return environment.math.clamp(environment.tonumber(window.State.get(key, default)) or default, lo, hi)
		end

		-- ===== onglet Theme =====
		local themeTab = window:Tab({Name = "Theme", Icon = "palette"})
		local appearance = themeTab:Section({Title = "Appearance"})
		local bases = {"Light", "Midnight", "Graphite", "Amoled", "Deep Sea", "Plum", "Forest", "Halloween"}
		appearance:Dropdown({Text = "Base", Options = dropdownOptions(bases),
			Default = window.State.get("base", "Light"),
			Callback = function(value) window:SetBase(value) end})

		local presetList = {
			{"Crimson", "d64458"}, {"Ember", "ff7a3d"}, {"Gold", "f5b94a"}, {"Mint", "3ddc97"},
			{"Ocean", "3d9bff"}, {"Violet", "8b6cff"}, {"Rose", "ff5fa2"}, {"Ice", "7fe0ff"},
		}
		local presetOptions, presetHex = {}, {}
		for _, preset in ipairs(presetList) do
			presetHex[preset[1]] = preset[2]
			table.insert(presetOptions, {code = preset[1], label = preset[1]})
		end
		local currentAccent = string.lower(tostring(window.State.get("accent", zec.Theme.base == "Light" and "3d9bff" or "d64458")))
		local currentPreset = "Crimson"
		for name, hex in pairs(presetHex) do
			if hex == currentAccent then currentPreset = name end
		end
		appearance:Dropdown({Text = "Preset d'accent", Options = presetOptions, Default = currentPreset,
			Callback = function(value)
				if presetHex[value] then window:SetAccent(environment.Color3.fromHex(presetHex[value])) end
			end})
		appearance:Colorpicker({Text = "Custom accent",
			Default = environment.Color3.fromHex(window.State.get("accent", zec.Theme.base == "Light" and "3d9bff" or "d64458")),
			Callback = function(color) window:SetAccent(color) end})
		local fonts = {"Builder Sans", "Montserrat", "Nunito", "Roboto", "Ubuntu", "Titillium Web",
			"Josefin Sans", "Jura", "Source Sans", "Oswald", "Roboto Mono", "Michroma"}
		appearance:Dropdown({Text = "Font", Options = dropdownOptions(fonts), Default = zec.Font.name,
			Callback = function(value) window:SetFont(value) end})

		local interfaceSec = themeTab:Section({Title = "Interface"})
		interfaceSec:Slider({Text = "Corner radius", Min = 0, Max = 1, Decimals = 2,
			Default = clamped("radius", 1, 0, 1), Callback = function(value) window:SetCornerRadius(value) end})
		interfaceSec:Slider({Text = "Text scale", Min = 0.8, Max = 1.3, Decimals = 2,
			Default = clamped("textScale", 1, 0.8, 1.3), Callback = function(value) window:SetTextScale(value) end})
		interfaceSec:Slider({Text = "Interface scale", Min = 0.6, Max = 1.5, Decimals = 2,
			Default = environment.math.clamp(environment.tonumber(window.UserScale) or 1, 0.6, 1.5),
			Callback = function(value) window:SetScale(value) end})
		interfaceSec:Slider({Text = "Background opacity", Min = 0.5, Max = 1, Decimals = 2,
			Default = environment.math.clamp(environment.tonumber(window.Opacity) or 0.93, 0.5, 1),
			Callback = function(value) window:SetOpacity(value) end})
		interfaceSec:Dropdown({Text = "Density", Options = {{code = "Compact", label = "Compact"}, {code = "Comfortable", label = "Confortable"}},
			Default = window.Density or "Comfortable", Callback = function(value) window:SetDensity(value) end})
		interfaceSec:Toggle({Text = "Background blur", Default = window.State.get("blur", false) == true,
			Callback = function(value) window:SetBlur(value) end})
		interfaceSec:Toggle({Text = "Auto fit", Default = window.State.get("autoFit", true) ~= false,
			Callback = function(value) window:SetAutoFit(value) end})
		interfaceSec:Toggle({Text = "Sons d'interface", Default = window.State.get("sounds", true) ~= false,
			Callback = function(value) window:SetSounds(value) end})
		interfaceSec:Slider({Text = "Sound volume", Min = 0, Max = 1, Decimals = 2,
			Default = clamped("volume", 0.5, 0, 1), Callback = function(value) window:SetVolume(value) end})

		local backgroundSec = themeTab:Section({Title = "Background & cards"})
		backgroundSec:Dropdown({Text = "Background style", Options = dropdownOptions(class.BackgroundStyles),
			Default = window.BgStyle or "Plain", Callback = function(value) window:SetBackground(value) end})
		backgroundSec:Slider({Text = "Background intensity", Min = 0, Max = 1.5, Decimals = 1,
			Default = clamped("bgIntensity", 1, 0, 1.5), Callback = function(value) window:SetBackgroundIntensity(value) end})
		backgroundSec:Dropdown({Text = "Card style", Options = dropdownOptions(class.CardStyles),
			Default = window.CardStyle or window.State.get("cardStyle", "Glass"),
			Callback = function(value) window:SetCardStyle(value) end})

		local sidebarSec = themeTab:Section({Title = "Sidebar"})
		sidebarSec:Toggle({Text = "Group labels", Default = window.GroupLabels ~= false,
			Callback = function(value) window:SetGroupLabels(value) end})
		if window.SetWatermark then
			sidebarSec:Toggle({Text = "Watermark", Default = window.State.get("watermark", false) == true,
				Callback = function(value) window:SetWatermark(value) end})
		end
		if window.SetKeybindList then
			sidebarSec:Toggle({Text = "Key list", Default = window.State.get("keybindList", window.IsTouch == true) == true,
				Callback = function(value) window:SetKeybindList(value) end})
		end
		if window.SetTooltips then
			sidebarSec:Toggle({Text = "Bulles d'aide", Default = window.State.get("tooltips", true) ~= false,
				Callback = function(value) window:SetTooltips(value) end})
		end

		-- ===== onglet Config =====
		local configTab = window:Tab({Name = "Config", Icon = "settings"})
		local profilesSec = configTab:Section({Title = "Config profiles"})
		profilesSec:Label({Text = "A profile saves widget values and appearance under a name."})
		local nameInput = profilesSec:Input({Text = "Profile name", Placeholder = "Ex : Legit, Rage...", Default = ""})

		local listFrame = profilesSec:Container()
		local function refreshProfiles()
			for _, child in ipairs(listFrame:GetChildren()) do
				if child.Name == "ProfileRow" then
					environment.pcall(function() child:Destroy() end)
				end
			end
			local names = window:ListProfiles()
			if #names == 0 then
				zec.label({Parent = listFrame, Name = "ProfileRow",
					Text = "No profiles yet. Save the current configuration with the button above.",
					Font = zec.Font.Regular(), Size = 12, Color = "Muted", Wrap = true,
					Box = environment.UDim2.new(1, -8, 0, 34), Z = 3})
				return
			end
			for index, name in ipairs(names) do
				local row = utility.new("Frame", {Name = "ProfileRow", Size = environment.UDim2.new(1, -8, 0, 36),
					BackgroundTransparency = 1, LayoutOrder = index, ZIndex = 3, Parent = listFrame})
				zec.tile(row, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Surface2", Alpha = 0.5, Z = 3})
				utility.corner(row, 10)
				zec.label({Parent = row, Text = name, Font = zec.Font.Semi(), Size = 13,
					Pos = environment.UDim2.fromOffset(12, 0), Box = environment.UDim2.new(1, -178, 0, 36), Truncate = true, Z = 4})
				local function rowButton(text, color, x, callback)
					local button = utility.new("TextButton", {Name = "Action", Text = "", AutoButtonColor = false,
						AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, x, 0.5, 0),
						Size = environment.UDim2.new(0, 80, 0, 28), BackgroundTransparency = 1, ZIndex = 4, Parent = row})
					zec.label({Parent = button, Text = text, Font = zec.Font.Semi(), Size = 12, Color = color,
						Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Z = 5})
					utility.connect(button.MouseButton1Click, callback, window.Conns)
				end
				rowButton("Load", "Accent", -84, function()
					if window:LoadProfile(name) then
						window:Notify({Title = "Profile loaded", Text = name, Kind = "success", Duration = 3})
					end
				end)
				rowButton("Delete", "Danger", -12, function()
					window:DeleteProfile(name)
					refreshProfiles()
				end)
			end
		end

		profilesSec:Button({Text = "Save profile", Style = "Primary", Callback = function()
			local name = nameInput:Get()
			if window:SaveProfile(name) then
				refreshProfiles()
				window:Notify({Title = "Profile saved", Text = tostring(name), Kind = "success", Duration = 3})
			else
				window:Notify({Title = "Nom invalide", Text = "Give the profile a name.", Kind = "error", Duration = 3})
			end
		end})
		refreshProfiles()

		local configSec = configTab:Section({Title = "Configuration"})
		configSec:Button({Text = "Reset appearance", Callback = function()
			window:ResetAppearance()
			window:Notify({Title = "Appearance reset", Kind = "success", Duration = 3})
		end})
		configSec:Button({Text = "Destroy UI", Callback = function()
			window:Confirm({Title = "Destroy UI?",
				Text = "The window will be closed and removed. Reload the script to reopen it.",
				ConfirmText = "Destroy", CancelText = "Cancel",
				Callback = function() window:Destroy() end})
		end})

		window.CurGroup = previousGroup
	end


	function class._buildSystemTabs(window, options)
		local utility, theme = zec.U, zec.Theme
		local previousGroup = window.CurGroup
		window:TabGroup("System")
		local systemGroup = window.CurGroup
		if systemGroup then
			systemGroup.System = true
		end

		local function dropdownOptions(list)
			local out = {}
			for _, name in ipairs(list) do
				table.insert(out, {code = name, label = name})
			end
			return out
		end
		local function clamped(key, default, lo, hi)
			return environment.math.clamp(environment.tonumber(window.State.get(key, default)) or default, lo, hi)
		end

		-- ===== onglet Theme =====
		local themeTab = window:Tab({Name = "Theme", Icon = "palette"})
		local appearance = themeTab:Section({Title = "Appearance"})
		local bases = {"Light", "Midnight", "Graphite", "Amoled", "Deep Sea", "Plum", "Forest", "Halloween"}
		appearance:Dropdown({Text = "Base", Options = dropdownOptions(bases),
			Default = window.State.get("base", "Light"),
			Callback = function(value) window:SetBase(value) end})

		local presetList = {
			{"Crimson", "d64458"}, {"Ember", "ff7a3d"}, {"Gold", "f5b94a"}, {"Mint", "3ddc97"},
			{"Ocean", "3d9bff"}, {"Violet", "8b6cff"}, {"Rose", "ff5fa2"}, {"Ice", "7fe0ff"},
		}
		local presetOptions, presetHex = {}, {}
		for _, preset in ipairs(presetList) do
			presetHex[preset[1]] = preset[2]
			table.insert(presetOptions, {code = preset[1], label = preset[1]})
		end
		local currentAccent = string.lower(tostring(window.State.get("accent", zec.Theme.base == "Light" and "3d9bff" or "d64458")))
		local currentPreset = "Crimson"
		for name, hex in pairs(presetHex) do
			if hex == currentAccent then currentPreset = name end
		end
		appearance:Dropdown({Text = "Preset d'accent", Options = presetOptions, Default = currentPreset,
			Callback = function(value)
				if presetHex[value] then window:SetAccent(environment.Color3.fromHex(presetHex[value])) end
			end})
		appearance:Colorpicker({Text = "Custom accent",
			Default = environment.Color3.fromHex(window.State.get("accent", zec.Theme.base == "Light" and "3d9bff" or "d64458")),
			Callback = function(color) window:SetAccent(color) end})
		local fonts = {"Builder Sans", "Montserrat", "Nunito", "Roboto", "Ubuntu", "Titillium Web",
			"Josefin Sans", "Jura", "Source Sans", "Oswald", "Roboto Mono", "Michroma"}
		appearance:Dropdown({Text = "Font", Options = dropdownOptions(fonts), Default = zec.Font.name,
			Callback = function(value) window:SetFont(value) end})

		local interfaceSec = themeTab:Section({Title = "Interface"})
		interfaceSec:Slider({Text = "Corner radius", Min = 0, Max = 1, Decimals = 2,
			Default = clamped("radius", 1, 0, 1), Callback = function(value) window:SetCornerRadius(value) end})
		interfaceSec:Slider({Text = "Text scale", Min = 0.8, Max = 1.3, Decimals = 2,
			Default = clamped("textScale", 1, 0.8, 1.3), Callback = function(value) window:SetTextScale(value) end})
		interfaceSec:Slider({Text = "Interface scale", Min = 0.6, Max = 1.5, Decimals = 2,
			Default = environment.math.clamp(environment.tonumber(window.UserScale) or 1, 0.6, 1.5),
			Callback = function(value) window:SetScale(value) end})
		interfaceSec:Slider({Text = "Background opacity", Min = 0.5, Max = 1, Decimals = 2,
			Default = environment.math.clamp(environment.tonumber(window.Opacity) or 0.93, 0.5, 1),
			Callback = function(value) window:SetOpacity(value) end})
		interfaceSec:Dropdown({Text = "Density", Options = {{code = "Compact", label = "Compact"}, {code = "Comfortable", label = "Confortable"}},
			Default = window.Density or "Comfortable", Callback = function(value) window:SetDensity(value) end})
		interfaceSec:Toggle({Text = "Background blur", Default = window.State.get("blur", false) == true,
			Callback = function(value) window:SetBlur(value) end})
		interfaceSec:Toggle({Text = "Auto fit", Default = window.State.get("autoFit", true) ~= false,
			Callback = function(value) window:SetAutoFit(value) end})
		interfaceSec:Toggle({Text = "Sons d'interface", Default = window.State.get("sounds", true) ~= false,
			Callback = function(value) window:SetSounds(value) end})
		interfaceSec:Slider({Text = "Sound volume", Min = 0, Max = 1, Decimals = 2,
			Default = clamped("volume", 0.5, 0, 1), Callback = function(value) window:SetVolume(value) end})

		local backgroundSec = themeTab:Section({Title = "Background & cards"})
		backgroundSec:Dropdown({Text = "Background style", Options = dropdownOptions(class.BackgroundStyles),
			Default = window.BgStyle or "Plain", Callback = function(value) window:SetBackground(value) end})
		backgroundSec:Slider({Text = "Background intensity", Min = 0, Max = 1.5, Decimals = 1,
			Default = clamped("bgIntensity", 1, 0, 1.5), Callback = function(value) window:SetBackgroundIntensity(value) end})
		backgroundSec:Dropdown({Text = "Card style", Options = dropdownOptions(class.CardStyles),
			Default = window.CardStyle or window.State.get("cardStyle", "Glass"),
			Callback = function(value) window:SetCardStyle(value) end})

		local sidebarSec = themeTab:Section({Title = "Sidebar"})
		sidebarSec:Toggle({Text = "Group labels", Default = window.GroupLabels ~= false,
			Callback = function(value) window:SetGroupLabels(value) end})
		if window.SetWatermark then
			sidebarSec:Toggle({Text = "Watermark", Default = window.State.get("watermark", false) == true,
				Callback = function(value) window:SetWatermark(value) end})
		end
		if window.SetKeybindList then
			sidebarSec:Toggle({Text = "Key list", Default = window.State.get("keybindList", window.IsTouch == true) == true,
				Callback = function(value) window:SetKeybindList(value) end})
		end
		if window.SetTooltips then
			sidebarSec:Toggle({Text = "Bulles d'aide", Default = window.State.get("tooltips", true) ~= false,
				Callback = function(value) window:SetTooltips(value) end})
		end

		-- ===== onglet Config =====
		local configTab = window:Tab({Name = "Config", Icon = "settings"})
		local profilesSec = configTab:Section({Title = "Config profiles"})
		profilesSec:Label({Text = "A profile saves widget values and appearance under a name."})
		local nameInput = profilesSec:Input({Text = "Profile name", Placeholder = "Ex : Legit, Rage...", Default = ""})

		local listFrame = profilesSec:Container()
		local function refreshProfiles()
			for _, child in ipairs(listFrame:GetChildren()) do
				if child.Name == "ProfileRow" then
					environment.pcall(function() child:Destroy() end)
				end
			end
			local names = window:ListProfiles()
			if #names == 0 then
				zec.label({Parent = listFrame, Name = "ProfileRow",
					Text = "No profiles yet. Save the current configuration with the button above.",
					Font = zec.Font.Regular(), Size = 12, Color = "Muted", Wrap = true,
					Box = environment.UDim2.new(1, -8, 0, 34), Z = 3})
				return
			end
			for index, name in ipairs(names) do
				local row = utility.new("Frame", {Name = "ProfileRow", Size = environment.UDim2.new(1, -8, 0, 36),
					BackgroundTransparency = 1, LayoutOrder = index, ZIndex = 3, Parent = listFrame})
				zec.tile(row, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Surface2", Alpha = 0.5, Z = 3})
				utility.corner(row, 10)
				zec.label({Parent = row, Text = name, Font = zec.Font.Semi(), Size = 13,
					Pos = environment.UDim2.fromOffset(12, 0), Box = environment.UDim2.new(1, -178, 0, 36), Truncate = true, Z = 4})
				local function rowButton(text, color, x, callback)
					local button = utility.new("TextButton", {Name = "Action", Text = "", AutoButtonColor = false,
						AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, x, 0.5, 0),
						Size = environment.UDim2.new(0, 80, 0, 28), BackgroundTransparency = 1, ZIndex = 4, Parent = row})
					zec.label({Parent = button, Text = text, Font = zec.Font.Semi(), Size = 12, Color = color,
						Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Z = 5})
					utility.connect(button.MouseButton1Click, callback, window.Conns)
				end
				rowButton("Load", "Accent", -84, function()
					if window:LoadProfile(name) then
						window:Notify({Title = "Profile loaded", Text = name, Kind = "success", Duration = 3})
					end
				end)
				rowButton("Delete", "Danger", -12, function()
					window:DeleteProfile(name)
					refreshProfiles()
				end)
			end
		end

		profilesSec:Button({Text = "Save profile", Style = "Primary", Callback = function()
			local name = nameInput:Get()
			if window:SaveProfile(name) then
				refreshProfiles()
				window:Notify({Title = "Profile saved", Text = tostring(name), Kind = "success", Duration = 3})
			else
				window:Notify({Title = "Nom invalide", Text = "Give the profile a name.", Kind = "error", Duration = 3})
			end
		end})
		refreshProfiles()

		local configSec = configTab:Section({Title = "Configuration"})
		configSec:Button({Text = "Reset appearance", Callback = function()
			window:ResetAppearance()
			window:Notify({Title = "Appearance reset", Kind = "success", Duration = 3})
		end})
		configSec:Button({Text = "Destroy UI", Callback = function()
			window:Confirm({Title = "Destroy UI?",
				Text = "The window will be closed and removed. Reload the script to reopen it.",
				ConfirmText = "Destroy", CancelText = "Cancel",
				Callback = function() window:Destroy() end})
		end})

		window.CurGroup = previousGroup
	end

	function class.Open(window)
		zec.trace("Open")
		if window.Destroyed or window.IsOpen then
			return
		end

		window.IsOpen = true
		window.OpenToken = (window.OpenToken or 0) + 1
		local token = window.OpenToken
		window:_stopGenie()
		local position = window:_placeOnScreen(window.HomePos or window.Root.Position)
		window.HomePos = nil
		window.Root.Position = position
		local launcher = window.GenieAnim and window:_launcherPoint() or nil

		if window.IsTouch and window.Launcher then
			window.Launcher.Visible = false
		end

		local scale = window.AutoScale * window.UserScale
		local tween = zec.Motion.tween
		local easing = environment.Enum.EasingStyle
		local direction = environment.Enum.EasingDirection
		local fade = environment.TweenInfo.new(0.28, easing.Quad, direction.Out)
		window.Win.GroupTransparency = 1

		if launcher then
			local genie = environment.TweenInfo.new(0.44, easing.Quint, direction.Out)
			window.Scaling = true
			window.Root.Position = launcher
			window.Scale.Scale = scale * 0.12
			window:_syncLayers()
			window.Root.Visible = true
			window.FloatLayer.Visible = true
			window.GeniePos = tween(window.Root, genie, {Position = position})
			window.GenieScale = tween(window.Scale, genie, {Scale = scale})
			tween(window.Win, fade, {GroupTransparency = 0})
			environment.task.delay(genie.Time + 0.03, function()
				if window.OpenToken == token then
					window:_endScaling()
				end
			end)
		end

		if not launcher then
			window:_endScaling()
			window.Scale.Scale = scale
			window:_syncLayers()
			window.Root.Visible = true
			window.FloatLayer.Visible = true
			tween(window.Win, fade, {GroupTransparency = 0})
		end

		if window.WindowShadow then
			window.WindowShadow.ImageTransparency = 1
			tween(window.WindowShadow, "Slow", {ImageTransparency = 0.45})
		end

		window:_blur(true)
		window:_launcherState(true)
		zec.Sound.play("open")

		if not window.Current and window.TabList[1] then
			window:SelectTab(window.TabList[1])
		end

		environment.task.defer(function()
			window:_layoutTabs(false)
		end)
	end

	function class.Close(window)
		zec.trace("Close")
		if window.Destroyed or not window.IsOpen then
			return
		end

		window.IsOpen = false
		window.OpenToken = (window.OpenToken or 0) + 1
		local token = window.OpenToken
		window:ClosePopups()
		window:HideTip()
		window:_stopGenie()

		if window.Launcher then
			window.Launcher.Visible = window.LauncherOn
		end

		local scale = window.AutoScale * window.UserScale
		local launcher = window.GenieAnim and window:_launcherPoint() or nil
		local duration = 0.2
		local tween = zec.Motion.tween
		local easing = environment.Enum.EasingStyle
		local direction = environment.Enum.EasingDirection

		if launcher then
			local genie = environment.TweenInfo.new(0.3, easing.Quart, direction.In)
			window.Scaling = true
			window.HomePos = window.Root.Position
			window.GeniePos = tween(window.Root, genie, {Position = launcher})
			window.GenieScale = tween(window.Scale, genie, {Scale = scale * 0.12})
			tween(window.Win, environment.TweenInfo.new(0.26, easing.Quad, direction.In), {GroupTransparency = 1})
			duration = genie.Time + 0.03
			local parts = window.LauncherParts

			if parts then
				environment.task.delay(0.24, function()
					if window.OpenToken ~= token then
						return
					end

					tween(parts.scale, environment.TweenInfo.new(0.12, easing.Quad, direction.Out), {Scale = window.LauncherBase * 1.08})
					environment.task.delay(0.12, function()
						tween(parts.scale, environment.TweenInfo.new(0.3, easing.Quint, direction.Out), {Scale = window.LauncherBase})
					end)
				end)
			end
		end

		if not launcher then
			tween(window.Win, "Exit", {GroupTransparency = 1})
		end

		if window.WindowShadow then
			tween(window.WindowShadow, "Exit", {ImageTransparency = 1})
		end

		window:_blur(false)
		window:_launcherState(false)
		zec.Sound.play("close")
		environment.task.delay(duration, function()
			if window.IsOpen or window.OpenToken ~= token then
				return
			end

			window:_stopGenie()
			window.Root.Visible = false
			if window.HomePos then
				window.Root.Position = window.HomePos
				window.HomePos = nil
			end
			window.Scale.Scale = scale
			environment.task.defer(function()
				if not window.IsOpen and window.OpenToken == token then
					window:_endScaling()
				end
			end)
		end)
	end

	function class.RegistryCount(window)
		return zec.U.regCount()
	end

	function class.Toggle(window)
		if window.IntroActive then window:FinishIntro() return end
		if window.IsOpen then
			window:Close()
			return
		end

		window:Open()
	end

	function class.Destroy(window)
		if window.Destroyed then
			return
		end

		window.Destroyed = true
		window:_blur(false)
		for _, connection in ipairs(window.Conns) do
			environment.pcall(function()
				connection:Disconnect()
			end)
		end

		environment.pcall(function() window.Gui:Destroy() end)
		environment.pcall(function() window.Parking:Destroy() end)
		if window.OnDestroy then
			environment.pcall(window.OnDestroy)
		end
	end

	function class.ClosePopups(window)
		for _, popup in environment.ipairs(window.Popups) do
			environment.pcall(popup.close)
		end

		window.Popups = {}
		window.Catcher.Visible = false
	end

	function class.OpenPopup(window, popup)
		zec.trace("OpenPopup")
		window:ClosePopups()
		table.insert(window.Popups, popup)
		window.Catcher.Visible = true
	end


	function class.Dialog(window, options)
		options = options or {}
		local utility, theme = zec.U, zec.Theme
		local title = tostring(options.Title or "Confirmation")
		local text = tostring(options.Text or options.Content or options.Description or "")
		local buttons = options.Buttons
		if type(buttons) ~= "table" or #buttons == 0 then buttons = {{Text = "OK", Primary = true}} end

		local backdrop = utility.new("TextButton", {Name = "DialogBackdrop", Text = "", AutoButtonColor = false,
			Size = environment.UDim2.fromScale(1, 1), BackgroundColor3 = environment.Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45, ZIndex = 60, Parent = window.PopLayer})
		local height = #text > 110 and 210 or 168
		local card = utility.new("CanvasGroup", {Name = "Dialog", AnchorPoint = environment.Vector2.new(0.5, 0.5),
			Position = environment.UDim2.fromScale(0.5, 0.5), Size = environment.UDim2.new(0, 440, 0, height),
			BackgroundTransparency = 0, GroupTransparency = 1, ZIndex = 61, Parent = window.PopLayer})
		theme.bind(card, "BackgroundColor3", "Surface")
		local cardScale = utility.new("UIScale", {Scale = 0.9, Parent = card})
		utility.corner(card, 14)
		local stroke = utility.stroke(card, environment.Color3.new(1, 1, 1), 1, 1)
		theme.bind(stroke, "Color", "Glass")
		utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(205, 207, 214)), Rotation = 90, Parent = card})

		local handle = {Destroyed = false, Frame = card, Backdrop = backdrop}
		local function close()
			if handle.Destroyed then return end
			handle.Destroyed = true
			zec.Motion.tween(card, "Quick", {GroupTransparency = 1})
			zec.Motion.tween(backdrop, "Quick", {BackgroundTransparency = 1})
			environment.task.delay(0.25, function()
				environment.pcall(function() card:Destroy() end)
				environment.pcall(function() backdrop:Destroy() end)
			end)
		end
		handle.Destroy = close
		handle.Close = close

		local iconTile = utility.new("Frame", {Name = "Icon", Position = environment.UDim2.fromOffset(20, 16),
			Size = environment.UDim2.fromOffset(36, 36), BackgroundTransparency = 1, ZIndex = 62, Parent = card})
		zec.tile(iconTile, {Name = "Face", Size = environment.UDim2.fromScale(1, 1), Color = "Accent", Z = 62})
		zec.label({Parent = iconTile, Text = "!", Font = zec.Font.Heavy(), Size = 18,
			Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = "OnAccent", Z = 63})
		zec.label({Parent = card, Text = title, Font = zec.Font.Bold(), Size = 17,
			Pos = environment.UDim2.fromOffset(68, 23), Box = environment.UDim2.new(1, -88, 0, 24), Z = 62})
		if text ~= "" then
			zec.label({Parent = card, Text = text, Font = zec.Font.Regular(), Size = 13, Color = "Muted", Wrap = true,
				Pos = environment.UDim2.fromOffset(20, 62), Box = environment.UDim2.new(1, -40, 0, height - 124),
				AlignY = environment.Enum.TextYAlignment.Top, Z = 62})
		end

		local x = 0
		for index = #buttons, 1, -1 do
			local button = buttons[index]
			local holder = utility.new("TextButton", {Name = "Button", Text = "", AutoButtonColor = false,
				AnchorPoint = environment.Vector2.new(1, 1), Position = environment.UDim2.new(1, -20 - x, 1, -16),
				Size = environment.UDim2.new(0, 118, 0, 36), ZIndex = 62, Parent = card})
			if button.Primary then
				theme.bind(holder, "BackgroundColor3", "Accent")
			else
				theme.bind(holder, "BackgroundColor3", "Surface2")
			end
			utility.corner(holder, 10)
			utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(205, 207, 214)), Rotation = 90, Parent = holder})
			local buttonStroke = utility.stroke(holder, environment.Color3.new(1, 1, 1), 1, 1)
			theme.bind(buttonStroke, "Color", "Glass")
			zec.label({Parent = holder, Text = tostring(button.Text or "OK"), Font = zec.Font.Semi(), Size = 13,
				Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center,
				Color = button.Primary and "OnAccent" or "Text", Z = 63})
			utility.connect(holder.MouseButton1Click, function()
				zec.Sound.play("click")
				close()
				if button.Callback then environment.pcall(button.Callback) end
			end, window.Conns)
			x += 128
		end

		utility.connect(backdrop.MouseButton1Click, function() close() end, window.Conns)
		window:OpenPopup({close = close})
		zec.Motion.tween(card, "Quick", {GroupTransparency = 0})
		return handle
	end

	function class.Confirm(window, title, text, callback)
		if type(title) == "table" then
			local options = title
			return window:Dialog({Title = options.Title, Text = options.Text or options.Content,
				Buttons = {{Text = options.CancelText or "Cancel"},
					{Text = options.ConfirmText or "Confirm", Primary = true, Callback = options.Callback or options.OnConfirm}}})
		end

		return window:Dialog({Title = title, Text = text,
			Buttons = {{Text = "Cancel"}, {Text = "Confirm", Primary = true, Callback = callback}}})
	end

	function class.PointerOverUI(window)
		if window.Destroyed then
			return false
		end

		local mouse = zec.U.mouse()
		local function contains(object)
			if not object or not object.Visible then
				return false
			end

			local position, size = object.AbsolutePosition, object.AbsoluteSize
			return mouse.X >= position.X and mouse.X <= position.X + size.X
				and mouse.Y >= position.Y and mouse.Y <= position.Y + size.Y
		end

		if window.IsOpen and contains(window.Root) then
			return true
		end

		for _, layer in environment.ipairs({window.FloatLayer, window.PopLayer}) do
			for _, object in environment.ipairs(layer:GetChildren()) do
				if object:IsA("GuiObject") and contains(object) then
					return true
				end
			end
		end

		return contains(window.KeybindFrame) or contains(window.WatermarkFrame)
			or contains(window.FlingFrame) or contains(window.Launcher)
	end

	function class.PopupShell(window, width, height)
		local utility = zec.U
		local textures = zec.Tex
		local frame = utility.new("Frame", {
			Name = "PopupFrame", BackgroundTransparency = 1, Size = environment.UDim2.fromOffset(width, height),
			ZIndex = 2, Parent = window.PopLayer,
		})
		textures.image(frame, "shadow9", {
			Name = "Shadow", Position = environment.UDim2.fromOffset(-30, -22), Size = environment.UDim2.new(1, 60, 1, 64),
			SliceScale = 1, ImageTransparency = 0.4, ZIndex = 1,
		})

		local popup = utility.new("CanvasGroup", {
			Name = "Popup", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 2, Parent = frame,
		})
		zec.Theme.bind(popup, "BackgroundColor3", "Elevated")
		utility.corner(popup, 12)
		textures.image(popup, "gloss9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.86,
			ImageTransparency = 0.88, ZIndex = 2})

		local rim = textures.image(popup, "rim9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.86,
			ImageTransparency = 0.45, ZIndex = 300})

		if rim then
			zec.Theme.bind(rim, "ImageColor3", "Glass")
		end

		if not rim then
			local stroke = utility.stroke(popup, environment.Color3.new(1, 1, 1), 1, 0.85)
			zec.Theme.bind(stroke, "Color", "Glass")
		end

		return frame, popup, utility.new("UIScale", {Scale = 0.92, Parent = popup})
	end

	function class.PopupPlace(window, anchor, width, height, alignment)
		local scale = environment.math.max(window.PopScale.Scale, 0.1)
		local position = (anchor.AbsolutePosition - window.PopLayer.AbsolutePosition) / scale
		local size = anchor.AbsoluteSize / scale
		local layerSize = window.PopLayer.AbsoluteSize / scale
		local x = alignment == "left" and position.X or position.X + size.X - width
		x = environment.math.clamp(x, 8, environment.math.max(8, layerSize.X - width - 8))

		local y = position.Y + size.Y + 6
		local isAbove = false

		if y + height > layerSize.Y - 8 then
			y = environment.math.max(8, position.Y - height - 6)
			isAbove = true
		end

		return x, y, alignment == "left" and 0 or 1, isAbove and 1 or 0
	end

	function class.PopupReveal(window, frame, popup, scale, above)
		local origin = above and 1 or 0
		if scale then scale.Scale = 1 end
		popup.AnchorPoint = environment.Vector2.new(0, origin)
		popup.Position = environment.UDim2.fromScale(0, origin)
		popup.Size = environment.UDim2.new(1, 0, 0, 0)
		popup.GroupTransparency = 1
		local easing, direction = environment.Enum.EasingStyle, environment.Enum.EasingDirection
		local grow = environment.TweenInfo.new(0.32, easing.Quint, direction.Out)
		local fade = environment.TweenInfo.new(0.2, easing.Quad, direction.Out)
		zec.Motion.tween(popup, grow, {Size = environment.UDim2.fromScale(1, 1)})
		zec.Motion.tween(popup, fade, {GroupTransparency = 0})
		local shadow = frame:FindFirstChild("Shadow")
		if shadow then
			shadow.ImageTransparency = 1
			zec.Motion.tween(shadow, grow, {ImageTransparency = 0.4})
		end
	end

	function class.PopupConceal(window, frame, popup)
		local info = environment.TweenInfo.new(0.16, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.In)
		zec.Motion.tween(popup, info, {Size = environment.UDim2.new(1, 0, 0, 0), GroupTransparency = 1})
		local shadow = frame:FindFirstChild("Shadow")
		if shadow then zec.Motion.tween(shadow, info, {ImageTransparency = 1}) end
	end

	function class.PopupOrigin(window, popup, x, y)
		popup.AnchorPoint = environment.Vector2.new(x or 0.5, y or 0.5)
		popup.Position = environment.UDim2.fromScale(x or 0.5, y or 0.5)
	end

	function class.ConfirmPopup(window, anchor, options, callback)
		options = type(options) == "table" and options or {}
		local text = tostring(options.Text or "")
		local textHeight = 0
		if text ~= "" then
			local fontSize = math.ceil(13 * (tonumber(zec.U.textScale) or 1))
			local ok, measured = environment.pcall(function()
				return zec.Services.TextService:GetTextSize(text, fontSize, environment.Enum.Font.GothamMedium, environment.Vector2.new(235.7142857142857, 1000))
			end)
			textHeight = (ok and measured and measured.Y or 40) + 6
		end
		local buttonY = 50 + (textHeight > 0 and textHeight + 8 or 0)
		local height = buttonY + 34 + 14
		local frame, popup, scale = window:PopupShell(296, height)
		local x, y, _, above = window:PopupPlace(anchor, 296, height, "right")
		frame.Position = environment.UDim2.fromOffset(x, y)
		window:PopupReveal(frame, popup, scale, above == 1)
		local danger = options.Danger == true
		local utility, theme = zec.U, zec.Theme
		local badge = utility.new("Frame", {Name = "Badge", Position = environment.UDim2.fromOffset(14, 14), Size = environment.UDim2.fromOffset(28, 28),
			BorderSizePixel = 0, BackgroundTransparency = 0.8, ZIndex = 61, Parent = popup})
		theme.bind(badge, "BackgroundColor3", danger and "Danger" or "Accent")
		utility.corner(badge, 9)
		zec.icon({Parent = badge, Icon = options.Icon or (danger and "triangle-alert" or "info"), Size = 15, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = danger and "Danger" or "Accent", Z = 62})
		zec.label({Parent = popup, Text = tostring(options.Title or "Are you sure?"), Font = zec.Font.Semi(), Size = 15,
			Pos = environment.UDim2.fromOffset(50, 15), Box = environment.UDim2.new(1, -64, 0, 26), Truncate = true, Color = "Text", Z = 61})
		local description
		if textHeight > 0 then
			description = zec.label({Parent = popup, Text = text, Font = zec.Font.Medium(), Size = 13, Pos = environment.UDim2.fromOffset(16, 50),
				Box = environment.UDim2.new(1, -32, 0, textHeight), Wrap = true, AlignY = environment.Enum.TextYAlignment.Top, Color = "Muted", Z = 61})
		end
		local closed = false
		local function close()
			if closed then return end
			closed = true
			window:ClosePopups()
		end
		local function makeButton(label, position, width, accept)
			local button = utility.new("TextButton", {Name = accept and "Accept" or "Cancel", Text = "", AutoButtonColor = false,
				Position = environment.UDim2.fromOffset(position, buttonY), Size = environment.UDim2.fromOffset(width, 34), BorderSizePixel = 0, ZIndex = 61, Parent = popup})
			theme.bind(button, "BackgroundColor3", accept and (danger and "Danger" or "Accent") or "Surface2")
			utility.corner(button, 9)
			theme.bind(utility.stroke(button, environment.Color3.new(1, 1, 1), 1, accept and 0.78 or 0.88), "Color", "Glass")
			local color = accept and (danger and function() return environment.Color3.new(1, 1, 1) end or "OnAccent") or "Text"
			zec.label({Parent = button, Text = label, Font = zec.Font.Semi(), Size = 14, Box = environment.UDim2.fromScale(1, 1),
				AlignX = environment.Enum.TextXAlignment.Center, Color = color, Z = 62})
			local buttonScale = utility.new("UIScale", {Parent = button})
			button.MouseEnter:Connect(function()
				zec.Motion.tween(button, "Quick", {BackgroundTransparency = 0.14})
				zec.Sound.play("hover", 0.6)
			end)
			utility.leave(button, function()
				zec.Motion.tween(button, "Quick", {BackgroundTransparency = 0})
				zec.Motion.tween(buttonScale, "Quick", {Scale = 1})
			end)
			button.MouseButton1Down:Connect(function() zec.Motion.tween(buttonScale, "Quick", {Scale = 0.97}) end)
			button.MouseButton1Up:Connect(function() zec.Motion.tween(buttonScale, "Quick", {Scale = 1}) end)
			return button
		end
		local cancel = makeButton(tostring(options.Cancel or "Cancel"), 16, 128, false)
		local accept = makeButton(tostring(options.Accept or "OK"), 152, 128, true)
		if description then
			environment.task.delay(0.05, function()
				if closed or not description.Parent then return end
				local measured = math.ceil(description.TextBounds.Y) + 6
				if measured <= textHeight then return end
				local difference = measured - textHeight
				textHeight = measured
				description.Size = environment.UDim2.new(1, -32, 0, measured)
				frame.Size = environment.UDim2.fromOffset(296, height + difference)
				cancel.Position = environment.UDim2.fromOffset(cancel.Position.X.Offset, buttonY + difference)
				accept.Position = environment.UDim2.fromOffset(accept.Position.X.Offset, buttonY + difference)
				if above == 1 then frame.Position = environment.UDim2.fromOffset(x, y - difference) end
			end)
		end
		cancel.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			close()
		end)
		accept.MouseButton1Click:Connect(function()
			zec.Sound.play("click")
			close()
			if type(callback) == "function" then environment.task.defer(callback, accept) end
		end)
		window:OpenPopup({close = function()
			closed = true
			window:PopupConceal(frame, popup)
			environment.task.delay(0.18, function() frame:Destroy() end)
		end})
	end

	local function stripMarkup(value)
		return (string.gsub(tostring(value or ""), "<[^>]->", ""))
	end

	local function searchText(value)
		local text = stripMarkup(string.lower(tostring(value or "")))
		text = string.gsub(text, "\208([\144-\159])", function(byte) return "\208" .. string.char(string.byte(byte) + 32) end)
		text = string.gsub(text, "\208([\160-\175])", function(byte) return "\209" .. string.char(string.byte(byte) - 32) end)
		return (string.gsub(text, "\208([\129\132\134\135])", function(byte) return "\209" .. string.char(string.byte(byte) + 16) end))
	end

	local function escapeMarkup(text)
		text = string.gsub(text, "&", "&amp;")
		text = string.gsub(text, "<", "&lt;")
		return (string.gsub(text, ">", "&gt;"))
	end

	local function highlight(text, query, color)
		local first, last = string.find(searchText(text), query, 1, true)
		if not first then return escapeMarkup(text) end
		return escapeMarkup(string.sub(text, 1, first - 1)) .. '<font color="#' .. color .. '">' .. escapeMarkup(string.sub(text, first, last)) .. "</font>" .. escapeMarkup(string.sub(text, last + 1))
	end

	function class._searchSubLabel(window, tab, page)
		local key = page and page.Key
		if not key or key == "_" or not tab.SubButtons then return nil end
		local button = tab.SubButtons[key]
		return stripMarkup(button and button.Label and button.Label.Text or key)
	end

	function class._searchCollect(window)
		local results = {}
		local separator = "  ›  "
		for _, tab in ipairs(window.TabList) do
			local tabTitle = stripMarkup(tab.Label and tab.Label.Text or tab.Name)
			local tabHay = searchText(tabTitle .. " " .. tostring(tab.Name))
			table.insert(results, {kind = "tab", tab = tab, title = tabTitle, path = zec.tr("Tab"), hay = tabHay, titleL = searchText(tabTitle)})
			if tab.SubDefs and tab.SubButtons then
				for _, sub in ipairs(tab.SubDefs) do
					local button = tab.SubButtons[sub.key]
					local title = stripMarkup(button and button.Label and button.Label.Text or sub.label or sub.key)
					table.insert(results, {kind = "sub", tab = tab, sub = sub.key, title = title, path = tabTitle,
						hay = searchText(title .. " " .. tostring(sub.key)) .. " " .. tabHay, titleL = searchText(title)})
				end
			end
			for _, section in ipairs(tab.Sections) do
				if not section.Hidden and section.TitleLabel and not section.ParentSection then
					local sub = window:_searchSubLabel(tab, section.Page)
					local title = stripMarkup(section.TitleLabel.Text)
					local path = sub and tabTitle .. separator .. sub or tabTitle
					table.insert(results, {kind = "section", tab = tab, sec = section, title = title, path = path,
						hay = searchText(title .. " " .. tostring(section.Key) .. " " .. path), titleL = searchText(title)})
				end
			end
			for _, entry in ipairs(tab.Rows) do
				local row = entry.row
				if not row or not row.Title or row.selfHidden or row.parentHidden or not row.Frame or not row.Frame.Parent then continue end
				local chain, section, visible = {}, entry.sec, true
				while section and section.ParentSection do
					if section.OwnerRow and (section.OwnerRow.selfHidden or section.OwnerRow.parentHidden) then visible = false end
					table.insert(chain, section)
					section = section.ParentSection
				end
				local title = stripMarkup(row.Title.Text)
				if not visible or not section or section.Hidden or title == "" then continue end
				local path = {tabTitle}
				local sub = window:_searchSubLabel(tab, section.Page)
				if sub then table.insert(path, sub) end
				if section.TitleLabel then table.insert(path, stripMarkup(section.TitleLabel.Text)) end
				for index = #chain, 1, -1 do
					local owner = chain[index].OwnerRow
					if owner and owner.Title then table.insert(path, stripMarkup(owner.Title.Text)) end
				end
				local pathText = table.concat(path, separator)
				local extra = (row.Desc and row.Desc.Text or "") .. " " .. tostring(row.Opts and row.Opts.Text or "")
				if row.SearchOptions then
					local ok, options = environment.pcall(row.SearchOptions)
					if ok and type(options) == "string" then extra ..= " " .. options end
				end
				table.insert(results, {kind = "row", tab = tab, sec = section, row = row, chain = chain, title = title, path = pathText,
					hay = searchText(title .. " " .. extra .. " " .. pathText), titleL = searchText(title)})
			end
		end
		return results
	end

	function class._searchRank(window, query)
		query = string.gsub(searchText(query), "^%s+", "")
		query = string.gsub(query, "%s+$", "")
		if query == "" then return {}, query end
		local words = {}
		for word in string.gmatch(query, "%S+") do table.insert(words, word) end
		local results, seen = {}, {}
		local priorities = {tab = 30, sub = 22, section = 10, row = 0}
		for _, result in ipairs(window:_searchCollect()) do
			local position = string.find(result.titleL, query, 1, true)
			local score, titleMatch, matches = position == 1 and 120 or position and 70 or 0, position ~= nil, true
			for _, word in ipairs(words) do
				if string.find(result.titleL, word, 1, true) then
					score, titleMatch = score + 18, true
					continue
				end
				if string.find(result.hay, word, 1, true) then
					score += 4
					continue
				end
				matches = false
				break
			end
			local key = result.kind .. "|" .. result.title .. "|" .. result.path
			if matches and (titleMatch or result.kind ~= "row") and not seen[key] then
				seen[key] = true
				result.score = score + priorities[result.kind] - #result.titleL / 40
				table.insert(results, result)
			end
		end
		table.sort(results, function(left, right) return left.score > right.score end)
		while #results > 40 do table.remove(results) end
		return results, query
	end

	function class._searchClose(window)
		local popup = window.SearchPop
		if not popup then return end
		window.SearchPop = nil
		window:PopupConceal(popup.Frame, popup.Shell)
		environment.task.delay(0.18, function() environment.pcall(function() popup.Frame:Destroy() end) end)
	end

	function class._searchOpen(window, height)
		if window.SearchPop then return window.SearchPop end
		local frame, shell, scale = window:PopupShell(360, height)
		frame.Name = "SearchResults"
		local list = zec.U.new("ScrollingFrame", {Name = "List", Position = environment.UDim2.fromOffset(0, 5), Size = environment.UDim2.new(1, 0, 1, -10),
			BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y,
			ScrollingDirection = environment.Enum.ScrollingDirection.Y, ZIndex = 61, Parent = shell})
		zec.Theme.bind(list, "ScrollBarImageColor3", "Faint")
		zec.U.list(list, 2)
		zec.U.pad(list, 0, 5, 0, 5)
		local empty = zec.label({Parent = shell, Text = zec.tr("Nothing found"), Font = zec.Font.Medium(), Size = 13, Color = "Muted",
			AlignX = environment.Enum.TextXAlignment.Center, Box = environment.UDim2.fromScale(1, 1), Z = 62})
		empty.Visible = false
		local popup = {Frame = frame, Shell = shell, List = list, Empty = empty, Rows = {}, Items = {}, Sel = 1, H = height}
		window.SearchPop = popup
		local x, y, _, above = window:PopupPlace(window.SearchField, 360, height, "left")
		frame.Position = environment.UDim2.fromOffset(x, y)
		window:PopupReveal(frame, shell, scale, above == 1)
		table.insert(window.Popups, {close = function() if window.SearchPop == popup then window:_searchClose() end end})
		return popup
	end

	function class._searchSelect(window, index)
		local popup = window.SearchPop
		if not popup or #popup.Rows == 0 then return end
		index = math.clamp(index, 1, #popup.Rows)
		popup.Sel = index
		for position, row in ipairs(popup.Rows) do zec.Motion.tween(row, "Quick", {BackgroundTransparency = position == index and 0.84 or 1}) end
		local scroll, scale = popup.List, math.max(window.PopScale.Scale, 0.1)
		local y = (index - 1) * 48
		local height, current = scroll.AbsoluteWindowSize.Y / scale, scroll.CanvasPosition.Y
		if y < current then
			scroll.CanvasPosition = environment.Vector2.new(0, y)
			return
		end
		if height > 1 and y + 46 > current + height then scroll.CanvasPosition = environment.Vector2.new(0, y + 46 - height) end
	end

	function class._searchRender(window, results, query)
		local popup = window.SearchPop
		if not popup then return end
		for _, row in ipairs(popup.Rows) do row:Destroy() end
		popup.Rows, popup.Items = {}, results
		popup.Empty.Visible = #results == 0
		local color = zec.Theme.resolve("Accent"):ToHex()
		for index, result in ipairs(results) do
			local row = zec.U.new("TextButton", {Name = "Result", Text = "", AutoButtonColor = false, Size = environment.UDim2.new(1, 0, 0, 46),
				BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = index, ZIndex = 62, Parent = popup.List})
			zec.Theme.bind(row, "BackgroundColor3", "Accent")
			zec.U.corner(row, 9)
			local tile = zec.U.new("Frame", {Name = "Tile", AnchorPoint = environment.Vector2.new(0, 0.5), Position = environment.UDim2.new(0, 8, 0.5, 0),
				Size = environment.UDim2.fromOffset(30, 30), BorderSizePixel = 0, BackgroundTransparency = 0.82, ZIndex = 63, Parent = row})
			zec.Theme.bind(tile, "BackgroundColor3", "Accent")
			zec.U.corner(tile, 9)
			zec.icon({Parent = tile, Icon = result.tab.Icon or "search", Size = 15, Pos = environment.UDim2.fromScale(0.5, 0.5),
				Anchor = environment.Vector2.new(0.5, 0.5), Color = "Accent", Z = 64})
			zec.label({Parent = row, Text = highlight(result.title, query, color), Rich = true, Font = zec.Font.Semi(), Size = 13,
				Pos = environment.UDim2.fromOffset(48, 6), Box = environment.UDim2.new(1, -58, 0, 18), Truncate = true, Z = 63})
			zec.label({Parent = row, Text = escapeMarkup(result.path), Rich = true, Font = zec.Font.Medium(), Size = 11, Color = "Muted",
				Pos = environment.UDim2.fromOffset(48, 24), Box = environment.UDim2.new(1, -58, 0, 15), Truncate = true, Z = 63})
			row.MouseEnter:Connect(function() if popup.Sel ~= index then window:_searchSelect(index) end end)
			row.MouseButton1Click:Connect(function() window:_searchJump(result) end)
			table.insert(popup.Rows, row)
		end
		local height = #results == 0 and 56 or math.min(#results, 7) * 48 + 8
		if popup.H ~= height then
			popup.H = height
			local info = environment.TweenInfo.new(0.2, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(popup.Frame, info, {Size = environment.UDim2.fromOffset(360, height)})
		end
		popup.List.CanvasPosition = environment.Vector2.zero
		popup.Sel = 1
		window:_searchSelect(1)
	end

	function class._searchFlash(window, target)
		if not target or not target.Parent then return end
		local frame = zec.U.new("Frame", {Name = "SearchFlash", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0,
			BackgroundTransparency = 1, ZIndex = 0, Parent = target})
		zec.Theme.bind(frame, "BackgroundColor3", "Accent")
		zec.U.corner(frame, 10)
		local stroke = zec.U.stroke(frame, environment.Color3.new(1, 1, 1), 1.5, 1)
		zec.Theme.bind(stroke, "Color", "Accent")
		local show = environment.TweenInfo.new(0.22, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.Out)
		local hide = environment.TweenInfo.new(0.55, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.In)
		environment.task.spawn(function()
			for _ = 1, 2 do
				zec.Motion.tween(frame, show, {BackgroundTransparency = 0.8})
				zec.Motion.tween(stroke, show, {Transparency = 0.25})
				environment.task.wait(0.24)
				zec.Motion.tween(frame, hide, {BackgroundTransparency = 1})
				zec.Motion.tween(stroke, hide, {Transparency = 1})
				environment.task.wait(0.56)
			end
			frame:Destroy()
		end)
	end

	function class._searchScroll(window, section, target)
		if not section or section.Floating then return end
		local scroll = section.Page and section.Page.Scroll
		if not scroll or not target or not target.Parent then return end
		local scale = math.max(window.Scale.Scale, 0.1)
		local y = (target.AbsolutePosition.Y - scroll.AbsolutePosition.Y) / scale + scroll.CanvasPosition.Y
		local height = scroll.AbsoluteWindowSize.Y / scale
		local maximum = math.max(0, scroll.AbsoluteCanvasSize.Y / scale - height)
		local position = math.clamp(y - height * 0.3, 0, maximum)
		local info = environment.TweenInfo.new(0.45, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
		zec.Motion.tween(scroll, info, {CanvasPosition = environment.Vector2.new(0, position)})
	end

	function class._searchJump(window, result)
		if not result or not result.tab then return end
		local tab = result.tab
		window:_searchClose()
		window.SearchBox.Text = ""
		environment.pcall(function() window.SearchBox:ReleaseFocus() end)
		zec.Sound.play("click")
		if window.Current ~= tab then window:SelectTab(tab) end
		if result.kind == "tab" then return end
		local section = result.sec
		local sub = result.sub or section and section.Page and section.Page.Key
		if sub and tab.SubButtons and tab.SubButtons[sub] and tab.ActiveSub ~= sub then tab:SelectSub(sub) end
		if result.kind == "sub" then return end
		if section and section.Collapsed then section:SetCollapsed(false) end
		local chain = result.chain or {}
		for index = #chain, 1, -1 do
			local toggle = chain[index].OwnerToggle
			if toggle and toggle.SetDrawer and toggle.IsDrawerOpen and not toggle:IsDrawerOpen() then toggle:SetDrawer(true) end
		end
		local target = result.kind == "row" and result.row.Frame or section and section.Wrap
		local flash = result.kind == "row" and result.row.Frame or section and section.Card
		environment.task.delay(0.4, function()
			if window.Destroyed or not target or not target.Parent then return end
			window:_searchScroll(section, target)
			environment.task.delay(0.35, function() window:_searchFlash(flash) end)
		end)
	end

	function class.Search(window, query)
		zec.trace("Search")
		if window.Query ~= "" then
			for _, tab in ipairs(window.TabList) do
				for _, entry in ipairs(tab.Rows) do
					if entry.searchHidden then entry.searchHidden = false; entry.refresh() end
				end
				for _, section in ipairs(tab.Sections) do section:_refreshVisibility() end
				if tab.Label and not window.SidebarCollapsed then zec.Motion.tween(tab.Label, "Quick", {TextTransparency = 0}) end
				if tab.IconImg then zec.Motion.tween(tab.IconImg, "Quick", {ImageTransparency = 0}) end
			end
		end
		window.Query = ""
		local text = tostring(query or "")
		if not string.find(text, "%S") then window:_searchClose(); return end
		local results, normalized = window:_searchRank(text)
		local height = #results == 0 and 56 or math.min(#results, 7) * 48 + 8
		window:_searchOpen(height)
		window:_searchRender(results, normalized)
	end

	function class._drag(window, target)
		if environment.typeof(target) ~= "Instance" then
			return
		end

		local isDragging, start, origin, startedInput
		target.InputBegan:Connect(function(input)
			if not zec.U.isClick(input) then
				return
			end

			isDragging = true
			start = input.Position
			origin = window.Root.Position
			startedInput = input

			local connection
			connection = input.Changed:Connect(function()
				if input.UserInputState == environment.Enum.UserInputState.End then
					isDragging = false
					connection:Disconnect()
					window:_savePos()
				end
			end)
		end)

		zec.U.connect(zec.Services.UserInputService.InputChanged, function(input)
			if not isDragging or not zec.U.sameMove(input, startedInput) then
				return
			end

			local delta = input.Position - start
			window.Root.Position = environment.UDim2.new(origin.X.Scale, origin.X.Offset + delta.X,
				origin.Y.Scale, origin.Y.Offset + delta.Y)
		end, window.Conns)
	end

	function class._savePos(window)
		if not window.State or not window.Root then
			return
		end

		local position = window.Root.Position

		if environment.math.abs(position.X.Scale - 0.5) > 0.001 then
			return
		end

		if environment.math.abs(position.Y.Scale - 0.5) > 0.001 then
			return
		end

		environment.pcall(window.State.set, window.IsTouch and "touchPos" or "winPos", {
			environment.math.floor(position.X.Offset + 0.5), environment.math.floor(position.Y.Offset + 0.5),
		})
	end

	function class._resize(window, target)
		local isResizing, start, originalSize, origin, startedInput
		target.InputBegan:Connect(function(input)
			if not zec.U.isClick(input) then
				return
			end

			isResizing = true
			start = input.Position
			originalSize = window.Root.AbsoluteSize / environment.math.max(window.Scale.Scale, 0.1)
			origin = window.Root.Position
			startedInput = input

			local connection
			connection = input.Changed:Connect(function()
				if input.UserInputState == environment.Enum.UserInputState.End then
					isResizing = false
					connection:Disconnect()
					window:_finishResize()
				end
			end)
		end)

		zec.U.connect(zec.Services.UserInputService.InputChanged, function(input)
			if not isResizing or not zec.U.sameMove(input, startedInput) then
				return
			end

			local scale = environment.math.max(window.Scale.Scale, 0.1)
			local delta = (input.Position - start) / scale
			local minimumX, minimumY = window.MinSize.X, window.MinSize.Y

			if window.IsTouch then
				local camera = environment.workspace.CurrentCamera
				local viewport = camera and camera.ViewportSize or environment.Vector2.new(1280, 720)
				delta = environment.Vector2.new(
					environment.math.min(delta.X, (viewport.X - 16) / scale - originalSize.X),
					environment.math.min(delta.Y, (viewport.Y - 16) / scale - originalSize.Y)
				)
				minimumX, minimumY = 360, 240
			end

			local width = environment.math.max(minimumX, originalSize.X + delta.X)
			local height = environment.math.max(minimumY, originalSize.Y + delta.Y)
			window.Size = environment.Vector2.new(width, height)
			window.Root.Size = environment.UDim2.fromOffset(width, height)

			local actualScale = window.Scale.Scale
			window.Root.Position = environment.UDim2.new(origin.X.Scale, origin.X.Offset + (width - originalSize.X) * actualScale / 2,
				origin.Y.Scale, origin.Y.Offset + (height - originalSize.Y) * actualScale / 2)
		end, window.Conns)
	end

	function class._finishResize(window)
		if window.IsTouch then
			window.TouchSize = window.Size
		end

		if window.State then
			environment.pcall(window.State.set, window.IsTouch and "touchSize" or "size", {
				environment.math.floor(window.Size.X + 0.5), environment.math.floor(window.Size.Y + 0.5),
			})
		end

		window:_savePos()
	end

	function class._syncLayers(window)
		local scale = environment.math.max((window.AutoScale or 1) * window.UserScale, 0.1)

		for _, layer in environment.ipairs({{window.FloatLayer, window.FloatScale}, {window.PopLayer, window.PopScale}}) do
			layer[2].Scale = scale
			layer[1].Size = environment.UDim2.fromScale(1 / scale, 1 / scale)
		end
	end

	function class._placeOnScreen(window, position)
		local camera = environment.workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or environment.Vector2.new(1280, 720)
		position = position or window.Root.Position

		local scale = (window.AutoScale or 1) * window.UserScale
		local size = environment.Vector2.new(window.Root.Size.X.Offset, window.Root.Size.Y.Offset) * scale
		local width, height = size.X, size.Y
		local x = position.X.Scale * viewport.X + position.X.Offset
		local y = position.Y.Scale * viewport.Y + position.Y.Offset
		local boundedX = width + 16 >= viewport.X and viewport.X / 2
			or environment.math.clamp(x, width / 2 + 8, viewport.X - width / 2 - 8)
		local boundedY = height + 16 >= viewport.Y and viewport.Y / 2
			or environment.math.clamp(y, height / 2 + 8, viewport.Y - height / 2 - 8)

		if environment.math.abs(boundedX - x) < 0.5 and environment.math.abs(boundedY - y) < 0.5 then
			return position
		end

		return environment.UDim2.new(position.X.Scale, environment.math.floor(position.X.Offset + (boundedX - x) + 0.5),
			position.Y.Scale, environment.math.floor(position.Y.Offset + (boundedY - y) + 0.5))
	end

	function class.OnScreenScale(window, callback)
		table.insert(window.ScaleHooks, callback)
		local camera = environment.workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or environment.Vector2.new(1280, 720)
		local ok, result = environment.pcall(callback, window.OverlayScale or 1, viewport)

		if ok and result == false then
			local index = table.find(window.ScaleHooks, callback)

			if index then
				table.remove(window.ScaleHooks, index)
			end
		end
	end

	function class.SetAutoFit(window, isEnabled)
		zec.trace("SetAutoFit")
		window.AutoFit = isEnabled and true or false
		window.State.set("autoFit", window.AutoFit)

		if not window.AutoFit and not window.IsTouch then
			window.Root.Size = environment.UDim2.fromOffset(window.Size.X, window.Size.Y)
		end

		if window._applyScale then
			window._applyScale(true)
		end
	end

	function class._autoScale(window)
		local camera = environment.workspace.CurrentCamera
		local function applyScale()
			local viewport = camera and camera.ViewportSize or environment.Vector2.new(1280, 720)
			local factor = window.AutoFit and zec.screenFactor(viewport) or 1
			window.ScreenFactor = factor
			window.OverlayScale = window.AutoFit and zec.U.clamp(factor, 0.6, 1.2) or 1

			if window.IsTouch then
				window:_scaleTouch(viewport)
			end

			if not window.IsTouch and window.AutoFit then
				window:_scaleFit(viewport, factor)
			end

			if not window.IsTouch and not window.AutoFit then
				window:_scaleManual(viewport)
			end

			window.Scale.Scale = window.AutoScale * window.UserScale
			window.ToastScale.Scale = zec.U.clamp(environment.math.min(window.OverlayScale, viewport.X / 900), 0.55, 1.2)
			window:_syncLayers()

			if not window.Scaling and not window.HomePos then
				local position = window:_placeOnScreen(window.Root.Position)

				if position ~= window.Root.Position then
					window.Root.Position = position
				end
			end

			for index = #window.ScaleHooks, 1, -1 do
				local ok, result = environment.pcall(window.ScaleHooks[index], window.OverlayScale, viewport)

				if ok and result == false then
					table.remove(window.ScaleHooks, index)
				end
			end
		end

		applyScale()

		if camera then
			zec.U.connect(camera:GetPropertyChangedSignal("ViewportSize"), applyScale, window.Conns)
		end

		window._applyScale = applyScale
	end

	function class._scaleTouch(window, viewport)
		local baseScale = zec.U.clamp((viewport.Y - 16) / 440, 0.55, 1)
		local scale = zec.U.clamp(baseScale * window.UserScale / environment.math.max(window.DefaultScale or 1, 0.1), 0.45, 1.3)
		local maxWidth = environment.math.floor(environment.math.min(window.BaseSize.X, (viewport.X - 16) / scale))
		local maxHeight = environment.math.floor(environment.math.min(window.BaseSize.Y, (viewport.Y - 16) / scale))
		local width, height

		if window.TouchSize then
			width = environment.math.floor(zec.U.clamp(window.TouchSize.X, environment.math.min(360, maxWidth), maxWidth))
			height = environment.math.floor(zec.U.clamp(window.TouchSize.Y, environment.math.min(240, maxHeight), maxHeight))
		end

		if not window.TouchSize then
			width = environment.math.min(maxWidth, environment.math.floor(viewport.X * 0.72 / scale))
			height = environment.math.min(maxHeight, environment.math.floor(viewport.Y * 0.86 / scale))
		end

		if window.Size.X ~= width or window.Size.Y ~= height then
			window.Size = environment.Vector2.new(width, height)
			window.Root.Size = environment.UDim2.fromOffset(width, height)
		end

		window.AutoScale = scale / environment.math.max(window.UserScale, 0.1)
	end

	function class._scaleFit(window, viewport, factor)
		local userScale = environment.math.max(window.UserScale, 0.1)
		local scale = environment.math.max(userScale * factor, environment.math.min(0.6, userScale))
		local availableWidth, availableHeight = viewport.X - 24, viewport.Y - 24
		local width = environment.math.max(environment.math.min(window.MinSize.X, window.Size.X),
			environment.math.min(window.Size.X, environment.math.floor(availableWidth / scale)))
		local height = environment.math.max(environment.math.min(window.MinSize.Y, window.Size.Y),
			environment.math.min(window.Size.Y, environment.math.floor(availableHeight / scale)))
		local fit = environment.math.min(1, availableWidth / (width * scale), availableHeight / (height * scale))
		local size = environment.UDim2.fromOffset(width, height)

		if window.Root.Size ~= size then
			window.Root.Size = size
		end

		window.AutoScale = zec.U.clamp(scale * fit, 0.3, 1.8) / userScale
	end

	function class._scaleManual(window, viewport)
		local scale = environment.math.min(1, (viewport.X - 30) / window.Size.X, (viewport.Y - 30) / window.Size.Y)
		window.AutoScale = zec.U.clamp(scale, 0.45, 1)
	end

	function class.SetScale(window, value)
		zec.trace("SetScale")
		window.UserScale = zec.U.clamp(environment.tonumber(value) or 1, 0.6, 1.5)
		window.State.set("scale", window.UserScale)

		if window._applyScale then
			window._applyScale(true)
		end
	end

	return class
end

function ZecWindow.screenFactor(environment, utility, viewport)
	if not viewport then
		local camera = environment.workspace.CurrentCamera
		viewport = camera and camera.ViewportSize or environment.Vector2.new(1920, 1000)
	end

	local factor = environment.math.min(viewport.X / 1920, viewport.Y / 1000)

	if environment.math.abs(factor - 1) < 0.04 then
		factor = 1
	end

	return utility.clamp(factor, 0.5, 1.3)
end

function ZecSection.createClass(environment, zec)
	local class = {}
	class.__index = class

	function class.SetTitle(section, title)
		section.TitleLabel.Text = tostring(title)
	end

	function class._refreshVisibility(section)
		local visible = false
		for _, row in ipairs(section.Rows) do
			if row.Frame.Visible then visible = true; break end
		end
		local query = section.Window.Query or ""
		if section.Floating then
			section.Wrap.Visible = not section.Hidden
			return
		end
		section.Wrap.Visible = not section.Hidden and (query == "" or visible)
	end

	function class.SetVisible(section, visible)
		section.Hidden = not visible
		section:_refreshVisibility()
	end

	function class.SetCollapsed(section, collapsed, immediate)
		collapsed = collapsed and true or false
		if collapsed == section.Collapsed then return end
		section.Collapsed = collapsed
		local window = section.Window
		local saved = window.State.get("collapsed", {})
		if type(saved) ~= "table" then saved = {} end
		saved[section.Key] = collapsed or nil
		window.State.data.collapsed = saved
		window.State.save()
		local body, content = section.Body, section.Content
		local scale = math.max(window.Scale.Scale, 0.1)
		section.BodyToken = (section.BodyToken or 0) + 1
		local token = section.BodyToken
		local preset = (immediate or not zec.Motion.enabled) and environment.TweenInfo.new(0) or "Base"
		zec.Motion.tween(section.Chev, preset, {Rotation = collapsed and -90 or 0})
		zec.Motion.tween(section.HeadLine, preset, {BackgroundTransparency = collapsed and 1 or 0.5})
		local height = math.ceil(content.AbsoluteSize.Y / scale) + 16
		local info = environment.TweenInfo.new(0.32, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
		if collapsed then
			body.AutomaticSize = environment.Enum.AutomaticSize.None
			body.Size = environment.UDim2.new(1, 0, 0, immediate and 0 or height)
			if not immediate then zec.Motion.tween(body, info, {Size = environment.UDim2.new(1, 0, 0, 0)}) end
			return
		end
		body.AutomaticSize = environment.Enum.AutomaticSize.None
		if immediate then
			body.AutomaticSize = environment.Enum.AutomaticSize.Y
			body.Size = environment.UDim2.new(1, 0, 0, 0)
			return
		end
		zec.Motion.tween(body, info, {Size = environment.UDim2.new(1, 0, 0, height)})
		environment.task.delay(0.34, function()
			if section.BodyToken == token and not section.Collapsed then
				body.AutomaticSize = environment.Enum.AutomaticSize.Y
				body.Size = environment.UDim2.new(1, 0, 0, 0)
			end
		end)
	end

	function class.Colorpicker(section, options)
		options = options or {}
		local window, utility, theme = section.Window, zec.U, zec.Theme
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip, Reserve = 150,
			Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		local color = environment.typeof(options.Default) == "Color3" and options.Default or environment.Color3.new(1, 1, 1)
		local state = {alpha = math.clamp(tonumber(options.DefaultAlpha) or 1, 0, 1), alphaEnabled = options.Alpha ~= false}
		state.hue, state.saturation, state.value = color:ToHSV()
		state.color = color
		local function hex(value) return "#" .. string.upper(value:ToHex()) end
		local function description()
			if state.alphaEnabled and state.alpha < 0.995 then return hex(color) .. "  " .. math.floor(state.alpha * 100 + 0.5) .. "%" end
			return hex(color)
		end
		local label = zec.label({Parent = row.Right, Text = description(), Font = zec.Font.Semi(), Size = 12, Box = environment.UDim2.new(0, 0, 0, 20),
			Auto = environment.Enum.AutomaticSize.X, AlignX = environment.Enum.TextXAlignment.Right, Color = "Faint", Z = 3, Name = "Hex"})
		label.LayoutOrder = 5
		local titleWidth
		local function measureTitle()
			environment.task.spawn(function()
				local text = row.Title.Text
				local width = utility.textWidth(text, row.Title.FontFace, 14)
				if row.Title.Text == text then
					titleWidth = width
					if row.fitTitle then row.fitTitle() end
				end
			end)
		end
		row.OnWidth = function(width)
			if not titleWidth then return end
			local hexWidth = math.max(label.TextBounds.X / math.max(window.Scale.Scale, 0.1), 52)
			local visible = width - (10 + row.Indent) - titleWidth - 44 - hexWidth - 32 >= 0
			if label.Visible ~= visible then label.Visible = visible end
		end
		row.Title:GetPropertyChangedSignal("Text"):Connect(measureTitle)
		row.Title:GetPropertyChangedSignal("FontFace"):Connect(measureTitle)
		measureTitle()
		local swatch = utility.new("TextButton", {Name = "Swatch", Text = "", AutoButtonColor = false, Size = environment.UDim2.fromOffset(44, 24),
			BackgroundTransparency = 1, LayoutOrder = 10, ZIndex = 3, Parent = row.Right})
		local swatchScale = utility.new("UIScale", {Parent = swatch})
		local checker = zec.Tex.image(swatch, "checker", {Name = "Checker", Size = environment.UDim2.fromScale(1, 1), ZIndex = 3})
		if checker then utility.corner(checker, 8) end
		local fill = utility.new("Frame", {Name = "Fill", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = color,
			BackgroundTransparency = state.alphaEnabled and 1 - state.alpha or 0, ZIndex = 4, Parent = swatch})
		utility.corner(fill, 8)
		zec.Tex.image(swatch, "gloss9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.57, ImageTransparency = 0.75, ZIndex = 5})
		local rim = zec.Tex.image(swatch, "rim9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.57, ImageTransparency = 0.3, ZIndex = 6})
		if rim then
			theme.bind(rim, "ImageColor3", "Glass")
		else
			theme.bind(utility.stroke(swatch, environment.Color3.new(1, 1, 1), 1, 0.7), "Color", "Glass")
		end
		local picker = {Row = row.Frame, Type = "Colorpicker"}
		local function update(notify)
			color = environment.Color3.fromHSV(state.hue, state.saturation, state.value)
			state.color = color
			fill.BackgroundColor3 = color
			fill.BackgroundTransparency = state.alphaEnabled and 1 - state.alpha or 0
			label.Text = description()
			if state.updatePopup then state.updatePopup() end
			if notify ~= false then
				zec.safe(options.Callback, color, state.alpha)
				if picker.Changed then zec.safe(picker.Changed, color, state.alpha) end
			end
		end
		swatch.MouseButton1Click:Connect(function() section:_colorPopup(swatch, swatchScale, state, color, update, hex) end)
		swatch.MouseEnter:Connect(function() if not swatchScale:GetAttribute("open") then zec.Motion.tween(swatchScale, "Quick", {Scale = 1.06}) end end)
		utility.leave(swatch, function() zec.Motion.tween(swatchScale, "Quick", {Scale = 1}) end)
		local function setColor(nextColor, alpha, notify)
			if environment.typeof(nextColor) ~= "Color3" then return end
			state.hue, state.saturation, state.value = nextColor:ToHSV()
			if alpha ~= nil then state.alpha = math.clamp(tonumber(alpha) or 1, 0, 1) end
			update(notify)
		end
		picker.Set = function(_, nextColor, alpha) setColor(nextColor, alpha, true) end
		picker.SetValue, picker.SetValueRGB = picker.Set, picker.Set
		picker.SetSilent = function(_, nextColor, alpha) setColor(nextColor, alpha, false) end
		picker.Get = function() return color, state.alpha end
		picker.SetText = function(_, text) row.SetText(text) end
		picker.SetVisible = function(_, visible) row.SetVisible(visible) end
		picker.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		picker.RowObj, picker.Title = row, row.Title
		return picker
	end

	function class._colorPopup(section, swatch, swatchScale, state, originalColor, update, hex)
		local window, utility, theme = section.Window, zec.U, zec.Theme
		zec.Sound.play("click")
		local frame, popup, popupScale = window:PopupShell(236, 234)
		local x, y, _, above = window:PopupPlace(swatch, 236, 234, "right")
		frame.Position = environment.UDim2.fromOffset(x, y)
		window:PopupReveal(frame, popup, popupScale, above == 1)
		zec.Motion.tween(swatchScale, "Quick", {Scale = 0.94})
		local originalAlpha = state.alpha
		local white = environment.Color3.new(1, 1, 1)
		local black = environment.Color3.new(0, 0, 0)
		local function makeKnob(parent, size)
			local knob = utility.new("Frame", {Name = "Knob", AnchorPoint = environment.Vector2.new(0.5, 0.5), Size = environment.UDim2.fromOffset(size, size),
				BackgroundColor3 = state.color, ZIndex = 10, Parent = parent})
			utility.corner(knob, environment.UDim.new(1, 0))
			utility.stroke(knob, white, 2, 0, environment.Enum.ApplyStrokeMode.Border)
			local shade = utility.new("Frame", {Name = "Shade", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
				Size = environment.UDim2.new(1, 6, 1, 6), BackgroundTransparency = 1, ZIndex = 9, Parent = knob})
			utility.corner(shade, environment.UDim.new(1, 0))
			utility.stroke(shade, black, 1, 0.7, environment.Enum.ApplyStrokeMode.Border)
			return knob
		end
		local saturation = utility.new("TextButton", {Name = "SV", Text = "", AutoButtonColor = false, Position = environment.UDim2.fromOffset(12, 12),
			Size = environment.UDim2.fromOffset(212, 124), BorderSizePixel = 0, BackgroundColor3 = environment.Color3.fromHSV(state.hue, 1, 1), ZIndex = 5, Parent = popup})
		utility.corner(saturation, 9)
		local whiteLayer = utility.new("Frame", {Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = white, ZIndex = 6, Parent = saturation})
		utility.corner(whiteLayer, 9)
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new(0, 1), Parent = whiteLayer})
		local blackLayer = utility.new("Frame", {Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = black, ZIndex = 7, Parent = saturation})
		utility.corner(blackLayer, 9)
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new(1, 0), Rotation = 90, Parent = blackLayer})
		local rim = zec.Tex.image(saturation, "rim9", {Size = environment.UDim2.fromScale(1, 1), SliceScale = 0.71, ImageTransparency = 0.6, ZIndex = 8})
		if rim then theme.bind(rim, "ImageColor3", "Glass") end
		local saturationKnob = makeKnob(saturation, 14)
		local preview = utility.new("Frame", {Name = "Preview", Position = environment.UDim2.fromOffset(12, 148), Size = environment.UDim2.fromOffset(34, 34),
			BackgroundTransparency = 1, ZIndex = 5, Parent = popup})
		local checker = zec.Tex.image(preview, "checker", {Size = environment.UDim2.fromScale(1, 1), ZIndex = 5})
		if checker then utility.corner(checker, environment.UDim.new(1, 0)) end
		local previewFill = utility.new("Frame", {Name = "Fill", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = state.color, ZIndex = 6, Parent = preview})
		utility.corner(previewFill, environment.UDim.new(1, 0))
		theme.bind(utility.stroke(previewFill, white, 1, 0.75, environment.Enum.ApplyStrokeMode.Border), "Color", "Glass")
		local hue = utility.new("TextButton", {Name = "Hue", Text = "", AutoButtonColor = false, Position = environment.UDim2.fromOffset(60, state.alphaEnabled and 150 or 160),
			Size = environment.UDim2.fromOffset(157, 10), BorderSizePixel = 0, BackgroundColor3 = white, ZIndex = 5, Parent = popup})
		utility.corner(hue, environment.UDim.new(1, 0))
		local huePoints = {}
		for index = 0, 6 do
			table.insert(huePoints, environment.ColorSequenceKeypoint.new(index / 6, environment.Color3.fromHSV(index / 6, 1, 1)))
		end
		utility.new("UIGradient", {Color = environment.ColorSequence.new(huePoints), Parent = hue})
		local hueKnob = makeKnob(hue, 14)
		local alphaTrack, alphaKnob, alphaFill
		if state.alphaEnabled then
			alphaTrack = utility.new("TextButton", {Name = "Alpha", Text = "", AutoButtonColor = false, Position = environment.UDim2.fromOffset(60, 170),
				Size = environment.UDim2.fromOffset(157, 10), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 5, Parent = popup})
			utility.corner(alphaTrack, environment.UDim.new(1, 0))
			checker = zec.Tex.image(alphaTrack, "checker", {Size = environment.UDim2.fromScale(1, 1), ZIndex = 5})
			if checker then utility.corner(checker, environment.UDim.new(1, 0)) end
			alphaFill = utility.new("Frame", {Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = state.color, ZIndex = 6, Parent = alphaTrack})
			utility.corner(alphaFill, environment.UDim.new(1, 0))
			utility.new("UIGradient", {Transparency = environment.NumberSequence.new(1, 0), Parent = alphaFill})
			alphaKnob = makeKnob(alphaTrack, 14)
		end
		local alphaWidth = state.alphaEnabled and 56 or 0
		local hexWidth = 178 - (state.alphaEnabled and alphaWidth + 6 or 0)
		local hexField, hexStroke = zec.field(popup, {Name = "HexField", Size = environment.UDim2.fromOffset(hexWidth, 28), Z = 5})
		hexField.Position = environment.UDim2.fromOffset(12, 194)
		zec.label({Parent = hexField, Text = "#", Font = zec.Font.Semi(), Size = 12, Pos = environment.UDim2.fromOffset(9, 0),
			Box = environment.UDim2.fromOffset(10, 28), Color = "Faint", Z = 6})
		local hexBox = utility.new("TextBox", {BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(20, 0), Size = environment.UDim2.new(1, -26, 1, 0),
			Text = "", FontFace = zec.Font.Semi(), TextSize = 13, ClearTextOnFocus = false, TextXAlignment = environment.Enum.TextXAlignment.Left, ZIndex = 6, Parent = hexField})
		theme.bind(hexBox, "TextColor3", "Text")
		local alphaBox, alphaStroke
		if state.alphaEnabled then
			local field
			field, alphaStroke = zec.field(popup, {Name = "AlphaField", Size = environment.UDim2.fromOffset(alphaWidth, 28), Z = 5})
			field.Position = environment.UDim2.fromOffset(12 + hexWidth + 6, 194)
			alphaBox = utility.new("TextBox", {BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(8, 0), Size = environment.UDim2.new(1, -24, 1, 0),
				Text = "", FontFace = zec.Font.Semi(), TextSize = 13, ClearTextOnFocus = false, TextXAlignment = environment.Enum.TextXAlignment.Right, ZIndex = 6, Parent = field})
			theme.bind(alphaBox, "TextColor3", "Text")
			zec.label({Parent = field, Text = "%", Font = zec.Font.Semi(), Size = 12, Anchor = environment.Vector2.new(1, 0), Pos = environment.UDim2.new(1, -8, 0, 0),
				Box = environment.UDim2.fromOffset(12, 28), AlignX = environment.Enum.TextXAlignment.Right, Color = "Faint", Z = 6})
		end
		local revert, revertStroke = zec.field(popup, {Class = "TextButton", Name = "Revert", Size = environment.UDim2.fromOffset(28, 28), Z = 5})
		revert.Position = environment.UDim2.fromOffset(196, 194)
		local revertIcon = zec.icon({Parent = revert, Icon = "rotate-ccw", Size = 13, Pos = environment.UDim2.fromScale(0.5, 0.5),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 6})
		revert.MouseEnter:Connect(function()
			zec.paint(revertIcon, "ImageColor3", "Text", "Quick")
			zec.paint(revertStroke, "Color", "Accent", "Quick")
			zec.Motion.tween(revertStroke, "Quick", {Transparency = 0.5})
		end)
		utility.leave(revert, function()
			zec.paint(revertIcon, "ImageColor3", "Muted", "Quick")
			zec.paint(revertStroke, "Color", "Glass", "Quick")
			zec.Motion.tween(revertStroke, "Quick", {Transparency = 0.84})
		end)
		local smooth = environment.TweenInfo.new(0.08, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.Out)
		local first = true
		state.updatePopup = function()
			local info = first and environment.TweenInfo.new(0) or smooth
			first = false
			zec.Motion.tween(saturationKnob, info, {Position = environment.UDim2.fromScale(state.saturation, 1 - state.value)})
			saturationKnob.BackgroundColor3 = state.color
			saturation.BackgroundColor3 = environment.Color3.fromHSV(state.hue, 1, 1)
			zec.Motion.tween(hueKnob, info, {Position = environment.UDim2.fromScale(state.hue, 0.5)})
			hueKnob.BackgroundColor3 = environment.Color3.fromHSV(state.hue, 1, 1)
			previewFill.BackgroundColor3 = state.color
			previewFill.BackgroundTransparency = state.alphaEnabled and 1 - state.alpha or 0
			if alphaTrack then
				alphaFill.BackgroundColor3 = state.color
				zec.Motion.tween(alphaKnob, info, {Position = environment.UDim2.fromScale(state.alpha, 0.5)})
				alphaKnob.BackgroundColor3 = state.color
				if not alphaBox:IsFocused() then alphaBox.Text = tostring(math.floor(state.alpha * 100 + 0.5)) end
			end
			if not hexBox:IsFocused() then hexBox.Text = string.sub(hex(state.color), 2) end
		end
		state.updatePopup()
		local dragging, started
		local function move(position)
			if dragging == "sv" then
				state.saturation = utility.clamp((position.X - saturation.AbsolutePosition.X) / math.max(saturation.AbsoluteSize.X, 1), 0, 1)
				state.value = 1 - utility.clamp((position.Y - saturation.AbsolutePosition.Y) / math.max(saturation.AbsoluteSize.Y, 1), 0, 1)
			end
			if dragging == "hue" then state.hue = utility.clamp((position.X - hue.AbsolutePosition.X) / math.max(hue.AbsoluteSize.X, 1), 0, 0.999) end
			if dragging == "alpha" and alphaTrack then state.alpha = utility.clamp((position.X - alphaTrack.AbsolutePosition.X) / math.max(alphaTrack.AbsoluteSize.X, 1), 0, 1) end
			update(true)
		end
		local function begin(kind, knob, event)
			if not utility.isClick(event) then return end
			dragging, started = kind, event
			if knob then zec.Motion.tween(knob, "Quick", {Size = environment.UDim2.fromOffset(17, 17)}) end
			move(event.Position)
		end
		local function finish()
			for _, knob in ipairs({saturationKnob, hueKnob, alphaKnob}) do
				if knob then
					local info = environment.TweenInfo.new(0.25, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
					zec.Motion.tween(knob, info, {Size = environment.UDim2.fromOffset(14, 14)})
				end
			end
			dragging = nil
		end
		saturation.InputBegan:Connect(function(event) begin("sv", saturationKnob, event) end)
		hue.InputBegan:Connect(function(event) begin("hue", hueKnob, event) end)
		if alphaTrack then alphaTrack.InputBegan:Connect(function(event) begin("alpha", alphaKnob, event) end) end
		local input = zec.Services.UserInputService
		local connections = {
			input.InputChanged:Connect(function(event) if dragging and utility.sameMove(event, started) then move(event.Position) end end),
			input.InputEnded:Connect(function(event) if dragging and utility.sameEnd(event, started) then finish() end end),
		}
		revert.MouseButton1Click:Connect(function()
			state.hue, state.saturation, state.value = originalColor:ToHSV()
			state.alpha = originalAlpha
			update(true)
			zec.Sound.play("tick")
			local info = environment.TweenInfo.new(0.35, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(revertIcon, info, {Rotation = -360})
			environment.task.delay(0.36, function() revertIcon.Rotation = 0 end)
		end)
		hexBox.Focused:Connect(function()
			zec.paint(hexStroke, "Color", "Accent", "Quick")
			zec.Motion.tween(hexStroke, "Quick", {Transparency = 0.25})
		end)
		hexBox.FocusLost:Connect(function()
			zec.paint(hexStroke, "Color", "Glass", "Quick")
			zec.Motion.tween(hexStroke, "Quick", {Transparency = 0.84})
			local text = hexBox.Text
			local red, green, blue = string.match(text, "^%s*(%d+)%s*[,;%s]%s*(%d+)%s*[,;%s]%s*(%d+)%s*$")
			if red then
				local color = environment.Color3.fromRGB(math.clamp(tonumber(red), 0, 255), math.clamp(tonumber(green), 0, 255), math.clamp(tonumber(blue), 0, 255))
				state.hue, state.saturation, state.value = color:ToHSV()
				update(true)
				state.updatePopup()
				return
			end
			local value = text:gsub("#", ""):gsub("%s", "")
			if #value == 3 then value = value:sub(1, 1):rep(2) .. value:sub(2, 2):rep(2) .. value:sub(3, 3):rep(2) end
			local ok, color = environment.pcall(environment.Color3.fromHex, value)
			if ok and environment.typeof(color) == "Color3" and #value == 6 then
				state.hue, state.saturation, state.value = color:ToHSV()
				update(true)
			end
			state.updatePopup()
		end)
		if alphaBox then
			alphaBox.Focused:Connect(function()
				zec.paint(alphaStroke, "Color", "Accent", "Quick")
				zec.Motion.tween(alphaStroke, "Quick", {Transparency = 0.25})
			end)
			alphaBox.FocusLost:Connect(function()
				zec.paint(alphaStroke, "Color", "Glass", "Quick")
				zec.Motion.tween(alphaStroke, "Quick", {Transparency = 0.84})
				local value = tonumber((alphaBox.Text:gsub("%%", "")))
				if value then state.alpha = math.clamp(value, 0, 100) / 100; update(true) end
				state.updatePopup()
			end)
		end
		window:OpenPopup({close = function()
			for _, connection in ipairs(connections) do connection:Disconnect() end
			state.updatePopup = nil
			zec.Motion.tween(swatchScale, "Quick", {Scale = 1})
			window:PopupConceal(frame, popup)
			environment.task.delay(0.18, function() frame:Destroy() end)
		end})
	end

	function class.Dropdown(section, options)
		options = options or {}
		local window, utility, theme = section.Window, zec.U, zec.Theme
		local inline = section.Nested == true and options.Inline ~= true
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip, Reserve = inline and 0 or 190,
			Height = inline and (options.Desc and 74 or 60) or nil, Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		local function normalize(values)
			local items = {}
			for _, item in ipairs(values or {}) do
				if type(item) == "table" then
					table.insert(items, {value = item.code ~= nil and item.code or item.value or item[1],
						label = tostring(item.label or item.Text or item.code or item.value or item[2] or item[1]), image = item.image or item.Image})
				else
					table.insert(items, {value = item, label = tostring(item)})
				end
			end
			return items
		end
		local items, multi, selected, value = normalize(options.Options or options.Values), options.Multi == true, {}, nil
		if multi then
			for _, item in ipairs(type(options.Default) == "table" and options.Default or {}) do selected[item] = true end
		else
			value = options.Default
		end
		local box, stroke
		if inline then
			local x = 10 + row.Indent
			box, stroke = zec.field(row.Frame, {Class = "TextButton", Name = "Box", Size = environment.UDim2.new(1, -(x + 10), 0, 28)})
			box.Position = environment.UDim2.fromOffset(x, row.Frame.Size.Y.Offset - 33)
			row.Title.Position = environment.UDim2.fromOffset(x, 5)
			row.Title.Size = environment.UDim2.new(1, -(x + 10), 0, 18)
			if row.Desc then
				row.Desc.Position = environment.UDim2.fromOffset(x, 24)
				row.Desc.Size = environment.UDim2.new(1, -(x + 10), 0, 16)
			end
			row.Right.Visible = false
		else
			box, stroke = zec.field(row.Right, {Class = "TextButton", Name = "Box", Size = environment.UDim2.fromOffset(150, 30)})
		end
		local titleWidth
		local function measureTitle()
			environment.task.spawn(function()
				local text = row.Title.Text
				local width = utility.textWidth(text, row.Title.FontFace, 14)
				if row.Title.Text == text then
					titleWidth = width
					if row.fitTitle then row.fitTitle() end
				end
			end)
		end
		row.OnWidth = function(width)
			if inline then return end
			local target = width * 0.44
			if titleWidth then target = math.max(target, width - (10 + row.Indent) - titleWidth - 36) end
			target = math.floor(utility.clamp(target, 100, 190))
			if box.Size.X.Offset ~= target then box.Size = environment.UDim2.fromOffset(target, 30) end
		end
		row.Title:GetPropertyChangedSignal("Text"):Connect(measureTitle)
		row.Title:GetPropertyChangedSignal("FontFace"):Connect(measureTitle)
		measureTitle()
		local label = zec.label({Parent = box, Text = "", Font = zec.Font.Medium(), Size = 13, Pos = environment.UDim2.fromOffset(12, 0),
			Box = environment.UDim2.new(1, -46, 1, 0), Truncate = true, Z = 3})
		local valueIcon = utility.new("ImageLabel", {Name = "ValueIcon", BackgroundTransparency = 1, AnchorPoint = environment.Vector2.new(0, 0.5),
			Position = environment.UDim2.new(0, 8, 0.5, 0), Size = environment.UDim2.fromOffset(20, 20), ScaleType = environment.Enum.ScaleType.Fit, Visible = false, ZIndex = 3, Parent = box})
		utility.corner(valueIcon, 5)
		utility.new("Frame", {Name = "Divider", AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -30, 0.5, 0),
			Size = environment.UDim2.new(0, 1, 1, -12), BorderSizePixel = 0, BackgroundColor3 = environment.Color3.new(1, 1, 1), BackgroundTransparency = 0.9, ZIndex = 3, Parent = box})
		local chevron = zec.icon({Parent = box, Icon = "chevron-down", Size = 14, Pos = environment.UDim2.new(1, -15, 0.5, 0),
			Anchor = environment.Vector2.new(0.5, 0.5), Color = "Muted", Z = 3})
		local dropdown = {Row = row.Frame, Type = "Dropdown"}
		local function display()
			local image
			if multi then
				local labels = {}
				for _, item in ipairs(items) do if selected[item.value] then table.insert(labels, item.label) end end
				local joined = table.concat(labels, ", ")
				label.Text = #labels == 0 and (options.Placeholder or zec.tr("None")) or ((#labels == 1 or #joined <= 13) and joined or #labels .. " " .. zec.tr("selected"))
			else
				local text
				for _, item in ipairs(items) do
					if item.value == value then text, image = item.label, item.image; break end
				end
				label.Text = text or (value ~= nil and tostring(value)) or (options.Placeholder or zec.tr("Select"))
			end
			if image then
				valueIcon.Image, valueIcon.Visible = image, true
				label.Position = environment.UDim2.fromOffset(34, 0)
				label.Size = environment.UDim2.new(1, -68, 1, 0)
				return
			end
			if valueIcon.Visible then
				valueIcon.Visible = false
				label.Position = environment.UDim2.fromOffset(12, 0)
				label.Size = environment.UDim2.new(1, -46, 1, 0)
			end
		end
		display()
		row.SearchExtra = function() return label.Text end
		row.SearchOptions = function()
			local labels = {}
			for _, item in ipairs(items) do table.insert(labels, tostring(item.label)) end
			return table.concat(labels, " ")
		end
		local function getValue()
			if not multi then return value end
			local values = {}
			for _, item in ipairs(items) do if selected[item.value] then table.insert(values, item.value) end end
			return values
		end
		local opened = false
		local function open()
			if opened then window:ClosePopups(); return end
			opened = true
			zec.Sound.play("click")
			local scale = math.max(window.PopScale.Scale, 0.1)
			local minWidth = 96
			for _, item in ipairs(items) do minWidth = math.max(minWidth, utility.textWidth(item.label, zec.Font.Medium(), 13) + 56) end
			local width = math.min(math.max(box.AbsoluteSize.X / scale, minWidth), 280)
			local filterHeight = #items > 8 and 42 or 0
			local height = math.min(#items, 8) * 32 + 8 + filterHeight
			local frame, popup, popupScale = window:PopupShell(width, height)
			local x, y, _, above = window:PopupPlace(box, width, height, "right")
			frame.Position = environment.UDim2.fromOffset(x, y)
			window:PopupReveal(frame, popup, popupScale, above == 1)
			zec.Motion.tween(chevron, "Base", {Rotation = 180})
			zec.paint(stroke, "Color", "Accent", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.25})
			zec.paint(chevron, "ImageColor3", "Accent", "Quick")
			local filter, rows = "", {}
			local list = utility.new("ScrollingFrame", {Name = "List", Position = environment.UDim2.fromOffset(0, filterHeight), Size = environment.UDim2.new(1, 0, 1, -filterHeight),
				BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y, ZIndex = 61, Parent = popup})
			theme.bind(list, "ScrollBarImageColor3", "Faint")
			utility.list(list, 2)
			utility.pad(list, 5, 5, 5, 5)
			local function renderRows()
				for _, old in ipairs(rows) do old:Destroy() end
				rows = {}
				for index, item in ipairs(items) do
					if filter ~= "" and not string.find(string.lower(item.label), filter, 1, true) then continue end
					local isSelected = multi and selected[item.value] or not multi and item.value == value
					local option = utility.new("TextButton", {Name = "Opt", Text = "", AutoButtonColor = false, Size = environment.UDim2.new(1, 0, 0, 30),
						BackgroundTransparency = isSelected and 0.8 or 1, BorderSizePixel = 0, LayoutOrder = index, ZIndex = 62, Parent = list})
					theme.bind(option, "BackgroundColor3", isSelected and "Accent" or "Surface2")
					utility.corner(option, 8)
					local textX = 11
					if item.image then
						local icon = utility.new("ImageLabel", {Name = "Icon", Image = item.image, BackgroundTransparency = 1, AnchorPoint = environment.Vector2.new(0, 0.5),
							Position = environment.UDim2.new(0, 8, 0.5, 0), Size = environment.UDim2.fromOffset(22, 22), ScaleType = environment.Enum.ScaleType.Fit, ZIndex = 62, Parent = option})
						utility.corner(icon, 6)
						textX = 37
					end
					local optionLabel = zec.label({Parent = option, Text = item.label, Font = isSelected and zec.Font.Semi() or zec.Font.Medium(), Size = 13,
						Pos = environment.UDim2.fromOffset(textX, 0), Box = environment.UDim2.new(1, -(textX + 27), 1, 0), Truncate = true, Color = "Text", Z = 62})
					local check = zec.icon({Parent = option, Icon = "check", Size = 14, Pos = environment.UDim2.new(1, -10, 0.5, 0),
						Anchor = environment.Vector2.new(1, 0.5), Color = "Accent", Z = 62})
					if not isSelected then check.ImageTransparency = 1 end
					local hovering = false
					local function style()
						local active = multi and selected[item.value] or not multi and item.value == value
						zec.paint(option, "BackgroundColor3", active and "Accent" or "Surface2", "Quick")
						zec.Motion.tween(option, "Quick", {BackgroundTransparency = hovering and (active and 0.68 or 0.5) or (active and 0.8 or 1)})
					end
					option.MouseEnter:Connect(function() hovering = true; style() end)
					utility.leave(option, function() hovering = false; style() end)
					option.MouseButton1Click:Connect(function()
						zec.Sound.play("tick")
						if multi then
							selected[item.value] = not selected[item.value] or nil
							local active = selected[item.value] == true
							zec.Motion.tween(check, "Quick", {ImageTransparency = active and 0 or 1})
							optionLabel.FontFace = active and zec.Font.Semi() or zec.Font.Medium()
							style()
							display()
							zec.safe(options.Callback, getValue())
							if dropdown.Changed then zec.safe(dropdown.Changed, getValue()) end
							return
						end
						value = item.value
						display()
						window:ClosePopups()
						zec.safe(options.Callback, value)
						if dropdown.Changed then zec.safe(dropdown.Changed, value) end
					end)
					table.insert(rows, option)
				end
			end
			if filterHeight > 0 then
				local search = utility.new("TextBox", {Name = "Filter", Position = environment.UDim2.fromOffset(6, 7), Size = environment.UDim2.new(1, -12, 0, 28),
					BorderSizePixel = 0, Text = "", PlaceholderText = zec.tr("Search") .. "...", FontFace = zec.Font.Medium(), TextSize = 13, ClearTextOnFocus = false,
					TextXAlignment = environment.Enum.TextXAlignment.Left, ZIndex = 62, Parent = popup})
				theme.bind(search, "BackgroundColor3", "Surface")
				theme.bind(search, "TextColor3", "Text")
				theme.bind(search, "PlaceholderColor3", "Faint")
				utility.corner(search, 7)
				utility.pad(search, 0, 8, 0, 8)
				search:GetPropertyChangedSignal("Text"):Connect(function() filter = string.lower(search.Text); renderRows() end)
			end
			renderRows()
			window:OpenPopup({close = function()
				opened = false
				zec.Motion.tween(chevron, "Base", {Rotation = 0})
				zec.paint(stroke, "Color", "Glass", "Quick")
				zec.Motion.tween(stroke, "Quick", {Transparency = 0.84})
				zec.paint(chevron, "ImageColor3", "Muted", "Quick")
				window:PopupConceal(frame, popup)
				environment.task.delay(0.18, function() frame:Destroy() end)
			end})
		end
		box.MouseButton1Click:Connect(open)
		box.MouseEnter:Connect(function()
			if opened then return end
			zec.paint(stroke, "Color", "Accent", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.62})
			zec.paint(chevron, "ImageColor3", "Text", "Quick")
		end)
		utility.leave(box, function()
			if opened then return end
			zec.paint(stroke, "Color", "Glass", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.84})
			zec.paint(chevron, "ImageColor3", "Muted", "Quick")
		end)
		dropdown.Set = function(_, nextValue, silent)
			if multi then
				selected = {}
				for _, item in ipairs(type(nextValue) == "table" and nextValue or {}) do selected[item] = true end
			else
				value = nextValue
			end
			display()
			if not silent then zec.safe(options.Callback, getValue()) end
		end
		dropdown.SetValue = function(_, nextValue) dropdown:Set(nextValue) end
		dropdown.SetSilent = function(_, nextValue) dropdown:Set(nextValue, true) end
		dropdown.Get = function() return getValue() end
		dropdown.SetOptions = function(_, values) items = normalize(values); display() end
		dropdown.Refresh = dropdown.SetOptions
		dropdown.SetText = function(_, text) row.SetText(text) end
		dropdown.SetVisible = function(_, visible) row.SetVisible(visible) end
		dropdown.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		dropdown.RowObj, dropdown.Title = row, row.Title
		return dropdown
	end

	function class.Keybind(section, options)
		options = options or {}
		local window = section.Window
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip, Reserve = 110,
			Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		local result = {Row = row.Frame, Type = "Keybind"}
		local bind = zec.bindChip(window, row.Right, options.Default, function(key)
			result.Key = key
			window:_kbDirty()
			zec.safe(options.Callback, key)
			zec.safe(options.ChangedCallback, key)
		end, 10)
		result.Key = options.Default
		local input = zec.Services.UserInputService
		zec.U.connect(input.InputBegan, function(event, processed)
			if window.Listening or not options.Pressed or not result.Key or input:GetFocusedTextBox() then return end
			if zec.bindHit(window, event, result.Key, processed) then zec.safe(options.Pressed, result.Key) end
		end, window.Conns)
		result.Set = function(_, key)
			result.Key = key
			bind.Set(key, true)
			window:_kbDirty()
		end
		if not options.NoList then
			window:RegisterKeybind({kind = "key", name = function() return row.Title.Text end, key = function() return result.Key end,
				active = function()
					if type(options.Active) == "function" then return options.Active() and true or false end
					return zec.keyHeld(result.Key)
				end,
				set = function(key) bind.Set(key) end, alive = function() return row.Frame.Parent ~= nil end})
		end
		result.SetValue = result.Set
		result.Get = function() return result.Key end
		result.SetText = function(_, text) row.SetText(text) end
		result.SetVisible = function(_, visible) row.SetVisible(visible) end
		result.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		row.SearchExtra = function() return zec.keyName(result.Key) end
		result.RowObj, result.Title = row, row.Title
		return result
	end

	function class.Toggle(section, options)
		options = options or {}
		local window, utility, theme = section.Window, zec.U, zec.Theme
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip,
			Reserve = (options.Keybind ~= nil or options.Bind) and 128 or 70, Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		local value = options.Default and true or false
		local hit = row.hit()
		local width, height, knobSize = 48, 24, 18
		if section.Nested then width, height, knobSize = 38, 20, 14 end
		local switch = utility.new("Frame", {Name = "Switch", Size = environment.UDim2.fromOffset(width, height), BackgroundTransparency = 1,
			BorderSizePixel = 0, LayoutOrder = 10, ZIndex = 2, Parent = row.Right})
		utility.corner(switch, environment.UDim.new(1, 0))
		local stroke = utility.stroke(switch, environment.Color3.new(1, 1, 1), 1, 0.86)
		theme.bind(stroke, "Color", "Glass")
		local glow = zec.Tex.image(switch, "glow", {Name = "Glow", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(width + 36, height + 32), ImageTransparency = 1, ZIndex = 1})
		if glow then theme.bind(glow, "ImageColor3", "Accent") end
		local fill = zec.Tex.image(switch, "pillfill", {Name = "Fill", Size = environment.UDim2.fromScale(1, 1), ZIndex = 2})
		zec.Tex.image(switch, "trackshade", {Name = "Shade", Size = environment.UDim2.fromScale(1, 1), ZIndex = 3})
		if not fill then switch.BackgroundTransparency = 0 end
		local knob = utility.new("Frame", {Name = "Knob", AnchorPoint = environment.Vector2.new(0, 0.5), Position = environment.UDim2.new(0, 3, 0.5, 0),
			Size = environment.UDim2.fromOffset(knobSize, knobSize), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4, Parent = switch})
		local face = zec.Tex.image(knob, "knob", {Name = "Face", Size = environment.UDim2.fromScale(1, 1), ZIndex = 4})
		if face then
			utility.shadow(face, 0.45, 5, 1.5, 0)
		else
			knob.BackgroundTransparency = 0
			utility.corner(knob, environment.UDim.new(1, 0))
		end
		local pressed = false
		local function render(immediate)
			local currentWidth = pressed and knobSize + 6 or knobSize
			local position = value and width - currentWidth - 3 or 3
			local info = immediate and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.3, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
			local colorInfo = immediate and environment.TweenInfo.new(0) or "Quick"
			zec.Motion.tween(knob, info, {Position = environment.UDim2.new(0, position, 0.5, 0), Size = environment.UDim2.fromOffset(currentWidth, knobSize)})
			zec.paint(fill or switch, fill and "ImageColor3" or "BackgroundColor3", value and "Accent" or "Elevated", colorInfo)
			local knobColor = value and "OnAccent" or function(tokens) return tokens.Muted:Lerp(tokens.Text, 0.5) end
			zec.paint(face or knob, face and "ImageColor3" or "BackgroundColor3", knobColor, colorInfo)
			if glow then zec.Motion.tween(glow, colorInfo, {ImageTransparency = value and 0.6 or 1}) end
			zec.paint(stroke, "Color", value and "Accent" or "Glass", colorInfo)
			zec.Motion.tween(stroke, colorInfo, {Transparency = value and 0.55 or 0.86})
		end
		render(true)
		local toggle = {Row = row.Frame, Type = "Toggle"}
		local function setValue(nextValue, notify)
			nextValue = nextValue and true or false
			local changed = nextValue ~= value
			value = nextValue
			render(false)
			if changed then window:_kbDirty() end
			if changed and toggle.Changed then zec.safe(toggle.Changed, value) end
			if notify ~= false then zec.safe(options.Callback, value) end
		end
		local function flip()
			if options.Locked then return end
			zec.Sound.play(value and "off" or "on")
			setValue(not value)
		end
		hit.MouseButton1Down:Connect(function() pressed = true; render(false) end)
		hit.MouseButton1Up:Connect(function() pressed = false end)
		utility.leave(hit, function() if pressed then pressed = false; render(false) end end)
		hit.MouseButton1Click:Connect(function()
			if options.Locked then return end
			pressed = false
			flip()
		end)
		if options.Keybind ~= nil or options.Bind then
			local key = environment.typeof(options.Keybind) == "EnumItem" and options.Keybind or nil
			toggle.Bind = zec.bindChip(window, row.Right, key, function(nextKey)
				zec.safe(options.OnBind, nextKey)
				window:_kbDirty()
			end, 5)
			window:RegisterKeybind({kind = "toggle", name = function() return row.Title.Text end, key = function() return toggle.Bind.Key end,
				active = function() return value end, set = function(nextKey) toggle.Bind.Set(nextKey) end, toggle = flip, alive = function() return row.Frame.Parent ~= nil end})
			if options.KeyToggle then
				utility.connect(zec.Services.UserInputService.InputBegan, function(event, processed)
					if window.Destroyed or window.Listening or options.Locked or zec.Services.UserInputService:GetFocusedTextBox() then return end
					if zec.bindHit(window, event, toggle.Bind.Key, processed) then
						zec.Sound.play(value and "off" or "on")
						setValue(not value)
					end
				end, window.Conns)
			end
		end
		if options.Drawer then section:_toggleDrawer(toggle, row, options, function() return value end) end
		toggle.Set = function(_, nextValue) setValue(nextValue, true) end
		toggle.SetValue = function(_, nextValue) setValue(nextValue, true) end
		toggle.SetSilent = function(_, nextValue) setValue(nextValue, false) end
		toggle.Get = function() return value end
		toggle.SetText = function(_, text) row.SetText(text) end
		toggle.SetDesc = function(_, desc) row.SetDesc(desc) end
		toggle.SetVisible = function(_, visible) row.SetVisible(visible) end
		toggle.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		toggle.SetLocked = function(_, locked) options.Locked = locked end
		toggle.RowObj, toggle.Title, toggle.DescLabel = row, row.Title, row.Desc
		return toggle
	end

	function class._toggleDrawer(section, toggle, row, options, getValue)
		local window, utility, theme = section.Window, zec.U, zec.Theme
		local icon = zec.icon({Parent = row.Right, Icon = "settings", Size = 13, Color = "Faint", Z = 3})
		icon.LayoutOrder = 8
		section.Order += 1
		local indent = row.Indent
		local tile = utility.new("Frame", {Name = "Tile", Position = environment.UDim2.fromOffset(indent + 2, 1),
			Size = environment.UDim2.new(1, -(indent + 4), 0, row.Frame.Size.Y.Offset - 2), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 0, Parent = row.Frame})
		theme.bind(tile, "BackgroundColor3", "Elevated")
		utility.corner(tile, 10)
		local frame = utility.new("Frame", {Name = "Drawer", Size = environment.UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
			ClipsDescendants = true, LayoutOrder = section.Order, Parent = options.Parent or section.Content})
		local panel = utility.new("Frame", {Name = "Panel", Position = environment.UDim2.fromOffset(indent, 0), Size = environment.UDim2.new(1, -indent, 0, 0),
			AutomaticSize = environment.Enum.AutomaticSize.Y, BorderSizePixel = 0, BackgroundTransparency = 1, Parent = frame})
		local content = utility.new("Frame", {Name = "Content", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, Parent = panel})
		utility.list(content, 0)
		local rule = utility.new("Frame", {Name = "Rule", Position = environment.UDim2.new(0, 12, 0, 0), Size = environment.UDim2.new(1, -24, 0, 1),
			BorderSizePixel = 0, BackgroundTransparency = 0.92, ZIndex = 2, Parent = panel})
		theme.bind(rule, "BackgroundColor3", "Glass")
		utility.pad(content, 3, 2, 4, 2)
		local drawer = setmetatable({Tab = section.Tab, Window = window, Page = section.Page, Side = section.Side, Rows = section.Rows, Order = 0,
			Content = content, Card = section.Card, ParentSection = section, Nested = true}, zec.SectionClass)
		drawer.OwnerToggle, drawer.OwnerRow = toggle, row
		drawer._refreshVisibility = function() section:_refreshVisibility() end
		local rows = {}
		drawer._row = function(self, rowOptions)
			local child = zec.SectionClass._row(self, rowOptions)
			table.insert(rows, child)
			return child
		end
		row.SearchExtra = function()
			local values = {}
			for _, child in ipairs(rows) do table.insert(values, child.Entry.text()) end
			return table.concat(values, " ")
		end
		local manual, search = false, false
		local function isOpen() return manual or search end
		local function openHeight() return math.floor(panel.AbsoluteSize.Y / math.max(window.Scale.Scale, 0.1) + 10) end
		local function tileSize(height)
			return environment.UDim2.new(1, -(indent + 4), 0, row.Frame.Size.Y.Offset - 2 + math.max(height - 8, 0))
		end
		local function update(immediate)
			local open = isOpen()
			zec.paint(icon, "ImageColor3", open and "Accent" or "Faint", immediate and environment.TweenInfo.new(0) or "Quick")
			local height, transparency = open and openHeight() or 0, open and 0.42 or 1
			if immediate then
				frame.Size = environment.UDim2.new(1, 0, 0, height)
				tile.Size = tileSize(height)
				tile.BackgroundTransparency = transparency
				return
			end
			local info = environment.TweenInfo.new(0.34, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(frame, info, {Size = environment.UDim2.new(1, 0, 0, height)})
			zec.Motion.tween(tile, info, {Size = tileSize(height), BackgroundTransparency = transparency})
		end
		local function setManual(open, immediate)
			manual = open and true or false
			update(immediate)
		end
		row.OnRefresh = function()
			local query = window.Query or ""
			local hasVisible = query == ""
			if not hasVisible then
				for _, child in ipairs(rows) do
					if child.isVisible() then hasVisible = true; break end
				end
			end
			frame.Visible = row.isVisible() and hasVisible
			tile.Visible = frame.Visible
			local shouldOpen = query ~= "" and hasVisible and row.isVisible()
			if shouldOpen ~= search then
				search = shouldOpen
				update(false)
			end
		end
		local function resize()
			if window.Scaling then
				window:_scalingDefer(resize)
				return
			end
			if isOpen() then
				local height = openHeight()
				frame.Size = environment.UDim2.new(1, 0, 0, height)
				tile.Size = tileSize(height)
			end
		end
		panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		toggle.Drawer, toggle.DrawerFrame = drawer, frame
		toggle.SetDrawer = function(_, open, immediate) setManual(open, immediate) end
		toggle.IsDrawerOpen = function() return manual end
		toggle.Changed = function(value) setManual(value, false) end
		environment.task.defer(function() setManual(getValue(), true) end)
	end

	function class.Slider(section, options)
		options = options or {}
		local minimum, maximum = tonumber(options.Min) or 0, tonumber(options.Max) or 100
		if maximum <= minimum then maximum = minimum + 1 end
		local decimals = tonumber(options.Decimals) or tonumber(options.Rounding) or 0
		local utility, theme, window = zec.U, zec.Theme, section.Window
		local row = section:_row({Text = options.Text, Tooltip = options.Tooltip, Height = 56, Reserve = 90,
			Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		row.Title.Position = environment.UDim2.fromOffset(10 + row.Indent, 7)
		row.Title.Size = environment.UDim2.new(1, -(100 + row.Indent), 0, 20)
		local display = zec.label({Parent = row.Frame, Text = "", Font = zec.Font.Semi(), Size = 13, Anchor = environment.Vector2.new(1, 0),
			Pos = environment.UDim2.new(1, -12, 0, 7), Box = environment.UDim2.fromOffset(90, 20), AlignX = environment.Enum.TextXAlignment.Right, Color = "Muted"})
		row.Right.Visible = false
		row.OnWidth = function(width)
			local displayWidth = display.TextBounds.X / math.max(window.Scale.Scale, 0.1)
			row.Title.Size = environment.UDim2.new(0, math.max(width - (10 + row.Indent) - displayWidth - 28, 40), 0, 20)
		end
		display:GetPropertyChangedSignal("TextBounds"):Connect(function() if row.fitTitle then row.fitTitle() end end)
		local track = utility.new("TextButton", {Name = "Track", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = environment.UDim2.new(0, 12 + row.Indent, 0, 30), Size = environment.UDim2.new(1, -(24 + row.Indent), 0, 20), ZIndex = 2, Parent = row.Frame})
		local bar = utility.new("Frame", {Name = "Bar", AnchorPoint = environment.Vector2.new(0, 0.5), Position = environment.UDim2.fromScale(0, 0.5),
			Size = environment.UDim2.new(1, 0, 0, 8), BorderSizePixel = 0, ZIndex = 2, Parent = track})
		theme.bind(bar, "BackgroundColor3", "Elevated")
		utility.corner(bar, environment.UDim.new(1, 0))
		local shade = utility.new("Frame", {Name = "Shade", Size = environment.UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = environment.Color3.new(0, 0, 0), ZIndex = 2, Parent = bar})
		utility.corner(shade, environment.UDim.new(1, 0))
		local point = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 0.35), point(0.6, 0.9), point(1, 1)}), Rotation = 90, Parent = shade})
		local white = environment.Color3.new(1, 1, 1)
		theme.bind(utility.stroke(bar, white, 1, 0.9), "Color", "Glass")
		local fill = utility.new("Frame", {Name = "Fill", Size = environment.UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 3, Parent = bar})
		theme.bind(fill, "BackgroundColor3", "Accent")
		utility.corner(fill, environment.UDim.new(1, 0))
		utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.fromRGB(200, 200, 200), white), Parent = fill})
		local shadow = utility.shadow(fill, 0.55, 8, 0, 0)
		if shadow then theme.bind(shadow, "Color", "Accent") end
		local knob = utility.new("Frame", {Name = "Knob", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0, 0.5),
			Size = environment.UDim2.fromOffset(16, 16), BorderSizePixel = 0, ZIndex = 4, Parent = bar})
		theme.bind(knob, "BackgroundColor3", "OnAccent")
		utility.corner(knob, environment.UDim.new(1, 0))
		if zec.Tex.image(knob, "knob", {Name = "Face", Size = environment.UDim2.fromScale(1, 1), ZIndex = 4}) then knob.BackgroundTransparency = 1 end
		theme.bind(utility.stroke(knob, white, 2, 0.1), "Color", "Accent")
		utility.shadow(knob, 0.35, 6, 1, 0)
		local knobScale = utility.new("UIScale", {Parent = knob})
		local value = utility.clamp(tonumber(options.Default) or minimum, minimum, maximum)
		local slider = {Row = row.Frame, Type = "Slider"}
		local function format(number)
			if options.Display then
				local ok, result = environment.pcall(options.Display, number)
				if ok and type(result) == "string" then return result end
			end
			return utility.fmt(number, decimals) .. (options.Suffix or "")
		end
		local function render(immediate)
			local ratio = (value - minimum) / (maximum - minimum)
			local info = immediate and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.09, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(fill, info, {Size = environment.UDim2.fromScale(ratio, 1)})
			zec.Motion.tween(knob, info, {Position = environment.UDim2.fromScale(ratio, 0.5)})
			display.Text = format(value)
		end
		render(true)
		local function setValue(nextValue, notify)
			nextValue = utility.round(utility.clamp(tonumber(nextValue) or minimum, minimum, maximum), decimals)
			if options.Step then nextValue = utility.round(math.floor((nextValue - minimum) / options.Step + 0.5) * options.Step + minimum, decimals) end
			if nextValue == value and notify ~= "force" then return end
			local previous = value
			value = nextValue
			render(false)
			if notify ~= false then zec.safe(options.Callback, value) end
			if previous ~= value and slider.Changed then zec.safe(slider.Changed, value) end
		end
		local dragging, dragInput, pending, origin = false, nil, nil, nil
		local lastTick = 0
		local function tick(previous)
			if value ~= previous and environment.os.clock() - lastTick > 0.04 then
				lastTick = environment.os.clock()
				zec.Sound.play("tick", 0.5)
			end
		end
		local function updateAt(position)
			local ratio = utility.clamp((position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			local previous = value
			setValue(minimum + (maximum - minimum) * ratio, true)
			tick(previous)
		end
		local function updateRelative(position)
			local ratio = utility.clamp((origin.value - minimum) / (maximum - minimum) + (position.X - origin.x) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			local previous = value
			setValue(minimum + (maximum - minimum) * ratio, true)
			tick(previous)
		end
		track.InputBegan:Connect(function(event)
			if not utility.isClick(event) or options.Locked then return end
			if event.UserInputType == environment.Enum.UserInputType.Touch then
				pending = {input = event, x = event.Position.X, y = event.Position.Y}
				return
			end
			dragging, dragInput, origin = true, event, nil
			zec.Motion.tween(knobScale, "Quick", {Scale = 1.3})
			zec.paint(display, "TextColor3", "Text", "Quick")
			updateAt(event.Position)
		end)
		local input = zec.Services.UserInputService
		utility.connect(input.InputChanged, function(event)
			if pending and event == pending.input then
				local dx, dy = event.Position.X - pending.x, event.Position.Y - pending.y
				if math.abs(dy) > 10 and math.abs(dy) > math.abs(dx) then
					pending = nil
					return
				end
				if math.abs(dx) > 8 then
					pending, dragging, dragInput = nil, true, event
					origin = {x = event.Position.X, value = value}
					zec.Motion.tween(knobScale, "Quick", {Scale = 1.3})
					zec.paint(display, "TextColor3", "Text", "Quick")
				end
				return
			end
			if dragging and utility.sameMove(event, dragInput) then
				if origin then updateRelative(event.Position) else updateAt(event.Position) end
			end
		end, window.Conns)
		utility.connect(input.InputEnded, function(event)
			if pending and event == pending.input then pending = nil end
			if not dragging or not utility.sameEnd(event, dragInput) then return end
			dragging, origin = false, nil
			zec.Motion.tween(knobScale, "PopSmall", {Scale = 1})
			zec.paint(display, "TextColor3", "Muted", "Quick")
			zec.safe(options.Released, value)
		end, window.Conns)
		row.Frame.MouseEnter:Connect(function() if not dragging then zec.Motion.tween(knobScale, "Quick", {Scale = 1.15}) end end)
		utility.leave(row.Frame, function() if not dragging then zec.Motion.tween(knobScale, "Quick", {Scale = 1}) end end)
		slider.Set = function(_, nextValue) setValue(nextValue, true) end
		slider.SetValue = function(_, nextValue) setValue(nextValue, true) end
		slider.SetSilent = function(_, nextValue) setValue(nextValue, false) end
		slider.Get = function() return value end
		slider.SetMax = function(_, nextValue) maximum = tonumber(nextValue) or maximum; setValue(value, false); render(true) end
		slider.SetMin = function(_, nextValue) minimum = tonumber(nextValue) or minimum; setValue(value, false); render(true) end
		slider.Refresh = function() render(true) end
		slider.SetText = function(_, text) row.SetText(text) end
		slider.SetVisible = function(_, visible) row.SetVisible(visible) end
		slider.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		slider.RowObj, slider.Title = row, row.Title
		return slider
	end

	function class.Input(section, options)
		options = options or {}
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip, Reserve = 200,
			Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		local field, stroke = zec.field(row.Right, {Name = "Input", Size = environment.UDim2.fromOffset(options.Width or 150, 30)})
		if not options.Width then
			row.OnWidth = function(width)
				local target = math.floor(zec.U.clamp(width * 0.5, 118, 200))
				if field.Size.X.Offset ~= target then field.Size = environment.UDim2.fromOffset(target, 30) end
			end
		end
		local box = zec.U.new("TextBox", {Name = "Box", BackgroundTransparency = 1, Position = environment.UDim2.fromOffset(10, 0),
			Size = environment.UDim2.new(1, -20, 1, 0), Text = tostring(options.Default or ""), PlaceholderText = options.Placeholder or "",
			FontFace = zec.Font.Medium(), TextSize = 13, ClearTextOnFocus = options.ClearOnFocus == true,
			TextXAlignment = environment.Enum.TextXAlignment.Left, TextTruncate = environment.Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = field})
		zec.Theme.bind(box, "TextColor3", "Text")
		zec.Theme.bind(box, "PlaceholderColor3", "Faint")
		local input = {Row = row.Frame, Type = "Input", Box = box}
		local previous = box.Text
		box.Focused:Connect(function()
			zec.paint(stroke, "Color", "Accent", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.25})
		end)
		box.FocusLost:Connect(function(enter)
			zec.paint(stroke, "Color", "Glass", "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = 0.84})
			if options.Numeric and box.Text ~= "" and not tonumber(box.Text) then box.Text = previous end
			if box.Text ~= previous or enter then
				previous = box.Text
				local value = options.Numeric and tonumber(box.Text) or box.Text
				zec.safe(options.Callback, value)
				zec.safe(options.Finished, value, enter)
			end
		end)
		if options.Live then
			box:GetPropertyChangedSignal("Text"):Connect(function()
				if options.Numeric and box.Text ~= "" and not tonumber(box.Text) and box.Text ~= "-" and box.Text ~= "." then return end
				zec.safe(options.Callback, options.Numeric and tonumber(box.Text) or box.Text)
			end)
		end
		input.Set = function(_, value) box.Text = tostring(value or ""); previous = box.Text end
		input.SetValue = input.Set
		input.Get = function() return options.Numeric and tonumber(box.Text) or box.Text end
		input.SetText = function(_, value) row.SetText(value) end
		input.SetVisible = function(_, value) row.SetVisible(value) end
		input.SetParentHidden = function(_, value) row.SetParentHidden(value) end
		input.RowObj, input.Title = row, row.Title
		return input
	end

	function class.ProgressBar(section, options)
		options = options or {}
		local minimum, maximum = tonumber(options.Min) or 0, tonumber(options.Max) or 100
		if maximum <= minimum then maximum = minimum + 1 end
		local decimals = tonumber(options.Decimals) or tonumber(options.Rounding) or 0
		local utility, theme, window = zec.U, zec.Theme, section.Window
		local rowHeight = options.Desc and 68 or 56
		local barY = options.Desc and 48 or 36
		local row = section:_row({Text = options.Text, Desc = options.Desc, Tooltip = options.Tooltip, Height = rowHeight, Reserve = 90,
			Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		row.Title.Position = environment.UDim2.fromOffset(10 + row.Indent, 7)
		row.Title.Size = environment.UDim2.new(1, -(100 + row.Indent), 0, 20)
		local display = zec.label({Parent = row.Frame, Text = "", Font = zec.Font.Semi(), Size = 13, Anchor = environment.Vector2.new(1, 0),
			Pos = environment.UDim2.new(1, -12, 0, 7), Box = environment.UDim2.fromOffset(90, 20), AlignX = environment.Enum.TextXAlignment.Right, Color = "Muted"})
		row.Right.Visible = false
		row.OnWidth = function(width)
			local displayWidth = display.TextBounds.X / math.max(window.Scale.Scale, 0.1)
			row.Title.Size = environment.UDim2.new(0, math.max(width - (10 + row.Indent) - displayWidth - 28, 40), 0, 20)
		end
		display:GetPropertyChangedSignal("TextBounds"):Connect(function() if row.fitTitle then row.fitTitle() end end)
		local bar = utility.new("Frame", {Name = "Bar", Position = environment.UDim2.new(0, 12 + row.Indent, 0, barY),
			Size = environment.UDim2.new(1, -(24 + row.Indent), 0, 10), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2, Parent = row.Frame})
		theme.bind(bar, "BackgroundColor3", "Elevated")
		utility.corner(bar, environment.UDim.new(1, 0))
		local fill = utility.new("Frame", {Name = "Fill", Size = environment.UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 3, Parent = bar})
		theme.bind(fill, "BackgroundColor3", "Accent")
		utility.corner(fill, environment.UDim.new(1, 0))
		utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.fromRGB(200, 200, 200), environment.Color3.new(1, 1, 1)), Parent = fill})
		local value = utility.clamp(tonumber(options.Default) or tonumber(options.Value) or minimum, minimum, maximum)
		local progress = {Row = row.Frame, Type = "ProgressBar", Bar = bar, Fill = fill, Display = display}
		local function format(number)
			if options.Display then
				local ok, result = environment.pcall(options.Display, number)
				if ok and type(result) == "string" then return result end
			end
			return utility.fmt(number, decimals) .. (options.Suffix or "")
		end
		local function render(immediate)
			local ratio = (value - minimum) / (maximum - minimum)
			local info = immediate and environment.TweenInfo.new(0) or environment.TweenInfo.new(0.12, environment.Enum.EasingStyle.Quad, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(fill, info, {Size = environment.UDim2.fromScale(ratio, 1)})
			display.Text = format(value)
		end
		render(true)
		local function setValue(nextValue, notify)
			nextValue = utility.round(utility.clamp(tonumber(nextValue) or minimum, minimum, maximum), decimals)
			if nextValue == value and notify ~= "force" then return end
			local previous = value
			value = nextValue
			render(false)
			if notify ~= false then zec.safe(options.Callback, value) end
			if previous ~= value and progress.Changed then zec.safe(progress.Changed, value) end
		end
		progress.Set = function(_, nextValue) setValue(nextValue, true) end
		progress.SetValue = progress.Set
		progress.SetSilent = function(_, nextValue) setValue(nextValue, false) end
		progress.SetRatio = function(_, ratio) setValue(minimum + (maximum - minimum) * utility.clamp(tonumber(ratio) or 0, 0, 1), true) end
		progress.SetRatioSilent = function(_, ratio) setValue(minimum + (maximum - minimum) * utility.clamp(tonumber(ratio) or 0, 0, 1), false) end
		progress.Get = function() return value end
		progress.GetRatio = function() return (value - minimum) / (maximum - minimum) end
		progress.SetText = function(_, text) row.SetText(text) end
		progress.SetDesc = function(_, text) row.SetDesc(text) end
		progress.SetVisible = function(_, visible) row.SetVisible(visible) end
		progress.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		progress.RowObj, progress.Title, progress.DescLabel = row, row.Title, row.Desc
		return progress
	end
	function class.Button(section, options)
		options = options or {}
		local window, utility, theme = section.Window, zec.U, zec.Theme
		local row = section:_row({Text = "", Tooltip = options.Tooltip, Height = 44, Reserve = 0, Indent = options.Indent, Order = options.Order, Parent = options.Parent})
		row.Title.Visible, row.Right.Visible, row.Hover.Visible = false, false, false
		local primary = options.Style == "Primary"
		local button = utility.new("TextButton", {Name = "Button", Text = "", AutoButtonColor = false, Position = environment.UDim2.fromOffset(8 + row.Indent, 5),
			Size = environment.UDim2.new(1, -(16 + row.Indent), 0, 34), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2, Parent = row.Frame})
		theme.bind(button, "BackgroundColor3", primary and "Accent" or "Surface2")
		utility.corner(button, 9)
		local white = environment.Color3.new(1, 1, 1)
		local stroke = utility.stroke(button, white, 1, 0.9)
		theme.bind(stroke, "Color", "Glass")
		local shadow = utility.shadow(button, 0.7, 10, 3, 0)
		local scale = utility.new("UIScale", {Parent = button})
		utility.new("UIGradient", {Color = environment.ColorSequence.new(white, environment.Color3.fromRGB(205, 207, 214)), Rotation = 90, Parent = button})
		local bevel = utility.new("Frame", {Name = "Bevel", Size = environment.UDim2.new(1, -16, 0, 1), Position = environment.UDim2.fromOffset(8, 1),
			BorderSizePixel = 0, BackgroundColor3 = white, BackgroundTransparency = primary and 0.55 or 0.8, ZIndex = 3, Parent = button})
		local point = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 1), point(0.5, 0), point(1, 1)}), Parent = bevel})
		local spotIdle, spotHover = 1, primary and 0.76 or 0.66
		local clip = utility.new("CanvasGroup", {Name = "SpotClip", Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = button})
		utility.corner(clip, 9)
		local spot = zec.Tex.image(clip, "glow", {Name = "Spot", AnchorPoint = environment.Vector2.new(0.5, 0.5), Position = environment.UDim2.fromScale(0.5, 0.5),
			Size = environment.UDim2.fromOffset(190, 120), ImageTransparency = spotIdle, ZIndex = 2})
		if spot then theme.bind(spot, "ImageColor3", primary and "OnAccent" or "Accent") end
		local gradient = utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 0.85), point(0.5, 0), point(1, 0.85)}), Enabled = false, Parent = stroke})
		local easing, direction = environment.Enum.EasingStyle, environment.Enum.EasingDirection
		local enter = environment.TweenInfo.new(0.24, easing.Sine, direction.Out)
		local leave = environment.TweenInfo.new(0.32, easing.Sine, direction.Out)
		local move = environment.TweenInfo.new(0.14, easing.Quad, direction.Out)
		local press = environment.TweenInfo.new(0.1, easing.Quad, direction.Out)
		local release = environment.TweenInfo.new(0.32, easing.Quint, direction.Out)
		local hovering = false
		local function moveSpot(immediate)
			if button.AbsoluteSize.X < 1 then return end
			local x = utility.clamp((utility.mouse().X - button.AbsolutePosition.X) / button.AbsoluteSize.X, 0, 1)
			if spot and immediate then spot.Position = environment.UDim2.fromScale(x, 0.5) end
			if spot and not immediate then zec.Motion.tween(spot, move, {Position = environment.UDim2.fromScale(x, 0.5)}) end
			if immediate then
				gradient.Offset = environment.Vector2.new(x - 0.5, 0)
				return
			end
			zec.Motion.tween(gradient, move, {Offset = environment.Vector2.new(x - 0.5, 0)})
		end
		local content = utility.new("Frame", {Name = "Content", Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = button})
		local label = zec.label({Parent = content, Text = options.Text or "Button", Font = zec.Font.Semi(), Size = 14,
			Box = environment.UDim2.fromScale(1, 1), AlignX = environment.Enum.TextXAlignment.Center, Color = primary and "OnAccent" or "Text", Z = 3})
		if options.Icon then
			label.Size = environment.UDim2.new(1, -24, 1, 0)
			label.Position = environment.UDim2.fromOffset(24, 0)
			zec.icon({Parent = content, Icon = options.Icon, Size = 15, Pos = environment.UDim2.new(0.5, -math.floor(utility.textWidth(options.Text or "", zec.Font.Semi(), 14) / 2) - 2, 0.5, 0),
				Anchor = environment.Vector2.new(1, 0.5), Color = primary and "OnAccent" or "Accent", Z = 3})
		end
		local confirming, token = false, 0
		local result = {Row = row.Frame, Type = "Button", Base = button}
		local function resetConfirmation()
			confirming = false
			label.Text = options.Text or "Button"
			gradient.Enabled = hovering
			local role = hovering and (primary and "OnAccent" or "Accent") or "Glass"
			zec.paint(stroke, "Color", role, "Quick")
			zec.Motion.tween(stroke, "Quick", {Transparency = hovering and (primary and 0.55 or 0.4) or 0.9})
		end
		button.MouseEnter:Connect(function()
			if options.Locked then return end
			hovering = true
			moveSpot(true)
			if spot then zec.Motion.tween(spot, enter, {ImageTransparency = spotHover}) end
			if not primary then zec.paint(button, "BackgroundColor3", "Elevated", enter) end
			if shadow then zec.Motion.tween(shadow, enter, {Transparency = 0.55}) end
			if not confirming then
				gradient.Enabled = true
				zec.paint(stroke, "Color", primary and "OnAccent" or "Accent", enter)
				zec.Motion.tween(stroke, enter, {Transparency = primary and 0.55 or 0.4})
			end
			zec.Sound.play("hover", 0.6)
			if options.Tooltip then window:ShowTip(options.Tooltip) end
		end)
		button.MouseMoved:Connect(function() if hovering then moveSpot(false) end end)
		utility.leave(button, function()
			hovering = false
			if spot then zec.Motion.tween(spot, leave, {ImageTransparency = spotIdle}) end
			if not primary then zec.paint(button, "BackgroundColor3", "Surface2", leave) end
			if shadow then zec.Motion.tween(shadow, leave, {Transparency = 0.75}) end
			if not confirming then
				zec.paint(stroke, "Color", "Glass", leave)
				zec.Motion.tween(stroke, leave, {Transparency = 0.9})
				environment.task.delay(0.32, function() if not hovering and not confirming then gradient.Enabled = false end end)
			end
			zec.Motion.tween(scale, release, {Scale = 1})
			window:HideTip()
		end)
		button.MouseButton1Down:Connect(function()
			if options.Locked then return end
			zec.Motion.tween(scale, press, {Scale = 0.975})
			if spot then zec.Motion.tween(spot, press, {ImageTransparency = spotHover - 0.14}) end
		end)
		button.MouseButton1Up:Connect(function()
			zec.Motion.tween(scale, release, {Scale = 1})
			if spot then zec.Motion.tween(spot, release, {ImageTransparency = hovering and spotHover or spotIdle}) end
		end)
		button.MouseButton1Click:Connect(function()
			if options.Locked then return end
			zec.Sound.play("click")
			if options.Confirm and type(window.ConfirmPopup) == "function" then
				window:ConfirmPopup(button, options.Confirm, function() zec.safe(options.Callback) end)
				return
			end
			if options.DoubleClick and not confirming then
				confirming = true
				token += 1
				local current = token
				label.Text = options.ConfirmText or "Click again to confirm"
				gradient.Enabled = false
				zec.paint(stroke, "Color", "Danger", "Quick")
				zec.Motion.tween(stroke, "Quick", {Transparency = 0.3})
				environment.task.delay(2.5, function() if confirming and token == current then resetConfirmation() end end)
				return
			end
			if confirming then resetConfirmation() end
			zec.safe(options.Callback)
		end)
		result.SetText = function(_, text)
			options.Text = tostring(text)
			if not confirming then label.Text = options.Text end
		end
		result.SetVisible = function(_, visible) row.SetVisible(visible) end
		result.SetParentHidden = function(_, hidden) row.SetParentHidden(hidden) end
		result.SetLocked = function(_, locked) options.Locked = locked; label.TextTransparency = locked and 0.5 or 0 end
		row.SearchExtra = function() return options.Text or "" end
		result.RowObj, result.Label = row, label
		return result
	end

	function class.Label(section, options)
		if type(options) == "string" then options = {Text = options} end
		options = options or {}
		section.Order += 1
		local frame = zec.U.new("Frame", {Name = "Label", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, LayoutOrder = options.Order or section.Order, Parent = options.Parent or section.Content})
		zec.U.pad(frame, 6, 10, 6, 10 + (options.Indent or 0) * 14)
		local label = zec.label({Parent = frame, Text = options.Text or "", Font = zec.Font.Regular(), Size = options.Size or 13,
			Box = environment.UDim2.new(1, 0, 0, 0), Auto = environment.Enum.AutomaticSize.Y, Wrap = true, Rich = true, Color = options.Color or "Muted"})
		local row = {Frame = frame, Title = label, selfHidden = false, parentHidden = false, searchHidden = false}
		local entry = {text = function() return string.lower(label.Text) end, refresh = function() frame.Visible = not (row.selfHidden or row.parentHidden or row.searchHidden) end}
		table.insert(section.Tab.Rows, entry)
		table.insert(section.Rows, row)
		row.Entry = entry
		return {Row = frame, Type = "Label", Label = label, Title = label,
			SetText = function(_, text) label.Text = tostring(text) end,
			SetVisible = function(_, visible) row.selfHidden = not visible; entry.refresh() end,
			SetParentHidden = function(_, hidden) row.parentHidden = hidden and true or false; entry.refresh() end}
	end

	function class.Paragraph(section, options)
		options = options or {}
		section.Order += 1
		local frame = zec.U.new("Frame", {Name = "Paragraph", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, LayoutOrder = options.Order or section.Order, Parent = options.Parent or section.Content})
		zec.U.pad(frame, 8, 10, 8, 10)
		zec.U.list(frame, 3)
		local title = zec.label({Parent = frame, Text = options.Title or "", Font = zec.Font.Semi(), Size = 14, Box = environment.UDim2.new(1, 0, 0, 18)})
		local text = zec.label({Parent = frame, Text = options.Text or "", Font = zec.Font.Regular(), Size = 13, Box = environment.UDim2.new(1, 0, 0, 0),
			Auto = environment.Enum.AutomaticSize.Y, Wrap = true, Rich = true, Color = "Muted"})
		text.LayoutOrder = 1
		return {Row = frame, Type = "Paragraph", SetTitle = function(_, value) title.Text = tostring(value) end,
			SetText = function(_, value) text.Text = tostring(value) end, SetVisible = function(_, visible) frame.Visible = visible end}
	end

	function class.Divider(section, title)
		section.Order += 1
		local frame = zec.U.new("Frame", {Name = "Divider", Size = environment.UDim2.new(1, 0, 0, title and 30 or 13),
			BackgroundTransparency = 1, LayoutOrder = section.Order, Parent = section.Content})
		local line = zec.U.new("Frame", {AnchorPoint = environment.Vector2.new(0, 1), Position = environment.UDim2.new(0, 10, 1, -6),
			Size = environment.UDim2.new(1, -20, 0, 1), BorderSizePixel = 0, Parent = frame})
		zec.Theme.bind(line, "BackgroundColor3", "Line")
		local label
		if title then
			label = zec.label({Parent = frame, Text = string.upper(title), Font = zec.Font.Bold(), Size = 11, Pos = environment.UDim2.fromOffset(10, 4),
				Box = environment.UDim2.new(1, -20, 0, 14), Color = "Faint"})
		end
		return {Row = frame, Type = "Divider", Label = label, SetText = function(_, value) if label then label.Text = string.upper(tostring(value)) end end,
			SetVisible = function(_, visible) frame.Visible = visible end}
	end

	function class.Container(section, options)
		options = options or {}
		section.Order += 1
		local frame = zec.U.new("Frame", {Name = "Container", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, LayoutOrder = options.Order or section.Order, Parent = options.Parent or section.Content})
		zec.U.pad(frame, options.Pad or 4, 8, options.Pad or 4, 8)
		zec.U.list(frame, options.Gap or 6)
		return frame
	end

	function class._row(section, options)
		section.Order += 1
		section.Tab.Loads[section.Page.Key] = (section.Tab.Loads[section.Page.Key] or 0) + 1
		if not section.ParentSection then section.Page.Load[section.Side] += 1 end
		local window, utility = section.Window, zec.U
		local desc, nested = options.Desc, section.Nested == true
		local height = options.Height or (desc and (nested and 46 or 50) or (nested and 33 or 38))
		local indent = (options.Indent or 0) * 14
		local frame = utility.new("Frame", {Name = options.Name or "Row", Size = environment.UDim2.new(1, 0, 0, height),
			BackgroundTransparency = 1, LayoutOrder = options.Order or section.Order, Parent = options.Parent or section.Content})
		local hover = utility.new("Frame", {Name = "Hover", Position = environment.UDim2.fromOffset(indent, 1), Size = environment.UDim2.new(1, -indent, 1, -2),
			BorderSizePixel = 0, BackgroundTransparency = 1, Parent = frame})
		zec.Theme.bind(hover, "BackgroundColor3", "Elevated")
		utility.corner(hover, 9)
		if indent > 0 then
			local guide = utility.new("Frame", {Name = "Guide", Position = environment.UDim2.fromOffset(indent - 6, 8), Size = environment.UDim2.new(0, 2, 1, -16), BorderSizePixel = 0, Parent = frame})
			zec.Theme.bind(guide, "BackgroundColor3", zec.Theme.accentSoft(0.45))
			utility.corner(guide, environment.UDim.new(1, 0))
		end
		local row = {Frame = frame, Hover = hover, Section = section, Opts = options, Indent = indent}
		local titleX = 10 + indent
		local color = nested and function(tokens) return tokens.Text:Lerp(tokens.Muted, 0.22) end or nil
		row.Title = zec.label({Parent = frame, Text = options.Text or "", Font = zec.Font.Medium(), Size = nested and 13 or 14, Color = color,
			Pos = environment.UDim2.fromOffset(titleX, desc and 8 or 0), Box = environment.UDim2.new(1, -(titleX + (options.Reserve or 70)), 0, desc and 18 or height),
			Truncate = true, Rich = options.Rich})
		if desc then
			row.Desc = zec.label({Parent = frame, Text = desc, Font = zec.Font.Regular(), Size = 12, Pos = environment.UDim2.fromOffset(titleX, 27),
				Box = environment.UDim2.new(1, -(titleX + (options.Reserve or 70)), 0, 16), Color = "Muted", Truncate = true})
		end
		row.Right = utility.new("Frame", {Name = "Right", AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -10, 0.5, 0),
			Size = environment.UDim2.fromOffset(0, 28), AutomaticSize = environment.Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 2, Parent = frame})
		utility.list(row.Right, 8, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Right, environment.Enum.VerticalAlignment.Center)
		local wrapHeight = not desc and not options.Height and options.Wrap ~= false and (nested and 46 or 52) or nil
		local textWidth, measuredKey, fitTitle
		local function measureTitle()
			if not wrapHeight then return end
			local title = row.Title
			local key = title.Text .. "|" .. tostring(title.TextSize) .. "|" .. tostring(title.FontFace)
			if key == measuredKey then return end
			measuredKey = key
			environment.task.spawn(function()
				local width = utility.textWidth(title.Text, title.FontFace, title.TextSize)
				if measuredKey == key then
					textWidth = width
					if fitTitle then fitTitle() end
				end
			end)
		end
		fitTitle = function()
			if window.Scaling then
				window:_scalingDefer(fitTitle)
				return
			end
			local scale = math.max(window.Scale.Scale, 0.1)
			if row.OnWidth then row.OnWidth(frame.AbsoluteSize.X / scale) end
			if options.Reserve == 0 or not row.Right.Visible then return end
			local available = frame.AbsoluteSize.X / scale - titleX - row.Right.AbsoluteSize.X / scale - 16
			local titleHeight = row.Title.Size.Y.Offset
			if wrapHeight and textWidth then
				local wrapped = textWidth > math.max(available, 40) + 1
				if wrapped ~= (row.wrapped == true) then
					row.wrapped = wrapped
					row.Title.TextWrapped = wrapped
					frame.Size = environment.UDim2.new(1, 0, 0, wrapped and wrapHeight or height)
				end
				titleHeight = wrapped and wrapHeight or height
			end
			row.Title.Size = environment.UDim2.new(0, math.max(available, 40), row.Title.Size.Y.Scale, titleHeight)
			if row.Desc then row.Desc.Size = environment.UDim2.new(0, math.max(available, 40), 0, 16) end
		end
		row.fitTitle = fitTitle
		row.Right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTitle)
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTitle)
		if wrapHeight then
			row.Title:GetPropertyChangedSignal("Text"):Connect(measureTitle)
			row.Title:GetPropertyChangedSignal("TextSize"):Connect(measureTitle)
			row.Title:GetPropertyChangedSignal("FontFace"):Connect(measureTitle)
			environment.task.defer(measureTitle)
		end
		environment.task.defer(fitTitle)
		row.selfHidden, row.parentHidden, row.searchHidden = false, false, false
		local entry = {sec = section, searchHidden = false, row = row, text = function()
			local text = row.Title and row.Title.Text or ""
			if row.Desc then text ..= " " .. row.Desc.Text end
			if row.SearchExtra then text ..= " " .. row.SearchExtra() end
			return string.lower(text)
		end}
		row.isVisible = function() return not (row.selfHidden or row.parentHidden or entry.searchHidden) end
		entry.refresh = function()
			frame.Visible = row.isVisible()
			if row.OnRefresh then row.OnRefresh() end
		end
		row.Entry = entry
		table.insert(section.Tab.Rows, entry)
		table.insert(section.Rows, row)
		row.setHover = function(active) zec.Motion.tween(hover, "Quick", {BackgroundTransparency = active and 0.55 or 1}) end
		frame.MouseEnter:Connect(function()
			row.setHover(true)
			if options.Tooltip then window:ShowTip(options.Tooltip) end
		end)
		utility.leave(frame, function()
			row.setHover(false)
			if options.Tooltip then window:HideTip() end
		end)
		row.SetText = function(text) row.Title.Text = tostring(text) end
		row.SetDesc = function(text) if row.Desc then row.Desc.Text = tostring(text) end end
		row.SetVisible = function(visible)
			row.selfHidden = not visible
			entry.refresh()
			section:_refreshVisibility()
		end
		row.SetParentHidden = function(hidden)
			row.parentHidden = hidden and true or false
			entry.refresh()
			section:_refreshVisibility()
		end
		row.hit = function()
			return utility.new("TextButton", {Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				Size = environment.UDim2.fromScale(1, 1), ZIndex = 1, Parent = frame})
		end
		return row
	end

	function class.IsCollapsed(section)
		return section.Collapsed == true
	end

	function class.Float(section, position)
		section.Window:FloatSection(section, position)
	end

	function class.Dock(section)
		section.Window:DockSection(section)
	end

	return class
end

function ZecTab.createClass(environment, zec)
	local class = {}
	class.__index = class

	function class.Section(tab, options)
		if type(options) == "string" then options = {Title = options} end
		options = options or {}
		local window, utility, theme = tab.Window, zec.U, zec.Theme
		local sub = options.Sub or tab.SubDefs and (options.Sub or tab.BuildSub or tab.SubDefs[1].key)
		local page = tab:_page(sub or "_")
		local column = page.Left
		if tab.Columns ~= 1 and not page.One and (options.Side == "Right" or options.Side ~= "Left" and page.Load[1] > page.Load[2]) then column = page.Right end
		local section = setmetatable({}, zec.SectionClass)
		section.Tab, section.Window, section.Page = tab, window, page
		section.Side, section.Pinned, section.Rows, section.Order = column == page.Left and 1 or 2, options.Side ~= nil, {}, 0
		section.Key = tab.Name .. "/" .. tostring(options.Title or "Section")
		tab.KeyCount = tab.KeyCount or {}
		local count = (tab.KeyCount[section.Key] or 0) + 1
		tab.KeyCount[section.Key] = count
		if count > 1 then section.Key ..= "#" .. count end
		table.insert(tab.Sections, section)
		local wrap = utility.new("Frame", {Name = options.Title or "Section", Size = environment.UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1, LayoutOrder = #column:GetChildren(), Parent = column})
		section.Wrap = wrap
		section.Shadow = zec.Tex.image(wrap, "shadow9", {Name = "Shadow", Position = environment.UDim2.fromOffset(-28, -18),
			Size = environment.UDim2.new(1, 56, 1, 58), SliceScale = 1, ImageTransparency = 0.62, ZIndex = 0})
		local card = utility.new("Frame", {Name = "Card", Size = environment.UDim2.new(1, 0, 0, 44), BorderSizePixel = 0,
			BackgroundTransparency = 0.03, ClipsDescendants = true, ZIndex = 1, Parent = wrap})
		theme.bind(card, "BackgroundColor3", "Surface")
		utility.corner(card, 14)
		section.CardGrad = utility.new("UIGradient", {Color = environment.ColorSequence.new(environment.Color3.new(1, 1, 1), environment.Color3.fromRGB(208, 210, 218)), Rotation = 90, Parent = card})
		section.Card = card
		section.Gloss = zec.Tex.image(card, "gloss9", {Name = "Gloss", Size = environment.UDim2.fromScale(1, 1), SliceScale = 1, ImageTransparency = 0.9, ZIndex = 1})
		section.Grain = zec.Tex.image(card, "grain", {Name = "Grain", Size = environment.UDim2.fromScale(1, 1), ImageTransparency = 0.94, ZIndex = 1})
		section.Spot = zec.Tex.image(card, "glow", {Name = "Spot", AnchorPoint = environment.Vector2.new(0.5, 0.5), Size = environment.UDim2.fromOffset(300, 220), ImageTransparency = 1, ZIndex = 1})
		if section.Spot then theme.bind(section.Spot, "ImageColor3", "Accent") end
		section.Rim = zec.Tex.image(card, "rim9", {Name = "Rim", Size = environment.UDim2.fromScale(1, 1), SliceScale = 1, ImageTransparency = 0.5, ZIndex = 8})
		if section.Rim then
			theme.bind(section.Rim, "ImageColor3", "Glass")
		else
			theme.bind(utility.stroke(card, environment.Color3.new(1, 1, 1), 1, 0.92), "Color", "Glass")
		end

		local stack = utility.new("Frame", {Name = "Stack", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, ZIndex = 2, Parent = card})
		utility.list(stack, 0)
		section._sync = function()
			if window.Scaling and not section.Floating then
				window:_scalingDefer(section._sync)
				return
			end
			local height = math.ceil(stack.AbsoluteSize.Y / math.max(window.Scale.Scale, 0.1))
			if height < 1 then return end
			card.Size = environment.UDim2.new(1, 0, 0, height)
			wrap.Size = environment.UDim2.new(wrap.Size.X.Scale, wrap.Size.X.Offset, 0, height)
		end
		stack:GetPropertyChangedSignal("AbsoluteSize"):Connect(section._sync)
		local head = utility.new("Frame", {Name = "Head", Size = environment.UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 3, Parent = stack})
		section.Head = head
		local titleX = 16
		if options.Icon then
			section.IconTile = zec.tile(head, {Name = "IconTile", Size = environment.UDim2.fromOffset(26, 26), Pos = environment.UDim2.new(0, 12, 0.5, 0),
				Anchor = environment.Vector2.new(0, 0.5), Color = "Accent", Alpha = 0.78, Z = 3})
			section.HeadIcon = zec.icon({Parent = head, Icon = options.Icon, Size = 15, Pos = environment.UDim2.new(0, 25, 0.5, 0),
				Anchor = environment.Vector2.new(0.5, 0.5), Color = "Accent", Z = 4})
			titleX = 46
		end
		section.TitleLabel = zec.label({Parent = head, Text = options.Title or "Section", Font = zec.Font.Bold(), Size = 14,
			Pos = environment.UDim2.new(0, titleX, 0, 0), Box = environment.UDim2.new(1, -titleX - 52, 1, 0), Truncate = true, Z = 4})
		section.Accessory = utility.new("Frame", {Name = "Accessory", AnchorPoint = environment.Vector2.new(1, 0.5), Position = environment.UDim2.new(1, -34, 0.5, 0),
			Size = environment.UDim2.fromOffset(0, 24), AutomaticSize = environment.Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 9, Parent = head})
		utility.list(section.Accessory, 6, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Right, environment.Enum.VerticalAlignment.Center)
		section.Chev = zec.icon({Parent = head, Icon = "chevron-down", Size = 14, Pos = environment.UDim2.new(1, -16, 0.5, 0), Anchor = environment.Vector2.new(0.5, 0.5), Color = "Faint", Z = 4})
		section.HeadLine = utility.new("Frame", {Name = "Line", AnchorPoint = environment.Vector2.new(0.5, 1), Position = environment.UDim2.new(0.5, 0, 1, 0),
			Size = environment.UDim2.new(1, -28, 0, 1), BorderSizePixel = 0, BackgroundTransparency = 0.5, ZIndex = 3, Parent = head})
		theme.bind(section.HeadLine, "BackgroundColor3", "Line")
		local point = environment.NumberSequenceKeypoint.new
		utility.new("UIGradient", {Transparency = environment.NumberSequence.new({point(0, 1), point(0.12, 0), point(0.88, 0), point(1, 1)}), Parent = section.HeadLine})
		local hit = utility.new("TextButton", {Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Size = environment.UDim2.fromScale(1, 1), ZIndex = 6, Parent = head})
		section.HeadHit = hit
		hit.InputBegan:Connect(function(event)
			if event.UserInputType == environment.Enum.UserInputType.MouseButton1 or event.UserInputType == environment.Enum.UserInputType.Touch then window:_cardPress(section, event) end
		end)
		hit.MouseButton1Click:Connect(function()
			if window.CardDrag or environment.os.clock() - (window.LastCardDrag or 0) < 0.3 or options.Collapsible == false then return end
			zec.Sound.play("tick")
			section:SetCollapsed(not section.Collapsed)
		end)
		hit.MouseEnter:Connect(function()
			if options.Collapsible ~= false then zec.paint(section.Chev, "ImageColor3", "Text", "Quick") end
			window:ShowTip("Drag out to float · click to fold")
		end)
		utility.leave(hit, function()
			zec.paint(section.Chev, "ImageColor3", "Faint", "Quick")
			window:HideTip()
		end)
		if options.Collapsible == false then section.Chev.Visible = false end
		section.Body = utility.new("Frame", {Name = "Body", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, ClipsDescendants = true, LayoutOrder = 1, ZIndex = 2, Parent = stack})
		local content = utility.new("Frame", {Name = "Content", Size = environment.UDim2.new(1, 0, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, ZIndex = 2, Parent = section.Body})
		utility.list(content, 0)
		utility.pad(content, 6, 6, 10, 6)
		section.Content = content
		card.MouseMoved:Connect(function()
			if not section.Spot then return end
			local offset = (utility.mouse() - card.AbsolutePosition) / math.max(window.Scale.Scale, 0.1)
			section.Spot.Position = environment.UDim2.fromOffset(offset.X, offset.Y)
		end)
		card.MouseEnter:Connect(function()
			if section.Spot then zec.Motion.tween(section.Spot, "Base", {ImageTransparency = 0.9}) end
			if section.Rim then zec.Motion.tween(section.Rim, "Quick", {ImageTransparency = 0.25}) end
		end)
		utility.leave(card, function()
			if section.Spot then zec.Motion.tween(section.Spot, "Base", {ImageTransparency = 1}) end
			if section.Rim then zec.Motion.tween(section.Rim, "Quick", {ImageTransparency = section.Floating and 0.3 or 0.5}) end
		end)
		page.Load[section.Side] += 1
		tab:_queueBalance(page)
		window:_applyCardStyle(section)
		local collapsed = window.State.get("collapsed", {})
		if type(collapsed) == "table" and collapsed[section.Key] then section:SetCollapsed(true, true) end
		local floats = window.State.get("floats", {})
		if type(floats) == "table" and floats[section.Key] then
			local position = floats[section.Key]
			environment.task.delay(0.8, function()
				if not section.Floating and not window.Destroyed then
					environment.pcall(function() window:FloatSection(section, environment.Vector2.new(tonumber(position[1]) or 40, tonumber(position[2]) or 40)) end)
				end
			end)
		end
		return section
	end

	function class._setActive(tab, active)
		tab.Window:_styleTab(tab, active, true)
	end

	function class._page(tab, key)
		key = key or "_"
		if tab.Pages[key] then return tab.Pages[key] end
		local one = tab.Columns == 1 or tab.PageColumns ~= nil and tab.PageColumns[key] == 1
		local offset = tab.SubBar and 48 or 0
		local utility = zec.U
		local clip = utility.new("CanvasGroup", {Name = "Clip_" .. tostring(key), Position = environment.UDim2.fromOffset(0, offset),
			Size = environment.UDim2.new(1, 0, 1, -offset), BackgroundTransparency = 1, Visible = key == "_" or key == tab.ActiveSub, Parent = tab.PageHost})
		local scroll = utility.new("ScrollingFrame", {Name = "Page_" .. tostring(key), Size = environment.UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, ScrollBarImageTransparency = 0.4, CanvasSize = environment.UDim2.new(), AutomaticCanvasSize = environment.Enum.AutomaticSize.Y,
			ScrollingDirection = environment.Enum.ScrollingDirection.Y, Parent = clip})
		local gradient = utility.new("UIGradient", {Rotation = 90, Parent = clip})
		local function updateGradient()
			if tab.Window.Scaling then
				tab.Window:_scalingDefer(updateGradient)
				return
			end
			local height = clip.AbsoluteSize.Y
			if height < 60 then return end
			local top = math.clamp(scroll.CanvasPosition.Y / 12, 0, 1)
			local bottom = math.clamp((scroll.AbsoluteCanvasSize.Y - scroll.CanvasPosition.Y - scroll.AbsoluteWindowSize.Y) / 12, 0, 1)
			local inset = math.min(22 / height, 0.3)
			local point = environment.NumberSequenceKeypoint.new
			gradient.Transparency = environment.NumberSequence.new({point(0, top * 0.9), point(inset, 0), point(1 - inset, 0), point(1, bottom * 0.9)})
		end
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateGradient)
		scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateGradient)
		scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateGradient)
		environment.task.defer(updateGradient)
		zec.Theme.bind(scroll, "ScrollBarImageColor3", "Faint")
		utility.pad(scroll, 6, 0, 22, 0)
		local columns = utility.new("Frame", {Name = "Columns", Position = environment.UDim2.fromOffset(22, 0), Size = environment.UDim2.new(1, -44, 0, 0),
			AutomaticSize = environment.Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = scroll})
		local left = utility.new("Frame", {Name = "Left", Size = environment.UDim2.new(one and 1 or 0.5, one and 0 or -8, 0, 0),
			AutomaticSize = environment.Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = columns})
		utility.list(left, 16)
		local right = utility.new("Frame", {Name = "Right", AnchorPoint = environment.Vector2.new(1, 0), Position = environment.UDim2.fromScale(1, 0),
			Size = environment.UDim2.new(0.5, -8, 0, 0), AutomaticSize = environment.Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = not one, Parent = columns})
		utility.list(right, 16)
		local page = {Root = clip, Scroll = scroll, Left = left, Right = right, Load = {0, 0}, Key = key, Cols = columns, One = one}
		local layout = utility.new("UIListLayout", {Padding = environment.UDim.new(0, 16), SortOrder = environment.Enum.SortOrder.LayoutOrder})
		local stacked = false
		local function updateColumns()
			if tab.Window.Scaling then
				tab.Window:_scalingDefer(updateColumns)
				return
			end
			local width = scroll.AbsoluteSize.X / math.max(tab.Window.Scale.Scale, 0.1)
			local shouldStack = not one and width < 440
			if shouldStack == stacked then return end
			stacked = shouldStack
			if stacked then
				left.Size = environment.UDim2.new(1, 0, 0, 0)
				right.AnchorPoint, right.Position, right.Size = environment.Vector2.zero, environment.UDim2.new(), environment.UDim2.new(1, 0, 0, 0)
				left.LayoutOrder, right.LayoutOrder, layout.Parent = 1, 2, columns
				return
			end
			layout.Parent = nil
			left.Size = environment.UDim2.new(0.5, -8, 0, 0)
			right.AnchorPoint, right.Position, right.Size = environment.Vector2.new(1, 0), environment.UDim2.fromScale(1, 0), environment.UDim2.new(0.5, -8, 0, 0)
		end
		scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateColumns)
		environment.task.defer(updateColumns)
		tab.Pages[key] = page
		return page
	end

	function class.SubTabs(tab, options)
		if tab.SubBar then return end
		local definitions = {}
		for _, option in ipairs(options or {}) do
			if type(option) == "string" then option = {key = option, label = option} end
			if type(option) == "table" and option.key then table.insert(definitions, option) end
		end
		if #definitions == 0 then return end
		tab.SubDefs = definitions
		for _, definition in ipairs(definitions) do
			if definition.Columns then
				tab.PageColumns = tab.PageColumns or {}
				tab.PageColumns[definition.key] = definition.Columns
			end
		end
		local utility, theme = zec.U, zec.Theme
		local bar = utility.new("Frame", {Name = "SubBar", Size = environment.UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = tab.Frame})
		tab.SubBar = bar
		local shell = utility.new("Frame", {Name = "Shell", Position = environment.UDim2.fromOffset(22, 6), Size = environment.UDim2.fromOffset(0, 36),
			AutomaticSize = environment.Enum.AutomaticSize.X, BorderSizePixel = 0, Parent = bar})
		theme.bind(shell, "BackgroundColor3", "Surface")
		utility.corner(shell, 11)
		theme.bind(utility.stroke(shell, environment.Color3.new(1, 1, 1), 1, 0.9), "Color", "Glass")
		local pill = utility.new("Frame", {Name = "Pill", Size = environment.UDim2.fromOffset(60, 30), Position = environment.UDim2.fromOffset(3, 3),
			BorderSizePixel = 0, ZIndex = 2, Parent = shell})
		theme.bind(pill, "BackgroundColor3", "Elevated")
		utility.corner(pill, 9)
		theme.bind(utility.stroke(pill, environment.Color3.new(1, 1, 1), 1, 0.88), "Color", "Glass")
		tab.SubPill = pill
		local row = utility.new("Frame", {Name = "Row", Size = environment.UDim2.new(0, 0, 1, 0), AutomaticSize = environment.Enum.AutomaticSize.X,
			BackgroundTransparency = 1, ZIndex = 3, Parent = shell})
		utility.list(row, 2, environment.Enum.FillDirection.Horizontal, environment.Enum.HorizontalAlignment.Left, environment.Enum.VerticalAlignment.Center)
		utility.pad(row, 3, 3, 3, 3)
		tab.SubButtons = {}
		for index, definition in ipairs(definitions) do
			local button = utility.new("TextButton", {Name = definition.key, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				Size = environment.UDim2.fromOffset(0, 30), AutomaticSize = environment.Enum.AutomaticSize.X, LayoutOrder = index, ZIndex = 4, Parent = row})
			local padding = utility.pad(button, 0, 15, 0, 15)
			local label = zec.label({Parent = button, Text = definition.label or definition.key, Font = zec.Font.Semi(), Size = 13,
				Box = environment.UDim2.new(0, 0, 1, 0), Auto = environment.Enum.AutomaticSize.X, Color = "Muted", Z = 4})
			local registry = utility.textReg[label]
			tab.SubButtons[definition.key] = {Button = button, Label = label, Def = definition, Pad = padding, Base = registry and registry.size or 13}
			button.MouseEnter:Connect(function()
				if tab.ActiveSub ~= definition.key then zec.paint(label, "TextColor3", "Text", "Quick") end
				zec.Sound.play("hover", 0.4)
			end)
			utility.leave(button, function()
				if tab.ActiveSub ~= definition.key then zec.paint(label, "TextColor3", "Muted", "Quick") end
			end)
			button.MouseButton1Click:Connect(function()
				if tab.ActiveSub ~= definition.key then zec.Sound.play("tick") end
				tab:SelectSub(definition.key)
			end)
		end
		for _, page in pairs(tab.Pages) do
			page.Root.Position = environment.UDim2.fromOffset(0, 48)
			page.Root.Size = environment.UDim2.new(1, 0, 1, -48)
		end
		tab.ActiveSub = definitions[1].key
		local function place() tab:_placePill(true) end
		shell:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			tab:_queueFitSubs()
			if tab.Window.Scaling then
				tab.Window:_scalingDefer(place)
				return
			end
			place()
		end)
		bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() tab:_queueFitSubs() end)
		environment.task.defer(place)
		tab:_queueFitSubs()
	end

	function class._queueFitSubs(tab)
		if tab.FitQueued then return end
		tab.FitQueued = true
		environment.task.delay(0.06, function()
			tab.FitQueued = false
			local window = tab.Window
			if not window or window.Destroyed then return end
			if window.Scaling then
				window:_scalingDefer(function() tab:_queueFitSubs() end)
				return
			end
			environment.pcall(tab._fitSubs, tab)
		end)
	end

	function class._fitSubs(tab)
		local bar, shell = tab.SubBar, tab.SubPill and tab.SubPill.Parent
		if not bar or not shell or not tab.SubButtons then return end
		local scale = shell.AbsoluteSize.Y / 36
		if scale <= 0.01 then return end
		local available = bar.AbsoluteSize.X / scale
		if available < 60 then return end
		if not tab.SubFitAvail or math.abs(tab.SubFitAvail - available) > 2 then tab.SubFitAdj = 1 end
		tab.SubFitAvail = available
		local adjustment, count, width = tab.SubFitAdj or 1, 0, 0
		for _, button in pairs(tab.SubButtons) do
			local size = button.Label.TextSize
			if size <= 0 then return end
			count += 1
			width += button.Label.AbsoluteSize.X / scale * (button.Base * zec.U.textScale) / size
		end
		if count == 0 or width <= 0 then return end
		width /= adjustment
		local gaps, margin, padding, factor = (count - 1) * 2 + 6, 22, 15, 1
		if width + count * 30 + gaps + 44 > available then
			margin = 10
			padding = math.floor((available - 20 - gaps - width) / (2 * count))
			if padding >= 6 then
				padding = math.min(padding, 15)
			else
				padding, factor = 6, (available - 20 - gaps - count * 12) / width
				if factor < 0.75 then margin, padding, factor = 4, 3, (available - 8 - gaps - count * 6) / width end
				factor = math.clamp(factor, 0.6, 1)
			end
		end
		local changed = false
		if shell.Position.X.Offset ~= margin then
			shell.Position = environment.UDim2.fromOffset(margin, 6)
			changed = true
		end
		for _, button in pairs(tab.SubButtons) do
			if button.Pad and button.Pad.PaddingLeft.Offset ~= padding then
				button.Pad.PaddingLeft, button.Pad.PaddingRight = environment.UDim.new(0, padding), environment.UDim.new(0, padding)
				changed = true
			end
			local size = math.max(8, math.floor(button.Base * factor + 0.5))
			local entry = zec.U.textReg[button.Label]
			if entry and entry.size ~= size then
				entry.size = size
				zec.Font.sizeOne(button.Label)
				changed = true
			end
		end
		tab.SubFit = {margin = margin, pad = padding, f = factor}
		if changed then environment.task.defer(function() tab:_placePill(true) end) end
		environment.task.delay(0.08, function()
			if not shell.Parent or not bar.Parent then return end
			local currentScale = shell.AbsoluteSize.Y / 36
			if currentScale <= 0.01 then return end
			if (shell.AbsolutePosition.X + shell.AbsoluteSize.X - bar.AbsolutePosition.X) / currentScale > bar.AbsoluteSize.X / currentScale - 2
				and (tab.SubFitAdj or 1) > 0.8 then
				tab.SubFitAdj = (tab.SubFitAdj or 1) - 0.04
				environment.pcall(tab._fitSubs, tab)
			end
		end)
	end

	function class._placePill(tab, immediate)
		local button = tab.SubButtons and tab.SubButtons[tab.ActiveSub]
		if not button or not tab.SubPill or not tab.SubPill.Parent then return end
		local shell = tab.SubPill.Parent
		local scale = shell.AbsoluteSize.Y / 36
		if scale <= 0.01 then return end
		local x = (button.Button.AbsolutePosition.X - shell.AbsolutePosition.X) / scale
		local width = button.Button.AbsoluteSize.X / scale
		if width <= 1 then return end
		local position, size = environment.UDim2.fromOffset(x, 3), environment.UDim2.fromOffset(width, 30)
		if immediate then
			tab.SubPill.Position, tab.SubPill.Size = position, size
		else
			local info = environment.TweenInfo.new(0.34, environment.Enum.EasingStyle.Quint, environment.Enum.EasingDirection.Out)
			zec.Motion.tween(tab.SubPill, info, {Position = position, Size = size})
		end
		for key, item in pairs(tab.SubButtons) do
			zec.paint(item.Label, "TextColor3", key == tab.ActiveSub and "Text" or "Muted", immediate and environment.TweenInfo.new(0) or "Quick")
		end
	end

	function class.SelectSub(tab, key)
		if not tab.SubButtons or not tab.SubButtons[key] or key == tab.ActiveSub then return end
		local previous = tab.ActiveSub
		tab.ActiveSub = key
		tab.Window:ClosePopups()
		tab:_placePill(false)
		local old, page = tab.Pages[previous], tab:_page(key)
		if old then old.Root.Visible = false end
		page.Root.Visible = true
		page.Root.Position = environment.UDim2.fromOffset(18, 48)
		zec.Motion.tween(page.Root, "Base", {Position = environment.UDim2.fromOffset(0, 48)})
		environment.task.delay(0.2, function()
			if tab.ActiveSub == key then tab:_balanceActive() end
		end)
		if tab.OnSubChanged then environment.pcall(tab.OnSubChanged, key) end
	end

	function class._balance(tab, page, attempt)
		local window = tab.Window
		if not page or window.Destroyed or not page.Root.Visible then return end
		if not window.Scaling then
			for _, section in ipairs(tab.Sections) do
				if section.Page == page and section._sync and not section.Floating then environment.pcall(section._sync) end
			end
		end
		if page.One or tab.Columns == 1 then return end
		if window.Scaling then
			if (attempt or 0) < 12 then
				environment.task.delay(0.25, function() tab:_balance(page, (attempt or 0) + 1) end)
			end
			return
		end

		local scale, sections, movable = math.max(window.Scale.Scale, 0.1), {}, 0
		for index, section in ipairs(tab.Sections) do
			if section.Page == page and not section.ParentSection and section.Wrap and section.Wrap.Parent then
				table.insert(sections, {section = section, order = index})
				if not section.Pinned and not section.Floating then movable += 1 end
			end
		end
		if movable == 0 then return end
		local heights = {}
		for _, item in ipairs(sections) do
			local section, height = item.section, 0
			if section.Floating then
				height = section.Slot and section.Slot.Visible and section.Slot.AbsoluteSize.Y / scale or 0
			end
			if not section.Floating and not section.Hidden and section.Wrap.Visible then
				height = section.Wrap.AbsoluteSize.Y / scale
				if height < 2 then
					if (attempt or 0) < 12 then environment.task.delay(0.25, function() tab:_balance(page, (attempt or 0) + 1) end) end
					return
				end
			end
			heights[section] = height
		end
		local loads = {0, 0}
		for _, item in ipairs(sections) do
			local section = item.section
			local side = section.Side or 1
			if not section.Pinned and not section.Floating then
				side = loads[1] <= loads[2] + 1 and 1 or 2
				local parent = side == 1 and page.Left or page.Right
				if section.Wrap.Parent ~= parent then section.Wrap.Parent = parent end
				section.Side = side
			end
			local object = section.Floating and section.Slot or section.Wrap
			if object then object.LayoutOrder = item.order end
			if heights[section] > 0 then loads[side] += heights[section] + 16 end
		end
		page.BalancedCount = #sections
	end

	function class._balanceActive(tab, force)
		local page = tab.Pages[tab.ActiveSub or "_"] or tab.Pages._
		if not page then return end
		local count = 0
		for _, section in ipairs(tab.Sections) do
			if section.Page == page and not section.ParentSection then count += 1 end
		end
		if not force and page.BalancedCount == count then return end
		tab:_balance(page)
	end

	function class._queueBalance(tab, page)
		if page.BalanceQueued then return end
		page.BalanceQueued = true
		environment.task.delay(0.4, function()
			page.BalanceQueued = false
			if tab.Window.Current == tab and page.Root.Visible then tab:_balanceActive() end
		end)
	end

	return class
end

local ZecFoundation = {}

function ZecFoundation.create(environment)
	ensureCompat(environment)
	local game = environment.game
	local function getService(name)
		local ok, service = environment.pcall(function() return game:GetService(name) end)
		if ok then return service end
		return nil
	end
	local services = {
		Players = getService("Players"), TweenService = getService("TweenService"),
		UserInputService = getService("UserInputService"), RunService = getService("RunService"),
		TextService = getService("TextService"), HttpService = getService("HttpService"),
		Lighting = getService("Lighting"),
	}
	local foundation = {Version = "1.0.0", Windows = {}, Conns = {}, Services = services}
	foundation.tr = function(value) return value end
	foundation.safe = function(callback, ...)
		if type(callback) ~= "function" then return end
		local ok, message = environment.pcall(callback, ...)
		if not ok then environment.warn("[Zec] " .. tostring(message)) end
	end
	foundation.trace = function(message)
		local ok, globals = environment.pcall(environment.getgenv)

		if ok and globals and globals.ZEC_TRACE and environment.appendfile then
			environment.pcall(environment.appendfile, "PulseHub/zec_trace.txt",
				environment.string.format("%.3f %s\n", environment.os.clock(), environment.tostring(message)))
		end
	end
	foundation.Refresh = ZecRefresh.create(environment, foundation.Windows)
	foundation.U = ZecUtility.create(environment, foundation.Windows, foundation.Conns, {
		refresh = foundation.Refresh, player = services.Players and services.Players.LocalPlayer or nil,
		inputService = services.UserInputService, textService = services.TextService,
	})
	foundation.Motion = ZecMotion.create(environment, services.TweenService, foundation.U)
	foundation.Theme = ZecTheme.create(environment, foundation.U, foundation.Refresh)
	foundation.Font = ZecFont.create(environment, foundation.U, foundation.Refresh)
	foundation.Icons = ZecIcons.create(environment)
	foundation.Sound = ZecSound.create(environment)
	foundation.Store = ZecStore.create(environment, services.HttpService)
	table.insert(foundation.Refresh.full, function(object) foundation.Theme.applyOne(object) end)
	table.insert(foundation.Refresh.full, foundation.U.radiusOne)
	table.insert(foundation.Refresh.full, foundation.Font.fontOne)
	table.insert(foundation.Refresh.full, foundation.Font.sizeOne)
	foundation.Tex = ZecTexture.create(environment, foundation.U, foundation.Refresh)
	ZecWidgets.install(environment, foundation)
	foundation.SectionClass = ZecSection.createClass(environment, foundation)
	foundation.TabClass = ZecTab.createClass(environment, foundation)
	foundation.WindowClass = ZecWindow.createClass(environment, foundation)
	foundation.CreateWindow = function(_, options)
		return ZecWindow.create(environment, foundation, options)
	end
	foundation.Notify = function(_, options)
		local window = foundation.Windows[#foundation.Windows]
		if window and not window.Destroyed then return window:Notify(options) end
	end
	foundation.screenFactor = function(viewport)
		return ZecWindow.screenFactor(environment, foundation.U, viewport)
	end

	return foundation
end



-- ============================================================================
-- Wrapper public : Zec.create(environment?) / Zec:CreateWindow(options)
-- ============================================================================

local ZecLibrary = { Version = "1.0.0", Source = "Pulse Hub (MM2)" }

function ZecLibrary.create(environment)
	if environment == nil then environment = defaultEnvironment() end
	assert(type(environment) == "table", "[Zec] environment attendu (table)")
	return ZecFoundation.create(environment)
end

function ZecLibrary:CreateWindow(options)
	local foundation = self.create(nil)
	return foundation:CreateWindow(options)
end

return ZecLibrary

end)()

local REGISTRY = (function()
-- PerfectusHub - Supported Games Registry (Multi-PlaceId aware)
-- Synced with https://perfectushub.vercel.app/
-- Discord: https://discord.gg/TaMxHp6DJX

return {
	version = "1.8.0",
	website = "https://perfectushub.vercel.app/",
	discord = "https://discord.gg/TaMxHp6DJX",
	pluaBaseUrl = "https://plua.vercel.app",
	pluaHubScriptId = "ocz2p9cvwlgpglrvyfem",
	games = {
		{
			slug = "roll-your-heroes",
			name = "Roll Your Heroes",
			universeId = 10772222133,
			placeIds = { 116401445503772 },
			placeNames = { [116401445503772] = "Main" },
			link = "https://www.roblox.com/games/116401445503772/Roll-Your-Heroes",
			status = "working", -- working | updating | patched
			category = "RNG / RPG",
			version = "v1.3.8",
			keyRequired = true,
			description = "Full automation hub for Roll Your Heroes with Krampus Raid, Global Soul Storm Goal, Event Max-Luck Roll, Tickets Shop Auto-Reroll, Christmas Tree & Baubles, Smart Sell, Loadouts, Towers, Soulstone Trials, Gear Reroll Slot Limits, Config Share, and FPS Boost.",
			features = {
				-- Rolling
				{ category = "Rolling", name = "Auto Roll", description = "Fast Roll (cooldown-aware remote rolling) and native Game Auto toggle." },
				{ category = "Rolling", name = "Smart Auto Sell", description = "Filters by manual odds cutoff, strongest hero, or weakest team slot with max rarity and element limits." },
				{ category = "Rolling", name = "Grade & Trait Protection", description = "Protects selected Grades and Traits from being auto-sold." },
				{ category = "Rolling", name = "Keep Favorites & Modifiers", description = "Protects equipped team, favorite heroes, and Huge / Titanic modifiers." },
				{ category = "Rolling", name = "Auto Fuse & Auto Buy Dice", description = "Automatically fuses duplicate heroes and purchases dice." },
				{ category = "Rolling", name = "Rare Drop Banners", description = "Displays on-screen catch banners for rare hero rolls." },
				{ category = "Rolling", name = "Event Max-Luck Roll", description = "Monitors selected storms, pauses normal Auto Roll / Game Auto / Auto Equip, rolls at max luck, and restores previous state when the event ends." },
				{ category = "Rolling", name = "Target Events Multi-Select", description = "Pick Voidstorm, Acidstorm, Icestorm, Firestorm, Soulstorm, Traitstorm, Gemstorm, or 10x Soul Storm (prioritizes Voidstorm)." },
				{ category = "Rolling", name = "Best Luck Trinkets", description = "Equips top passive luck trinkets during events and restores previous slots afterward." },
				{ category = "Rolling", name = "Sync Charged / Destiny Rolls", description = "Aligns 10th, 15th, 20th, and 25th roll trinket bonuses (Fate Dice, Chuubrry's Lucky Charm, Charged Dice, The Last Die)." },
				{ category = "Rolling", name = "Auto Luck & Speed Potions (Event)", description = "Uses highest-duration Luck and Speed potions (Big -> Medium -> Small) during active events." },
				{ category = "Rolling", name = "Remove Luck Cap (Event)", description = "Unlocks game luckCap to Max during events and restores your previous setting afterward." },
				{ category = "Rolling", name = "Pause Auto Prestige (Event)", description = "Prevents Auto Prestige from interrupting active max-luck event rolls." },
				{ category = "Rolling", name = "Clovers Auto-Buy (1B / 1T Luck)", description = "Optional Ticket Shop auto-buy for Lucky Clover (1B Luck) and Blessed Clover (1T Luck) synced to charged or every roll." },
				{ category = "Rolling", name = "Event Auto Sell Protection", description = "Protect all elementals while keeping the bag free, pause Auto Sell completely, or keep your server rule during events." },
				{ category = "Rolling", name = "Auto-Favorite Rolled Heroes", description = "Auto-favorites event element rolls, any elemental, Rare+, or all rolled heroes during active events." },
				-- Equip Modes
				{ category = "Equip Modes", name = "Auto Equip Master", description = "Manages Equipment, Trinkets, and Heroes with cooldown slider and one-click Equip Now." },
				{ category = "Equip Modes", name = "Equip Modes & Custom Combo", description = "Preset focus modes or custom stat mixes with fallback hero sorting." },
				{ category = "Equip Modes", name = "Keep Favorites in Team", description = "Locks favorited heroes into your active team during auto-equip." },
				{ category = "Equip Modes", name = "Smart Stage Switch & Event Profiles", description = "Auto-switches to Push mode at target stage, fast-clear drop, or stuck; custom profiles for Storms, Towers, Soul Runs & Krampus Raid." },
				{ category = "Equip Modes", name = "Loadout Manager", description = "Create, wear, update, and delete saved Equipment, Trinket, and Team loadouts." },
				-- Combat
				{ category = "Combat", name = "Auto Prestige", description = "At Target Stage, When Stuck, Stage or Stuck, or 10x Event Only trigger with manual confirm button." },
				{ category = "Combat", name = "Endless Towers", description = "Auto-climb Goblin, Dungeon, Volcano, Pirate, or Snowy towers with manual enter/leave buttons." },
				{ category = "Combat", name = "Soulstone Trials", description = "Auto Soul Run with stone slotting (Best Rarity, Highest Tier, Highest Share %), safety cash-out margin, and auto-close results." },
				{ category = "Combat", name = "Soul Storm & 1B Goal Monitor", description = "Tracks scheduled and global 1B Soul Storm Goal progress & alerts on active storms." },
				{ category = "Combat", name = "Auto Krampus Raid", description = "Joins hourly :15 30s Krampus Raids automatically, yields Towers, equips Krampus profile, and uses best Damage/Speed potions." },
				-- Heroes
				{ category = "Heroes", name = "Auto Level Team", description = "Levels team heroes automatically with cooldown slider and Hold Gold for Goblin Trader option." },
				{ category = "Heroes", name = "Auto Upgrade Abilities", description = "Upgrades hero abilities up to your chosen target level." },
				{ category = "Heroes", name = "Gold Upgrades (12 Branches)", description = "Auto-buys selected Gold upgrade branches including Damage and Battle Speed." },
				{ category = "Heroes", name = "Souls Tree Bulk Buy & Free Reset", description = "Auto-buys selected Souls Tree nodes in bulk and triggers the free 24h Souls reset." },
				{ category = "Heroes", name = "Auto Use Potions", description = "Automatically uses selected standard and rare Tower drop potions." },
				{ category = "Heroes", name = "Auto Roll Grades & Traits", description = "Target a specific hero or equipped team with dynamic refresh until hitting wanted Grades or Traits." },
				-- Gear & Forge
				{ category = "Gear & Forge", name = "Auto Fuse Equipment", description = "Fast batch fusing up to max tier/rarity while skipping rerolled and loadout gear." },
				{ category = "Gear & Forge", name = "Auto Forge Trinkets", description = "Forges selected or equipped trinkets at your target shard chance %." },
				{ category = "Gear & Forge", name = "Auto Scrap Trinkets", description = "Disenchants duplicate trinkets automatically." },
				{ category = "Gear & Forge", name = "Auto Scrap Gear & Stones", description = "Supports OR / AND tier & rarity rules, keeps better-than-worn and rerolled gear, plus manual Scrap Now buttons." },
				{ category = "Gear & Forge", name = "Equipment Auto Reroll", description = "Target by rarity/tier, equipped, or specific pieces, wanted stats, min quality %, auto-lock hits, and skip locked gear." },
				{ category = "Gear & Forge", name = "Gear Reroll Target Slots Filter", description = "Filter rerolling strictly to chosen slots (Helmet, Armor, Belt, Leggings, Boots, Ring, Amulet)." },
				{ category = "Gear & Forge", name = "Skip Covered Slots (Max Per Slot)", description = "Stops spending Souls on slots that already meet target pieces (1-5 per slot) and prioritizes missing slots first." },
				{ category = "Gear & Forge", name = "2x Limit for Rings", description = "Doubles the slot coverage cap for Rings (ring + ring2)." },
				{ category = "Gear & Forge", name = "Count Locked & Skip-Rule Gear as Covered", description = "Counts locked target pieces and active Skip Rule hits toward each slot limit." },
				{ category = "Gear & Forge", name = "Reroll Skip Rules", description = "Create, enable, and delete persistent multi-stat rules that protect rolled gear." },
				{ category = "Gear & Forge", name = "Expeditions", description = "Auto-collect and auto-send across chosen tiers with team hero and below-100% DPS options." },
				{ category = "Gear & Forge", name = "Goblin Trader & Tickets Shop (+ Auto Reroll)", description = "Auto-buys Goblin Trader wares and rotating Tickets Shop offers with configurable Auto Reroll (max price & reserve guards)." },
				{ category = "Gear & Forge", name = "Auto Open Crates", description = "Opens selected crates automatically in x100 batches." },
				-- Rewards
				{ category = "Rewards", name = "Auto Claim All Rewards", description = "Playtime, Quests, Daily (all tiers), Mail, and Offline rewards plus one-click Claim All." },
				{ category = "Rewards", name = "Christmas Event (Tree & Baubles)", description = "Auto-claims Xmas quests, auto-opens presents, auto-hangs highest Christmas Luck decorations (12 slots + Star), and auto-pulls Baubles (1x/10x)." },
				{ category = "Rewards", name = "Code Redeemer", description = "Redeem All known codes or enter and redeem a custom code." },
				-- Webhook
				{ category = "Webhook", name = "Discord Webhook & Test Embed", description = "Connect your Discord Webhook URL and verify with a live test embed." },
				{ category = "Webhook", name = "Hero Roll Alerts", description = "Alerts by minimum rarity or odds (1 in X), Huge/Titanic modifiers, and elemental rolls." },
				{ category = "Webhook", name = "Soulstone Trial Alerts", description = "Reports Soul Run loot filtered by selected rarities." },
				{ category = "Webhook", name = "Storm, Krampus & Gear Reroll Alerts", description = "Alerts on active storms, Krampus Raid joins, and equipment reroll stat hits." },
				{ category = "Webhook", name = "Timed Summary Reports", description = "Sends periodic progress summaries at a configurable minute interval." },
				-- Safety
				{ category = "Safety", name = "Multi-Layer Anti-AFK", description = "Prevents idle disconnects cleanly without breaking input." },
				{ category = "Safety", name = "Persistent Auto Hide UI", description = "Boots minimized cleanly with a floating toggle button and saved preference." },
				{ category = "Safety", name = "Auto Execute & Rejoin on Kick", description = "Queues hub reload on server hop/teleport and auto-rejoins after kicks." },
				{ category = "Safety", name = "Timed Rejoin & Server Hop", description = "Scheduled rejoin timer, instant Rejoin, Server Hop, and Low Server hop buttons." },
				{ category = "Safety", name = "Modular FPS Boost & Screen Overlays", description = "Disable scene, battle VFX, damage numbers, roll FX, postFX, terrain, plus White / Black Screen overlays." },
				-- Settings
				{ category = "Settings", name = "Unload Script", description = "Stops all loops, restores FPS/screen overrides, disconnects events, and removes UI cleanly." },
				{ category = "Settings", name = "Interface & Config Profiles", description = "Theme controls and Pluent SaveManager profiles with autoload and autosave." },
				{ category = "Settings", name = "Config Share (PHCFG1)", description = "Copy and import shareable Base64 configs for Discord (auto-excludes webhook, theme, and manager keys)." },
				{ category = "Settings", name = "In-Game PLua Feedback", description = "Send Suggestions or Bug Reports straight to PLua with 60s client cooldown protection." },
			},
		},
		{
			slug = "anime-pixel-legends",
			name = "Anime Pixel Legends",
			universeId = 10774764208,
			placeIds = { 127888232241302 },
			placeNames = { [127888232241302] = "Main" },
			link = "https://www.roblox.com/games/127888232241302/Anime-Pixel-Legends",
			status = "working",
			category = "Anime / Auto Battler",
			version = "v2.2.0",
			keyRequired = true,
			description = "Full automation hub for Anime Pixel Legends with Story/Infinite, Raids, Krampus, World Boss, Boss Rush, Elemental Rush, Arena, Guild Check-In, Smart Combat & Gear Abilities, Summon, Pets & Charm Capsules, Grade-Protected Gear & Awakening, Crests, Tavern, Ramen, Pixelmas, Drop Feed, Webhooks, FPS Boost, and Safety Suite.",
			features = {
				{ category = "Modes", name = "Live Status & Timers", description = "Active mode, level, wave/best, gems, ore, crest tokens, awakening stones, drop count, World Boss & Free x10 timers." },
				{ category = "Modes", name = "Auto Story & Infinite", description = "Normal to Abyss difficulty, Push Next / Repeat / Infinite Only, chapter/stage picker, and wave reset." },
				{ category = "Modes", name = "Auto Raid & Krampus Solo", description = "Dynamic boss portraits, Normal to Abyss difficulty, auto replay, and solo winter raid support." },
				{ category = "Modes", name = "Bosses, Rush & Arena", description = "Auto World Boss, Secret Boss, Boss Rush, Elemental Rush (single or cycle all), and lowest-power Arena." },
				{ category = "Modes", name = "Guild Actions & Daily Check-In", description = "Auto Guild Check-In & Chest, Daily Check-In, Start Guild Boss, Claim Boss Loot, Claim Guild Chest, and Open Guild Bag." },
				{ category = "Combat", name = "Smart Combat & Auto Gear Abilities", description = "1x/2x/3x speed, Smart Auto Specials, Auto Gear Abilities, Target Priority, fixed Auto Revive, and Force Resync." },
				{ category = "Summon", name = "Fighter Summons", description = "Auto Free x10, dynamic banners (incl. Masks and Reapers), x1/x10/x50 pulls, gem reserve, and skip/hide animations." },
				{ category = "Summon", name = "Pets, Eggs & Charm Capsules", description = "Auto Hatch Pet/Beast/Winter eggs, Auto Open Charm Capsules (Magic Knights & Christmas), rarity & shiny locking, and safe auto-sell." },
				{ category = "Upgrades", name = "Gear, Roll-Grade Protection & Native Auto-Salvage", description = "Auto salvage unlocked gear with X/S/A/B/C/D roll-grade protection, Sync Native Auto-Salvage, and auto upgrade equipped gear." },
				{ category = "Upgrades", name = "Crest Roller", description = "Team fighter crest auto-roller with min rarity stop and native crestSkip sync." },
				{ category = "Upgrades", name = "Tavern, Ramen & Team Awakening", description = "Auto collect & send tavern, reroll board, ramen auto cook/eat, team dupe merge, and Awaken Ready Team (Medals, Gems & Stones)." },
				{ category = "Events", name = "Pixelmas & Live Seasonal Token Shops", description = "Auto claim Pixelmas quests, open Frost Crystals, daily stock buyer, live Arena & Guild token shops with stock/coin checks." },
				{ category = "Events", name = "Rewards, VIP XP, Index & Codes", description = "Auto claim All/Offline/Daily/Group/Item Index/Daily VIP XP rewards plus custom and bulk code redeemer." },
				{ category = "Drops", name = "Drop Feed & Discord Webhook", description = "Bottom-right rarity-tinted drop cards (with roll grade tags) and rate-limited Discord webhook alerts with timed reports." },
				{ category = "Performance", name = "FPS Boost & Screen Overlays", description = "Game-specific reversible FPS boost plus White/Black Screen overlays (3D off)." },
				{ category = "Settings", name = "Safety, Config Share & Feedback", description = "Anti AFK (20m + 18m timer), Auto Hide UI, Auto Rejoin, Server Hop, PHCFG1 Config Share, and PLua Feedback." },
			},
		},
		{
			slug = "steal-an-anime-pack",
			name = "Steal an Anime Pack",
			universeId = 10701622575,
			placeIds = { 133151378618377 },
			placeNames = { [133151378618377] = "Main" },
			link = "https://www.roblox.com/games/133151378618377/Steal-an-Anime-Pack",
			status = "working",
			category = "Anime / Tycoon / RNG",
			version = "v1.1.4",
			keyRequired = true,
			description = "Full automation hub for Steal an Anime Pack (Update 6.5) with Anti-Snapback Auto Steal (17 Stages, 21 Rarities, 12 Mutations), Krampus Raid & Summon (Key Deposits & 6-Part Tracker), Boundless Craft & Fragment Exchange, Christmas Grades & Traits, Unit Awakenings, Size & DNA Modifiers, Treadmill Boost, Towers, Smart Auto Sell/Lock, 27 Promo Codes, ESP, Drop Feed, Webhooks, Config Share & Reversible FPS Boost.",
			features = {
				{ category = "Farm", name = "Live Session & Economy Card", description = "Compact colorized card with Active Mode, Uptime, Cash/Income/s, Speed/Gems/Souls/Magic Gems/Snowflakes, Progression (incl. Krampus Parts x/6), and Coach Shop restock countdown." },
				{ category = "Farm", name = "Auto Steal Packs & Enemy Avoidance", description = "Anti-snapback Safe Step & Walk movement, Return Target, Enemy Avoidance modes, 17 stages, 21 rarities, 13 size tiers, 12 mutations (incl. Christmas & Krampus), weight/distance filters, and priority sorting." },
				{ category = "Farm", name = "Event Farming, Krampus Raid, Treadmill & Towers", description = "Auto Mutated Packs, Dragon Balls, Dragon Event, Shenron, Christmas Gifts, Krampus Key Auto-Deposit (with Keep Rare+ L8+ guard), Auto Summon Krampus (6 Parts), Auto Treadmill with Boost token responder, and Auto Tower Farm (Stage1–Stage11)." },
				{ category = "Packs", name = "Pack Management, Smart Auto Sell & Auto Lock", description = "Auto Place (valid AnimeArea + priority), Auto Open, TimeSkip, Equip Best Units/Gear, Smart Auto Sell & Auto Lock with rarity, size, income, weight, mutation, trait & grade rules." },
				{ category = "Summon", name = "Summon, Boundless Craft, Christmas Rerolls & Awakenings", description = "Live Summon balances/pities, Auto Summon (+ Divinity Spins), Boundless Craft Spin & Old Fragment Exchange, Standard & Christmas Trait/Grade Rerollers (Snowflakes & Magic Gems up to Ice x2222), Unit Awakening (Divinity+), and Size/DNA Modifiers." },
				{ category = "Upgrades", name = "Core Upgrades, Auras, Coaches & 27 Promo Codes", description = "Keep Cash Reserve, Auto Treadmill/Base/Hatch Luck/Rebirth, Cash Auras (#1–#29), Rotating Cash Coaches (#1–#26), Daily/FreeGift/Offline/Index claimers (incl. Christmas & Krampus), and 27 Active Codes (incl. 11 Update 6.5 codes)." },
				{ category = "World", name = "Pack ESP, Player ESP, Teleports & Saved Positions", description = "Customizable Pack ESP (Highlight/Tag modes + distance cap), colored Player ESP, Landmark (incl. Krampus Portal)/Stage/Player teleports, persistent Saved Position + Auto Return, and Hide Title." },
				{ category = "Alerts", name = "Drop Feed Overlay & Discord Webhooks", description = "Customizable slide-in drop cards (position, max stack, duration, rarity/mutation filters) and rate-limited Discord Webhooks with Ping ID, Embed Color, thumbnails, and timed stat reports." },
				{ category = "Settings", name = "Safety, FPS Boost, Config Share & Feedback", description = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Server Hop/Low Hop, reversible FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config profiles." },
			},
		},
		{
			slug = "snipe-for-animals",
			name = "Snipe For Animals",
			universeId = 10776692342,
			placeIds = { 134649509355224 },
			placeNames = { [134649509355224] = "Main" },
			link = "https://www.roblox.com/games/134649509355224/Snipe-For-Animals",
			status = "working",
			category = "Simulator / Hunting",
			version = "v1.2.0",
			keyRequired = true,
			description = "Full automation hub for Snipe For Animals with Safe Human Auto Snipe, Lucky Snipe Gate, Smart Targeting & Filters, Aim Assist (Soft/Snap), World ESP, Safe Tap AFK Dummy Training, 4-Phase Smart Cycle, ROI Optimizer, 7-Layer Protected Smart Auto Sell, Eggs & Hats, Treasure Chest & Gold Dragon Boss (Vault + Plaza), Daily Quests (Bounty Hunter), Gold Mine Rift & Goblin Altar, Goblin King Boss, Gun Game Arena, 14 Verified Promo Codes, Top-Right Catch Drop Banners, Discord Webhooks, Config Share & 14-Target Reversible FPS Boost.",
			features = {
				{ category = "Snipe", name = "Live Telemetry & Pause All", description = "Real-time colorized phase/gun/range/money/herd/chest/rift telemetry, live Admin Boosts readout, and Pause All button." },
				{ category = "Snipe", name = "Auto Snipe & Lucky Snipe Gate", description = "Active Target readout, Safe Human / Adaptive Fast / Manual Cooldown pacing with server refusal adaptive backoff, Shooting Line pin, Auto Hold Gun, 8s WASD pause, Focus Best, Catch Best Once, and Lucky Snipe tier/mutation/size/odds/index gates." },
				{ category = "Snipe", name = "Targeting Priority, Filters, Aim Assist & World ESP", description = "7 priority modes, stage/tier/mutation/size/odds/species filters, Auto Max Scope Zoom, Manual RMB Aim Assist (Soft/Snap + strength), Rare Target in Range alerts, and Highlight/Billboard/Range Edge ESP." },
				{ category = "Training", name = "AFK Dummy Training & 4-Phase Smart Cycle", description = "Auto Train Dummy with safe tap-button AFK Boost, stage/points stop targets, reserve-protected Dummy Upgrades, 4-phase Smart Cycle (Train First / Hunt First / Chores First), 6 event preemption gates (incl. Treasure Chest / Dragon), phase-aware trails, and ROI Progression Optimizer." },
				{ category = "Pets & Farm", name = "Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns", description = "Auto Equip Best, Auto Claim Offline, 4 Smart Auto Sell modes with 7 layered protections, Auto Favorite rules, Auto Place/Hatch Eggs, Auto Hat Best Pets, Auto Buy/Equip Guns, Fence Upgrades, and Farm/Shop teleports." },
				{ category = "Events", name = "Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses", description = "Full Treasure Chest Vault & Plaza Gold Dragon automation (3x Head crits, Mash, hazard dodge & prison rescue), Daily Quests (Bounty Hunter) auto-claim & daily free reroll, Gold Mine Rift, Goblin Gold shop & Auto Collect Goblin Altar, Goblin King Boss, Gun Game Arena, Animal Index Trails, Free Chest, 14 verified promo codes + custom code, and equip-only Gun/Scope Skins." },
				{ category = "Visuals", name = "Catch Drop Banners, Docked Status Pill & Discord Webhooks", description = "Non-overlapping top-right Catch Drop Banners with 2D creature portraits, compact bottom-center Docked Status Pill, live Boosts & Weather card, and rate-limited Discord Webhooks with catch/event/summary alerts." },
				{ category = "Settings", name = "Feedback, Safety, 14-Target FPS Boost & Config Sharing", description = "In-game Feedback, Auto Execute, Auto Hide UI, Anti AFK, Auto Rejoin, Pause >1 Player, Timed Rejoin, 2x2 Rejoin/Server Hop/Low Hop/Unload buttons, 14-target reversible FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config profiles." },
			},
		},
		{
			slug = "anime-power-2",
			name = "Anime Power 2",
			universeId = 10772791089,
			placeIds = { 139459810995572 },
			placeNames = { [139459810995572] = "Main" },
			link = "https://www.roblox.com/games/139459810995572/Anime-Power-2",
			status = "working",
			category = "Anime / Simulator",
			version = "v2.0.0",
			keyRequired = true,
			description = "Full Pluent v2.1 hub for Anime Power 2 with Dedicated Drag-and-Drop Priority Tab (Feature, Coin Spending & Gamemode Priority), Live Data Tables (Active Quests, Star Info, Recent Hatches, Gacha Info), Draggable Mob & Quest Priority, Max Kill Time auto-skip, Auto Daily Quest, Hide Summon/Roll/Popup Animations, Dungeons & Frooze Raid Arbiter, Best Unlocked Star Summon, Never Fuse / Never Delete shields, World Gachas, Artifacts Crafting, Multi-Webhooks & Config Share.",
			features = {
				{ category = "Farm", name = "Auto Click, Auto Farm, Max Kill Time & Mob Priority", description = "4-island farming (26 enemies w/ real icons & difficulty colors), Max Kill Time stuck-mob auto-skip, draggable zone-reactive Mob Priority, Tween/Walk/Teleport, Perfect Position, Hover Farm & Auto Cast Abilities." },
				{ category = "Farm", name = "Live Quests Table, Draggable Quest Priority & Upgrades", description = "Live Active Quests table, draggable Quest Priority, Auto Main/Trainer/Side/Secret/Daily Quests, Zone Unlock/Travel, Holy/Ki/Cursed progressions, Rank Up w/ Pause In Gamemodes, Level Stats, Auto Attack upgrades & Best Team/Powers." },
				{ category = "Modes", name = "Dungeon & Frooze Raid Arbiter", description = "Scheduled Easy/Med/Hard dungeons w/ room caps & timing slots, Frooze Raid w/ Open Raids With Keys toggle, key reserve & wave cap, stuck watchdog, and Snapshot & Restore." },
				{ category = "Summon", name = "Star Info, Recent Hatches, Gacha Info & Swords", description = "Best Unlocked star zone, live Star Info & Recent Hatches tables, Never Fuse shield, Gacha Zones filter, Skip When Best Owned, live Gacha Info table, Hide Summon/Roll/Drop Popups, Delete Weaker Swords When Full w/ Never Delete & native Sword Auto-Delete." },
				{ category = "Priority", name = "Drag-and-Drop Feature, Coin & Gamemode Priority", description = "Dedicated Priority tab with press-and-hold drag reordering for Feature Priority (Gamemodes/Quests/Auto Farm), Coin Spending Priority (Stars/Upgrades), Gamemode Priority, bidirectional preemption & Master Pause." },
				{ category = "Shop", name = "Merchants, Gear, Artifacts, Mounts & Potion Freeze", description = "Real-icon Merchant & Black Market buyers, Best Gear/Aura/Avatar/Skin/Title equip, Artifacts Crafting, Mounts & Flight, 18 Tier I-III Potions & Gamemode Potion Freeze." },
				{ category = "World", name = "Saved Position, Teleports, Remote Systems & Anim Speed", description = "Per-account anchor + Auto Return, 6 quick teleports, 16-menu Remote Systems Opener w/ [MAX] tracker, opt-in Animation Speed & Auto Discovery." },
				{ category = "Rewards", name = "Quests/Inbox Claims & Multi-Webhooks", description = "Auto claim Quests & Inbox gifts (omits built-in AUTO Daily/Playtime/Achievements/Chests) plus granular per-category Discord Webhook routing." },
				{ category = "Settings", name = "Feedback, Safety, FPS Boost & Config Share", description = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop, reversible FPS Boost, White/Black Screen & PHCFG1 Config Share." },
			},
		},
		{
			slug = "heaven-incremental",
			name = "Heaven Incremental",
			universeId = 10772623146,
			placeIds = { 90511332275365 },
			placeNames = { [90511332275365] = "Main" },
			link = "https://www.roblox.com/games/90511332275365/Heaven-Incremental",
			status = "working",
			category = "Incremental / Simulator",
			version = "v1.2.1",
			keyRequired = true,
			description = "Full Pluent v1.0 hub for Heaven Incremental with Smart Rotation Scheduler, Auto Climb Bridge, Upgrade Boards & Trees, Blood Contract, 13-Mine Crystal Farming, Soul Pit, Blood Pearl & Weak Spots, Midnight Vigil & Wraiths, Title Altar, Rebirth, Blood Moon Event, Drop Cards, Config Share & Reversible FPS Boost.",
			features = {
				{ category = "Upgrades", name = "Live Status & Smart Rotation", description = "Colorized Energy/s parity, Bridge height, layer-aware currencies, Smart Rotation dwell scheduler, and Pause All / Turn All Off." },
				{ category = "Upgrades", name = "Bridge, Boards, Trees & Blood Contract", description = "Burst Auto Climb Bridge, Auto Unlock Areas, Upgrade Boards/Trees w/ reserve & Hardcore support, and Stocked Blood Contract w/ Energy Hold." },
				{ category = "Grind", name = "13-Mine Crystals, Soul Pit & Blood Pearl", description = "Smart/Highest/Selected Crystal mining, 5/s standalone Auto Click, Soul Pit sweep & Frenzy, 5/s Blood Pearl, Weak Spots & Blood Bath." },
				{ category = "Grind", name = "Midnight Vigil, Wraiths, Cemetery & Endgame", description = "Batched 20/s Vigil clicks, Wraiths & Jar binding, Cemetery shoot, Deep Learning research, Pearl Forge, Witch Brew/Energyfy & Midnight Shop." },
				{ category = "Titles & Progress", name = "Title Altar, Rebirth & Blood Moon", description = "Background Title rolling w/ Luck Share, multi-slot Best Title equip, Auto Rebirth, Spiritfication, Everlasting Keys, Boss Prep & Blood Moon Event." },
				{ category = "Rewards & Alerts", name = "Free Rewards, Potions, Drop Cards & Webhooks", description = "Daily/Gift/Free Board/Spins/Teddies claimers, all 6 Potions, World Teleports, top-right rare title drop cards & FIFO Discord Webhooks." },
				{ category = "Settings", name = "Feedback, Safety, FPS Boost & Config Share", description = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop, reversible 6-target FPS Boost, White/Black Screen & PHCFG1 Config Share." },
			},
		},
	},
}

end)()

local KNOWLEDGE = {
	{
		id = "KB-0001",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Auto Roll",
		d = "Fast Roll (cooldown-aware remote rolling) and native Game Auto toggle.",
		k = "auto roll your heroes rolling fast cooldown aware remote native game toggle",
		a = {
			"Auto Roll",
			"Roll",
			"Rolling Auto Roll",
			"Roll Your Heroes Auto Roll",
		},
		kw = {
			"auto",
			"roll",
			"your",
			"heroes",
			"rolling",
			"fast",
			"cooldown",
			"aware",
			"remote",
			"native",
			"game",
			"toggle",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Auto Roll\".",
			"Set its options for your goal (keywords: auto, roll, your, heroes, rolling, fast).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, roll, your, heroes, rolling, fast, cooldown, aware. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : auto, roll, your, heroes, rolling, fast, cooldown, aware. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Smart Auto Sell",
			"Grade & Trait Protection",
			"Keep Favorites & Modifiers",
		},
	},

	{
		id = "KB-0002",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Smart Auto Sell",
		d = "Filters by manual odds cutoff, strongest hero, or weakest team slot with max rarity and"
			.. " element limits.",
		k = "smart auto sell roll your heroes rolling filters manual odds cutoff strongest hero weakest"
			.. " team slot max rarity element limits",
		a = {
			"Smart Auto Sell",
			"Rolling Smart Auto Sell",
			"Roll Your Heroes Smart Auto Sell",
		},
		kw = {
			"smart",
			"auto",
			"sell",
			"roll",
			"your",
			"heroes",
			"rolling",
			"filters",
			"manual",
			"odds",
			"cutoff",
			"strongest",
			"hero",
			"weakest",
			"team",
			"slot",
			"max",
			"rarity",
			"element",
			"limits",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Smart Auto Sell\".",
			"Set its options for your goal (keywords: smart, auto, sell, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"smart\".",
		},
		noteEn = "Best for: smart, auto, sell, roll, your, heroes, rolling, filters. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : smart, auto, sell, roll, your, heroes, rolling, filters. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Grade & Trait Protection",
			"Keep Favorites & Modifiers",
		},
	},

	{
		id = "KB-0003",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Grade & Trait Protection",
		d = "Protects selected Grades and Traits from being auto-sold.",
		k = "grade trait protection roll your heroes rolling protects selected grades traits auto sold",
		a = {
			"Grade & Trait Protection",
			"Rolling Grade & Trait Protection",
			"Roll Your Heroes Grade & Trait Protection",
			"Grade and Trait Protection",
		},
		kw = {
			"grade",
			"trait",
			"protection",
			"roll",
			"your",
			"heroes",
			"rolling",
			"protects",
			"selected",
			"grades",
			"traits",
			"auto",
			"sold",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Grade & Trait Protection\".",
			"Set its options for your goal (keywords: grade, trait, protection, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"grade\".",
		},
		noteEn = "Best for: grade, trait, protection, roll, your, heroes, rolling, protects. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : grade, trait, protection, roll, your, heroes, rolling, protects. Jeu : Roll"
			.. " Your Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Keep Favorites & Modifiers",
		},
	},

	{
		id = "KB-0004",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Keep Favorites & Modifiers",
		d = "Protects equipped team, favorite heroes, and Huge / Titanic modifiers.",
		k = "keep favorites modifiers roll your heroes rolling protects equipped team favorite huge"
			.. " titanic",
		a = {
			"Keep Favorites & Modifiers",
			"Rolling Keep Favorites & Modifiers",
			"Roll Your Heroes Keep Favorites & Modifiers",
			"Keep Favorites and Modifiers",
		},
		kw = {
			"keep",
			"favorites",
			"modifiers",
			"roll",
			"your",
			"heroes",
			"rolling",
			"protects",
			"equipped",
			"team",
			"favorite",
			"huge",
			"titanic",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Keep Favorites & Modifiers\".",
			"Set its options for your goal (keywords: keep, favorites, modifiers, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"keep\".",
		},
		noteEn = "Best for: keep, favorites, modifiers, roll, your, heroes, rolling, protects. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : keep, favorites, modifiers, roll, your, heroes, rolling, protects. Jeu : Roll"
			.. " Your Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0005",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Auto Fuse & Auto Buy Dice",
		d = "Automatically fuses duplicate heroes and purchases dice.",
		k = "auto fuse buy dice roll your heroes rolling automatically fuses duplicate purchases",
		a = {
			"Auto Fuse & Auto Buy Dice",
			"Fuse & Auto Buy Dice",
			"Rolling Auto Fuse & Auto Buy Dice",
			"Roll Your Heroes Auto Fuse & Auto Buy Dice",
			"Auto Fuse and Auto Buy Dice",
		},
		kw = {
			"auto",
			"fuse",
			"buy",
			"dice",
			"roll",
			"your",
			"heroes",
			"rolling",
			"automatically",
			"fuses",
			"duplicate",
			"purchases",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Auto Fuse & Auto Buy Dice\".",
			"Set its options for your goal (keywords: auto, fuse, buy, dice, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, fuse, buy, dice, roll, your, heroes, rolling. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : auto, fuse, buy, dice, roll, your, heroes, rolling. Jeu : Roll Your Heroes."
			.. " Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0006",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Rare Drop Banners",
		d = "Displays on-screen catch banners for rare hero rolls.",
		k = "rare drop banners roll your heroes rolling displays screen catch hero rolls",
		a = {
			"Rare Drop Banners",
			"Rolling Rare Drop Banners",
			"Roll Your Heroes Rare Drop Banners",
		},
		kw = {
			"rare",
			"drop",
			"banners",
			"roll",
			"your",
			"heroes",
			"rolling",
			"displays",
			"screen",
			"catch",
			"hero",
			"rolls",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Rare Drop Banners\".",
			"Set its options for your goal (keywords: rare, drop, banners, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"rare\".",
		},
		noteEn = "Best for: rare, drop, banners, roll, your, heroes, rolling, displays. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : rare, drop, banners, roll, your, heroes, rolling, displays. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0007",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Event Max-Luck Roll",
		d = "Monitors selected storms, pauses normal Auto Roll / Game Auto / Auto Equip, rolls at max"
			.. " luck, and restores previous state when the event ends.",
		k = "event max luck roll your heroes rolling monitors selected storms pauses normal auto game"
			.. " equip rolls restores previous state when ends",
		a = {
			"Event Max-Luck Roll",
			"Rolling Event Max-Luck Roll",
			"Roll Your Heroes Event Max-Luck Roll",
		},
		kw = {
			"event",
			"max",
			"luck",
			"roll",
			"your",
			"heroes",
			"rolling",
			"monitors",
			"selected",
			"storms",
			"pauses",
			"normal",
			"auto",
			"game",
			"equip",
			"rolls",
			"restores",
			"previous",
			"state",
			"when",
			"ends",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Event Max-Luck Roll\".",
			"Set its options for your goal (keywords: event, max, luck, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"event\".",
		},
		noteEn = "Best for: event, max, luck, roll, your, heroes, rolling, monitors. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : event, max, luck, roll, your, heroes, rolling, monitors. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0008",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Target Events Multi-Select",
		d = "Pick Voidstorm, Acidstorm, Icestorm, Firestorm, Soulstorm, Traitstorm, Gemstorm, or 10x Soul"
			.. " Storm (prioritizes Voidstorm).",
		k = "target events multi select roll your heroes rolling pick voidstorm acidstorm icestorm"
			.. " firestorm soulstorm traitstorm gemstorm 10x soul storm prioritizes",
		a = {
			"Target Events Multi-Select",
			"Rolling Target Events Multi-Select",
			"Roll Your Heroes Target Events Multi-Select",
		},
		kw = {
			"target",
			"events",
			"multi",
			"select",
			"roll",
			"your",
			"heroes",
			"rolling",
			"pick",
			"voidstorm",
			"acidstorm",
			"icestorm",
			"firestorm",
			"soulstorm",
			"traitstorm",
			"gemstorm",
			"10x",
			"soul",
			"storm",
			"prioritizes",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Target Events Multi-Select\".",
			"Set its options for your goal (keywords: target, events, multi, select, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"target\".",
		},
		noteEn = "Best for: target, events, multi, select, roll, your, heroes, rolling. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : target, events, multi, select, roll, your, heroes, rolling. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0009",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Best Luck Trinkets",
		d = "Equips top passive luck trinkets during events and restores previous slots afterward.",
		k = "best luck trinkets roll your heroes rolling equips top passive during events restores"
			.. " previous slots afterward",
		a = {
			"Best Luck Trinkets",
			"Rolling Best Luck Trinkets",
			"Roll Your Heroes Best Luck Trinkets",
		},
		kw = {
			"best",
			"luck",
			"trinkets",
			"roll",
			"your",
			"heroes",
			"rolling",
			"equips",
			"top",
			"passive",
			"during",
			"events",
			"restores",
			"previous",
			"slots",
			"afterward",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Best Luck Trinkets\".",
			"Set its options for your goal (keywords: best, luck, trinkets, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"best\".",
		},
		noteEn = "Best for: best, luck, trinkets, roll, your, heroes, rolling, equips. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : best, luck, trinkets, roll, your, heroes, rolling, equips. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0010",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Sync Charged / Destiny Rolls",
		d = "Aligns 10th, 15th, 20th, and 25th roll trinket bonuses (Fate Dice, Chuubrry's Lucky Charm,"
			.. " Charged Dice, The Last Die).",
		k = "sync charged destiny rolls roll your heroes rolling aligns 10th 15th 20th 25th trinket"
			.. " bonuses fate dice chuubrry lucky charm last die",
		a = {
			"Sync Charged / Destiny Rolls",
			"Rolling Sync Charged / Destiny Rolls",
			"Roll Your Heroes Sync Charged / Destiny Rolls",
		},
		kw = {
			"sync",
			"charged",
			"destiny",
			"rolls",
			"roll",
			"your",
			"heroes",
			"rolling",
			"aligns",
			"10th",
			"15th",
			"20th",
			"25th",
			"trinket",
			"bonuses",
			"fate",
			"dice",
			"chuubrry",
			"lucky",
			"charm",
			"last",
			"die",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Sync Charged / Destiny Rolls\".",
			"Set its options for your goal (keywords: sync, charged, destiny, rolls, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"sync\".",
		},
		noteEn = "Best for: sync, charged, destiny, rolls, roll, your, heroes, rolling. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : sync, charged, destiny, rolls, roll, your, heroes, rolling. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0011",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Auto Luck & Speed Potions (Event)",
		d = "Uses highest-duration Luck and Speed potions (Big -> Medium -> Small) during active events.",
		k = "auto luck speed potions event roll your heroes rolling uses highest duration big medium"
			.. " small during active events",
		a = {
			"Auto Luck & Speed Potions (Event)",
			"Luck & Speed Potions (Event)",
			"Auto Luck & Speed Potions",
			"Rolling Auto Luck & Speed Potions (Event)",
			"Roll Your Heroes Auto Luck & Speed Potions (Event)",
			"Auto Luck and Speed Potions (Event)",
		},
		kw = {
			"auto",
			"luck",
			"speed",
			"potions",
			"event",
			"roll",
			"your",
			"heroes",
			"rolling",
			"uses",
			"highest",
			"duration",
			"big",
			"medium",
			"small",
			"during",
			"active",
			"events",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Auto Luck & Speed Potions (Event)\".",
			"Set its options for your goal (keywords: auto, luck, speed, potions, event, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, luck, speed, potions, event, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : auto, luck, speed, potions, event, roll, your, heroes. Jeu : Roll Your Heroes."
			.. " Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0012",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Remove Luck Cap (Event)",
		d = "Unlocks game luckCap to Max during events and restores your previous setting afterward.",
		k = "remove luck cap event roll your heroes rolling unlocks game luckcap max during events"
			.. " restores previous setting afterward",
		a = {
			"Remove Luck Cap (Event)",
			"Remove Luck Cap",
			"Rolling Remove Luck Cap (Event)",
			"Roll Your Heroes Remove Luck Cap (Event)",
		},
		kw = {
			"remove",
			"luck",
			"cap",
			"event",
			"roll",
			"your",
			"heroes",
			"rolling",
			"unlocks",
			"game",
			"luckcap",
			"max",
			"during",
			"events",
			"restores",
			"previous",
			"setting",
			"afterward",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Remove Luck Cap (Event)\".",
			"Set its options for your goal (keywords: remove, luck, cap, event, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"remove\".",
		},
		noteEn = "Best for: remove, luck, cap, event, roll, your, heroes, rolling. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : remove, luck, cap, event, roll, your, heroes, rolling. Jeu : Roll Your Heroes."
			.. " Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0013",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Pause Auto Prestige (Event)",
		d = "Prevents Auto Prestige from interrupting active max-luck event rolls.",
		k = "pause auto prestige event roll your heroes rolling prevents interrupting active max luck"
			.. " rolls",
		a = {
			"Pause Auto Prestige (Event)",
			"Pause Auto Prestige",
			"Rolling Pause Auto Prestige (Event)",
			"Roll Your Heroes Pause Auto Prestige (Event)",
		},
		kw = {
			"pause",
			"auto",
			"prestige",
			"event",
			"roll",
			"your",
			"heroes",
			"rolling",
			"prevents",
			"interrupting",
			"active",
			"max",
			"luck",
			"rolls",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Pause Auto Prestige (Event)\".",
			"Set its options for your goal (keywords: pause, auto, prestige, event, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"pause\".",
		},
		noteEn = "Best for: pause, auto, prestige, event, roll, your, heroes, rolling. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : pause, auto, prestige, event, roll, your, heroes, rolling. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0014",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Clovers Auto-Buy (1B / 1T Luck)",
		d = "Optional Ticket Shop auto-buy for Lucky Clover (1B Luck) and Blessed Clover (1T Luck) synced"
			.. " to charged or every roll.",
		k = "clovers auto buy luck roll your heroes rolling optional ticket shop lucky clover blessed"
			.. " synced charged every",
		a = {
			"Clovers Auto-Buy (1B / 1T Luck)",
			"Clovers Auto-Buy",
			"Rolling Clovers Auto-Buy (1B / 1T Luck)",
			"Roll Your Heroes Clovers Auto-Buy (1B / 1T Luck)",
		},
		kw = {
			"clovers",
			"auto",
			"buy",
			"luck",
			"roll",
			"your",
			"heroes",
			"rolling",
			"optional",
			"ticket",
			"shop",
			"lucky",
			"clover",
			"blessed",
			"synced",
			"charged",
			"every",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Clovers Auto-Buy (1B / 1T Luck)\".",
			"Set its options for your goal (keywords: clovers, auto, buy, luck, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"clovers\".",
		},
		noteEn = "Best for: clovers, auto, buy, luck, roll, your, heroes, rolling. Game: Roll Your Heroes."
			.. " Section: Rolling.",
		noteFr = "Idéal pour : clovers, auto, buy, luck, roll, your, heroes, rolling. Jeu : Roll Your Heroes."
			.. " Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0015",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Event Auto Sell Protection",
		d = "Protect all elementals while keeping the bag free, pause Auto Sell completely, or keep your"
			.. " server rule during events.",
		k = "event auto sell protection roll your heroes rolling protect all elementals while keeping bag"
			.. " free pause completely keep server rule during events",
		a = {
			"Event Auto Sell Protection",
			"Rolling Event Auto Sell Protection",
			"Roll Your Heroes Event Auto Sell Protection",
		},
		kw = {
			"event",
			"auto",
			"sell",
			"protection",
			"roll",
			"your",
			"heroes",
			"rolling",
			"protect",
			"all",
			"elementals",
			"while",
			"keeping",
			"bag",
			"free",
			"pause",
			"completely",
			"keep",
			"server",
			"rule",
			"during",
			"events",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Event Auto Sell Protection\".",
			"Set its options for your goal (keywords: event, auto, sell, protection, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"event\".",
		},
		noteEn = "Best for: event, auto, sell, protection, roll, your, heroes, rolling. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : event, auto, sell, protection, roll, your, heroes, rolling. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0016",
		g = "roll-your-heroes",
		c = "Rolling",
		n = "Auto-Favorite Rolled Heroes",
		d = "Auto-favorites event element rolls, any elemental, Rare+, or all rolled heroes during active"
			.. " events.",
		k = "auto favorite rolled heroes roll your rolling favorites event element rolls any elemental"
			.. " rare all during active events",
		a = {
			"Auto-Favorite Rolled Heroes",
			"Rolling Auto-Favorite Rolled Heroes",
			"Roll Your Heroes Auto-Favorite Rolled Heroes",
		},
		kw = {
			"auto",
			"favorite",
			"rolled",
			"heroes",
			"roll",
			"your",
			"rolling",
			"favorites",
			"event",
			"element",
			"rolls",
			"any",
			"elemental",
			"rare",
			"all",
			"during",
			"active",
			"events",
		},
		s = {
			"Open the Rolling section in Roll Your Heroes.",
			"Find and enable \"Auto-Favorite Rolled Heroes\".",
			"Set its options for your goal (keywords: auto, favorite, rolled, heroes, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, favorite, rolled, heroes, roll, your, rolling, favorites. Game: Roll Your"
			.. " Heroes. Section: Rolling.",
		noteFr = "Idéal pour : auto, favorite, rolled, heroes, roll, your, rolling, favorites. Jeu : Roll Your"
			.. " Heroes. Section : Rolling.",
		rel = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
		},
	},

	{
		id = "KB-0017",
		g = "roll-your-heroes",
		c = "Equip Modes",
		n = "Auto Equip Master",
		d = "Manages Equipment, Trinkets, and Heroes with cooldown slider and one-click Equip Now.",
		k = "auto equip master roll your heroes modes manages equipment trinkets cooldown slider one"
			.. " click now",
		a = {
			"Auto Equip Master",
			"Equip Master",
			"Equip Modes Auto Equip Master",
			"Roll Your Heroes Auto Equip Master",
		},
		kw = {
			"auto",
			"equip",
			"master",
			"roll",
			"your",
			"heroes",
			"modes",
			"manages",
			"equipment",
			"trinkets",
			"cooldown",
			"slider",
			"one",
			"click",
			"now",
		},
		s = {
			"Open the Equip Modes section in Roll Your Heroes.",
			"Find and enable \"Auto Equip Master\".",
			"Set its options for your goal (keywords: auto, equip, master, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, equip, master, roll, your, heroes, modes, manages. Game: Roll Your Heroes."
			.. " Section: Equip Modes.",
		noteFr = "Idéal pour : auto, equip, master, roll, your, heroes, modes, manages. Jeu : Roll Your"
			.. " Heroes. Section : Equip Modes.",
		rel = {
			"Equip Modes & Custom Combo",
			"Keep Favorites in Team",
			"Smart Stage Switch & Event Profiles",
		},
	},

	{
		id = "KB-0018",
		g = "roll-your-heroes",
		c = "Equip Modes",
		n = "Equip Modes & Custom Combo",
		d = "Preset focus modes or custom stat mixes with fallback hero sorting.",
		k = "equip modes custom combo roll your heroes preset focus stat mixes fallback hero sorting",
		a = {
			"Equip Modes & Custom Combo",
			"Equip Modes Equip Modes & Custom Combo",
			"Roll Your Heroes Equip Modes & Custom Combo",
			"Equip Modes and Custom Combo",
		},
		kw = {
			"equip",
			"modes",
			"custom",
			"combo",
			"roll",
			"your",
			"heroes",
			"preset",
			"focus",
			"stat",
			"mixes",
			"fallback",
			"hero",
			"sorting",
		},
		s = {
			"Open the Equip Modes section in Roll Your Heroes.",
			"Find and enable \"Equip Modes & Custom Combo\".",
			"Set its options for your goal (keywords: equip, modes, custom, combo, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"equip\".",
		},
		noteEn = "Best for: equip, modes, custom, combo, roll, your, heroes, preset. Game: Roll Your Heroes."
			.. " Section: Equip Modes.",
		noteFr = "Idéal pour : equip, modes, custom, combo, roll, your, heroes, preset. Jeu : Roll Your"
			.. " Heroes. Section : Equip Modes.",
		rel = {
			"Auto Equip Master",
			"Keep Favorites in Team",
			"Smart Stage Switch & Event Profiles",
		},
	},

	{
		id = "KB-0019",
		g = "roll-your-heroes",
		c = "Equip Modes",
		n = "Keep Favorites in Team",
		d = "Locks favorited heroes into your active team during auto-equip.",
		k = "keep favorites team roll your heroes equip modes locks favorited active during auto",
		a = {
			"Keep Favorites in Team",
			"Equip Modes Keep Favorites in Team",
			"Roll Your Heroes Keep Favorites in Team",
		},
		kw = {
			"keep",
			"favorites",
			"team",
			"roll",
			"your",
			"heroes",
			"equip",
			"modes",
			"locks",
			"favorited",
			"active",
			"during",
			"auto",
		},
		s = {
			"Open the Equip Modes section in Roll Your Heroes.",
			"Find and enable \"Keep Favorites in Team\".",
			"Set its options for your goal (keywords: keep, favorites, team, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"keep\".",
		},
		noteEn = "Best for: keep, favorites, team, roll, your, heroes, equip, modes. Game: Roll Your Heroes."
			.. " Section: Equip Modes.",
		noteFr = "Idéal pour : keep, favorites, team, roll, your, heroes, equip, modes. Jeu : Roll Your"
			.. " Heroes. Section : Equip Modes.",
		rel = {
			"Auto Equip Master",
			"Equip Modes & Custom Combo",
			"Smart Stage Switch & Event Profiles",
		},
	},

	{
		id = "KB-0020",
		g = "roll-your-heroes",
		c = "Equip Modes",
		n = "Smart Stage Switch & Event Profiles",
		d = "Auto-switches to Push mode at target stage, fast-clear drop, or stuck; custom profiles for"
			.. " Storms, Towers, Soul Runs & Krampus Raid.",
		k = "smart stage switch event profiles roll your heroes equip modes auto switches push mode"
			.. " target fast clear drop stuck custom storms towers soul runs",
		a = {
			"Smart Stage Switch & Event Profiles",
			"Equip Modes Smart Stage Switch & Event Profiles",
			"Roll Your Heroes Smart Stage Switch & Event Profiles",
			"Smart Stage Switch and Event Profiles",
		},
		kw = {
			"smart",
			"stage",
			"switch",
			"event",
			"profiles",
			"roll",
			"your",
			"heroes",
			"equip",
			"modes",
			"auto",
			"switches",
			"push",
			"mode",
			"target",
			"fast",
			"clear",
			"drop",
			"stuck",
			"custom",
			"storms",
			"towers",
			"soul",
			"runs",
		},
		s = {
			"Open the Equip Modes section in Roll Your Heroes.",
			"Find and enable \"Smart Stage Switch & Event Profiles\".",
			"Set its options for your goal (keywords: smart, stage, switch, event, profiles, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"smart\".",
		},
		noteEn = "Best for: smart, stage, switch, event, profiles, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Equip Modes.",
		noteFr = "Idéal pour : smart, stage, switch, event, profiles, roll, your, heroes. Jeu : Roll Your"
			.. " Heroes. Section : Equip Modes.",
		rel = {
			"Auto Equip Master",
			"Equip Modes & Custom Combo",
			"Keep Favorites in Team",
		},
	},

	{
		id = "KB-0021",
		g = "roll-your-heroes",
		c = "Equip Modes",
		n = "Loadout Manager",
		d = "Create, wear, update, and delete saved Equipment, Trinket, and Team loadouts.",
		k = "loadout manager roll your heroes equip modes create wear update delete saved equipment"
			.. " trinket team loadouts",
		a = {
			"Loadout Manager",
			"Equip Modes Loadout Manager",
			"Roll Your Heroes Loadout Manager",
		},
		kw = {
			"loadout",
			"manager",
			"roll",
			"your",
			"heroes",
			"equip",
			"modes",
			"create",
			"wear",
			"update",
			"delete",
			"saved",
			"equipment",
			"trinket",
			"team",
			"loadouts",
		},
		s = {
			"Open the Equip Modes section in Roll Your Heroes.",
			"Find and enable \"Loadout Manager\".",
			"Set its options for your goal (keywords: loadout, manager, roll, your, heroes, equip).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"loadout\".",
		},
		noteEn = "Best for: loadout, manager, roll, your, heroes, equip, modes, create. Game: Roll Your"
			.. " Heroes. Section: Equip Modes.",
		noteFr = "Idéal pour : loadout, manager, roll, your, heroes, equip, modes, create. Jeu : Roll Your"
			.. " Heroes. Section : Equip Modes.",
		rel = {
			"Auto Equip Master",
			"Equip Modes & Custom Combo",
			"Keep Favorites in Team",
		},
	},

	{
		id = "KB-0022",
		g = "roll-your-heroes",
		c = "Combat",
		n = "Auto Prestige",
		d = "At Target Stage, When Stuck, Stage or Stuck, or 10x Event Only trigger with manual confirm"
			.. " button.",
		k = "auto prestige roll your heroes combat target stage when stuck 10x event only trigger manual"
			.. " confirm button",
		a = {
			"Auto Prestige",
			"Prestige",
			"Combat Auto Prestige",
			"Roll Your Heroes Auto Prestige",
		},
		kw = {
			"auto",
			"prestige",
			"roll",
			"your",
			"heroes",
			"combat",
			"target",
			"stage",
			"when",
			"stuck",
			"10x",
			"event",
			"only",
			"trigger",
			"manual",
			"confirm",
			"button",
		},
		s = {
			"Open the Combat section in Roll Your Heroes.",
			"Find and enable \"Auto Prestige\".",
			"Set its options for your goal (keywords: auto, prestige, roll, your, heroes, combat).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, prestige, roll, your, heroes, combat, target, stage. Game: Roll Your Heroes."
			.. " Section: Combat.",
		noteFr = "Idéal pour : auto, prestige, roll, your, heroes, combat, target, stage. Jeu : Roll Your"
			.. " Heroes. Section : Combat.",
		rel = {
			"Endless Towers",
			"Soulstone Trials",
			"Soul Storm & 1B Goal Monitor",
		},
	},

	{
		id = "KB-0023",
		g = "roll-your-heroes",
		c = "Combat",
		n = "Endless Towers",
		d = "Auto-climb Goblin, Dungeon, Volcano, Pirate, or Snowy towers with manual enter/leave"
			.. " buttons.",
		k = "endless towers roll your heroes combat auto climb goblin dungeon volcano pirate snowy manual"
			.. " enter leave buttons",
		a = {
			"Endless Towers",
			"Combat Endless Towers",
			"Roll Your Heroes Endless Towers",
		},
		kw = {
			"endless",
			"towers",
			"roll",
			"your",
			"heroes",
			"combat",
			"auto",
			"climb",
			"goblin",
			"dungeon",
			"volcano",
			"pirate",
			"snowy",
			"manual",
			"enter",
			"leave",
			"buttons",
		},
		s = {
			"Open the Combat section in Roll Your Heroes.",
			"Find and enable \"Endless Towers\".",
			"Set its options for your goal (keywords: endless, towers, roll, your, heroes, combat).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"endless\".",
		},
		noteEn = "Best for: endless, towers, roll, your, heroes, combat, auto, climb. Game: Roll Your Heroes."
			.. " Section: Combat.",
		noteFr = "Idéal pour : endless, towers, roll, your, heroes, combat, auto, climb. Jeu : Roll Your"
			.. " Heroes. Section : Combat.",
		rel = {
			"Auto Prestige",
			"Soulstone Trials",
			"Soul Storm & 1B Goal Monitor",
		},
	},

	{
		id = "KB-0024",
		g = "roll-your-heroes",
		c = "Combat",
		n = "Soulstone Trials",
		d = "Auto Soul Run with stone slotting (Best Rarity, Highest Tier, Highest Share %), safety"
			.. " cash-out margin, and auto-close results.",
		k = "soulstone trials roll your heroes combat auto soul run stone slotting best rarity highest"
			.. " tier share safety cash out margin close results",
		a = {
			"Soulstone Trials",
			"Combat Soulstone Trials",
			"Roll Your Heroes Soulstone Trials",
		},
		kw = {
			"soulstone",
			"trials",
			"roll",
			"your",
			"heroes",
			"combat",
			"auto",
			"soul",
			"run",
			"stone",
			"slotting",
			"best",
			"rarity",
			"highest",
			"tier",
			"share",
			"safety",
			"cash",
			"out",
			"margin",
			"close",
			"results",
		},
		s = {
			"Open the Combat section in Roll Your Heroes.",
			"Find and enable \"Soulstone Trials\".",
			"Set its options for your goal (keywords: soulstone, trials, roll, your, heroes, combat).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"soulstone\".",
		},
		noteEn = "Best for: soulstone, trials, roll, your, heroes, combat, auto, soul. Game: Roll Your Heroes."
			.. " Section: Combat.",
		noteFr = "Idéal pour : soulstone, trials, roll, your, heroes, combat, auto, soul. Jeu : Roll Your"
			.. " Heroes. Section : Combat.",
		rel = {
			"Auto Prestige",
			"Endless Towers",
			"Soul Storm & 1B Goal Monitor",
		},
	},

	{
		id = "KB-0025",
		g = "roll-your-heroes",
		c = "Combat",
		n = "Soul Storm & 1B Goal Monitor",
		d = "Tracks scheduled and global 1B Soul Storm Goal progress & alerts on active storms.",
		k = "soul storm goal monitor roll your heroes combat tracks scheduled global progress alerts"
			.. " active storms",
		a = {
			"Soul Storm & 1B Goal Monitor",
			"Combat Soul Storm & 1B Goal Monitor",
			"Roll Your Heroes Soul Storm & 1B Goal Monitor",
			"Soul Storm and 1B Goal Monitor",
		},
		kw = {
			"soul",
			"storm",
			"goal",
			"monitor",
			"roll",
			"your",
			"heroes",
			"combat",
			"tracks",
			"scheduled",
			"global",
			"progress",
			"alerts",
			"active",
			"storms",
		},
		s = {
			"Open the Combat section in Roll Your Heroes.",
			"Find and enable \"Soul Storm & 1B Goal Monitor\".",
			"Set its options for your goal (keywords: soul, storm, goal, monitor, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"soul\".",
		},
		noteEn = "Best for: soul, storm, goal, monitor, roll, your, heroes, combat. Game: Roll Your Heroes."
			.. " Section: Combat.",
		noteFr = "Idéal pour : soul, storm, goal, monitor, roll, your, heroes, combat. Jeu : Roll Your Heroes."
			.. " Section : Combat.",
		rel = {
			"Auto Prestige",
			"Endless Towers",
			"Soulstone Trials",
		},
	},

	{
		id = "KB-0026",
		g = "roll-your-heroes",
		c = "Combat",
		n = "Auto Krampus Raid",
		d = "Joins hourly :15 30s Krampus Raids automatically, yields Towers, equips Krampus profile, and"
			.. " uses best Damage/Speed potions.",
		k = "auto krampus raid roll your heroes combat joins hourly 30s raids automatically yields towers"
			.. " equips profile uses best damage speed potions",
		a = {
			"Auto Krampus Raid",
			"Krampus Raid",
			"Combat Auto Krampus Raid",
			"Roll Your Heroes Auto Krampus Raid",
		},
		kw = {
			"auto",
			"krampus",
			"raid",
			"roll",
			"your",
			"heroes",
			"combat",
			"joins",
			"hourly",
			"30s",
			"raids",
			"automatically",
			"yields",
			"towers",
			"equips",
			"profile",
			"uses",
			"best",
			"damage",
			"speed",
			"potions",
		},
		s = {
			"Open the Combat section in Roll Your Heroes.",
			"Find and enable \"Auto Krampus Raid\".",
			"Set its options for your goal (keywords: auto, krampus, raid, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, krampus, raid, roll, your, heroes, combat, joins. Game: Roll Your Heroes."
			.. " Section: Combat.",
		noteFr = "Idéal pour : auto, krampus, raid, roll, your, heroes, combat, joins. Jeu : Roll Your Heroes."
			.. " Section : Combat.",
		rel = {
			"Auto Prestige",
			"Endless Towers",
			"Soulstone Trials",
		},
	},

	{
		id = "KB-0027",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Auto Level Team",
		d = "Levels team heroes automatically with cooldown slider and Hold Gold for Goblin Trader"
			.. " option.",
		k = "auto level team roll your heroes levels automatically cooldown slider hold gold goblin"
			.. " trader option",
		a = {
			"Auto Level Team",
			"Level Team",
			"Heroes Auto Level Team",
			"Roll Your Heroes Auto Level Team",
		},
		kw = {
			"auto",
			"level",
			"team",
			"roll",
			"your",
			"heroes",
			"levels",
			"automatically",
			"cooldown",
			"slider",
			"hold",
			"gold",
			"goblin",
			"trader",
			"option",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Auto Level Team\".",
			"Set its options for your goal (keywords: auto, level, team, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, level, team, roll, your, heroes, levels, automatically. Game: Roll Your"
			.. " Heroes. Section: Heroes.",
		noteFr = "Idéal pour : auto, level, team, roll, your, heroes, levels, automatically. Jeu : Roll Your"
			.. " Heroes. Section : Heroes.",
		rel = {
			"Auto Upgrade Abilities",
			"Gold Upgrades (12 Branches)",
			"Souls Tree Bulk Buy & Free Reset",
		},
	},

	{
		id = "KB-0028",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Auto Upgrade Abilities",
		d = "Upgrades hero abilities up to your chosen target level.",
		k = "auto upgrade abilities roll your heroes upgrades hero chosen target level",
		a = {
			"Auto Upgrade Abilities",
			"Upgrade Abilities",
			"Heroes Auto Upgrade Abilities",
			"Roll Your Heroes Auto Upgrade Abilities",
		},
		kw = {
			"auto",
			"upgrade",
			"abilities",
			"roll",
			"your",
			"heroes",
			"upgrades",
			"hero",
			"chosen",
			"target",
			"level",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Auto Upgrade Abilities\".",
			"Set its options for your goal (keywords: auto, upgrade, abilities, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, upgrade, abilities, roll, your, heroes, upgrades, hero. Game: Roll Your"
			.. " Heroes. Section: Heroes.",
		noteFr = "Idéal pour : auto, upgrade, abilities, roll, your, heroes, upgrades, hero. Jeu : Roll Your"
			.. " Heroes. Section : Heroes.",
		rel = {
			"Auto Level Team",
			"Gold Upgrades (12 Branches)",
			"Souls Tree Bulk Buy & Free Reset",
		},
	},

	{
		id = "KB-0029",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Gold Upgrades (12 Branches)",
		d = "Auto-buys selected Gold upgrade branches including Damage and Battle Speed.",
		k = "gold upgrades branches roll your heroes auto buys selected upgrade including damage battle"
			.. " speed",
		a = {
			"Gold Upgrades (12 Branches)",
			"Gold Upgrades",
			"Heroes Gold Upgrades (12 Branches)",
			"Roll Your Heroes Gold Upgrades (12 Branches)",
		},
		kw = {
			"gold",
			"upgrades",
			"branches",
			"roll",
			"your",
			"heroes",
			"auto",
			"buys",
			"selected",
			"upgrade",
			"including",
			"damage",
			"battle",
			"speed",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Gold Upgrades (12 Branches)\".",
			"Set its options for your goal (keywords: gold, upgrades, branches, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"gold\".",
		},
		noteEn = "Best for: gold, upgrades, branches, roll, your, heroes, auto, buys. Game: Roll Your Heroes."
			.. " Section: Heroes.",
		noteFr = "Idéal pour : gold, upgrades, branches, roll, your, heroes, auto, buys. Jeu : Roll Your"
			.. " Heroes. Section : Heroes.",
		rel = {
			"Auto Level Team",
			"Auto Upgrade Abilities",
			"Souls Tree Bulk Buy & Free Reset",
		},
	},

	{
		id = "KB-0030",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Souls Tree Bulk Buy & Free Reset",
		d = "Auto-buys selected Souls Tree nodes in bulk and triggers the free 24h Souls reset.",
		k = "souls tree bulk buy free reset roll your heroes auto buys selected nodes triggers 24h",
		a = {
			"Souls Tree Bulk Buy & Free Reset",
			"Heroes Souls Tree Bulk Buy & Free Reset",
			"Roll Your Heroes Souls Tree Bulk Buy & Free Reset",
			"Souls Tree Bulk Buy and Free Reset",
		},
		kw = {
			"souls",
			"tree",
			"bulk",
			"buy",
			"free",
			"reset",
			"roll",
			"your",
			"heroes",
			"auto",
			"buys",
			"selected",
			"nodes",
			"triggers",
			"24h",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Souls Tree Bulk Buy & Free Reset\".",
			"Set its options for your goal (keywords: souls, tree, bulk, buy, free, reset).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"souls\".",
		},
		noteEn = "Best for: souls, tree, bulk, buy, free, reset, roll, your. Game: Roll Your Heroes. Section:"
			.. " Heroes.",
		noteFr = "Idéal pour : souls, tree, bulk, buy, free, reset, roll, your. Jeu : Roll Your Heroes."
			.. " Section : Heroes.",
		rel = {
			"Auto Level Team",
			"Auto Upgrade Abilities",
			"Gold Upgrades (12 Branches)",
		},
	},

	{
		id = "KB-0031",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Auto Use Potions",
		d = "Automatically uses selected standard and rare Tower drop potions.",
		k = "auto potions roll your heroes automatically uses selected standard rare tower drop",
		a = {
			"Auto Use Potions",
			"Use Potions",
			"Heroes Auto Use Potions",
			"Roll Your Heroes Auto Use Potions",
		},
		kw = {
			"auto",
			"potions",
			"roll",
			"your",
			"heroes",
			"automatically",
			"uses",
			"selected",
			"standard",
			"rare",
			"tower",
			"drop",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Auto Use Potions\".",
			"Set its options for your goal (keywords: auto, potions, roll, your, heroes, automatically).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, potions, roll, your, heroes, automatically, uses, selected. Game: Roll Your"
			.. " Heroes. Section: Heroes.",
		noteFr = "Idéal pour : auto, potions, roll, your, heroes, automatically, uses, selected. Jeu : Roll"
			.. " Your Heroes. Section : Heroes.",
		rel = {
			"Auto Level Team",
			"Auto Upgrade Abilities",
			"Gold Upgrades (12 Branches)",
		},
	},

	{
		id = "KB-0032",
		g = "roll-your-heroes",
		c = "Heroes",
		n = "Auto Roll Grades & Traits",
		d = "Target a specific hero or equipped team with dynamic refresh until hitting wanted Grades or"
			.. " Traits.",
		k = "auto roll grades traits your heroes target specific hero equipped team dynamic refresh until"
			.. " hitting wanted",
		a = {
			"Auto Roll Grades & Traits",
			"Roll Grades & Traits",
			"Heroes Auto Roll Grades & Traits",
			"Roll Your Heroes Auto Roll Grades & Traits",
			"Auto Roll Grades and Traits",
		},
		kw = {
			"auto",
			"roll",
			"grades",
			"traits",
			"your",
			"heroes",
			"target",
			"specific",
			"hero",
			"equipped",
			"team",
			"dynamic",
			"refresh",
			"until",
			"hitting",
			"wanted",
		},
		s = {
			"Open the Heroes section in Roll Your Heroes.",
			"Find and enable \"Auto Roll Grades & Traits\".",
			"Set its options for your goal (keywords: auto, roll, grades, traits, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, roll, grades, traits, your, heroes, target, specific. Game: Roll Your"
			.. " Heroes. Section: Heroes.",
		noteFr = "Idéal pour : auto, roll, grades, traits, your, heroes, target, specific. Jeu : Roll Your"
			.. " Heroes. Section : Heroes.",
		rel = {
			"Auto Level Team",
			"Auto Upgrade Abilities",
			"Gold Upgrades (12 Branches)",
		},
	},

	{
		id = "KB-0033",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Auto Fuse Equipment",
		d = "Fast batch fusing up to max tier/rarity while skipping rerolled and loadout gear.",
		k = "auto fuse equipment roll your heroes gear forge fast batch fusing max tier rarity while"
			.. " skipping rerolled loadout",
		a = {
			"Auto Fuse Equipment",
			"Fuse Equipment",
			"Gear & Forge Auto Fuse Equipment",
			"Roll Your Heroes Auto Fuse Equipment",
		},
		kw = {
			"auto",
			"fuse",
			"equipment",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"fast",
			"batch",
			"fusing",
			"max",
			"tier",
			"rarity",
			"while",
			"skipping",
			"rerolled",
			"loadout",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Auto Fuse Equipment\".",
			"Set its options for your goal (keywords: auto, fuse, equipment, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, fuse, equipment, roll, your, heroes, gear, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : auto, fuse, equipment, roll, your, heroes, gear, forge. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
			"Auto Scrap Gear & Stones",
		},
	},

	{
		id = "KB-0034",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Auto Forge Trinkets",
		d = "Forges selected or equipped trinkets at your target shard chance %.",
		k = "auto forge trinkets roll your heroes gear forges selected equipped target shard chance",
		a = {
			"Auto Forge Trinkets",
			"Forge Trinkets",
			"Gear & Forge Auto Forge Trinkets",
			"Roll Your Heroes Auto Forge Trinkets",
		},
		kw = {
			"auto",
			"forge",
			"trinkets",
			"roll",
			"your",
			"heroes",
			"gear",
			"forges",
			"selected",
			"equipped",
			"target",
			"shard",
			"chance",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Auto Forge Trinkets\".",
			"Set its options for your goal (keywords: auto, forge, trinkets, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, forge, trinkets, roll, your, heroes, gear, forges. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : auto, forge, trinkets, roll, your, heroes, gear, forges. Jeu : Roll Your"
			.. " Heroes. Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Scrap Trinkets",
			"Auto Scrap Gear & Stones",
		},
	},

	{
		id = "KB-0035",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Auto Scrap Trinkets",
		d = "Disenchants duplicate trinkets automatically.",
		k = "auto scrap trinkets roll your heroes gear forge disenchants duplicate automatically",
		a = {
			"Auto Scrap Trinkets",
			"Scrap Trinkets",
			"Gear & Forge Auto Scrap Trinkets",
			"Roll Your Heroes Auto Scrap Trinkets",
		},
		kw = {
			"auto",
			"scrap",
			"trinkets",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"disenchants",
			"duplicate",
			"automatically",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Auto Scrap Trinkets\".",
			"Set its options for your goal (keywords: auto, scrap, trinkets, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, scrap, trinkets, roll, your, heroes, gear, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : auto, scrap, trinkets, roll, your, heroes, gear, forge. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Gear & Stones",
		},
	},

	{
		id = "KB-0036",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Auto Scrap Gear & Stones",
		d = "Supports OR / AND tier & rarity rules, keeps better-than-worn and rerolled gear, plus manual"
			.. " Scrap Now buttons.",
		k = "auto scrap gear stones roll your heroes forge supports tier rarity rules keeps better than"
			.. " worn rerolled plus manual now buttons",
		a = {
			"Auto Scrap Gear & Stones",
			"Scrap Gear & Stones",
			"Gear & Forge Auto Scrap Gear & Stones",
			"Roll Your Heroes Auto Scrap Gear & Stones",
			"Auto Scrap Gear and Stones",
		},
		kw = {
			"auto",
			"scrap",
			"gear",
			"stones",
			"roll",
			"your",
			"heroes",
			"forge",
			"supports",
			"tier",
			"rarity",
			"rules",
			"keeps",
			"better",
			"than",
			"worn",
			"rerolled",
			"plus",
			"manual",
			"now",
			"buttons",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Auto Scrap Gear & Stones\".",
			"Set its options for your goal (keywords: auto, scrap, gear, stones, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, scrap, gear, stones, roll, your, heroes, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : auto, scrap, gear, stones, roll, your, heroes, forge. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0037",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Equipment Auto Reroll",
		d = "Target by rarity/tier, equipped, or specific pieces, wanted stats, min quality %, auto-lock"
			.. " hits, and skip locked gear.",
		k = "equipment auto reroll roll your heroes gear forge target rarity tier equipped specific"
			.. " pieces wanted stats min quality lock hits skip locked",
		a = {
			"Equipment Auto Reroll",
			"Gear & Forge Equipment Auto Reroll",
			"Roll Your Heroes Equipment Auto Reroll",
		},
		kw = {
			"equipment",
			"auto",
			"reroll",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"target",
			"rarity",
			"tier",
			"equipped",
			"specific",
			"pieces",
			"wanted",
			"stats",
			"min",
			"quality",
			"lock",
			"hits",
			"skip",
			"locked",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Equipment Auto Reroll\".",
			"Set its options for your goal (keywords: equipment, auto, reroll, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"equipment\".",
		},
		noteEn = "Best for: equipment, auto, reroll, roll, your, heroes, gear, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : equipment, auto, reroll, roll, your, heroes, gear, forge. Jeu : Roll Your"
			.. " Heroes. Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0038",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Gear Reroll Target Slots Filter",
		d = "Filter rerolling strictly to chosen slots (Helmet, Armor, Belt, Leggings, Boots, Ring,"
			.. " Amulet).",
		k = "gear reroll target slots filter roll your heroes forge rerolling strictly chosen helmet"
			.. " armor belt leggings boots ring amulet",
		a = {
			"Gear Reroll Target Slots Filter",
			"Gear & Forge Gear Reroll Target Slots Filter",
			"Roll Your Heroes Gear Reroll Target Slots Filter",
		},
		kw = {
			"gear",
			"reroll",
			"target",
			"slots",
			"filter",
			"roll",
			"your",
			"heroes",
			"forge",
			"rerolling",
			"strictly",
			"chosen",
			"helmet",
			"armor",
			"belt",
			"leggings",
			"boots",
			"ring",
			"amulet",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Gear Reroll Target Slots Filter\".",
			"Set its options for your goal (keywords: gear, reroll, target, slots, filter, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"gear\".",
		},
		noteEn = "Best for: gear, reroll, target, slots, filter, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : gear, reroll, target, slots, filter, roll, your, heroes. Jeu : Roll Your"
			.. " Heroes. Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0039",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Skip Covered Slots (Max Per Slot)",
		d = "Stops spending Souls on slots that already meet target pieces (1-5 per slot) and prioritizes"
			.. " missing slots first.",
		k = "skip covered slots max slot roll your heroes gear forge stops spending souls already meet"
			.. " target pieces prioritizes missing first",
		a = {
			"Skip Covered Slots (Max Per Slot)",
			"Skip Covered Slots",
			"Gear & Forge Skip Covered Slots (Max Per Slot)",
			"Roll Your Heroes Skip Covered Slots (Max Per Slot)",
		},
		kw = {
			"skip",
			"covered",
			"slots",
			"max",
			"slot",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"stops",
			"spending",
			"souls",
			"already",
			"meet",
			"target",
			"pieces",
			"prioritizes",
			"missing",
			"first",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Skip Covered Slots (Max Per Slot)\".",
			"Set its options for your goal (keywords: skip, covered, slots, max, slot, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"skip\".",
		},
		noteEn = "Best for: skip, covered, slots, max, slot, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : skip, covered, slots, max, slot, roll, your, heroes. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0040",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "2x Limit for Rings",
		d = "Doubles the slot coverage cap for Rings (ring + ring2).",
		k = "limit rings roll your heroes gear forge doubles slot coverage cap ring ring2",
		a = {
			"2x Limit for Rings",
			"Gear & Forge 2x Limit for Rings",
			"Roll Your Heroes 2x Limit for Rings",
		},
		kw = {
			"limit",
			"rings",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"doubles",
			"slot",
			"coverage",
			"cap",
			"ring",
			"ring2",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"2x Limit for Rings\".",
			"Set its options for your goal (keywords: limit, rings, roll, your, heroes, gear).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"limit\".",
		},
		noteEn = "Best for: limit, rings, roll, your, heroes, gear, forge, doubles. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : limit, rings, roll, your, heroes, gear, forge, doubles. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0041",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Count Locked & Skip-Rule Gear as Covered",
		d = "Counts locked target pieces and active Skip Rule hits toward each slot limit.",
		k = "count locked skip rule gear covered roll your heroes forge counts target pieces active hits"
			.. " toward each slot limit",
		a = {
			"Count Locked & Skip-Rule Gear as Covered",
			"Gear & Forge Count Locked & Skip-Rule Gear as Covered",
			"Roll Your Heroes Count Locked & Skip-Rule Gear as Covered",
			"Count Locked and Skip-Rule Gear as Covered",
		},
		kw = {
			"count",
			"locked",
			"skip",
			"rule",
			"gear",
			"covered",
			"roll",
			"your",
			"heroes",
			"forge",
			"counts",
			"target",
			"pieces",
			"active",
			"hits",
			"toward",
			"each",
			"slot",
			"limit",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Count Locked & Skip-Rule Gear as Covered\".",
			"Set its options for your goal (keywords: count, locked, skip, rule, gear, covered).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"count\".",
		},
		noteEn = "Best for: count, locked, skip, rule, gear, covered, roll, your. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : count, locked, skip, rule, gear, covered, roll, your. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0042",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Reroll Skip Rules",
		d = "Create, enable, and delete persistent multi-stat rules that protect rolled gear.",
		k = "reroll skip rules roll your heroes gear forge create enable delete persistent multi stat"
			.. " protect rolled",
		a = {
			"Reroll Skip Rules",
			"Gear & Forge Reroll Skip Rules",
			"Roll Your Heroes Reroll Skip Rules",
		},
		kw = {
			"reroll",
			"skip",
			"rules",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"create",
			"enable",
			"delete",
			"persistent",
			"multi",
			"stat",
			"protect",
			"rolled",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Reroll Skip Rules\".",
			"Set its options for your goal (keywords: reroll, skip, rules, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"reroll\".",
		},
		noteEn = "Best for: reroll, skip, rules, roll, your, heroes, gear, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : reroll, skip, rules, roll, your, heroes, gear, forge. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0043",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Expeditions",
		d = "Auto-collect and auto-send across chosen tiers with team hero and below-100% DPS options.",
		k = "expeditions roll your heroes gear forge auto collect send across chosen tiers team hero"
			.. " below 100 dps options",
		a = {
			"Expeditions",
			"Gear & Forge Expeditions",
			"Roll Your Heroes Expeditions",
		},
		kw = {
			"expeditions",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"auto",
			"collect",
			"send",
			"across",
			"chosen",
			"tiers",
			"team",
			"hero",
			"below",
			"100",
			"dps",
			"options",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Expeditions\".",
			"Set its options for your goal (keywords: expeditions, roll, your, heroes, gear, forge).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"expeditions\".",
		},
		noteEn = "Best for: expeditions, roll, your, heroes, gear, forge, auto, collect. Game: Roll Your"
			.. " Heroes. Section: Gear & Forge.",
		noteFr = "Idéal pour : expeditions, roll, your, heroes, gear, forge, auto, collect. Jeu : Roll Your"
			.. " Heroes. Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0044",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Goblin Trader & Tickets Shop (+ Auto Reroll)",
		d = "Auto-buys Goblin Trader wares and rotating Tickets Shop offers with configurable Auto Reroll"
			.. " (max price & reserve guards).",
		k = "goblin trader tickets shop auto reroll roll your heroes gear forge buys wares rotating"
			.. " offers configurable max price reserve guards",
		a = {
			"Goblin Trader & Tickets Shop (+ Auto Reroll)",
			"Goblin Trader & Tickets Shop",
			"Gear & Forge Goblin Trader & Tickets Shop (+ Auto Reroll)",
			"Roll Your Heroes Goblin Trader & Tickets Shop (+ Auto Reroll)",
			"Goblin Trader and Tickets Shop (+ Auto Reroll)",
		},
		kw = {
			"goblin",
			"trader",
			"tickets",
			"shop",
			"auto",
			"reroll",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"buys",
			"wares",
			"rotating",
			"offers",
			"configurable",
			"max",
			"price",
			"reserve",
			"guards",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Goblin Trader & Tickets Shop (+ Auto Reroll)\".",
			"Set its options for your goal (keywords: goblin, trader, tickets, shop, auto, reroll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"goblin\".",
		},
		noteEn = "Best for: goblin, trader, tickets, shop, auto, reroll, roll, your. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : goblin, trader, tickets, shop, auto, reroll, roll, your. Jeu : Roll Your"
			.. " Heroes. Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0045",
		g = "roll-your-heroes",
		c = "Gear & Forge",
		n = "Auto Open Crates",
		d = "Opens selected crates automatically in x100 batches.",
		k = "auto open crates roll your heroes gear forge opens selected automatically x100 batches",
		a = {
			"Auto Open Crates",
			"Open Crates",
			"Gear & Forge Auto Open Crates",
			"Roll Your Heroes Auto Open Crates",
		},
		kw = {
			"auto",
			"open",
			"crates",
			"roll",
			"your",
			"heroes",
			"gear",
			"forge",
			"opens",
			"selected",
			"automatically",
			"x100",
			"batches",
		},
		s = {
			"Open the Gear & Forge section in Roll Your Heroes.",
			"Find and enable \"Auto Open Crates\".",
			"Set its options for your goal (keywords: auto, open, crates, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, open, crates, roll, your, heroes, gear, forge. Game: Roll Your Heroes."
			.. " Section: Gear & Forge.",
		noteFr = "Idéal pour : auto, open, crates, roll, your, heroes, gear, forge. Jeu : Roll Your Heroes."
			.. " Section : Gear & Forge.",
		rel = {
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
		},
	},

	{
		id = "KB-0046",
		g = "roll-your-heroes",
		c = "Rewards",
		n = "Auto Claim All Rewards",
		d = "Playtime, Quests, Daily (all tiers), Mail, and Offline rewards plus one-click Claim All.",
		k = "auto claim all rewards roll your heroes playtime quests daily tiers mail offline plus one"
			.. " click",
		a = {
			"Auto Claim All Rewards",
			"Claim All Rewards",
			"Rewards Auto Claim All Rewards",
			"Roll Your Heroes Auto Claim All Rewards",
		},
		kw = {
			"auto",
			"claim",
			"all",
			"rewards",
			"roll",
			"your",
			"heroes",
			"playtime",
			"quests",
			"daily",
			"tiers",
			"mail",
			"offline",
			"plus",
			"one",
			"click",
		},
		s = {
			"Open the Rewards section in Roll Your Heroes.",
			"Find and enable \"Auto Claim All Rewards\".",
			"Set its options for your goal (keywords: auto, claim, all, rewards, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, claim, all, rewards, roll, your, heroes, playtime. Game: Roll Your Heroes."
			.. " Section: Rewards.",
		noteFr = "Idéal pour : auto, claim, all, rewards, roll, your, heroes, playtime. Jeu : Roll Your"
			.. " Heroes. Section : Rewards.",
		rel = {
			"Christmas Event (Tree & Baubles)",
			"Code Redeemer",
			"Auto Roll",
		},
	},

	{
		id = "KB-0047",
		g = "roll-your-heroes",
		c = "Rewards",
		n = "Christmas Event (Tree & Baubles)",
		d = "Auto-claims Xmas quests, auto-opens presents, auto-hangs highest Christmas Luck decorations"
			.. " (12 slots + Star), and auto-pulls Baubles (1x/10x).",
		k = "christmas event tree baubles roll your heroes rewards auto claims xmas quests opens presents"
			.. " hangs highest luck decorations slots star pulls 10x",
		a = {
			"Christmas Event (Tree & Baubles)",
			"Christmas Event",
			"Rewards Christmas Event (Tree & Baubles)",
			"Roll Your Heroes Christmas Event (Tree & Baubles)",
			"Christmas Event (Tree and Baubles)",
		},
		kw = {
			"christmas",
			"event",
			"tree",
			"baubles",
			"roll",
			"your",
			"heroes",
			"rewards",
			"auto",
			"claims",
			"xmas",
			"quests",
			"opens",
			"presents",
			"hangs",
			"highest",
			"luck",
			"decorations",
			"slots",
			"star",
			"pulls",
			"10x",
		},
		s = {
			"Open the Rewards section in Roll Your Heroes.",
			"Find and enable \"Christmas Event (Tree & Baubles)\".",
			"Set its options for your goal (keywords: christmas, event, tree, baubles, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"christmas\".",
		},
		noteEn = "Best for: christmas, event, tree, baubles, roll, your, heroes, rewards. Game: Roll Your"
			.. " Heroes. Section: Rewards.",
		noteFr = "Idéal pour : christmas, event, tree, baubles, roll, your, heroes, rewards. Jeu : Roll Your"
			.. " Heroes. Section : Rewards.",
		rel = {
			"Auto Claim All Rewards",
			"Code Redeemer",
			"Auto Roll",
		},
	},

	{
		id = "KB-0048",
		g = "roll-your-heroes",
		c = "Rewards",
		n = "Code Redeemer",
		d = "Redeem All known codes or enter and redeem a custom code.",
		k = "code redeemer roll your heroes rewards redeem all known codes enter custom",
		a = {
			"Code Redeemer",
			"Rewards Code Redeemer",
			"Roll Your Heroes Code Redeemer",
		},
		kw = {
			"code",
			"redeemer",
			"roll",
			"your",
			"heroes",
			"rewards",
			"redeem",
			"all",
			"known",
			"codes",
			"enter",
			"custom",
		},
		s = {
			"Open the Rewards section in Roll Your Heroes.",
			"Find and enable \"Code Redeemer\".",
			"Set its options for your goal (keywords: code, redeemer, roll, your, heroes, rewards).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"code\".",
		},
		noteEn = "Best for: code, redeemer, roll, your, heroes, rewards, redeem, all. Game: Roll Your Heroes."
			.. " Section: Rewards.",
		noteFr = "Idéal pour : code, redeemer, roll, your, heroes, rewards, redeem, all. Jeu : Roll Your"
			.. " Heroes. Section : Rewards.",
		rel = {
			"Auto Claim All Rewards",
			"Christmas Event (Tree & Baubles)",
			"Auto Roll",
		},
	},

	{
		id = "KB-0049",
		g = "roll-your-heroes",
		c = "Webhook",
		n = "Discord Webhook & Test Embed",
		d = "Connect your Discord Webhook URL and verify with a live test embed.",
		k = "discord webhook test embed roll your heroes connect url verify live",
		a = {
			"Discord Webhook & Test Embed",
			"Webhook Discord Webhook & Test Embed",
			"Roll Your Heroes Discord Webhook & Test Embed",
			"Discord Webhook and Test Embed",
		},
		kw = {
			"discord",
			"webhook",
			"test",
			"embed",
			"roll",
			"your",
			"heroes",
			"connect",
			"url",
			"verify",
			"live",
		},
		s = {
			"Open the Webhook section in Roll Your Heroes.",
			"Find and enable \"Discord Webhook & Test Embed\".",
			"Set its options for your goal (keywords: discord, webhook, test, embed, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"discord\".",
		},
		noteEn = "Best for: discord, webhook, test, embed, roll, your, heroes, connect. Game: Roll Your"
			.. " Heroes. Section: Webhook.",
		noteFr = "Idéal pour : discord, webhook, test, embed, roll, your, heroes, connect. Jeu : Roll Your"
			.. " Heroes. Section : Webhook.",
		rel = {
			"Hero Roll Alerts",
			"Soulstone Trial Alerts",
			"Storm, Krampus & Gear Reroll Alerts",
		},
	},

	{
		id = "KB-0050",
		g = "roll-your-heroes",
		c = "Webhook",
		n = "Hero Roll Alerts",
		d = "Alerts by minimum rarity or odds (1 in X), Huge/Titanic modifiers, and elemental rolls.",
		k = "hero roll alerts your heroes webhook minimum rarity odds huge titanic modifiers elemental"
			.. " rolls",
		a = {
			"Hero Roll Alerts",
			"Webhook Hero Roll Alerts",
			"Roll Your Heroes Hero Roll Alerts",
		},
		kw = {
			"hero",
			"roll",
			"alerts",
			"your",
			"heroes",
			"webhook",
			"minimum",
			"rarity",
			"odds",
			"huge",
			"titanic",
			"modifiers",
			"elemental",
			"rolls",
		},
		s = {
			"Open the Webhook section in Roll Your Heroes.",
			"Find and enable \"Hero Roll Alerts\".",
			"Set its options for your goal (keywords: hero, roll, alerts, your, heroes, webhook).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"hero\".",
		},
		noteEn = "Best for: hero, roll, alerts, your, heroes, webhook, minimum, rarity. Game: Roll Your"
			.. " Heroes. Section: Webhook.",
		noteFr = "Idéal pour : hero, roll, alerts, your, heroes, webhook, minimum, rarity. Jeu : Roll Your"
			.. " Heroes. Section : Webhook.",
		rel = {
			"Discord Webhook & Test Embed",
			"Soulstone Trial Alerts",
			"Storm, Krampus & Gear Reroll Alerts",
		},
	},

	{
		id = "KB-0051",
		g = "roll-your-heroes",
		c = "Webhook",
		n = "Soulstone Trial Alerts",
		d = "Reports Soul Run loot filtered by selected rarities.",
		k = "soulstone trial alerts roll your heroes webhook reports soul run loot filtered selected"
			.. " rarities",
		a = {
			"Soulstone Trial Alerts",
			"Webhook Soulstone Trial Alerts",
			"Roll Your Heroes Soulstone Trial Alerts",
		},
		kw = {
			"soulstone",
			"trial",
			"alerts",
			"roll",
			"your",
			"heroes",
			"webhook",
			"reports",
			"soul",
			"run",
			"loot",
			"filtered",
			"selected",
			"rarities",
		},
		s = {
			"Open the Webhook section in Roll Your Heroes.",
			"Find and enable \"Soulstone Trial Alerts\".",
			"Set its options for your goal (keywords: soulstone, trial, alerts, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"soulstone\".",
		},
		noteEn = "Best for: soulstone, trial, alerts, roll, your, heroes, webhook, reports. Game: Roll Your"
			.. " Heroes. Section: Webhook.",
		noteFr = "Idéal pour : soulstone, trial, alerts, roll, your, heroes, webhook, reports. Jeu : Roll Your"
			.. " Heroes. Section : Webhook.",
		rel = {
			"Discord Webhook & Test Embed",
			"Hero Roll Alerts",
			"Storm, Krampus & Gear Reroll Alerts",
		},
	},

	{
		id = "KB-0052",
		g = "roll-your-heroes",
		c = "Webhook",
		n = "Storm, Krampus & Gear Reroll Alerts",
		d = "Alerts on active storms, Krampus Raid joins, and equipment reroll stat hits.",
		k = "storm krampus gear reroll alerts roll your heroes webhook active storms raid joins equipment"
			.. " stat hits",
		a = {
			"Storm, Krampus & Gear Reroll Alerts",
			"Webhook Storm, Krampus & Gear Reroll Alerts",
			"Roll Your Heroes Storm, Krampus & Gear Reroll Alerts",
			"Storm, Krampus and Gear Reroll Alerts",
		},
		kw = {
			"storm",
			"krampus",
			"gear",
			"reroll",
			"alerts",
			"roll",
			"your",
			"heroes",
			"webhook",
			"active",
			"storms",
			"raid",
			"joins",
			"equipment",
			"stat",
			"hits",
		},
		s = {
			"Open the Webhook section in Roll Your Heroes.",
			"Find and enable \"Storm, Krampus & Gear Reroll Alerts\".",
			"Set its options for your goal (keywords: storm, krampus, gear, reroll, alerts, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"storm\".",
		},
		noteEn = "Best for: storm, krampus, gear, reroll, alerts, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Webhook.",
		noteFr = "Idéal pour : storm, krampus, gear, reroll, alerts, roll, your, heroes. Jeu : Roll Your"
			.. " Heroes. Section : Webhook.",
		rel = {
			"Discord Webhook & Test Embed",
			"Hero Roll Alerts",
			"Soulstone Trial Alerts",
		},
	},

	{
		id = "KB-0053",
		g = "roll-your-heroes",
		c = "Webhook",
		n = "Timed Summary Reports",
		d = "Sends periodic progress summaries at a configurable minute interval.",
		k = "timed summary reports roll your heroes webhook sends periodic progress summaries"
			.. " configurable minute interval",
		a = {
			"Timed Summary Reports",
			"Webhook Timed Summary Reports",
			"Roll Your Heroes Timed Summary Reports",
		},
		kw = {
			"timed",
			"summary",
			"reports",
			"roll",
			"your",
			"heroes",
			"webhook",
			"sends",
			"periodic",
			"progress",
			"summaries",
			"configurable",
			"minute",
			"interval",
		},
		s = {
			"Open the Webhook section in Roll Your Heroes.",
			"Find and enable \"Timed Summary Reports\".",
			"Set its options for your goal (keywords: timed, summary, reports, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"timed\".",
		},
		noteEn = "Best for: timed, summary, reports, roll, your, heroes, webhook, sends. Game: Roll Your"
			.. " Heroes. Section: Webhook.",
		noteFr = "Idéal pour : timed, summary, reports, roll, your, heroes, webhook, sends. Jeu : Roll Your"
			.. " Heroes. Section : Webhook.",
		rel = {
			"Discord Webhook & Test Embed",
			"Hero Roll Alerts",
			"Soulstone Trial Alerts",
		},
	},

	{
		id = "KB-0054",
		g = "roll-your-heroes",
		c = "Safety",
		n = "Multi-Layer Anti-AFK",
		d = "Prevents idle disconnects cleanly without breaking input.",
		k = "multi layer anti afk roll your heroes safety prevents idle disconnects cleanly without"
			.. " breaking input",
		a = {
			"Multi-Layer Anti-AFK",
			"Safety Multi-Layer Anti-AFK",
			"Roll Your Heroes Multi-Layer Anti-AFK",
		},
		kw = {
			"multi",
			"layer",
			"anti",
			"afk",
			"roll",
			"your",
			"heroes",
			"safety",
			"prevents",
			"idle",
			"disconnects",
			"cleanly",
			"without",
			"breaking",
			"input",
		},
		s = {
			"Open the Safety section in Roll Your Heroes.",
			"Find and enable \"Multi-Layer Anti-AFK\".",
			"Set its options for your goal (keywords: multi, layer, anti, afk, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"multi\".",
		},
		noteEn = "Best for: multi, layer, anti, afk, roll, your, heroes, safety. Game: Roll Your Heroes."
			.. " Section: Safety.",
		noteFr = "Idéal pour : multi, layer, anti, afk, roll, your, heroes, safety. Jeu : Roll Your Heroes."
			.. " Section : Safety.",
		rel = {
			"Persistent Auto Hide UI",
			"Auto Execute & Rejoin on Kick",
			"Timed Rejoin & Server Hop",
		},
	},

	{
		id = "KB-0055",
		g = "roll-your-heroes",
		c = "Safety",
		n = "Persistent Auto Hide UI",
		d = "Boots minimized cleanly with a floating toggle button and saved preference.",
		k = "persistent auto hide roll your heroes safety boots minimized cleanly floating toggle button"
			.. " saved preference",
		a = {
			"Persistent Auto Hide UI",
			"Safety Persistent Auto Hide UI",
			"Roll Your Heroes Persistent Auto Hide UI",
		},
		kw = {
			"persistent",
			"auto",
			"hide",
			"roll",
			"your",
			"heroes",
			"safety",
			"boots",
			"minimized",
			"cleanly",
			"floating",
			"toggle",
			"button",
			"saved",
			"preference",
		},
		s = {
			"Open the Safety section in Roll Your Heroes.",
			"Find and enable \"Persistent Auto Hide UI\".",
			"Set its options for your goal (keywords: persistent, auto, hide, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"persistent\".",
		},
		noteEn = "Best for: persistent, auto, hide, roll, your, heroes, safety, boots. Game: Roll Your Heroes."
			.. " Section: Safety.",
		noteFr = "Idéal pour : persistent, auto, hide, roll, your, heroes, safety, boots. Jeu : Roll Your"
			.. " Heroes. Section : Safety.",
		rel = {
			"Multi-Layer Anti-AFK",
			"Auto Execute & Rejoin on Kick",
			"Timed Rejoin & Server Hop",
		},
	},

	{
		id = "KB-0056",
		g = "roll-your-heroes",
		c = "Safety",
		n = "Auto Execute & Rejoin on Kick",
		d = "Queues hub reload on server hop/teleport and auto-rejoins after kicks.",
		k = "auto execute rejoin kick roll your heroes safety queues hub reload server hop teleport"
			.. " rejoins after kicks",
		a = {
			"Auto Execute & Rejoin on Kick",
			"Execute & Rejoin on Kick",
			"Safety Auto Execute & Rejoin on Kick",
			"Roll Your Heroes Auto Execute & Rejoin on Kick",
			"Auto Execute and Rejoin on Kick",
		},
		kw = {
			"auto",
			"execute",
			"rejoin",
			"kick",
			"roll",
			"your",
			"heroes",
			"safety",
			"queues",
			"hub",
			"reload",
			"server",
			"hop",
			"teleport",
			"rejoins",
			"after",
			"kicks",
		},
		s = {
			"Open the Safety section in Roll Your Heroes.",
			"Find and enable \"Auto Execute & Rejoin on Kick\".",
			"Set its options for your goal (keywords: auto, execute, rejoin, kick, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, execute, rejoin, kick, roll, your, heroes, safety. Game: Roll Your Heroes."
			.. " Section: Safety.",
		noteFr = "Idéal pour : auto, execute, rejoin, kick, roll, your, heroes, safety. Jeu : Roll Your"
			.. " Heroes. Section : Safety.",
		rel = {
			"Multi-Layer Anti-AFK",
			"Persistent Auto Hide UI",
			"Timed Rejoin & Server Hop",
		},
	},

	{
		id = "KB-0057",
		g = "roll-your-heroes",
		c = "Safety",
		n = "Timed Rejoin & Server Hop",
		d = "Scheduled rejoin timer, instant Rejoin, Server Hop, and Low Server hop buttons.",
		k = "timed rejoin server hop roll your heroes safety scheduled timer instant low buttons",
		a = {
			"Timed Rejoin & Server Hop",
			"Safety Timed Rejoin & Server Hop",
			"Roll Your Heroes Timed Rejoin & Server Hop",
			"Timed Rejoin and Server Hop",
		},
		kw = {
			"timed",
			"rejoin",
			"server",
			"hop",
			"roll",
			"your",
			"heroes",
			"safety",
			"scheduled",
			"timer",
			"instant",
			"low",
			"buttons",
		},
		s = {
			"Open the Safety section in Roll Your Heroes.",
			"Find and enable \"Timed Rejoin & Server Hop\".",
			"Set its options for your goal (keywords: timed, rejoin, server, hop, roll, your).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"timed\".",
		},
		noteEn = "Best for: timed, rejoin, server, hop, roll, your, heroes, safety. Game: Roll Your Heroes."
			.. " Section: Safety.",
		noteFr = "Idéal pour : timed, rejoin, server, hop, roll, your, heroes, safety. Jeu : Roll Your Heroes."
			.. " Section : Safety.",
		rel = {
			"Multi-Layer Anti-AFK",
			"Persistent Auto Hide UI",
			"Auto Execute & Rejoin on Kick",
		},
	},

	{
		id = "KB-0058",
		g = "roll-your-heroes",
		c = "Safety",
		n = "Modular FPS Boost & Screen Overlays",
		d = "Disable scene, battle VFX, damage numbers, roll FX, postFX, terrain, plus White / Black"
			.. " Screen overlays.",
		k = "modular fps boost screen overlays roll your heroes safety disable scene battle vfx damage"
			.. " numbers postfx terrain plus white black",
		a = {
			"Modular FPS Boost & Screen Overlays",
			"Safety Modular FPS Boost & Screen Overlays",
			"Roll Your Heroes Modular FPS Boost & Screen Overlays",
			"Modular FPS Boost and Screen Overlays",
		},
		kw = {
			"modular",
			"fps",
			"boost",
			"screen",
			"overlays",
			"roll",
			"your",
			"heroes",
			"safety",
			"disable",
			"scene",
			"battle",
			"vfx",
			"damage",
			"numbers",
			"postfx",
			"terrain",
			"plus",
			"white",
			"black",
		},
		s = {
			"Open the Safety section in Roll Your Heroes.",
			"Find and enable \"Modular FPS Boost & Screen Overlays\".",
			"Set its options for your goal (keywords: modular, fps, boost, screen, overlays, roll).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"modular\".",
		},
		noteEn = "Best for: modular, fps, boost, screen, overlays, roll, your, heroes. Game: Roll Your Heroes."
			.. " Section: Safety.",
		noteFr = "Idéal pour : modular, fps, boost, screen, overlays, roll, your, heroes. Jeu : Roll Your"
			.. " Heroes. Section : Safety.",
		rel = {
			"Multi-Layer Anti-AFK",
			"Persistent Auto Hide UI",
			"Auto Execute & Rejoin on Kick",
		},
	},

	{
		id = "KB-0059",
		g = "roll-your-heroes",
		c = "Settings",
		n = "Unload Script",
		d = "Stops all loops, restores FPS/screen overrides, disconnects events, and removes UI cleanly.",
		k = "unload script roll your heroes settings stops all loops restores fps screen overrides"
			.. " disconnects events removes cleanly",
		a = {
			"Unload Script",
			"Settings Unload Script",
			"Roll Your Heroes Unload Script",
		},
		kw = {
			"unload",
			"script",
			"roll",
			"your",
			"heroes",
			"settings",
			"stops",
			"all",
			"loops",
			"restores",
			"fps",
			"screen",
			"overrides",
			"disconnects",
			"events",
			"removes",
			"cleanly",
		},
		s = {
			"Open the Settings section in Roll Your Heroes.",
			"Find and enable \"Unload Script\".",
			"Set its options for your goal (keywords: unload, script, roll, your, heroes, settings).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"unload\".",
		},
		noteEn = "Best for: unload, script, roll, your, heroes, settings, stops, all. Game: Roll Your Heroes."
			.. " Section: Settings.",
		noteFr = "Idéal pour : unload, script, roll, your, heroes, settings, stops, all. Jeu : Roll Your"
			.. " Heroes. Section : Settings.",
		rel = {
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
			"In-Game PLua Feedback",
		},
	},

	{
		id = "KB-0060",
		g = "roll-your-heroes",
		c = "Settings",
		n = "Interface & Config Profiles",
		d = "Theme controls and Pluent SaveManager profiles with autoload and autosave.",
		k = "interface config profiles roll your heroes settings theme controls pluent savemanager"
			.. " autoload autosave",
		a = {
			"Interface & Config Profiles",
			"Settings Interface & Config Profiles",
			"Roll Your Heroes Interface & Config Profiles",
			"Interface and Config Profiles",
		},
		kw = {
			"interface",
			"config",
			"profiles",
			"roll",
			"your",
			"heroes",
			"settings",
			"theme",
			"controls",
			"pluent",
			"savemanager",
			"autoload",
			"autosave",
		},
		s = {
			"Open the Settings section in Roll Your Heroes.",
			"Find and enable \"Interface & Config Profiles\".",
			"Set its options for your goal (keywords: interface, config, profiles, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"interface\".",
		},
		noteEn = "Best for: interface, config, profiles, roll, your, heroes, settings, theme. Game: Roll Your"
			.. " Heroes. Section: Settings.",
		noteFr = "Idéal pour : interface, config, profiles, roll, your, heroes, settings, theme. Jeu : Roll"
			.. " Your Heroes. Section : Settings.",
		rel = {
			"Unload Script",
			"Config Share (PHCFG1)",
			"In-Game PLua Feedback",
		},
	},

	{
		id = "KB-0061",
		g = "roll-your-heroes",
		c = "Settings",
		n = "Config Share (PHCFG1)",
		d = "Copy and import shareable Base64 configs for Discord (auto-excludes webhook, theme, and"
			.. " manager keys).",
		k = "config share phcfg1 roll your heroes settings copy import shareable base64 configs discord"
			.. " auto excludes webhook theme manager keys",
		a = {
			"Config Share (PHCFG1)",
			"Config Share",
			"Settings Config Share (PHCFG1)",
			"Roll Your Heroes Config Share (PHCFG1)",
		},
		kw = {
			"config",
			"share",
			"phcfg1",
			"roll",
			"your",
			"heroes",
			"settings",
			"copy",
			"import",
			"shareable",
			"base64",
			"configs",
			"discord",
			"auto",
			"excludes",
			"webhook",
			"theme",
			"manager",
			"keys",
		},
		s = {
			"Open the Settings section in Roll Your Heroes.",
			"Find and enable \"Config Share (PHCFG1)\".",
			"Set its options for your goal (keywords: config, share, phcfg1, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"config\".",
		},
		noteEn = "Best for: config, share, phcfg1, roll, your, heroes, settings, copy. Game: Roll Your Heroes."
			.. " Section: Settings.",
		noteFr = "Idéal pour : config, share, phcfg1, roll, your, heroes, settings, copy. Jeu : Roll Your"
			.. " Heroes. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"In-Game PLua Feedback",
		},
	},

	{
		id = "KB-0062",
		g = "roll-your-heroes",
		c = "Settings",
		n = "In-Game PLua Feedback",
		d = "Send Suggestions or Bug Reports straight to PLua with 60s client cooldown protection.",
		k = "game plua feedback roll your heroes settings send suggestions bug reports straight 60s"
			.. " client cooldown protection",
		a = {
			"In-Game PLua Feedback",
			"Settings In-Game PLua Feedback",
			"Roll Your Heroes In-Game PLua Feedback",
		},
		kw = {
			"game",
			"plua",
			"feedback",
			"roll",
			"your",
			"heroes",
			"settings",
			"send",
			"suggestions",
			"bug",
			"reports",
			"straight",
			"60s",
			"client",
			"cooldown",
			"protection",
		},
		s = {
			"Open the Settings section in Roll Your Heroes.",
			"Find and enable \"In-Game PLua Feedback\".",
			"Set its options for your goal (keywords: game, plua, feedback, roll, your, heroes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"game\".",
		},
		noteEn = "Best for: game, plua, feedback, roll, your, heroes, settings, send. Game: Roll Your Heroes."
			.. " Section: Settings.",
		noteFr = "Idéal pour : game, plua, feedback, roll, your, heroes, settings, send. Jeu : Roll Your"
			.. " Heroes. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

	{
		id = "KB-0063",
		g = "anime-pixel-legends",
		c = "Modes",
		n = "Live Status & Timers",
		d = "Active mode, level, wave/best, gems, ore, crest tokens, awakening stones, drop count, World"
			.. " Boss & Free x10 timers.",
		k = "live status timers anime pixel legends modes active mode level wave best gems ore crest"
			.. " tokens awakening stones drop count world boss free x10",
		a = {
			"Live Status & Timers",
			"Modes Live Status & Timers",
			"Anime Pixel Legends Live Status & Timers",
			"Live Status and Timers",
		},
		kw = {
			"live",
			"status",
			"timers",
			"anime",
			"pixel",
			"legends",
			"modes",
			"active",
			"mode",
			"level",
			"wave",
			"best",
			"gems",
			"ore",
			"crest",
			"tokens",
			"awakening",
			"stones",
			"drop",
			"count",
			"world",
			"boss",
			"free",
			"x10",
		},
		s = {
			"Open the Modes section in Anime Pixel Legends.",
			"Find and enable \"Live Status & Timers\".",
			"Set its options for your goal (keywords: live, status, timers, anime, pixel, legends).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"live\".",
		},
		noteEn = "Best for: live, status, timers, anime, pixel, legends, modes, active. Game: Anime Pixel"
			.. " Legends. Section: Modes.",
		noteFr = "Idéal pour : live, status, timers, anime, pixel, legends, modes, active. Jeu : Anime Pixel"
			.. " Legends. Section : Modes.",
		rel = {
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
			"Bosses, Rush & Arena",
		},
	},

	{
		id = "KB-0064",
		g = "anime-pixel-legends",
		c = "Modes",
		n = "Auto Story & Infinite",
		d = "Normal to Abyss difficulty, Push Next / Repeat / Infinite Only, chapter/stage picker, and"
			.. " wave reset.",
		k = "auto story infinite anime pixel legends modes normal abyss difficulty push next repeat only"
			.. " chapter stage picker wave reset",
		a = {
			"Auto Story & Infinite",
			"Story & Infinite",
			"Modes Auto Story & Infinite",
			"Anime Pixel Legends Auto Story & Infinite",
			"Auto Story and Infinite",
		},
		kw = {
			"auto",
			"story",
			"infinite",
			"anime",
			"pixel",
			"legends",
			"modes",
			"normal",
			"abyss",
			"difficulty",
			"push",
			"next",
			"repeat",
			"only",
			"chapter",
			"stage",
			"picker",
			"wave",
			"reset",
		},
		s = {
			"Open the Modes section in Anime Pixel Legends.",
			"Find and enable \"Auto Story & Infinite\".",
			"Set its options for your goal (keywords: auto, story, infinite, anime, pixel, legends).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, story, infinite, anime, pixel, legends, modes, normal. Game: Anime Pixel"
			.. " Legends. Section: Modes.",
		noteFr = "Idéal pour : auto, story, infinite, anime, pixel, legends, modes, normal. Jeu : Anime Pixel"
			.. " Legends. Section : Modes.",
		rel = {
			"Live Status & Timers",
			"Auto Raid & Krampus Solo",
			"Bosses, Rush & Arena",
		},
	},

	{
		id = "KB-0065",
		g = "anime-pixel-legends",
		c = "Modes",
		n = "Auto Raid & Krampus Solo",
		d = "Dynamic boss portraits, Normal to Abyss difficulty, auto replay, and solo winter raid"
			.. " support.",
		k = "auto raid krampus solo anime pixel legends modes dynamic boss portraits normal abyss"
			.. " difficulty replay winter support",
		a = {
			"Auto Raid & Krampus Solo",
			"Raid & Krampus Solo",
			"Modes Auto Raid & Krampus Solo",
			"Anime Pixel Legends Auto Raid & Krampus Solo",
			"Auto Raid and Krampus Solo",
		},
		kw = {
			"auto",
			"raid",
			"krampus",
			"solo",
			"anime",
			"pixel",
			"legends",
			"modes",
			"dynamic",
			"boss",
			"portraits",
			"normal",
			"abyss",
			"difficulty",
			"replay",
			"winter",
			"support",
		},
		s = {
			"Open the Modes section in Anime Pixel Legends.",
			"Find and enable \"Auto Raid & Krampus Solo\".",
			"Set its options for your goal (keywords: auto, raid, krampus, solo, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, raid, krampus, solo, anime, pixel, legends, modes. Game: Anime Pixel"
			.. " Legends. Section: Modes.",
		noteFr = "Idéal pour : auto, raid, krampus, solo, anime, pixel, legends, modes. Jeu : Anime Pixel"
			.. " Legends. Section : Modes.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Bosses, Rush & Arena",
		},
	},

	{
		id = "KB-0066",
		g = "anime-pixel-legends",
		c = "Modes",
		n = "Bosses, Rush & Arena",
		d = "Auto World Boss, Secret Boss, Boss Rush, Elemental Rush (single or cycle all), and"
			.. " lowest-power Arena.",
		k = "bosses rush arena anime pixel legends modes auto world boss secret elemental single cycle"
			.. " all lowest power",
		a = {
			"Bosses, Rush & Arena",
			"Modes Bosses, Rush & Arena",
			"Anime Pixel Legends Bosses, Rush & Arena",
			"Bosses, Rush and Arena",
		},
		kw = {
			"bosses",
			"rush",
			"arena",
			"anime",
			"pixel",
			"legends",
			"modes",
			"auto",
			"world",
			"boss",
			"secret",
			"elemental",
			"single",
			"cycle",
			"all",
			"lowest",
			"power",
		},
		s = {
			"Open the Modes section in Anime Pixel Legends.",
			"Find and enable \"Bosses, Rush & Arena\".",
			"Set its options for your goal (keywords: bosses, rush, arena, anime, pixel, legends).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"bosses\".",
		},
		noteEn = "Best for: bosses, rush, arena, anime, pixel, legends, modes, auto. Game: Anime Pixel"
			.. " Legends. Section: Modes.",
		noteFr = "Idéal pour : bosses, rush, arena, anime, pixel, legends, modes, auto. Jeu : Anime Pixel"
			.. " Legends. Section : Modes.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
		},
	},

	{
		id = "KB-0067",
		g = "anime-pixel-legends",
		c = "Modes",
		n = "Guild Actions & Daily Check-In",
		d = "Auto Guild Check-In & Chest, Daily Check-In, Start Guild Boss, Claim Boss Loot, Claim Guild"
			.. " Chest, and Open Guild Bag.",
		k = "guild actions daily check anime pixel legends modes auto chest start boss claim loot open"
			.. " bag",
		a = {
			"Guild Actions & Daily Check-In",
			"Modes Guild Actions & Daily Check-In",
			"Anime Pixel Legends Guild Actions & Daily Check-In",
			"Guild Actions and Daily Check-In",
		},
		kw = {
			"guild",
			"actions",
			"daily",
			"check",
			"anime",
			"pixel",
			"legends",
			"modes",
			"auto",
			"chest",
			"start",
			"boss",
			"claim",
			"loot",
			"open",
			"bag",
		},
		s = {
			"Open the Modes section in Anime Pixel Legends.",
			"Find and enable \"Guild Actions & Daily Check-In\".",
			"Set its options for your goal (keywords: guild, actions, daily, check, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"guild\".",
		},
		noteEn = "Best for: guild, actions, daily, check, anime, pixel, legends, modes. Game: Anime Pixel"
			.. " Legends. Section: Modes.",
		noteFr = "Idéal pour : guild, actions, daily, check, anime, pixel, legends, modes. Jeu : Anime Pixel"
			.. " Legends. Section : Modes.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
		},
	},

	{
		id = "KB-0068",
		g = "anime-pixel-legends",
		c = "Combat",
		n = "Smart Combat & Auto Gear Abilities",
		d = "1x/2x/3x speed, Smart Auto Specials, Auto Gear Abilities, Target Priority, fixed Auto"
			.. " Revive, and Force Resync.",
		k = "smart combat auto gear abilities anime pixel legends speed specials target priority fixed"
			.. " revive force resync",
		a = {
			"Smart Combat & Auto Gear Abilities",
			"Combat Smart Combat & Auto Gear Abilities",
			"Anime Pixel Legends Smart Combat & Auto Gear Abilities",
			"Smart Combat and Auto Gear Abilities",
		},
		kw = {
			"smart",
			"combat",
			"auto",
			"gear",
			"abilities",
			"anime",
			"pixel",
			"legends",
			"speed",
			"specials",
			"target",
			"priority",
			"fixed",
			"revive",
			"force",
			"resync",
		},
		s = {
			"Open the Combat section in Anime Pixel Legends.",
			"Find and enable \"Smart Combat & Auto Gear Abilities\".",
			"Set its options for your goal (keywords: smart, combat, auto, gear, abilities, anime).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"smart\".",
		},
		noteEn = "Best for: smart, combat, auto, gear, abilities, anime, pixel, legends. Game: Anime Pixel"
			.. " Legends. Section: Combat.",
		noteFr = "Idéal pour : smart, combat, auto, gear, abilities, anime, pixel, legends. Jeu : Anime Pixel"
			.. " Legends. Section : Combat.",
		rel = {
			"Auto Prestige",
			"Endless Towers",
			"Soulstone Trials",
		},
	},

	{
		id = "KB-0069",
		g = "anime-pixel-legends",
		c = "Summon",
		n = "Fighter Summons",
		d = "Auto Free x10, dynamic banners (incl. Masks and Reapers), x1/x10/x50 pulls, gem reserve, and"
			.. " skip/hide animations.",
		k = "fighter summons anime pixel legends summon auto free x10 dynamic banners incl masks reapers"
			.. " x50 pulls gem reserve skip hide animations",
		a = {
			"Fighter Summons",
			"Summon Fighter Summons",
			"Anime Pixel Legends Fighter Summons",
		},
		kw = {
			"fighter",
			"summons",
			"anime",
			"pixel",
			"legends",
			"summon",
			"auto",
			"free",
			"x10",
			"dynamic",
			"banners",
			"incl",
			"masks",
			"reapers",
			"x50",
			"pulls",
			"gem",
			"reserve",
			"skip",
			"hide",
			"animations",
		},
		s = {
			"Open the Summon section in Anime Pixel Legends.",
			"Find and enable \"Fighter Summons\".",
			"Set its options for your goal (keywords: fighter, summons, anime, pixel, legends, summon).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"fighter\".",
		},
		noteEn = "Best for: fighter, summons, anime, pixel, legends, summon, auto, free. Game: Anime Pixel"
			.. " Legends. Section: Summon.",
		noteFr = "Idéal pour : fighter, summons, anime, pixel, legends, summon, auto, free. Jeu : Anime Pixel"
			.. " Legends. Section : Summon.",
		rel = {
			"Pets, Eggs & Charm Capsules",
			"Live Status & Timers",
			"Auto Story & Infinite",
		},
	},

	{
		id = "KB-0070",
		g = "anime-pixel-legends",
		c = "Summon",
		n = "Pets, Eggs & Charm Capsules",
		d = "Auto Hatch Pet/Beast/Winter eggs, Auto Open Charm Capsules (Magic Knights & Christmas),"
			.. " rarity & shiny locking, and safe auto-sell.",
		k = "pets eggs charm capsules anime pixel legends summon auto hatch pet beast winter open magic"
			.. " knights christmas rarity shiny locking safe sell",
		a = {
			"Pets, Eggs & Charm Capsules",
			"Summon Pets, Eggs & Charm Capsules",
			"Anime Pixel Legends Pets, Eggs & Charm Capsules",
			"Pets, Eggs and Charm Capsules",
		},
		kw = {
			"pets",
			"eggs",
			"charm",
			"capsules",
			"anime",
			"pixel",
			"legends",
			"summon",
			"auto",
			"hatch",
			"pet",
			"beast",
			"winter",
			"open",
			"magic",
			"knights",
			"christmas",
			"rarity",
			"shiny",
			"locking",
			"safe",
			"sell",
		},
		s = {
			"Open the Summon section in Anime Pixel Legends.",
			"Find and enable \"Pets, Eggs & Charm Capsules\".",
			"Set its options for your goal (keywords: pets, eggs, charm, capsules, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"pets\".",
		},
		noteEn = "Best for: pets, eggs, charm, capsules, anime, pixel, legends, summon. Game: Anime Pixel"
			.. " Legends. Section: Summon.",
		noteFr = "Idéal pour : pets, eggs, charm, capsules, anime, pixel, legends, summon. Jeu : Anime Pixel"
			.. " Legends. Section : Summon.",
		rel = {
			"Fighter Summons",
			"Live Status & Timers",
			"Auto Story & Infinite",
		},
	},

	{
		id = "KB-0071",
		g = "anime-pixel-legends",
		c = "Upgrades",
		n = "Gear, Roll-Grade Protection & Native Auto-Salvage",
		d = "Auto salvage unlocked gear with X/S/A/B/C/D roll-grade protection, Sync Native Auto-Salvage,"
			.. " and auto upgrade equipped gear.",
		k = "gear roll grade protection native auto salvage anime pixel legends upgrades unlocked sync"
			.. " upgrade equipped",
		a = {
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Upgrades Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Anime Pixel Legends Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Gear, Roll-Grade Protection and Native Auto-Salvage",
		},
		kw = {
			"gear",
			"roll",
			"grade",
			"protection",
			"native",
			"auto",
			"salvage",
			"anime",
			"pixel",
			"legends",
			"upgrades",
			"unlocked",
			"sync",
			"upgrade",
			"equipped",
		},
		s = {
			"Open the Upgrades section in Anime Pixel Legends.",
			"Find and enable \"Gear, Roll-Grade Protection & Native Auto-Salvage\".",
			"Set its options for your goal (keywords: gear, roll, grade, protection, native, auto).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"gear\".",
		},
		noteEn = "Best for: gear, roll, grade, protection, native, auto, salvage, anime. Game: Anime Pixel"
			.. " Legends. Section: Upgrades.",
		noteFr = "Idéal pour : gear, roll, grade, protection, native, auto, salvage, anime. Jeu : Anime Pixel"
			.. " Legends. Section : Upgrades.",
		rel = {
			"Crest Roller",
			"Tavern, Ramen & Team Awakening",
			"Live Status & Timers",
		},
	},

	{
		id = "KB-0072",
		g = "anime-pixel-legends",
		c = "Upgrades",
		n = "Crest Roller",
		d = "Team fighter crest auto-roller with min rarity stop and native crestSkip sync.",
		k = "crest roller anime pixel legends upgrades team fighter auto min rarity stop native crestskip"
			.. " sync",
		a = {
			"Crest Roller",
			"Upgrades Crest Roller",
			"Anime Pixel Legends Crest Roller",
		},
		kw = {
			"crest",
			"roller",
			"anime",
			"pixel",
			"legends",
			"upgrades",
			"team",
			"fighter",
			"auto",
			"min",
			"rarity",
			"stop",
			"native",
			"crestskip",
			"sync",
		},
		s = {
			"Open the Upgrades section in Anime Pixel Legends.",
			"Find and enable \"Crest Roller\".",
			"Set its options for your goal (keywords: crest, roller, anime, pixel, legends, upgrades).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"crest\".",
		},
		noteEn = "Best for: crest, roller, anime, pixel, legends, upgrades, team, fighter. Game: Anime Pixel"
			.. " Legends. Section: Upgrades.",
		noteFr = "Idéal pour : crest, roller, anime, pixel, legends, upgrades, team, fighter. Jeu : Anime"
			.. " Pixel Legends. Section : Upgrades.",
		rel = {
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Tavern, Ramen & Team Awakening",
			"Live Status & Timers",
		},
	},

	{
		id = "KB-0073",
		g = "anime-pixel-legends",
		c = "Upgrades",
		n = "Tavern, Ramen & Team Awakening",
		d = "Auto collect & send tavern, reroll board, ramen auto cook/eat, team dupe merge, and Awaken"
			.. " Ready Team (Medals, Gems & Stones).",
		k = "tavern ramen team awakening anime pixel legends upgrades auto collect send reroll board cook"
			.. " eat dupe merge awaken ready medals gems stones",
		a = {
			"Tavern, Ramen & Team Awakening",
			"Upgrades Tavern, Ramen & Team Awakening",
			"Anime Pixel Legends Tavern, Ramen & Team Awakening",
			"Tavern, Ramen and Team Awakening",
		},
		kw = {
			"tavern",
			"ramen",
			"team",
			"awakening",
			"anime",
			"pixel",
			"legends",
			"upgrades",
			"auto",
			"collect",
			"send",
			"reroll",
			"board",
			"cook",
			"eat",
			"dupe",
			"merge",
			"awaken",
			"ready",
			"medals",
			"gems",
			"stones",
		},
		s = {
			"Open the Upgrades section in Anime Pixel Legends.",
			"Find and enable \"Tavern, Ramen & Team Awakening\".",
			"Set its options for your goal (keywords: tavern, ramen, team, awakening, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"tavern\".",
		},
		noteEn = "Best for: tavern, ramen, team, awakening, anime, pixel, legends, upgrades. Game: Anime Pixel"
			.. " Legends. Section: Upgrades.",
		noteFr = "Idéal pour : tavern, ramen, team, awakening, anime, pixel, legends, upgrades. Jeu : Anime"
			.. " Pixel Legends. Section : Upgrades.",
		rel = {
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Crest Roller",
			"Live Status & Timers",
		},
	},

	{
		id = "KB-0074",
		g = "anime-pixel-legends",
		c = "Events",
		n = "Pixelmas & Live Seasonal Token Shops",
		d = "Auto claim Pixelmas quests, open Frost Crystals, daily stock buyer, live Arena & Guild token"
			.. " shops with stock/coin checks.",
		k = "pixelmas live seasonal token shops anime pixel legends events auto claim quests open frost"
			.. " crystals daily stock buyer arena guild coin checks",
		a = {
			"Pixelmas & Live Seasonal Token Shops",
			"Events Pixelmas & Live Seasonal Token Shops",
			"Anime Pixel Legends Pixelmas & Live Seasonal Token Shops",
			"Pixelmas and Live Seasonal Token Shops",
		},
		kw = {
			"pixelmas",
			"live",
			"seasonal",
			"token",
			"shops",
			"anime",
			"pixel",
			"legends",
			"events",
			"auto",
			"claim",
			"quests",
			"open",
			"frost",
			"crystals",
			"daily",
			"stock",
			"buyer",
			"arena",
			"guild",
			"coin",
			"checks",
		},
		s = {
			"Open the Events section in Anime Pixel Legends.",
			"Find and enable \"Pixelmas & Live Seasonal Token Shops\".",
			"Set its options for your goal (keywords: pixelmas, live, seasonal, token, shops, anime).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"pixelmas\".",
		},
		noteEn = "Best for: pixelmas, live, seasonal, token, shops, anime, pixel, legends. Game: Anime Pixel"
			.. " Legends. Section: Events.",
		noteFr = "Idéal pour : pixelmas, live, seasonal, token, shops, anime, pixel, legends. Jeu : Anime"
			.. " Pixel Legends. Section : Events.",
		rel = {
			"Rewards, VIP XP, Index & Codes",
			"Live Status & Timers",
			"Auto Story & Infinite",
		},
	},

	{
		id = "KB-0075",
		g = "anime-pixel-legends",
		c = "Events",
		n = "Rewards, VIP XP, Index & Codes",
		d = "Auto claim All/Offline/Daily/Group/Item Index/Daily VIP XP rewards plus custom and bulk code"
			.. " redeemer.",
		k = "rewards vip index codes anime pixel legends events auto claim all offline daily group item"
			.. " plus custom bulk code redeemer",
		a = {
			"Rewards, VIP XP, Index & Codes",
			"Events Rewards, VIP XP, Index & Codes",
			"Anime Pixel Legends Rewards, VIP XP, Index & Codes",
			"Rewards, VIP XP, Index and Codes",
		},
		kw = {
			"rewards",
			"vip",
			"index",
			"codes",
			"anime",
			"pixel",
			"legends",
			"events",
			"auto",
			"claim",
			"all",
			"offline",
			"daily",
			"group",
			"item",
			"plus",
			"custom",
			"bulk",
			"code",
			"redeemer",
		},
		s = {
			"Open the Events section in Anime Pixel Legends.",
			"Find and enable \"Rewards, VIP XP, Index & Codes\".",
			"Set its options for your goal (keywords: rewards, vip, index, codes, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"rewards\".",
		},
		noteEn = "Best for: rewards, vip, index, codes, anime, pixel, legends, events. Game: Anime Pixel"
			.. " Legends. Section: Events.",
		noteFr = "Idéal pour : rewards, vip, index, codes, anime, pixel, legends, events. Jeu : Anime Pixel"
			.. " Legends. Section : Events.",
		rel = {
			"Pixelmas & Live Seasonal Token Shops",
			"Live Status & Timers",
			"Auto Story & Infinite",
		},
	},

	{
		id = "KB-0076",
		g = "anime-pixel-legends",
		c = "Drops",
		n = "Drop Feed & Discord Webhook",
		d = "Bottom-right rarity-tinted drop cards (with roll grade tags) and rate-limited Discord"
			.. " webhook alerts with timed reports.",
		k = "drop feed discord webhook anime pixel legends drops bottom right rarity tinted cards roll"
			.. " grade tags rate limited alerts timed reports",
		a = {
			"Drop Feed & Discord Webhook",
			"Drops Drop Feed & Discord Webhook",
			"Anime Pixel Legends Drop Feed & Discord Webhook",
			"Drop Feed and Discord Webhook",
		},
		kw = {
			"drop",
			"feed",
			"discord",
			"webhook",
			"anime",
			"pixel",
			"legends",
			"drops",
			"bottom",
			"right",
			"rarity",
			"tinted",
			"cards",
			"roll",
			"grade",
			"tags",
			"rate",
			"limited",
			"alerts",
			"timed",
			"reports",
		},
		s = {
			"Open the Drops section in Anime Pixel Legends.",
			"Find and enable \"Drop Feed & Discord Webhook\".",
			"Set its options for your goal (keywords: drop, feed, discord, webhook, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"drop\".",
		},
		noteEn = "Best for: drop, feed, discord, webhook, anime, pixel, legends, drops. Game: Anime Pixel"
			.. " Legends. Section: Drops.",
		noteFr = "Idéal pour : drop, feed, discord, webhook, anime, pixel, legends, drops. Jeu : Anime Pixel"
			.. " Legends. Section : Drops.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
		},
	},

	{
		id = "KB-0077",
		g = "anime-pixel-legends",
		c = "Performance",
		n = "FPS Boost & Screen Overlays",
		d = "Game-specific reversible FPS boost plus White/Black Screen overlays (3D off).",
		k = "fps boost screen overlays anime pixel legends performance game specific reversible plus"
			.. " white black off",
		a = {
			"FPS Boost & Screen Overlays",
			"Performance FPS Boost & Screen Overlays",
			"Anime Pixel Legends FPS Boost & Screen Overlays",
			"FPS Boost and Screen Overlays",
		},
		kw = {
			"fps",
			"boost",
			"screen",
			"overlays",
			"anime",
			"pixel",
			"legends",
			"performance",
			"game",
			"specific",
			"reversible",
			"plus",
			"white",
			"black",
			"off",
		},
		s = {
			"Open the Performance section in Anime Pixel Legends.",
			"Find and enable \"FPS Boost & Screen Overlays\".",
			"Set its options for your goal (keywords: fps, boost, screen, overlays, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"fps\".",
		},
		noteEn = "Best for: fps, boost, screen, overlays, anime, pixel, legends, performance. Game: Anime"
			.. " Pixel Legends. Section: Performance.",
		noteFr = "Idéal pour : fps, boost, screen, overlays, anime, pixel, legends, performance. Jeu : Anime"
			.. " Pixel Legends. Section : Performance.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
		},
	},

	{
		id = "KB-0078",
		g = "anime-pixel-legends",
		c = "Settings",
		n = "Safety, Config Share & Feedback",
		d = "Anti AFK (20m + 18m timer), Auto Hide UI, Auto Rejoin, Server Hop, PHCFG1 Config Share, and"
			.. " PLua Feedback.",
		k = "safety config share feedback anime pixel legends settings anti afk 20m 18m timer auto hide"
			.. " rejoin server hop phcfg1 plua",
		a = {
			"Safety, Config Share & Feedback",
			"Settings Safety, Config Share & Feedback",
			"Anime Pixel Legends Safety, Config Share & Feedback",
			"Safety, Config Share and Feedback",
		},
		kw = {
			"safety",
			"config",
			"share",
			"feedback",
			"anime",
			"pixel",
			"legends",
			"settings",
			"anti",
			"afk",
			"20m",
			"18m",
			"timer",
			"auto",
			"hide",
			"rejoin",
			"server",
			"hop",
			"phcfg1",
			"plua",
		},
		s = {
			"Open the Settings section in Anime Pixel Legends.",
			"Find and enable \"Safety, Config Share & Feedback\".",
			"Set its options for your goal (keywords: safety, config, share, feedback, anime, pixel).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"safety\".",
		},
		noteEn = "Best for: safety, config, share, feedback, anime, pixel, legends, settings. Game: Anime"
			.. " Pixel Legends. Section: Settings.",
		noteFr = "Idéal pour : safety, config, share, feedback, anime, pixel, legends, settings. Jeu : Anime"
			.. " Pixel Legends. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

	{
		id = "KB-0079",
		g = "steal-an-anime-pack",
		c = "Farm",
		n = "Live Session & Economy Card",
		d = "Compact colorized card with Active Mode, Uptime, Cash/Income/s, Speed/Gems/Souls/Magic"
			.. " Gems/Snowflakes, Progression (incl. Krampus Parts x/6), and Coach Shop restock countdown.",
		k = "live session economy card steal anime pack farm compact colorized active mode uptime cash"
			.. " income speed gems souls magic snowflakes progression incl krampus parts",
		a = {
			"Live Session & Economy Card",
			"Farm Live Session & Economy Card",
			"Steal an Anime Pack Live Session & Economy Card",
			"Live Session and Economy Card",
		},
		kw = {
			"live",
			"session",
			"economy",
			"card",
			"steal",
			"anime",
			"pack",
			"farm",
			"compact",
			"colorized",
			"active",
			"mode",
			"uptime",
			"cash",
			"income",
			"speed",
			"gems",
			"souls",
			"magic",
			"snowflakes",
			"progression",
			"incl",
			"krampus",
			"parts",
		},
		s = {
			"Open the Farm section in Steal an Anime Pack.",
			"Find and enable \"Live Session & Economy Card\".",
			"Set its options for your goal (keywords: live, session, economy, card, steal, anime).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"live\".",
		},
		noteEn = "Best for: live, session, economy, card, steal, anime, pack, farm. Game: Steal an Anime Pack."
			.. " Section: Farm.",
		noteFr = "Idéal pour : live, session, economy, card, steal, anime, pack, farm. Jeu : Steal an Anime"
			.. " Pack. Section : Farm.",
		rel = {
			"Auto Steal Packs & Enemy Avoidance",
			"Event Farming, Krampus Raid, Treadmill & Towers",
			"Pack Management, Smart Auto Sell & Auto Lock",
		},
	},

	{
		id = "KB-0080",
		g = "steal-an-anime-pack",
		c = "Farm",
		n = "Auto Steal Packs & Enemy Avoidance",
		d = "Anti-snapback Safe Step & Walk movement, Return Target, Enemy Avoidance modes, 17 stages, 21"
			.. " rarities, 13 size tiers, 12 mutations (incl. Christmas & Krampus), weight/distance filters,"
			.. " and priority sorting.",
		k = "auto steal packs enemy avoidance anime pack farm anti snapback safe step walk movement"
			.. " return target modes stages rarities size tiers mutations incl christmas",
		a = {
			"Auto Steal Packs & Enemy Avoidance",
			"Steal Packs & Enemy Avoidance",
			"Farm Auto Steal Packs & Enemy Avoidance",
			"Steal an Anime Pack Auto Steal Packs & Enemy Avoidance",
			"Auto Steal Packs and Enemy Avoidance",
		},
		kw = {
			"auto",
			"steal",
			"packs",
			"enemy",
			"avoidance",
			"anime",
			"pack",
			"farm",
			"anti",
			"snapback",
			"safe",
			"step",
			"walk",
			"movement",
			"return",
			"target",
			"modes",
			"stages",
			"rarities",
			"size",
			"tiers",
			"mutations",
			"incl",
			"christmas",
		},
		s = {
			"Open the Farm section in Steal an Anime Pack.",
			"Find and enable \"Auto Steal Packs & Enemy Avoidance\".",
			"Set its options for your goal (keywords: auto, steal, packs, enemy, avoidance, anime).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, steal, packs, enemy, avoidance, anime, pack, farm. Game: Steal an Anime"
			.. " Pack. Section: Farm.",
		noteFr = "Idéal pour : auto, steal, packs, enemy, avoidance, anime, pack, farm. Jeu : Steal an Anime"
			.. " Pack. Section : Farm.",
		rel = {
			"Live Session & Economy Card",
			"Event Farming, Krampus Raid, Treadmill & Towers",
			"Pack Management, Smart Auto Sell & Auto Lock",
		},
	},

	{
		id = "KB-0081",
		g = "steal-an-anime-pack",
		c = "Farm",
		n = "Event Farming, Krampus Raid, Treadmill & Towers",
		d = "Auto Mutated Packs, Dragon Balls, Dragon Event, Shenron, Christmas Gifts, Krampus Key"
			.. " Auto-Deposit (with Keep Rare+ L8+ guard), Auto Summon Krampus (6 Parts), Auto Treadmill with"
			.. " Boost token responder, and Auto Tower Farm (Stage1–Stage11).",
		k = "event farming krampus raid treadmill towers steal anime pack farm auto mutated packs dragon"
			.. " balls shenron christmas gifts key deposit keep rare guard summon",
		a = {
			"Event Farming, Krampus Raid, Treadmill & Towers",
			"Farm Event Farming, Krampus Raid, Treadmill & Towers",
			"Steal an Anime Pack Event Farming, Krampus Raid, Treadmill & Towers",
			"Event Farming, Krampus Raid, Treadmill and Towers",
		},
		kw = {
			"event",
			"farming",
			"krampus",
			"raid",
			"treadmill",
			"towers",
			"steal",
			"anime",
			"pack",
			"farm",
			"auto",
			"mutated",
			"packs",
			"dragon",
			"balls",
			"shenron",
			"christmas",
			"gifts",
			"key",
			"deposit",
			"keep",
			"rare",
			"guard",
			"summon",
		},
		s = {
			"Open the Farm section in Steal an Anime Pack.",
			"Find and enable \"Event Farming, Krampus Raid, Treadmill & Towers\".",
			"Set its options for your goal (keywords: event, farming, krampus, raid, treadmill, towers).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"event\".",
		},
		noteEn = "Best for: event, farming, krampus, raid, treadmill, towers, steal, anime. Game: Steal an"
			.. " Anime Pack. Section: Farm.",
		noteFr = "Idéal pour : event, farming, krampus, raid, treadmill, towers, steal, anime. Jeu : Steal an"
			.. " Anime Pack. Section : Farm.",
		rel = {
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
			"Pack Management, Smart Auto Sell & Auto Lock",
		},
	},

	{
		id = "KB-0082",
		g = "steal-an-anime-pack",
		c = "Packs",
		n = "Pack Management, Smart Auto Sell & Auto Lock",
		d = "Auto Place (valid AnimeArea + priority), Auto Open, TimeSkip, Equip Best Units/Gear, Smart"
			.. " Auto Sell & Auto Lock with rarity, size, income, weight, mutation, trait & grade rules.",
		k = "pack management smart auto sell lock steal anime packs place valid animearea priority open"
			.. " timeskip equip best units gear rarity size income weight mutation",
		a = {
			"Pack Management, Smart Auto Sell & Auto Lock",
			"Packs Pack Management, Smart Auto Sell & Auto Lock",
			"Steal an Anime Pack Pack Management, Smart Auto Sell & Auto Lock",
			"Pack Management, Smart Auto Sell and Auto Lock",
		},
		kw = {
			"pack",
			"management",
			"smart",
			"auto",
			"sell",
			"lock",
			"steal",
			"anime",
			"packs",
			"place",
			"valid",
			"animearea",
			"priority",
			"open",
			"timeskip",
			"equip",
			"best",
			"units",
			"gear",
			"rarity",
			"size",
			"income",
			"weight",
			"mutation",
		},
		s = {
			"Open the Packs section in Steal an Anime Pack.",
			"Find and enable \"Pack Management, Smart Auto Sell & Auto Lock\".",
			"Set its options for your goal (keywords: pack, management, smart, auto, sell, lock).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"pack\".",
		},
		noteEn = "Best for: pack, management, smart, auto, sell, lock, steal, anime. Game: Steal an Anime"
			.. " Pack. Section: Packs.",
		noteFr = "Idéal pour : pack, management, smart, auto, sell, lock, steal, anime. Jeu : Steal an Anime"
			.. " Pack. Section : Packs.",
		rel = {
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
			"Event Farming, Krampus Raid, Treadmill & Towers",
		},
	},

	{
		id = "KB-0083",
		g = "steal-an-anime-pack",
		c = "Summon",
		n = "Summon, Boundless Craft, Christmas Rerolls & Awakenings",
		d = "Live Summon balances/pities, Auto Summon (+ Divinity Spins), Boundless Craft Spin & Old"
			.. " Fragment Exchange, Standard & Christmas Trait/Grade Rerollers (Snowflakes & Magic Gems up to"
			.. " Ice x2222), Unit Awakening (Divinity+), and Size/DNA Modifiers.",
		k = "summon boundless craft christmas rerolls awakenings steal anime pack live balances pities"
			.. " auto divinity spins spin old fragment exchange standard trait grade rerollers snowflakes",
		a = {
			"Summon, Boundless Craft, Christmas Rerolls & Awakenings",
			"Summon Summon, Boundless Craft, Christmas Rerolls & Awakenings",
			"Steal an Anime Pack Summon, Boundless Craft, Christmas Rerolls & Awakenings",
			"Summon, Boundless Craft, Christmas Rerolls and Awakenings",
		},
		kw = {
			"summon",
			"boundless",
			"craft",
			"christmas",
			"rerolls",
			"awakenings",
			"steal",
			"anime",
			"pack",
			"live",
			"balances",
			"pities",
			"auto",
			"divinity",
			"spins",
			"spin",
			"old",
			"fragment",
			"exchange",
			"standard",
			"trait",
			"grade",
			"rerollers",
			"snowflakes",
		},
		s = {
			"Open the Summon section in Steal an Anime Pack.",
			"Find and enable \"Summon, Boundless Craft, Christmas Rerolls & Awakenings\".",
			"Set its options for your goal (keywords: summon, boundless, craft, christmas, rerolls,"
				.. " awakenings).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"summon\".",
		},
		noteEn = "Best for: summon, boundless, craft, christmas, rerolls, awakenings, steal, anime. Game:"
			.. " Steal an Anime Pack. Section: Summon.",
		noteFr = "Idéal pour : summon, boundless, craft, christmas, rerolls, awakenings, steal, anime. Jeu :"
			.. " Steal an Anime Pack. Section : Summon.",
		rel = {
			"Fighter Summons",
			"Pets, Eggs & Charm Capsules",
			"Live Session & Economy Card",
		},
	},

	{
		id = "KB-0084",
		g = "steal-an-anime-pack",
		c = "Upgrades",
		n = "Core Upgrades, Auras, Coaches & 27 Promo Codes",
		d = "Keep Cash Reserve, Auto Treadmill/Base/Hatch Luck/Rebirth, Cash Auras (#1–#29), Rotating"
			.. " Cash Coaches (#1–#26), Daily/FreeGift/Offline/Index claimers (incl. Christmas & Krampus),"
			.. " and 27 Active Codes (incl. 11 Update 6.5 codes).",
		k = "core upgrades auras coaches promo codes steal anime pack keep cash reserve auto treadmill"
			.. " base hatch luck rebirth rotating daily freegift offline index claimers",
		a = {
			"Core Upgrades, Auras, Coaches & 27 Promo Codes",
			"Upgrades Core Upgrades, Auras, Coaches & 27 Promo Codes",
			"Steal an Anime Pack Core Upgrades, Auras, Coaches & 27 Promo Codes",
			"Core Upgrades, Auras, Coaches and 27 Promo Codes",
		},
		kw = {
			"core",
			"upgrades",
			"auras",
			"coaches",
			"promo",
			"codes",
			"steal",
			"anime",
			"pack",
			"keep",
			"cash",
			"reserve",
			"auto",
			"treadmill",
			"base",
			"hatch",
			"luck",
			"rebirth",
			"rotating",
			"daily",
			"freegift",
			"offline",
			"index",
			"claimers",
		},
		s = {
			"Open the Upgrades section in Steal an Anime Pack.",
			"Find and enable \"Core Upgrades, Auras, Coaches & 27 Promo Codes\".",
			"Set its options for your goal (keywords: core, upgrades, auras, coaches, promo, codes).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"core\".",
		},
		noteEn = "Best for: core, upgrades, auras, coaches, promo, codes, steal, anime. Game: Steal an Anime"
			.. " Pack. Section: Upgrades.",
		noteFr = "Idéal pour : core, upgrades, auras, coaches, promo, codes, steal, anime. Jeu : Steal an"
			.. " Anime Pack. Section : Upgrades.",
		rel = {
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Crest Roller",
			"Tavern, Ramen & Team Awakening",
		},
	},

	{
		id = "KB-0085",
		g = "steal-an-anime-pack",
		c = "World",
		n = "Pack ESP, Player ESP, Teleports & Saved Positions",
		d = "Customizable Pack ESP (Highlight/Tag modes + distance cap), colored Player ESP, Landmark"
			.. " (incl. Krampus Portal)/Stage/Player teleports, persistent Saved Position + Auto Return, and"
			.. " Hide Title.",
		k = "pack esp player teleports saved positions steal anime world customizable highlight tag modes"
			.. " distance cap colored landmark incl krampus portal stage persistent position auto",
		a = {
			"Pack ESP, Player ESP, Teleports & Saved Positions",
			"World Pack ESP, Player ESP, Teleports & Saved Positions",
			"Steal an Anime Pack Pack ESP, Player ESP, Teleports & Saved Positions",
			"Pack ESP, Player ESP, Teleports and Saved Positions",
		},
		kw = {
			"pack",
			"esp",
			"player",
			"teleports",
			"saved",
			"positions",
			"steal",
			"anime",
			"world",
			"customizable",
			"highlight",
			"tag",
			"modes",
			"distance",
			"cap",
			"colored",
			"landmark",
			"incl",
			"krampus",
			"portal",
			"stage",
			"persistent",
			"position",
			"auto",
		},
		s = {
			"Open the World section in Steal an Anime Pack.",
			"Find and enable \"Pack ESP, Player ESP, Teleports & Saved Positions\".",
			"Set its options for your goal (keywords: pack, esp, player, teleports, saved, positions).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"pack\".",
		},
		noteEn = "Best for: pack, esp, player, teleports, saved, positions, steal, anime. Game: Steal an Anime"
			.. " Pack. Section: World.",
		noteFr = "Idéal pour : pack, esp, player, teleports, saved, positions, steal, anime. Jeu : Steal an"
			.. " Anime Pack. Section : World.",
		rel = {
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
			"Event Farming, Krampus Raid, Treadmill & Towers",
		},
	},

	{
		id = "KB-0086",
		g = "steal-an-anime-pack",
		c = "Alerts",
		n = "Drop Feed Overlay & Discord Webhooks",
		d = "Customizable slide-in drop cards (position, max stack, duration, rarity/mutation filters)"
			.. " and rate-limited Discord Webhooks with Ping ID, Embed Color, thumbnails, and timed stat"
			.. " reports.",
		k = "drop feed overlay discord webhooks steal anime pack alerts customizable slide cards position"
			.. " max stack duration rarity mutation filters rate limited ping embed color",
		a = {
			"Drop Feed Overlay & Discord Webhooks",
			"Alerts Drop Feed Overlay & Discord Webhooks",
			"Steal an Anime Pack Drop Feed Overlay & Discord Webhooks",
			"Drop Feed Overlay and Discord Webhooks",
		},
		kw = {
			"drop",
			"feed",
			"overlay",
			"discord",
			"webhooks",
			"steal",
			"anime",
			"pack",
			"alerts",
			"customizable",
			"slide",
			"cards",
			"position",
			"max",
			"stack",
			"duration",
			"rarity",
			"mutation",
			"filters",
			"rate",
			"limited",
			"ping",
			"embed",
			"color",
		},
		s = {
			"Open the Alerts section in Steal an Anime Pack.",
			"Find and enable \"Drop Feed Overlay & Discord Webhooks\".",
			"Set its options for your goal (keywords: drop, feed, overlay, discord, webhooks, steal).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"drop\".",
		},
		noteEn = "Best for: drop, feed, overlay, discord, webhooks, steal, anime, pack. Game: Steal an Anime"
			.. " Pack. Section: Alerts.",
		noteFr = "Idéal pour : drop, feed, overlay, discord, webhooks, steal, anime, pack. Jeu : Steal an"
			.. " Anime Pack. Section : Alerts.",
		rel = {
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
			"Event Farming, Krampus Raid, Treadmill & Towers",
		},
	},

	{
		id = "KB-0087",
		g = "steal-an-anime-pack",
		c = "Settings",
		n = "Safety, FPS Boost, Config Share & Feedback",
		d = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Server Hop/Low Hop, reversible FPS"
			.. " Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config profiles.",
		k = "safety fps boost config share feedback steal anime pack settings game anti afk auto hide"
			.. " rejoin server hop low reversible white black screen overlays",
		a = {
			"Safety, FPS Boost, Config Share & Feedback",
			"Settings Safety, FPS Boost, Config Share & Feedback",
			"Steal an Anime Pack Safety, FPS Boost, Config Share & Feedback",
			"Safety, FPS Boost, Config Share and Feedback",
		},
		kw = {
			"safety",
			"fps",
			"boost",
			"config",
			"share",
			"feedback",
			"steal",
			"anime",
			"pack",
			"settings",
			"game",
			"anti",
			"afk",
			"auto",
			"hide",
			"rejoin",
			"server",
			"hop",
			"low",
			"reversible",
			"white",
			"black",
			"screen",
			"overlays",
		},
		s = {
			"Open the Settings section in Steal an Anime Pack.",
			"Find and enable \"Safety, FPS Boost, Config Share & Feedback\".",
			"Set its options for your goal (keywords: safety, fps, boost, config, share, feedback).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"safety\".",
		},
		noteEn = "Best for: safety, fps, boost, config, share, feedback, steal, anime. Game: Steal an Anime"
			.. " Pack. Section: Settings.",
		noteFr = "Idéal pour : safety, fps, boost, config, share, feedback, steal, anime. Jeu : Steal an Anime"
			.. " Pack. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

	{
		id = "KB-0088",
		g = "snipe-for-animals",
		c = "Snipe",
		n = "Live Telemetry & Pause All",
		d = "Real-time colorized phase/gun/range/money/herd/chest/rift telemetry, live Admin Boosts"
			.. " readout, and Pause All button.",
		k = "live telemetry pause all snipe animals real time colorized phase gun range money herd chest"
			.. " rift admin boosts readout button",
		a = {
			"Live Telemetry & Pause All",
			"Snipe Live Telemetry & Pause All",
			"Snipe For Animals Live Telemetry & Pause All",
			"Live Telemetry and Pause All",
		},
		kw = {
			"live",
			"telemetry",
			"pause",
			"all",
			"snipe",
			"animals",
			"real",
			"time",
			"colorized",
			"phase",
			"gun",
			"range",
			"money",
			"herd",
			"chest",
			"rift",
			"admin",
			"boosts",
			"readout",
			"button",
		},
		s = {
			"Open the Snipe section in Snipe For Animals.",
			"Find and enable \"Live Telemetry & Pause All\".",
			"Set its options for your goal (keywords: live, telemetry, pause, all, snipe, animals).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"live\".",
		},
		noteEn = "Best for: live, telemetry, pause, all, snipe, animals, real, time. Game: Snipe For Animals."
			.. " Section: Snipe.",
		noteFr = "Idéal pour : live, telemetry, pause, all, snipe, animals, real, time. Jeu : Snipe For"
			.. " Animals. Section : Snipe.",
		rel = {
			"Auto Snipe & Lucky Snipe Gate",
			"Targeting Priority, Filters, Aim Assist & World ESP",
			"AFK Dummy Training & 4-Phase Smart Cycle",
		},
	},

	{
		id = "KB-0089",
		g = "snipe-for-animals",
		c = "Snipe",
		n = "Auto Snipe & Lucky Snipe Gate",
		d = "Active Target readout, Safe Human / Adaptive Fast / Manual Cooldown pacing with server"
			.. " refusal adaptive backoff, Shooting Line pin, Auto Hold Gun, 8s WASD pause, Focus Best, Catch"
			.. " Best Once, and Lucky Snipe tier/mutation/size/odds/index gates.",
		k = "auto snipe lucky gate animals active target readout safe human adaptive fast manual cooldown"
			.. " pacing server refusal backoff shooting line pin hold gun wasd",
		a = {
			"Auto Snipe & Lucky Snipe Gate",
			"Snipe & Lucky Snipe Gate",
			"Snipe Auto Snipe & Lucky Snipe Gate",
			"Snipe For Animals Auto Snipe & Lucky Snipe Gate",
			"Auto Snipe and Lucky Snipe Gate",
		},
		kw = {
			"auto",
			"snipe",
			"lucky",
			"gate",
			"animals",
			"active",
			"target",
			"readout",
			"safe",
			"human",
			"adaptive",
			"fast",
			"manual",
			"cooldown",
			"pacing",
			"server",
			"refusal",
			"backoff",
			"shooting",
			"line",
			"pin",
			"hold",
			"gun",
			"wasd",
		},
		s = {
			"Open the Snipe section in Snipe For Animals.",
			"Find and enable \"Auto Snipe & Lucky Snipe Gate\".",
			"Set its options for your goal (keywords: auto, snipe, lucky, gate, animals, active).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, snipe, lucky, gate, animals, active, target, readout. Game: Snipe For"
			.. " Animals. Section: Snipe.",
		noteFr = "Idéal pour : auto, snipe, lucky, gate, animals, active, target, readout. Jeu : Snipe For"
			.. " Animals. Section : Snipe.",
		rel = {
			"Live Telemetry & Pause All",
			"Targeting Priority, Filters, Aim Assist & World ESP",
			"AFK Dummy Training & 4-Phase Smart Cycle",
		},
	},

	{
		id = "KB-0090",
		g = "snipe-for-animals",
		c = "Snipe",
		n = "Targeting Priority, Filters, Aim Assist & World ESP",
		d = "7 priority modes, stage/tier/mutation/size/odds/species filters, Auto Max Scope Zoom, Manual"
			.. " RMB Aim Assist (Soft/Snap + strength), Rare Target in Range alerts, and"
			.. " Highlight/Billboard/Range Edge ESP.",
		k = "targeting priority filters aim assist world esp snipe animals modes stage tier mutation size"
			.. " odds species auto max scope zoom manual rmb soft snap",
		a = {
			"Targeting Priority, Filters, Aim Assist & World ESP",
			"Snipe Targeting Priority, Filters, Aim Assist & World ESP",
			"Snipe For Animals Targeting Priority, Filters, Aim Assist & World ESP",
			"Targeting Priority, Filters, Aim Assist and World ESP",
		},
		kw = {
			"targeting",
			"priority",
			"filters",
			"aim",
			"assist",
			"world",
			"esp",
			"snipe",
			"animals",
			"modes",
			"stage",
			"tier",
			"mutation",
			"size",
			"odds",
			"species",
			"auto",
			"max",
			"scope",
			"zoom",
			"manual",
			"rmb",
			"soft",
			"snap",
		},
		s = {
			"Open the Snipe section in Snipe For Animals.",
			"Find and enable \"Targeting Priority, Filters, Aim Assist & World ESP\".",
			"Set its options for your goal (keywords: targeting, priority, filters, aim, assist, world).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"targeting\".",
		},
		noteEn = "Best for: targeting, priority, filters, aim, assist, world, esp, snipe. Game: Snipe For"
			.. " Animals. Section: Snipe.",
		noteFr = "Idéal pour : targeting, priority, filters, aim, assist, world, esp, snipe. Jeu : Snipe For"
			.. " Animals. Section : Snipe.",
		rel = {
			"Live Telemetry & Pause All",
			"Auto Snipe & Lucky Snipe Gate",
			"AFK Dummy Training & 4-Phase Smart Cycle",
		},
	},

	{
		id = "KB-0091",
		g = "snipe-for-animals",
		c = "Training",
		n = "AFK Dummy Training & 4-Phase Smart Cycle",
		d = "Auto Train Dummy with safe tap-button AFK Boost, stage/points stop targets,"
			.. " reserve-protected Dummy Upgrades, 4-phase Smart Cycle (Train First / Hunt First / Chores"
			.. " First), 6 event preemption gates (incl. Treasure Chest / Dragon), phase-aware trails, and"
			.. " ROI Progression Optimizer.",
		k = "afk dummy training phase smart cycle snipe animals auto train safe tap button boost stage"
			.. " points stop targets reserve protected upgrades first hunt chores",
		a = {
			"AFK Dummy Training & 4-Phase Smart Cycle",
			"Training AFK Dummy Training & 4-Phase Smart Cycle",
			"Snipe For Animals AFK Dummy Training & 4-Phase Smart Cycle",
			"AFK Dummy Training and 4-Phase Smart Cycle",
		},
		kw = {
			"afk",
			"dummy",
			"training",
			"phase",
			"smart",
			"cycle",
			"snipe",
			"animals",
			"auto",
			"train",
			"safe",
			"tap",
			"button",
			"boost",
			"stage",
			"points",
			"stop",
			"targets",
			"reserve",
			"protected",
			"upgrades",
			"first",
			"hunt",
			"chores",
		},
		s = {
			"Open the Training section in Snipe For Animals.",
			"Find and enable \"AFK Dummy Training & 4-Phase Smart Cycle\".",
			"Set its options for your goal (keywords: afk, dummy, training, phase, smart, cycle).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"afk\".",
		},
		noteEn = "Best for: afk, dummy, training, phase, smart, cycle, snipe, animals. Game: Snipe For"
			.. " Animals. Section: Training.",
		noteFr = "Idéal pour : afk, dummy, training, phase, smart, cycle, snipe, animals. Jeu : Snipe For"
			.. " Animals. Section : Training.",
		rel = {
			"Live Telemetry & Pause All",
			"Auto Snipe & Lucky Snipe Gate",
			"Targeting Priority, Filters, Aim Assist & World ESP",
		},
	},

	{
		id = "KB-0092",
		g = "snipe-for-animals",
		c = "Pets & Farm",
		n = "Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns",
		d = "Auto Equip Best, Auto Claim Offline, 4 Smart Auto Sell modes with 7 layered protections,"
			.. " Auto Favorite rules, Auto Place/Hatch Eggs, Auto Hat Best Pets, Auto Buy/Equip Guns, Fence"
			.. " Upgrades, and Farm/Shop teleports.",
		k = "protected smart auto sell favorite eggs hats guns snipe animals pets farm equip best claim"
			.. " offline modes layered protections rules place hatch hat buy",
		a = {
			"Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns",
			"Pets & Farm Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns",
			"Snipe For Animals Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns",
			"Protected Smart Auto Sell, Auto Favorite, Eggs, Hats and Guns",
		},
		kw = {
			"protected",
			"smart",
			"auto",
			"sell",
			"favorite",
			"eggs",
			"hats",
			"guns",
			"snipe",
			"animals",
			"pets",
			"farm",
			"equip",
			"best",
			"claim",
			"offline",
			"modes",
			"layered",
			"protections",
			"rules",
			"place",
			"hatch",
			"hat",
			"buy",
		},
		s = {
			"Open the Pets & Farm section in Snipe For Animals.",
			"Find and enable \"Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns\".",
			"Set its options for your goal (keywords: protected, smart, auto, sell, favorite, eggs).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"protected\".",
		},
		noteEn = "Best for: protected, smart, auto, sell, favorite, eggs, hats, guns. Game: Snipe For Animals."
			.. " Section: Pets & Farm.",
		noteFr = "Idéal pour : protected, smart, auto, sell, favorite, eggs, hats, guns. Jeu : Snipe For"
			.. " Animals. Section : Pets & Farm.",
		rel = {
			"Live Telemetry & Pause All",
			"Auto Snipe & Lucky Snipe Gate",
			"Targeting Priority, Filters, Aim Assist & World ESP",
		},
	},

	{
		id = "KB-0093",
		g = "snipe-for-animals",
		c = "Events",
		n = "Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses",
		d = "Full Treasure Chest Vault & Plaza Gold Dragon automation (3x Head crits, Mash, hazard dodge"
			.. " & prison rescue), Daily Quests (Bounty Hunter) auto-claim & daily free reroll, Gold Mine"
			.. " Rift, Goblin Gold shop & Auto Collect Goblin Altar, Goblin King Boss, Gun Game Arena, Animal"
			.. " Index Trails, Free Chest, 14 verified promo codes + custom code, and equip-only Gun/Scope"
			.. " Skins.",
		k = "treasure chest gold dragon daily quests mine bosses snipe animals events full vault plaza"
			.. " automation head crits mash hazard dodge prison rescue bounty hunter",
		a = {
			"Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses",
			"Events Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses",
			"Snipe For Animals Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses",
			"Treasure Chest and Gold Dragon, Daily Quests, Gold Mine and Bosses",
		},
		kw = {
			"treasure",
			"chest",
			"gold",
			"dragon",
			"daily",
			"quests",
			"mine",
			"bosses",
			"snipe",
			"animals",
			"events",
			"full",
			"vault",
			"plaza",
			"automation",
			"head",
			"crits",
			"mash",
			"hazard",
			"dodge",
			"prison",
			"rescue",
			"bounty",
			"hunter",
		},
		s = {
			"Open the Events section in Snipe For Animals.",
			"Find and enable \"Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses\".",
			"Set its options for your goal (keywords: treasure, chest, gold, dragon, daily, quests).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"treasure\".",
		},
		noteEn = "Best for: treasure, chest, gold, dragon, daily, quests, mine, bosses. Game: Snipe For"
			.. " Animals. Section: Events.",
		noteFr = "Idéal pour : treasure, chest, gold, dragon, daily, quests, mine, bosses. Jeu : Snipe For"
			.. " Animals. Section : Events.",
		rel = {
			"Pixelmas & Live Seasonal Token Shops",
			"Rewards, VIP XP, Index & Codes",
			"Live Telemetry & Pause All",
		},
	},

	{
		id = "KB-0094",
		g = "snipe-for-animals",
		c = "Visuals",
		n = "Catch Drop Banners, Docked Status Pill & Discord Webhooks",
		d = "Non-overlapping top-right Catch Drop Banners with 2D creature portraits, compact"
			.. " bottom-center Docked Status Pill, live Boosts & Weather card, and rate-limited Discord"
			.. " Webhooks with catch/event/summary alerts.",
		k = "catch drop banners docked status pill discord webhooks snipe animals visuals non overlapping"
			.. " top right creature portraits compact bottom center live boosts weather card",
		a = {
			"Catch Drop Banners, Docked Status Pill & Discord Webhooks",
			"Visuals Catch Drop Banners, Docked Status Pill & Discord Webhooks",
			"Snipe For Animals Catch Drop Banners, Docked Status Pill & Discord Webhooks",
			"Catch Drop Banners, Docked Status Pill and Discord Webhooks",
		},
		kw = {
			"catch",
			"drop",
			"banners",
			"docked",
			"status",
			"pill",
			"discord",
			"webhooks",
			"snipe",
			"animals",
			"visuals",
			"non",
			"overlapping",
			"top",
			"right",
			"creature",
			"portraits",
			"compact",
			"bottom",
			"center",
			"live",
			"boosts",
			"weather",
			"card",
		},
		s = {
			"Open the Visuals section in Snipe For Animals.",
			"Find and enable \"Catch Drop Banners, Docked Status Pill & Discord Webhooks\".",
			"Set its options for your goal (keywords: catch, drop, banners, docked, status, pill).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"catch\".",
		},
		noteEn = "Best for: catch, drop, banners, docked, status, pill, discord, webhooks. Game: Snipe For"
			.. " Animals. Section: Visuals.",
		noteFr = "Idéal pour : catch, drop, banners, docked, status, pill, discord, webhooks. Jeu : Snipe For"
			.. " Animals. Section : Visuals.",
		rel = {
			"Live Telemetry & Pause All",
			"Auto Snipe & Lucky Snipe Gate",
			"Targeting Priority, Filters, Aim Assist & World ESP",
		},
	},

	{
		id = "KB-0095",
		g = "snipe-for-animals",
		c = "Settings",
		n = "Feedback, Safety, 14-Target FPS Boost & Config Sharing",
		d = "In-game Feedback, Auto Execute, Auto Hide UI, Anti AFK, Auto Rejoin, Pause >1 Player, Timed"
			.. " Rejoin, 2x2 Rejoin/Server Hop/Low Hop/Unload buttons, 14-target reversible FPS Boost,"
			.. " White/Black Screen overlays, PHCFG1 Config Share, Interface & Config profiles.",
		k = "feedback safety target fps boost config sharing snipe animals settings game auto execute"
			.. " hide anti afk rejoin pause player timed 2x2 server hop low",
		a = {
			"Feedback, Safety, 14-Target FPS Boost & Config Sharing",
			"Settings Feedback, Safety, 14-Target FPS Boost & Config Sharing",
			"Snipe For Animals Feedback, Safety, 14-Target FPS Boost & Config Sharing",
			"Feedback, Safety, 14-Target FPS Boost and Config Sharing",
		},
		kw = {
			"feedback",
			"safety",
			"target",
			"fps",
			"boost",
			"config",
			"sharing",
			"snipe",
			"animals",
			"settings",
			"game",
			"auto",
			"execute",
			"hide",
			"anti",
			"afk",
			"rejoin",
			"pause",
			"player",
			"timed",
			"2x2",
			"server",
			"hop",
			"low",
		},
		s = {
			"Open the Settings section in Snipe For Animals.",
			"Find and enable \"Feedback, Safety, 14-Target FPS Boost & Config Sharing\".",
			"Set its options for your goal (keywords: feedback, safety, target, fps, boost, config).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"feedback\".",
		},
		noteEn = "Best for: feedback, safety, target, fps, boost, config, sharing, snipe. Game: Snipe For"
			.. " Animals. Section: Settings.",
		noteFr = "Idéal pour : feedback, safety, target, fps, boost, config, sharing, snipe. Jeu : Snipe For"
			.. " Animals. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

	{
		id = "KB-0096",
		g = "anime-power-2",
		c = "Farm",
		n = "Auto Click, Auto Farm, Max Kill Time & Mob Priority",
		d = "4-island farming (26 enemies w/ real icons & difficulty colors), Max Kill Time stuck-mob"
			.. " auto-skip, draggable zone-reactive Mob Priority, Tween/Walk/Teleport, Perfect Position,"
			.. " Hover Farm & Auto Cast Abilities.",
		k = "auto click farm max kill time mob priority anime power island farming enemies real icons"
			.. " difficulty colors stuck skip draggable zone reactive tween walk",
		a = {
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Click, Auto Farm, Max Kill Time & Mob Priority",
			"Farm Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Anime Power 2 Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Auto Click, Auto Farm, Max Kill Time and Mob Priority",
		},
		kw = {
			"auto",
			"click",
			"farm",
			"max",
			"kill",
			"time",
			"mob",
			"priority",
			"anime",
			"power",
			"island",
			"farming",
			"enemies",
			"real",
			"icons",
			"difficulty",
			"colors",
			"stuck",
			"skip",
			"draggable",
			"zone",
			"reactive",
			"tween",
			"walk",
		},
		s = {
			"Open the Farm section in Anime Power 2.",
			"Find and enable \"Auto Click, Auto Farm, Max Kill Time & Mob Priority\".",
			"Set its options for your goal (keywords: auto, click, farm, max, kill, time).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"auto\".",
		},
		noteEn = "Best for: auto, click, farm, max, kill, time, mob, priority. Game: Anime Power 2. Section:"
			.. " Farm.",
		noteFr = "Idéal pour : auto, click, farm, max, kill, time, mob, priority. Jeu : Anime Power 2. Section"
			.. " : Farm.",
		rel = {
			"Live Quests Table, Draggable Quest Priority & Upgrades",
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
		},
	},

	{
		id = "KB-0097",
		g = "anime-power-2",
		c = "Farm",
		n = "Live Quests Table, Draggable Quest Priority & Upgrades",
		d = "Live Active Quests table, draggable Quest Priority, Auto Main/Trainer/Side/Secret/Daily"
			.. " Quests, Zone Unlock/Travel, Holy/Ki/Cursed progressions, Rank Up w/ Pause In Gamemodes,"
			.. " Level Stats, Auto Attack upgrades & Best Team/Powers.",
		k = "live quests table draggable quest priority upgrades anime power farm active auto main"
			.. " trainer side secret daily zone unlock travel holy cursed progressions rank",
		a = {
			"Live Quests Table, Draggable Quest Priority & Upgrades",
			"Farm Live Quests Table, Draggable Quest Priority & Upgrades",
			"Anime Power 2 Live Quests Table, Draggable Quest Priority & Upgrades",
			"Live Quests Table, Draggable Quest Priority and Upgrades",
		},
		kw = {
			"live",
			"quests",
			"table",
			"draggable",
			"quest",
			"priority",
			"upgrades",
			"anime",
			"power",
			"farm",
			"active",
			"auto",
			"main",
			"trainer",
			"side",
			"secret",
			"daily",
			"zone",
			"unlock",
			"travel",
			"holy",
			"cursed",
			"progressions",
			"rank",
		},
		s = {
			"Open the Farm section in Anime Power 2.",
			"Find and enable \"Live Quests Table, Draggable Quest Priority & Upgrades\".",
			"Set its options for your goal (keywords: live, quests, table, draggable, quest, priority).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"live\".",
		},
		noteEn = "Best for: live, quests, table, draggable, quest, priority, upgrades, anime. Game: Anime"
			.. " Power 2. Section: Farm.",
		noteFr = "Idéal pour : live, quests, table, draggable, quest, priority, upgrades, anime. Jeu : Anime"
			.. " Power 2. Section : Farm.",
		rel = {
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
		},
	},

	{
		id = "KB-0098",
		g = "anime-power-2",
		c = "Modes",
		n = "Dungeon & Frooze Raid Arbiter",
		d = "Scheduled Easy/Med/Hard dungeons w/ room caps & timing slots, Frooze Raid w/ Open Raids With"
			.. " Keys toggle, key reserve & wave cap, stuck watchdog, and Snapshot & Restore.",
		k = "dungeon frooze raid arbiter anime power modes scheduled easy med hard dungeons room caps"
			.. " timing slots open raids keys toggle key reserve wave cap",
		a = {
			"Dungeon & Frooze Raid Arbiter",
			"Modes Dungeon & Frooze Raid Arbiter",
			"Anime Power 2 Dungeon & Frooze Raid Arbiter",
			"Dungeon and Frooze Raid Arbiter",
		},
		kw = {
			"dungeon",
			"frooze",
			"raid",
			"arbiter",
			"anime",
			"power",
			"modes",
			"scheduled",
			"easy",
			"med",
			"hard",
			"dungeons",
			"room",
			"caps",
			"timing",
			"slots",
			"open",
			"raids",
			"keys",
			"toggle",
			"key",
			"reserve",
			"wave",
			"cap",
		},
		s = {
			"Open the Modes section in Anime Power 2.",
			"Find and enable \"Dungeon & Frooze Raid Arbiter\".",
			"Set its options for your goal (keywords: dungeon, frooze, raid, arbiter, anime, power).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"dungeon\".",
		},
		noteEn = "Best for: dungeon, frooze, raid, arbiter, anime, power, modes, scheduled. Game: Anime Power"
			.. " 2. Section: Modes.",
		noteFr = "Idéal pour : dungeon, frooze, raid, arbiter, anime, power, modes, scheduled. Jeu : Anime"
			.. " Power 2. Section : Modes.",
		rel = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
		},
	},

	{
		id = "KB-0099",
		g = "anime-power-2",
		c = "Summon",
		n = "Star Info, Recent Hatches, Gacha Info & Swords",
		d = "Best Unlocked star zone, live Star Info & Recent Hatches tables, Never Fuse shield, Gacha"
			.. " Zones filter, Skip When Best Owned, live Gacha Info table, Hide Summon/Roll/Drop Popups,"
			.. " Delete Weaker Swords When Full w/ Never Delete & native Sword Auto-Delete.",
		k = "star info recent hatches gacha swords anime power summon best unlocked zone live tables"
			.. " never fuse shield zones filter skip when owned table hide",
		a = {
			"Star Info, Recent Hatches, Gacha Info & Swords",
			"Summon Star Info, Recent Hatches, Gacha Info & Swords",
			"Anime Power 2 Star Info, Recent Hatches, Gacha Info & Swords",
			"Star Info, Recent Hatches, Gacha Info and Swords",
		},
		kw = {
			"star",
			"info",
			"recent",
			"hatches",
			"gacha",
			"swords",
			"anime",
			"power",
			"summon",
			"best",
			"unlocked",
			"zone",
			"live",
			"tables",
			"never",
			"fuse",
			"shield",
			"zones",
			"filter",
			"skip",
			"when",
			"owned",
			"table",
			"hide",
		},
		s = {
			"Open the Summon section in Anime Power 2.",
			"Find and enable \"Star Info, Recent Hatches, Gacha Info & Swords\".",
			"Set its options for your goal (keywords: star, info, recent, hatches, gacha, swords).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"star\".",
		},
		noteEn = "Best for: star, info, recent, hatches, gacha, swords, anime, power. Game: Anime Power 2."
			.. " Section: Summon.",
		noteFr = "Idéal pour : star, info, recent, hatches, gacha, swords, anime, power. Jeu : Anime Power 2."
			.. " Section : Summon.",
		rel = {
			"Fighter Summons",
			"Pets, Eggs & Charm Capsules",
			"Summon, Boundless Craft, Christmas Rerolls & Awakenings",
		},
	},

	{
		id = "KB-0100",
		g = "anime-power-2",
		c = "Priority",
		n = "Drag-and-Drop Feature, Coin & Gamemode Priority",
		d = "Dedicated Priority tab with press-and-hold drag reordering for Feature Priority"
			.. " (Gamemodes/Quests/Auto Farm), Coin Spending Priority (Stars/Upgrades), Gamemode Priority,"
			.. " bidirectional preemption & Master Pause.",
		k = "drag drop feature coin gamemode priority anime power dedicated tab press hold reordering"
			.. " gamemodes quests auto farm spending stars upgrades bidirectional preemption master pause",
		a = {
			"Drag-and-Drop Feature, Coin & Gamemode Priority",
			"Priority Drag-and-Drop Feature, Coin & Gamemode Priority",
			"Anime Power 2 Drag-and-Drop Feature, Coin & Gamemode Priority",
			"Drag-and-Drop Feature, Coin and Gamemode Priority",
		},
		kw = {
			"drag",
			"drop",
			"feature",
			"coin",
			"gamemode",
			"priority",
			"anime",
			"power",
			"dedicated",
			"tab",
			"press",
			"hold",
			"reordering",
			"gamemodes",
			"quests",
			"auto",
			"farm",
			"spending",
			"stars",
			"upgrades",
			"bidirectional",
			"preemption",
			"master",
			"pause",
		},
		s = {
			"Open the Priority section in Anime Power 2.",
			"Find and enable \"Drag-and-Drop Feature, Coin & Gamemode Priority\".",
			"Set its options for your goal (keywords: drag, drop, feature, coin, gamemode, priority).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"drag\".",
		},
		noteEn = "Best for: drag, drop, feature, coin, gamemode, priority, anime, power. Game: Anime Power 2."
			.. " Section: Priority.",
		noteFr = "Idéal pour : drag, drop, feature, coin, gamemode, priority, anime, power. Jeu : Anime Power"
			.. " 2. Section : Priority.",
		rel = {
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Live Quests Table, Draggable Quest Priority & Upgrades",
			"Dungeon & Frooze Raid Arbiter",
		},
	},

	{
		id = "KB-0101",
		g = "anime-power-2",
		c = "Shop",
		n = "Merchants, Gear, Artifacts, Mounts & Potion Freeze",
		d = "Real-icon Merchant & Black Market buyers, Best Gear/Aura/Avatar/Skin/Title equip, Artifacts"
			.. " Crafting, Mounts & Flight, 18 Tier I-III Potions & Gamemode Potion Freeze.",
		k = "merchants gear artifacts mounts potion freeze anime power shop real icon merchant black"
			.. " market buyers best aura avatar skin title equip crafting flight tier",
		a = {
			"Merchants, Gear, Artifacts, Mounts & Potion Freeze",
			"Shop Merchants, Gear, Artifacts, Mounts & Potion Freeze",
			"Anime Power 2 Merchants, Gear, Artifacts, Mounts & Potion Freeze",
			"Merchants, Gear, Artifacts, Mounts and Potion Freeze",
		},
		kw = {
			"merchants",
			"gear",
			"artifacts",
			"mounts",
			"potion",
			"freeze",
			"anime",
			"power",
			"shop",
			"real",
			"icon",
			"merchant",
			"black",
			"market",
			"buyers",
			"best",
			"aura",
			"avatar",
			"skin",
			"title",
			"equip",
			"crafting",
			"flight",
			"tier",
		},
		s = {
			"Open the Shop section in Anime Power 2.",
			"Find and enable \"Merchants, Gear, Artifacts, Mounts & Potion Freeze\".",
			"Set its options for your goal (keywords: merchants, gear, artifacts, mounts, potion,"
				.. " freeze).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"merchants\".",
		},
		noteEn = "Best for: merchants, gear, artifacts, mounts, potion, freeze, anime, power. Game: Anime"
			.. " Power 2. Section: Shop.",
		noteFr = "Idéal pour : merchants, gear, artifacts, mounts, potion, freeze, anime, power. Jeu : Anime"
			.. " Power 2. Section : Shop.",
		rel = {
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Live Quests Table, Draggable Quest Priority & Upgrades",
			"Dungeon & Frooze Raid Arbiter",
		},
	},

	{
		id = "KB-0102",
		g = "anime-power-2",
		c = "World",
		n = "Saved Position, Teleports, Remote Systems & Anim Speed",
		d = "Per-account anchor + Auto Return, 6 quick teleports, 16-menu Remote Systems Opener w/ [MAX]"
			.. " tracker, opt-in Animation Speed & Auto Discovery.",
		k = "saved position teleports remote systems anim speed anime power world account anchor auto"
			.. " return quick menu opener max tracker opt animation discovery",
		a = {
			"Saved Position, Teleports, Remote Systems & Anim Speed",
			"World Saved Position, Teleports, Remote Systems & Anim Speed",
			"Anime Power 2 Saved Position, Teleports, Remote Systems & Anim Speed",
			"Saved Position, Teleports, Remote Systems and Anim Speed",
		},
		kw = {
			"saved",
			"position",
			"teleports",
			"remote",
			"systems",
			"anim",
			"speed",
			"anime",
			"power",
			"world",
			"account",
			"anchor",
			"auto",
			"return",
			"quick",
			"menu",
			"opener",
			"max",
			"tracker",
			"opt",
			"animation",
			"discovery",
		},
		s = {
			"Open the World section in Anime Power 2.",
			"Find and enable \"Saved Position, Teleports, Remote Systems & Anim Speed\".",
			"Set its options for your goal (keywords: saved, position, teleports, remote, systems, anim).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"saved\".",
		},
		noteEn = "Best for: saved, position, teleports, remote, systems, anim, speed, anime. Game: Anime Power"
			.. " 2. Section: World.",
		noteFr = "Idéal pour : saved, position, teleports, remote, systems, anim, speed, anime. Jeu : Anime"
			.. " Power 2. Section : World.",
		rel = {
			"Pack ESP, Player ESP, Teleports & Saved Positions",
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Live Quests Table, Draggable Quest Priority & Upgrades",
		},
	},

	{
		id = "KB-0103",
		g = "anime-power-2",
		c = "Rewards",
		n = "Quests/Inbox Claims & Multi-Webhooks",
		d = "Auto claim Quests & Inbox gifts (omits built-in AUTO Daily/Playtime/Achievements/Chests)"
			.. " plus granular per-category Discord Webhook routing.",
		k = "quests inbox claims multi webhooks anime power rewards auto claim gifts omits built daily"
			.. " playtime achievements chests plus granular category discord webhook routing",
		a = {
			"Quests/Inbox Claims & Multi-Webhooks",
			"Rewards Quests/Inbox Claims & Multi-Webhooks",
			"Anime Power 2 Quests/Inbox Claims & Multi-Webhooks",
			"Quests/Inbox Claims and Multi-Webhooks",
		},
		kw = {
			"quests",
			"inbox",
			"claims",
			"multi",
			"webhooks",
			"anime",
			"power",
			"rewards",
			"auto",
			"claim",
			"gifts",
			"omits",
			"built",
			"daily",
			"playtime",
			"achievements",
			"chests",
			"plus",
			"granular",
			"category",
			"discord",
			"webhook",
			"routing",
		},
		s = {
			"Open the Rewards section in Anime Power 2.",
			"Find and enable \"Quests/Inbox Claims & Multi-Webhooks\".",
			"Set its options for your goal (keywords: quests, inbox, claims, multi, webhooks, anime).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"quests\".",
		},
		noteEn = "Best for: quests, inbox, claims, multi, webhooks, anime, power, rewards. Game: Anime Power"
			.. " 2. Section: Rewards.",
		noteFr = "Idéal pour : quests, inbox, claims, multi, webhooks, anime, power, rewards. Jeu : Anime"
			.. " Power 2. Section : Rewards.",
		rel = {
			"Auto Claim All Rewards",
			"Christmas Event (Tree & Baubles)",
			"Code Redeemer",
		},
	},

	{
		id = "KB-0104",
		g = "anime-power-2",
		c = "Settings",
		n = "Feedback, Safety, FPS Boost & Config Share",
		d = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop, reversible"
			.. " FPS Boost, White/Black Screen & PHCFG1 Config Share.",
		k = "feedback safety fps boost config share anime power settings game anti afk auto hide rejoin"
			.. " timed server hop reversible white black screen phcfg1",
		a = {
			"Feedback, Safety, FPS Boost & Config Share",
			"Settings Feedback, Safety, FPS Boost & Config Share",
			"Anime Power 2 Feedback, Safety, FPS Boost & Config Share",
			"Feedback, Safety, FPS Boost and Config Share",
		},
		kw = {
			"feedback",
			"safety",
			"fps",
			"boost",
			"config",
			"share",
			"anime",
			"power",
			"settings",
			"game",
			"anti",
			"afk",
			"auto",
			"hide",
			"rejoin",
			"timed",
			"server",
			"hop",
			"reversible",
			"white",
			"black",
			"screen",
			"phcfg1",
		},
		s = {
			"Open the Settings section in Anime Power 2.",
			"Find and enable \"Feedback, Safety, FPS Boost & Config Share\".",
			"Set its options for your goal (keywords: feedback, safety, fps, boost, config, share).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"feedback\".",
		},
		noteEn = "Best for: feedback, safety, fps, boost, config, share, anime, power. Game: Anime Power 2."
			.. " Section: Settings.",
		noteFr = "Idéal pour : feedback, safety, fps, boost, config, share, anime, power. Jeu : Anime Power 2."
			.. " Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

	{
		id = "KB-0105",
		g = "heaven-incremental",
		c = "Upgrades",
		n = "Live Status & Smart Rotation",
		d = "Colorized Energy/s parity, Bridge height, layer-aware currencies, Smart Rotation dwell"
			.. " scheduler, and Pause All / Turn All Off.",
		k = "live status smart rotation heaven incremental upgrades colorized energy parity bridge height"
			.. " layer aware currencies dwell scheduler pause all turn off",
		a = {
			"Live Status & Smart Rotation",
			"Upgrades Live Status & Smart Rotation",
			"Heaven Incremental Live Status & Smart Rotation",
			"Live Status and Smart Rotation",
		},
		kw = {
			"live",
			"status",
			"smart",
			"rotation",
			"heaven",
			"incremental",
			"upgrades",
			"colorized",
			"energy",
			"parity",
			"bridge",
			"height",
			"layer",
			"aware",
			"currencies",
			"dwell",
			"scheduler",
			"pause",
			"all",
			"turn",
			"off",
		},
		s = {
			"Open the Upgrades section in Heaven Incremental.",
			"Find and enable \"Live Status & Smart Rotation\".",
			"Set its options for your goal (keywords: live, status, smart, rotation, heaven,"
				.. " incremental).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"live\".",
		},
		noteEn = "Best for: live, status, smart, rotation, heaven, incremental, upgrades, colorized. Game:"
			.. " Heaven Incremental. Section: Upgrades.",
		noteFr = "Idéal pour : live, status, smart, rotation, heaven, incremental, upgrades, colorized. Jeu :"
			.. " Heaven Incremental. Section : Upgrades.",
		rel = {
			"Bridge, Boards, Trees & Blood Contract",
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Crest Roller",
		},
	},

	{
		id = "KB-0106",
		g = "heaven-incremental",
		c = "Upgrades",
		n = "Bridge, Boards, Trees & Blood Contract",
		d = "Burst Auto Climb Bridge, Auto Unlock Areas, Upgrade Boards/Trees w/ reserve & Hardcore"
			.. " support, and Stocked Blood Contract w/ Energy Hold.",
		k = "bridge boards trees blood contract heaven incremental upgrades burst auto climb unlock areas"
			.. " upgrade reserve hardcore support stocked energy hold",
		a = {
			"Bridge, Boards, Trees & Blood Contract",
			"Upgrades Bridge, Boards, Trees & Blood Contract",
			"Heaven Incremental Bridge, Boards, Trees & Blood Contract",
			"Bridge, Boards, Trees and Blood Contract",
		},
		kw = {
			"bridge",
			"boards",
			"trees",
			"blood",
			"contract",
			"heaven",
			"incremental",
			"upgrades",
			"burst",
			"auto",
			"climb",
			"unlock",
			"areas",
			"upgrade",
			"reserve",
			"hardcore",
			"support",
			"stocked",
			"energy",
			"hold",
		},
		s = {
			"Open the Upgrades section in Heaven Incremental.",
			"Find and enable \"Bridge, Boards, Trees & Blood Contract\".",
			"Set its options for your goal (keywords: bridge, boards, trees, blood, contract, heaven).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"bridge\".",
		},
		noteEn = "Best for: bridge, boards, trees, blood, contract, heaven, incremental, upgrades. Game:"
			.. " Heaven Incremental. Section: Upgrades.",
		noteFr = "Idéal pour : bridge, boards, trees, blood, contract, heaven, incremental, upgrades. Jeu :"
			.. " Heaven Incremental. Section : Upgrades.",
		rel = {
			"Live Status & Smart Rotation",
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Crest Roller",
		},
	},

	{
		id = "KB-0107",
		g = "heaven-incremental",
		c = "Grind",
		n = "13-Mine Crystals, Soul Pit & Blood Pearl",
		d = "Smart/Highest/Selected Crystal mining, 5/s standalone Auto Click, Soul Pit sweep & Frenzy,"
			.. " 5/s Blood Pearl, Weak Spots & Blood Bath.",
		k = "mine crystals soul pit blood pearl heaven incremental grind smart highest selected crystal"
			.. " mining standalone auto click sweep frenzy weak spots bath",
		a = {
			"13-Mine Crystals, Soul Pit & Blood Pearl",
			"Grind 13-Mine Crystals, Soul Pit & Blood Pearl",
			"Heaven Incremental 13-Mine Crystals, Soul Pit & Blood Pearl",
			"13-Mine Crystals, Soul Pit and Blood Pearl",
		},
		kw = {
			"mine",
			"crystals",
			"soul",
			"pit",
			"blood",
			"pearl",
			"heaven",
			"incremental",
			"grind",
			"smart",
			"highest",
			"selected",
			"crystal",
			"mining",
			"standalone",
			"auto",
			"click",
			"sweep",
			"frenzy",
			"weak",
			"spots",
			"bath",
		},
		s = {
			"Open the Grind section in Heaven Incremental.",
			"Find and enable \"13-Mine Crystals, Soul Pit & Blood Pearl\".",
			"Set its options for your goal (keywords: mine, crystals, soul, pit, blood, pearl).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"mine\".",
		},
		noteEn = "Best for: mine, crystals, soul, pit, blood, pearl, heaven, incremental. Game: Heaven"
			.. " Incremental. Section: Grind.",
		noteFr = "Idéal pour : mine, crystals, soul, pit, blood, pearl, heaven, incremental. Jeu : Heaven"
			.. " Incremental. Section : Grind.",
		rel = {
			"Midnight Vigil, Wraiths, Cemetery & Endgame",
			"Live Status & Smart Rotation",
			"Bridge, Boards, Trees & Blood Contract",
		},
	},

	{
		id = "KB-0108",
		g = "heaven-incremental",
		c = "Grind",
		n = "Midnight Vigil, Wraiths, Cemetery & Endgame",
		d = "Batched 20/s Vigil clicks, Wraiths & Jar binding, Cemetery shoot, Deep Learning research,"
			.. " Pearl Forge, Witch Brew/Energyfy & Midnight Shop.",
		k = "midnight vigil wraiths cemetery endgame heaven incremental grind batched clicks jar binding"
			.. " shoot deep learning research pearl forge witch brew energyfy shop",
		a = {
			"Midnight Vigil, Wraiths, Cemetery & Endgame",
			"Grind Midnight Vigil, Wraiths, Cemetery & Endgame",
			"Heaven Incremental Midnight Vigil, Wraiths, Cemetery & Endgame",
			"Midnight Vigil, Wraiths, Cemetery and Endgame",
		},
		kw = {
			"midnight",
			"vigil",
			"wraiths",
			"cemetery",
			"endgame",
			"heaven",
			"incremental",
			"grind",
			"batched",
			"clicks",
			"jar",
			"binding",
			"shoot",
			"deep",
			"learning",
			"research",
			"pearl",
			"forge",
			"witch",
			"brew",
			"energyfy",
			"shop",
		},
		s = {
			"Open the Grind section in Heaven Incremental.",
			"Find and enable \"Midnight Vigil, Wraiths, Cemetery & Endgame\".",
			"Set its options for your goal (keywords: midnight, vigil, wraiths, cemetery, endgame,"
				.. " heaven).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"midnight\".",
		},
		noteEn = "Best for: midnight, vigil, wraiths, cemetery, endgame, heaven, incremental, grind. Game:"
			.. " Heaven Incremental. Section: Grind.",
		noteFr = "Idéal pour : midnight, vigil, wraiths, cemetery, endgame, heaven, incremental, grind. Jeu :"
			.. " Heaven Incremental. Section : Grind.",
		rel = {
			"13-Mine Crystals, Soul Pit & Blood Pearl",
			"Live Status & Smart Rotation",
			"Bridge, Boards, Trees & Blood Contract",
		},
	},

	{
		id = "KB-0109",
		g = "heaven-incremental",
		c = "Titles & Progress",
		n = "Title Altar, Rebirth & Blood Moon",
		d = "Background Title rolling w/ Luck Share, multi-slot Best Title equip, Auto Rebirth,"
			.. " Spiritfication, Everlasting Keys, Boss Prep & Blood Moon Event.",
		k = "title altar rebirth blood moon heaven incremental titles progress background rolling luck"
			.. " share multi slot best equip auto spiritfication everlasting keys boss prep event",
		a = {
			"Title Altar, Rebirth & Blood Moon",
			"Titles & Progress Title Altar, Rebirth & Blood Moon",
			"Heaven Incremental Title Altar, Rebirth & Blood Moon",
			"Title Altar, Rebirth and Blood Moon",
		},
		kw = {
			"title",
			"altar",
			"rebirth",
			"blood",
			"moon",
			"heaven",
			"incremental",
			"titles",
			"progress",
			"background",
			"rolling",
			"luck",
			"share",
			"multi",
			"slot",
			"best",
			"equip",
			"auto",
			"spiritfication",
			"everlasting",
			"keys",
			"boss",
			"prep",
			"event",
		},
		s = {
			"Open the Titles & Progress section in Heaven Incremental.",
			"Find and enable \"Title Altar, Rebirth & Blood Moon\".",
			"Set its options for your goal (keywords: title, altar, rebirth, blood, moon, heaven).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"title\".",
		},
		noteEn = "Best for: title, altar, rebirth, blood, moon, heaven, incremental, titles. Game: Heaven"
			.. " Incremental. Section: Titles & Progress.",
		noteFr = "Idéal pour : title, altar, rebirth, blood, moon, heaven, incremental, titles. Jeu : Heaven"
			.. " Incremental. Section : Titles & Progress.",
		rel = {
			"Live Status & Smart Rotation",
			"Bridge, Boards, Trees & Blood Contract",
			"13-Mine Crystals, Soul Pit & Blood Pearl",
		},
	},

	{
		id = "KB-0110",
		g = "heaven-incremental",
		c = "Rewards & Alerts",
		n = "Free Rewards, Potions, Drop Cards & Webhooks",
		d = "Daily/Gift/Free Board/Spins/Teddies claimers, all 6 Potions, World Teleports, top-right rare"
			.. " title drop cards & FIFO Discord Webhooks.",
		k = "free rewards potions drop cards webhooks heaven incremental alerts daily gift board spins"
			.. " teddies claimers all world teleports top right rare title fifo discord",
		a = {
			"Free Rewards, Potions, Drop Cards & Webhooks",
			"Rewards & Alerts Free Rewards, Potions, Drop Cards & Webhooks",
			"Heaven Incremental Free Rewards, Potions, Drop Cards & Webhooks",
			"Free Rewards, Potions, Drop Cards and Webhooks",
		},
		kw = {
			"free",
			"rewards",
			"potions",
			"drop",
			"cards",
			"webhooks",
			"heaven",
			"incremental",
			"alerts",
			"daily",
			"gift",
			"board",
			"spins",
			"teddies",
			"claimers",
			"all",
			"world",
			"teleports",
			"top",
			"right",
			"rare",
			"title",
			"fifo",
			"discord",
		},
		s = {
			"Open the Rewards & Alerts section in Heaven Incremental.",
			"Find and enable \"Free Rewards, Potions, Drop Cards & Webhooks\".",
			"Set its options for your goal (keywords: free, rewards, potions, drop, cards, webhooks).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"free\".",
		},
		noteEn = "Best for: free, rewards, potions, drop, cards, webhooks, heaven, incremental. Game: Heaven"
			.. " Incremental. Section: Rewards & Alerts.",
		noteFr = "Idéal pour : free, rewards, potions, drop, cards, webhooks, heaven, incremental. Jeu :"
			.. " Heaven Incremental. Section : Rewards & Alerts.",
		rel = {
			"Live Status & Smart Rotation",
			"Bridge, Boards, Trees & Blood Contract",
			"13-Mine Crystals, Soul Pit & Blood Pearl",
		},
	},

	{
		id = "KB-0111",
		g = "heaven-incremental",
		c = "Settings",
		n = "Feedback, Safety, FPS Boost & Config Share",
		d = "In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop, reversible"
			.. " 6-target FPS Boost, White/Black Screen & PHCFG1 Config Share.",
		k = "feedback safety fps boost config share heaven incremental settings game anti afk auto hide"
			.. " rejoin timed server hop reversible target white black screen phcfg1",
		a = {
			"Feedback, Safety, FPS Boost & Config Share",
			"Settings Feedback, Safety, FPS Boost & Config Share",
			"Heaven Incremental Feedback, Safety, FPS Boost & Config Share",
			"Feedback, Safety, FPS Boost and Config Share",
		},
		kw = {
			"feedback",
			"safety",
			"fps",
			"boost",
			"config",
			"share",
			"heaven",
			"incremental",
			"settings",
			"game",
			"anti",
			"afk",
			"auto",
			"hide",
			"rejoin",
			"timed",
			"server",
			"hop",
			"reversible",
			"target",
			"white",
			"black",
			"screen",
			"phcfg1",
		},
		s = {
			"Open the Settings section in Heaven Incremental.",
			"Find and enable \"Feedback, Safety, FPS Boost & Config Share\".",
			"Set its options for your goal (keywords: feedback, safety, fps, boost, config, share).",
			"Watch the live result/feedback in the hub UI.",
			"No effect? Check Dashboard detection, then search the Games tab for \"feedback\".",
		},
		noteEn = "Best for: feedback, safety, fps, boost, config, share, heaven, incremental. Game: Heaven"
			.. " Incremental. Section: Settings.",
		noteFr = "Idéal pour : feedback, safety, fps, boost, config, share, heaven, incremental. Jeu : Heaven"
			.. " Incremental. Section : Settings.",
		rel = {
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
		},
	},

}

local FAQ = {
	{
		qEn = "How do I use Auto Roll in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Roll dans Roll Your Heroes ?",
		aEn = "Auto Roll is part of the Rolling section in Roll Your Heroes. Fast Roll (cooldown-aware"
			.. " remote rolling) and native Game Auto toggle. Steps: 1) Open the Rolling section. 2) Enable"
			.. " \"Auto Roll\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Roll fait partie de la section Rolling dans Roll Your Heroes. Fast Roll (cooldown-aware"
			.. " remote rolling) and native Game Auto toggle. Étapes : 1) Ouvre la section Rolling. 2) Active"
			.. " « Auto Roll » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0001",
	},

	{
		qEn = "How do I use Smart Auto Sell in Roll Your Heroes?",
		qFr = "Comment utiliser Smart Auto Sell dans Roll Your Heroes ?",
		aEn = "Smart Auto Sell is part of the Rolling section in Roll Your Heroes. Filters by manual odds"
			.. " cutoff, strongest hero, or weakest team slot with max rarity and element limits. Steps: 1)"
			.. " Open the Rolling section. 2) Enable \"Smart Auto Sell\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Smart Auto Sell fait partie de la section Rolling dans Roll Your Heroes. Filters by manual"
			.. " odds cutoff, strongest hero, or weakest team slot with max rarity and element limits. Étapes"
			.. " : 1) Ouvre la section Rolling. 2) Active « Smart Auto Sell » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0002",
	},

	{
		qEn = "How do I use Grade & Trait Protection in Roll Your Heroes?",
		qFr = "Comment utiliser Grade & Trait Protection dans Roll Your Heroes ?",
		aEn = "Grade & Trait Protection is part of the Rolling section in Roll Your Heroes. Protects"
			.. " selected Grades and Traits from being auto-sold. Steps: 1) Open the Rolling section. 2)"
			.. " Enable \"Grade & Trait Protection\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Grade & Trait Protection fait partie de la section Rolling dans Roll Your Heroes. Protects"
			.. " selected Grades and Traits from being auto-sold. Étapes : 1) Ouvre la section Rolling. 2)"
			.. " Active « Grade & Trait Protection » et règle ses options. 3) Vérifie le retour en direct"
			.. " dans l'UI.",
		ref = "KB-0003",
	},

	{
		qEn = "How do I use Keep Favorites & Modifiers in Roll Your Heroes?",
		qFr = "Comment utiliser Keep Favorites & Modifiers dans Roll Your Heroes ?",
		aEn = "Keep Favorites & Modifiers is part of the Rolling section in Roll Your Heroes. Protects"
			.. " equipped team, favorite heroes, and Huge / Titanic modifiers. Steps: 1) Open the Rolling"
			.. " section. 2) Enable \"Keep Favorites & Modifiers\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Keep Favorites & Modifiers fait partie de la section Rolling dans Roll Your Heroes. Protects"
			.. " equipped team, favorite heroes, and Huge / Titanic modifiers. Étapes : 1) Ouvre la section"
			.. " Rolling. 2) Active « Keep Favorites & Modifiers » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0004",
	},

	{
		qEn = "How do I use Auto Fuse & Auto Buy Dice in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Fuse & Auto Buy Dice dans Roll Your Heroes ?",
		aEn = "Auto Fuse & Auto Buy Dice is part of the Rolling section in Roll Your Heroes. Automatically"
			.. " fuses duplicate heroes and purchases dice. Steps: 1) Open the Rolling section. 2) Enable"
			.. " \"Auto Fuse & Auto Buy Dice\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Fuse & Auto Buy Dice fait partie de la section Rolling dans Roll Your Heroes."
			.. " Automatically fuses duplicate heroes and purchases dice. Étapes : 1) Ouvre la section"
			.. " Rolling. 2) Active « Auto Fuse & Auto Buy Dice » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0005",
	},

	{
		qEn = "How do I use Rare Drop Banners in Roll Your Heroes?",
		qFr = "Comment utiliser Rare Drop Banners dans Roll Your Heroes ?",
		aEn = "Rare Drop Banners is part of the Rolling section in Roll Your Heroes. Displays on-screen"
			.. " catch banners for rare hero rolls. Steps: 1) Open the Rolling section. 2) Enable \"Rare Drop"
			.. " Banners\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Rare Drop Banners fait partie de la section Rolling dans Roll Your Heroes. Displays"
			.. " on-screen catch banners for rare hero rolls. Étapes : 1) Ouvre la section Rolling. 2) Active"
			.. " « Rare Drop Banners » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0006",
	},

	{
		qEn = "How do I use Event Max-Luck Roll in Roll Your Heroes?",
		qFr = "Comment utiliser Event Max-Luck Roll dans Roll Your Heroes ?",
		aEn = "Event Max-Luck Roll is part of the Rolling section in Roll Your Heroes. Monitors selected"
			.. " storms, pauses normal Auto Roll / Game Auto / Auto Equip, rolls at max luck, and restores"
			.. " previous state when the event ends. Steps: 1) Open the Rolling section. 2) Enable \"Event"
			.. " Max-Luck Roll\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Event Max-Luck Roll fait partie de la section Rolling dans Roll Your Heroes. Monitors"
			.. " selected storms, pauses normal Auto Roll / Game Auto / Auto Equip, rolls at max luck, and"
			.. " restores previous state when the event ends. Étapes : 1) Ouvre la section Rolling. 2) Active"
			.. " « Event Max-Luck Roll » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0007",
	},

	{
		qEn = "How do I use Target Events Multi-Select in Roll Your Heroes?",
		qFr = "Comment utiliser Target Events Multi-Select dans Roll Your Heroes ?",
		aEn = "Target Events Multi-Select is part of the Rolling section in Roll Your Heroes. Pick"
			.. " Voidstorm, Acidstorm, Icestorm, Firestorm, Soulstorm, Traitstorm, Gemstorm, or 10x Soul"
			.. " Storm (prioritizes Voidstorm). Steps: 1) Open the Rolling section. 2) Enable \"Target Events"
			.. " Multi-Select\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Target Events Multi-Select fait partie de la section Rolling dans Roll Your Heroes. Pick"
			.. " Voidstorm, Acidstorm, Icestorm, Firestorm, Soulstorm, Traitstorm, Gemstorm, or 10x Soul"
			.. " Storm (prioritizes Voidstorm). Étapes : 1) Ouvre la section Rolling. 2) Active « Target"
			.. " Events Multi-Select » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0008",
	},

	{
		qEn = "How do I use Best Luck Trinkets in Roll Your Heroes?",
		qFr = "Comment utiliser Best Luck Trinkets dans Roll Your Heroes ?",
		aEn = "Best Luck Trinkets is part of the Rolling section in Roll Your Heroes. Equips top passive"
			.. " luck trinkets during events and restores previous slots afterward. Steps: 1) Open the"
			.. " Rolling section. 2) Enable \"Best Luck Trinkets\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Best Luck Trinkets fait partie de la section Rolling dans Roll Your Heroes. Equips top"
			.. " passive luck trinkets during events and restores previous slots afterward. Étapes : 1) Ouvre"
			.. " la section Rolling. 2) Active « Best Luck Trinkets » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0009",
	},

	{
		qEn = "How do I use Sync Charged / Destiny Rolls in Roll Your Heroes?",
		qFr = "Comment utiliser Sync Charged / Destiny Rolls dans Roll Your Heroes ?",
		aEn = "Sync Charged / Destiny Rolls is part of the Rolling section in Roll Your Heroes. Aligns"
			.. " 10th, 15th, 20th, and 25th roll trinket bonuses (Fate Dice, Chuubrry's Lucky Charm, Charged"
			.. " Dice, The Last Die). Steps: 1) Open the Rolling section. 2) Enable \"Sync Charged / Destiny"
			.. " Rolls\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Sync Charged / Destiny Rolls fait partie de la section Rolling dans Roll Your Heroes. Aligns"
			.. " 10th, 15th, 20th, and 25th roll trinket bonuses (Fate Dice, Chuubrry's Lucky Charm, Charged"
			.. " Dice, The Last Die). Étapes : 1) Ouvre la section Rolling. 2) Active « Sync Charged /"
			.. " Destiny Rolls » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0010",
	},

	{
		qEn = "How do I use Auto Luck & Speed Potions (Event) in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Luck & Speed Potions (Event) dans Roll Your Heroes ?",
		aEn = "Auto Luck & Speed Potions (Event) is part of the Rolling section in Roll Your Heroes. Uses"
			.. " highest-duration Luck and Speed potions (Big -> Medium -> Small) during active events."
			.. " Steps: 1) Open the Rolling section. 2) Enable \"Auto Luck & Speed Potions (Event)\" and set"
			.. " its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Luck & Speed Potions (Event) fait partie de la section Rolling dans Roll Your Heroes."
			.. " Uses highest-duration Luck and Speed potions (Big -> Medium -> Small) during active events."
			.. " Étapes : 1) Ouvre la section Rolling. 2) Active « Auto Luck & Speed Potions (Event) » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0011",
	},

	{
		qEn = "How do I use Remove Luck Cap (Event) in Roll Your Heroes?",
		qFr = "Comment utiliser Remove Luck Cap (Event) dans Roll Your Heroes ?",
		aEn = "Remove Luck Cap (Event) is part of the Rolling section in Roll Your Heroes. Unlocks game"
			.. " luckCap to Max during events and restores your previous setting afterward. Steps: 1) Open"
			.. " the Rolling section. 2) Enable \"Remove Luck Cap (Event)\" and set its options. 3) Check the"
			.. " live feedback in the UI.",
		aFr = "Remove Luck Cap (Event) fait partie de la section Rolling dans Roll Your Heroes. Unlocks"
			.. " game luckCap to Max during events and restores your previous setting afterward. Étapes : 1)"
			.. " Ouvre la section Rolling. 2) Active « Remove Luck Cap (Event) » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0012",
	},

	{
		qEn = "How do I use Pause Auto Prestige (Event) in Roll Your Heroes?",
		qFr = "Comment utiliser Pause Auto Prestige (Event) dans Roll Your Heroes ?",
		aEn = "Pause Auto Prestige (Event) is part of the Rolling section in Roll Your Heroes. Prevents"
			.. " Auto Prestige from interrupting active max-luck event rolls. Steps: 1) Open the Rolling"
			.. " section. 2) Enable \"Pause Auto Prestige (Event)\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Pause Auto Prestige (Event) fait partie de la section Rolling dans Roll Your Heroes."
			.. " Prevents Auto Prestige from interrupting active max-luck event rolls. Étapes : 1) Ouvre la"
			.. " section Rolling. 2) Active « Pause Auto Prestige (Event) » et règle ses options. 3) Vérifie"
			.. " le retour en direct dans l'UI.",
		ref = "KB-0013",
	},

	{
		qEn = "How do I use Clovers Auto-Buy (1B / 1T Luck) in Roll Your Heroes?",
		qFr = "Comment utiliser Clovers Auto-Buy (1B / 1T Luck) dans Roll Your Heroes ?",
		aEn = "Clovers Auto-Buy (1B / 1T Luck) is part of the Rolling section in Roll Your Heroes. Optional"
			.. " Ticket Shop auto-buy for Lucky Clover (1B Luck) and Blessed Clover (1T Luck) synced to"
			.. " charged or every roll. Steps: 1) Open the Rolling section. 2) Enable \"Clovers Auto-Buy (1B /"
			.. " 1T Luck)\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Clovers Auto-Buy (1B / 1T Luck) fait partie de la section Rolling dans Roll Your Heroes."
			.. " Optional Ticket Shop auto-buy for Lucky Clover (1B Luck) and Blessed Clover (1T Luck) synced"
			.. " to charged or every roll. Étapes : 1) Ouvre la section Rolling. 2) Active « Clovers Auto-Buy"
			.. " (1B / 1T Luck) » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0014",
	},

	{
		qEn = "How do I use Event Auto Sell Protection in Roll Your Heroes?",
		qFr = "Comment utiliser Event Auto Sell Protection dans Roll Your Heroes ?",
		aEn = "Event Auto Sell Protection is part of the Rolling section in Roll Your Heroes. Protect all"
			.. " elementals while keeping the bag free, pause Auto Sell completely, or keep your server rule"
			.. " during events. Steps: 1) Open the Rolling section. 2) Enable \"Event Auto Sell Protection\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Event Auto Sell Protection fait partie de la section Rolling dans Roll Your Heroes. Protect"
			.. " all elementals while keeping the bag free, pause Auto Sell completely, or keep your server"
			.. " rule during events. Étapes : 1) Ouvre la section Rolling. 2) Active « Event Auto Sell"
			.. " Protection » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0015",
	},

	{
		qEn = "How do I use Auto-Favorite Rolled Heroes in Roll Your Heroes?",
		qFr = "Comment utiliser Auto-Favorite Rolled Heroes dans Roll Your Heroes ?",
		aEn = "Auto-Favorite Rolled Heroes is part of the Rolling section in Roll Your Heroes."
			.. " Auto-favorites event element rolls, any elemental, Rare+, or all rolled heroes during active"
			.. " events. Steps: 1) Open the Rolling section. 2) Enable \"Auto-Favorite Rolled Heroes\" and set"
			.. " its options. 3) Check the live feedback in the UI.",
		aFr = "Auto-Favorite Rolled Heroes fait partie de la section Rolling dans Roll Your Heroes."
			.. " Auto-favorites event element rolls, any elemental, Rare+, or all rolled heroes during active"
			.. " events. Étapes : 1) Ouvre la section Rolling. 2) Active « Auto-Favorite Rolled Heroes » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0016",
	},

	{
		qEn = "How do I use Auto Equip Master in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Equip Master dans Roll Your Heroes ?",
		aEn = "Auto Equip Master is part of the Equip Modes section in Roll Your Heroes. Manages Equipment,"
			.. " Trinkets, and Heroes with cooldown slider and one-click Equip Now. Steps: 1) Open the Equip"
			.. " Modes section. 2) Enable \"Auto Equip Master\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Auto Equip Master fait partie de la section Equip Modes dans Roll Your Heroes. Manages"
			.. " Equipment, Trinkets, and Heroes with cooldown slider and one-click Equip Now. Étapes : 1)"
			.. " Ouvre la section Equip Modes. 2) Active « Auto Equip Master » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0017",
	},

	{
		qEn = "How do I use Equip Modes & Custom Combo in Roll Your Heroes?",
		qFr = "Comment utiliser Equip Modes & Custom Combo dans Roll Your Heroes ?",
		aEn = "Equip Modes & Custom Combo is part of the Equip Modes section in Roll Your Heroes. Preset"
			.. " focus modes or custom stat mixes with fallback hero sorting. Steps: 1) Open the Equip Modes"
			.. " section. 2) Enable \"Equip Modes & Custom Combo\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Equip Modes & Custom Combo fait partie de la section Equip Modes dans Roll Your Heroes."
			.. " Preset focus modes or custom stat mixes with fallback hero sorting. Étapes : 1) Ouvre la"
			.. " section Equip Modes. 2) Active « Equip Modes & Custom Combo » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0018",
	},

	{
		qEn = "How do I use Keep Favorites in Team in Roll Your Heroes?",
		qFr = "Comment utiliser Keep Favorites in Team dans Roll Your Heroes ?",
		aEn = "Keep Favorites in Team is part of the Equip Modes section in Roll Your Heroes. Locks"
			.. " favorited heroes into your active team during auto-equip. Steps: 1) Open the Equip Modes"
			.. " section. 2) Enable \"Keep Favorites in Team\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Keep Favorites in Team fait partie de la section Equip Modes dans Roll Your Heroes. Locks"
			.. " favorited heroes into your active team during auto-equip. Étapes : 1) Ouvre la section Equip"
			.. " Modes. 2) Active « Keep Favorites in Team » et règle ses options. 3) Vérifie le retour en"
			.. " direct dans l'UI.",
		ref = "KB-0019",
	},

	{
		qEn = "How do I use Smart Stage Switch & Event Profiles in Roll Your Heroes?",
		qFr = "Comment utiliser Smart Stage Switch & Event Profiles dans Roll Your Heroes ?",
		aEn = "Smart Stage Switch & Event Profiles is part of the Equip Modes section in Roll Your Heroes."
			.. " Auto-switches to Push mode at target stage, fast-clear drop, or stuck; custom profiles for"
			.. " Storms, Towers, Soul Runs & Krampus Raid. Steps: 1) Open the Equip Modes section. 2) Enable"
			.. " \"Smart Stage Switch & Event Profiles\" and set its options. 3) Check the live feedback in the"
			.. " UI.",
		aFr = "Smart Stage Switch & Event Profiles fait partie de la section Equip Modes dans Roll Your"
			.. " Heroes. Auto-switches to Push mode at target stage, fast-clear drop, or stuck; custom"
			.. " profiles for Storms, Towers, Soul Runs & Krampus Raid. Étapes : 1) Ouvre la section Equip"
			.. " Modes. 2) Active « Smart Stage Switch & Event Profiles » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0020",
	},

	{
		qEn = "How do I use Loadout Manager in Roll Your Heroes?",
		qFr = "Comment utiliser Loadout Manager dans Roll Your Heroes ?",
		aEn = "Loadout Manager is part of the Equip Modes section in Roll Your Heroes. Create, wear,"
			.. " update, and delete saved Equipment, Trinket, and Team loadouts. Steps: 1) Open the Equip"
			.. " Modes section. 2) Enable \"Loadout Manager\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Loadout Manager fait partie de la section Equip Modes dans Roll Your Heroes. Create, wear,"
			.. " update, and delete saved Equipment, Trinket, and Team loadouts. Étapes : 1) Ouvre la section"
			.. " Equip Modes. 2) Active « Loadout Manager » et règle ses options. 3) Vérifie le retour en"
			.. " direct dans l'UI.",
		ref = "KB-0021",
	},

	{
		qEn = "How do I use Auto Prestige in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Prestige dans Roll Your Heroes ?",
		aEn = "Auto Prestige is part of the Combat section in Roll Your Heroes. At Target Stage, When"
			.. " Stuck, Stage or Stuck, or 10x Event Only trigger with manual confirm button. Steps: 1) Open"
			.. " the Combat section. 2) Enable \"Auto Prestige\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Prestige fait partie de la section Combat dans Roll Your Heroes. At Target Stage, When"
			.. " Stuck, Stage or Stuck, or 10x Event Only trigger with manual confirm button. Étapes : 1)"
			.. " Ouvre la section Combat. 2) Active « Auto Prestige » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0022",
	},

	{
		qEn = "How do I use Endless Towers in Roll Your Heroes?",
		qFr = "Comment utiliser Endless Towers dans Roll Your Heroes ?",
		aEn = "Endless Towers is part of the Combat section in Roll Your Heroes. Auto-climb Goblin,"
			.. " Dungeon, Volcano, Pirate, or Snowy towers with manual enter/leave buttons. Steps: 1) Open"
			.. " the Combat section. 2) Enable \"Endless Towers\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Endless Towers fait partie de la section Combat dans Roll Your Heroes. Auto-climb Goblin,"
			.. " Dungeon, Volcano, Pirate, or Snowy towers with manual enter/leave buttons. Étapes : 1) Ouvre"
			.. " la section Combat. 2) Active « Endless Towers » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0023",
	},

	{
		qEn = "How do I use Soulstone Trials in Roll Your Heroes?",
		qFr = "Comment utiliser Soulstone Trials dans Roll Your Heroes ?",
		aEn = "Soulstone Trials is part of the Combat section in Roll Your Heroes. Auto Soul Run with stone"
			.. " slotting (Best Rarity, Highest Tier, Highest Share %), safety cash-out margin, and"
			.. " auto-close results. Steps: 1) Open the Combat section. 2) Enable \"Soulstone Trials\" and set"
			.. " its options. 3) Check the live feedback in the UI.",
		aFr = "Soulstone Trials fait partie de la section Combat dans Roll Your Heroes. Auto Soul Run with"
			.. " stone slotting (Best Rarity, Highest Tier, Highest Share %), safety cash-out margin, and"
			.. " auto-close results. Étapes : 1) Ouvre la section Combat. 2) Active « Soulstone Trials » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0024",
	},

	{
		qEn = "How do I use Soul Storm & 1B Goal Monitor in Roll Your Heroes?",
		qFr = "Comment utiliser Soul Storm & 1B Goal Monitor dans Roll Your Heroes ?",
		aEn = "Soul Storm & 1B Goal Monitor is part of the Combat section in Roll Your Heroes. Tracks"
			.. " scheduled and global 1B Soul Storm Goal progress & alerts on active storms. Steps: 1) Open"
			.. " the Combat section. 2) Enable \"Soul Storm & 1B Goal Monitor\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Soul Storm & 1B Goal Monitor fait partie de la section Combat dans Roll Your Heroes. Tracks"
			.. " scheduled and global 1B Soul Storm Goal progress & alerts on active storms. Étapes : 1)"
			.. " Ouvre la section Combat. 2) Active « Soul Storm & 1B Goal Monitor » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0025",
	},

	{
		qEn = "How do I use Auto Krampus Raid in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Krampus Raid dans Roll Your Heroes ?",
		aEn = "Auto Krampus Raid is part of the Combat section in Roll Your Heroes. Joins hourly :15 30s"
			.. " Krampus Raids automatically, yields Towers, equips Krampus profile, and uses best"
			.. " Damage/Speed potions. Steps: 1) Open the Combat section. 2) Enable \"Auto Krampus Raid\" and"
			.. " set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Krampus Raid fait partie de la section Combat dans Roll Your Heroes. Joins hourly :15"
			.. " 30s Krampus Raids automatically, yields Towers, equips Krampus profile, and uses best"
			.. " Damage/Speed potions. Étapes : 1) Ouvre la section Combat. 2) Active « Auto Krampus Raid »"
			.. " et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0026",
	},

	{
		qEn = "How do I use Auto Level Team in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Level Team dans Roll Your Heroes ?",
		aEn = "Auto Level Team is part of the Heroes section in Roll Your Heroes. Levels team heroes"
			.. " automatically with cooldown slider and Hold Gold for Goblin Trader option. Steps: 1) Open"
			.. " the Heroes section. 2) Enable \"Auto Level Team\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Level Team fait partie de la section Heroes dans Roll Your Heroes. Levels team heroes"
			.. " automatically with cooldown slider and Hold Gold for Goblin Trader option. Étapes : 1) Ouvre"
			.. " la section Heroes. 2) Active « Auto Level Team » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0027",
	},

	{
		qEn = "How do I use Auto Upgrade Abilities in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Upgrade Abilities dans Roll Your Heroes ?",
		aEn = "Auto Upgrade Abilities is part of the Heroes section in Roll Your Heroes. Upgrades hero"
			.. " abilities up to your chosen target level. Steps: 1) Open the Heroes section. 2) Enable \"Auto"
			.. " Upgrade Abilities\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Upgrade Abilities fait partie de la section Heroes dans Roll Your Heroes. Upgrades hero"
			.. " abilities up to your chosen target level. Étapes : 1) Ouvre la section Heroes. 2) Active «"
			.. " Auto Upgrade Abilities » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0028",
	},

	{
		qEn = "How do I use Gold Upgrades (12 Branches) in Roll Your Heroes?",
		qFr = "Comment utiliser Gold Upgrades (12 Branches) dans Roll Your Heroes ?",
		aEn = "Gold Upgrades (12 Branches) is part of the Heroes section in Roll Your Heroes. Auto-buys"
			.. " selected Gold upgrade branches including Damage and Battle Speed. Steps: 1) Open the Heroes"
			.. " section. 2) Enable \"Gold Upgrades (12 Branches)\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Gold Upgrades (12 Branches) fait partie de la section Heroes dans Roll Your Heroes."
			.. " Auto-buys selected Gold upgrade branches including Damage and Battle Speed. Étapes : 1)"
			.. " Ouvre la section Heroes. 2) Active « Gold Upgrades (12 Branches) » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0029",
	},

	{
		qEn = "How do I use Souls Tree Bulk Buy & Free Reset in Roll Your Heroes?",
		qFr = "Comment utiliser Souls Tree Bulk Buy & Free Reset dans Roll Your Heroes ?",
		aEn = "Souls Tree Bulk Buy & Free Reset is part of the Heroes section in Roll Your Heroes."
			.. " Auto-buys selected Souls Tree nodes in bulk and triggers the free 24h Souls reset. Steps: 1)"
			.. " Open the Heroes section. 2) Enable \"Souls Tree Bulk Buy & Free Reset\" and set its options."
			.. " 3) Check the live feedback in the UI.",
		aFr = "Souls Tree Bulk Buy & Free Reset fait partie de la section Heroes dans Roll Your Heroes."
			.. " Auto-buys selected Souls Tree nodes in bulk and triggers the free 24h Souls reset. Étapes :"
			.. " 1) Ouvre la section Heroes. 2) Active « Souls Tree Bulk Buy & Free Reset » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0030",
	},

	{
		qEn = "How do I use Auto Use Potions in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Use Potions dans Roll Your Heroes ?",
		aEn = "Auto Use Potions is part of the Heroes section in Roll Your Heroes. Automatically uses"
			.. " selected standard and rare Tower drop potions. Steps: 1) Open the Heroes section. 2) Enable"
			.. " \"Auto Use Potions\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Use Potions fait partie de la section Heroes dans Roll Your Heroes. Automatically uses"
			.. " selected standard and rare Tower drop potions. Étapes : 1) Ouvre la section Heroes. 2)"
			.. " Active « Auto Use Potions » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0031",
	},

	{
		qEn = "How do I use Auto Roll Grades & Traits in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Roll Grades & Traits dans Roll Your Heroes ?",
		aEn = "Auto Roll Grades & Traits is part of the Heroes section in Roll Your Heroes. Target a"
			.. " specific hero or equipped team with dynamic refresh until hitting wanted Grades or Traits."
			.. " Steps: 1) Open the Heroes section. 2) Enable \"Auto Roll Grades & Traits\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Auto Roll Grades & Traits fait partie de la section Heroes dans Roll Your Heroes. Target a"
			.. " specific hero or equipped team with dynamic refresh until hitting wanted Grades or Traits."
			.. " Étapes : 1) Ouvre la section Heroes. 2) Active « Auto Roll Grades & Traits » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0032",
	},

	{
		qEn = "How do I use Auto Fuse Equipment in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Fuse Equipment dans Roll Your Heroes ?",
		aEn = "Auto Fuse Equipment is part of the Gear & Forge section in Roll Your Heroes. Fast batch"
			.. " fusing up to max tier/rarity while skipping rerolled and loadout gear. Steps: 1) Open the"
			.. " Gear & Forge section. 2) Enable \"Auto Fuse Equipment\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Fuse Equipment fait partie de la section Gear & Forge dans Roll Your Heroes. Fast batch"
			.. " fusing up to max tier/rarity while skipping rerolled and loadout gear. Étapes : 1) Ouvre la"
			.. " section Gear & Forge. 2) Active « Auto Fuse Equipment » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0033",
	},

	{
		qEn = "How do I use Auto Forge Trinkets in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Forge Trinkets dans Roll Your Heroes ?",
		aEn = "Auto Forge Trinkets is part of the Gear & Forge section in Roll Your Heroes. Forges selected"
			.. " or equipped trinkets at your target shard chance %. Steps: 1) Open the Gear & Forge section."
			.. " 2) Enable \"Auto Forge Trinkets\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Forge Trinkets fait partie de la section Gear & Forge dans Roll Your Heroes. Forges"
			.. " selected or equipped trinkets at your target shard chance %. Étapes : 1) Ouvre la section"
			.. " Gear & Forge. 2) Active « Auto Forge Trinkets » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0034",
	},

	{
		qEn = "How do I use Auto Scrap Trinkets in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Scrap Trinkets dans Roll Your Heroes ?",
		aEn = "Auto Scrap Trinkets is part of the Gear & Forge section in Roll Your Heroes. Disenchants"
			.. " duplicate trinkets automatically. Steps: 1) Open the Gear & Forge section. 2) Enable \"Auto"
			.. " Scrap Trinkets\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Scrap Trinkets fait partie de la section Gear & Forge dans Roll Your Heroes."
			.. " Disenchants duplicate trinkets automatically. Étapes : 1) Ouvre la section Gear & Forge. 2)"
			.. " Active « Auto Scrap Trinkets » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0035",
	},

	{
		qEn = "How do I use Auto Scrap Gear & Stones in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Scrap Gear & Stones dans Roll Your Heroes ?",
		aEn = "Auto Scrap Gear & Stones is part of the Gear & Forge section in Roll Your Heroes. Supports"
			.. " OR / AND tier & rarity rules, keeps better-than-worn and rerolled gear, plus manual Scrap"
			.. " Now buttons. Steps: 1) Open the Gear & Forge section. 2) Enable \"Auto Scrap Gear & Stones\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Scrap Gear & Stones fait partie de la section Gear & Forge dans Roll Your Heroes."
			.. " Supports OR / AND tier & rarity rules, keeps better-than-worn and rerolled gear, plus manual"
			.. " Scrap Now buttons. Étapes : 1) Ouvre la section Gear & Forge. 2) Active « Auto Scrap Gear &"
			.. " Stones » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0036",
	},

	{
		qEn = "How do I use Equipment Auto Reroll in Roll Your Heroes?",
		qFr = "Comment utiliser Equipment Auto Reroll dans Roll Your Heroes ?",
		aEn = "Equipment Auto Reroll is part of the Gear & Forge section in Roll Your Heroes. Target by"
			.. " rarity/tier, equipped, or specific pieces, wanted stats, min quality %, auto-lock hits, and"
			.. " skip locked gear. Steps: 1) Open the Gear & Forge section. 2) Enable \"Equipment Auto Reroll\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Equipment Auto Reroll fait partie de la section Gear & Forge dans Roll Your Heroes. Target"
			.. " by rarity/tier, equipped, or specific pieces, wanted stats, min quality %, auto-lock hits,"
			.. " and skip locked gear. Étapes : 1) Ouvre la section Gear & Forge. 2) Active « Equipment Auto"
			.. " Reroll » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0037",
	},

	{
		qEn = "How do I use Gear Reroll Target Slots Filter in Roll Your Heroes?",
		qFr = "Comment utiliser Gear Reroll Target Slots Filter dans Roll Your Heroes ?",
		aEn = "Gear Reroll Target Slots Filter is part of the Gear & Forge section in Roll Your Heroes."
			.. " Filter rerolling strictly to chosen slots (Helmet, Armor, Belt, Leggings, Boots, Ring,"
			.. " Amulet). Steps: 1) Open the Gear & Forge section. 2) Enable \"Gear Reroll Target Slots"
			.. " Filter\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Gear Reroll Target Slots Filter fait partie de la section Gear & Forge dans Roll Your"
			.. " Heroes. Filter rerolling strictly to chosen slots (Helmet, Armor, Belt, Leggings, Boots,"
			.. " Ring, Amulet). Étapes : 1) Ouvre la section Gear & Forge. 2) Active « Gear Reroll Target"
			.. " Slots Filter » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0038",
	},

	{
		qEn = "How do I use Skip Covered Slots (Max Per Slot) in Roll Your Heroes?",
		qFr = "Comment utiliser Skip Covered Slots (Max Per Slot) dans Roll Your Heroes ?",
		aEn = "Skip Covered Slots (Max Per Slot) is part of the Gear & Forge section in Roll Your Heroes."
			.. " Stops spending Souls on slots that already meet target pieces (1-5 per slot) and prioritizes"
			.. " missing slots first. Steps: 1) Open the Gear & Forge section. 2) Enable \"Skip Covered Slots"
			.. " (Max Per Slot)\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Skip Covered Slots (Max Per Slot) fait partie de la section Gear & Forge dans Roll Your"
			.. " Heroes. Stops spending Souls on slots that already meet target pieces (1-5 per slot) and"
			.. " prioritizes missing slots first. Étapes : 1) Ouvre la section Gear & Forge. 2) Active « Skip"
			.. " Covered Slots (Max Per Slot) » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0039",
	},

	{
		qEn = "How do I use 2x Limit for Rings in Roll Your Heroes?",
		qFr = "Comment utiliser 2x Limit for Rings dans Roll Your Heroes ?",
		aEn = "2x Limit for Rings is part of the Gear & Forge section in Roll Your Heroes. Doubles the slot"
			.. " coverage cap for Rings (ring + ring2). Steps: 1) Open the Gear & Forge section. 2) Enable"
			.. " \"2x Limit for Rings\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "2x Limit for Rings fait partie de la section Gear & Forge dans Roll Your Heroes. Doubles the"
			.. " slot coverage cap for Rings (ring + ring2). Étapes : 1) Ouvre la section Gear & Forge. 2)"
			.. " Active « 2x Limit for Rings » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0040",
	},

	{
		qEn = "How do I use Count Locked & Skip-Rule Gear as Covered in Roll Your Heroes?",
		qFr = "Comment utiliser Count Locked & Skip-Rule Gear as Covered dans Roll Your Heroes ?",
		aEn = "Count Locked & Skip-Rule Gear as Covered is part of the Gear & Forge section in Roll Your"
			.. " Heroes. Counts locked target pieces and active Skip Rule hits toward each slot limit. Steps:"
			.. " 1) Open the Gear & Forge section. 2) Enable \"Count Locked & Skip-Rule Gear as Covered\" and"
			.. " set its options. 3) Check the live feedback in the UI.",
		aFr = "Count Locked & Skip-Rule Gear as Covered fait partie de la section Gear & Forge dans Roll"
			.. " Your Heroes. Counts locked target pieces and active Skip Rule hits toward each slot limit."
			.. " Étapes : 1) Ouvre la section Gear & Forge. 2) Active « Count Locked & Skip-Rule Gear as"
			.. " Covered » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0041",
	},

	{
		qEn = "How do I use Reroll Skip Rules in Roll Your Heroes?",
		qFr = "Comment utiliser Reroll Skip Rules dans Roll Your Heroes ?",
		aEn = "Reroll Skip Rules is part of the Gear & Forge section in Roll Your Heroes. Create, enable,"
			.. " and delete persistent multi-stat rules that protect rolled gear. Steps: 1) Open the Gear &"
			.. " Forge section. 2) Enable \"Reroll Skip Rules\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Reroll Skip Rules fait partie de la section Gear & Forge dans Roll Your Heroes. Create,"
			.. " enable, and delete persistent multi-stat rules that protect rolled gear. Étapes : 1) Ouvre"
			.. " la section Gear & Forge. 2) Active « Reroll Skip Rules » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0042",
	},

	{
		qEn = "How do I use Expeditions in Roll Your Heroes?",
		qFr = "Comment utiliser Expeditions dans Roll Your Heroes ?",
		aEn = "Expeditions is part of the Gear & Forge section in Roll Your Heroes. Auto-collect and"
			.. " auto-send across chosen tiers with team hero and below-100% DPS options. Steps: 1) Open the"
			.. " Gear & Forge section. 2) Enable \"Expeditions\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Expeditions fait partie de la section Gear & Forge dans Roll Your Heroes. Auto-collect and"
			.. " auto-send across chosen tiers with team hero and below-100% DPS options. Étapes : 1) Ouvre"
			.. " la section Gear & Forge. 2) Active « Expeditions » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0043",
	},

	{
		qEn = "How do I use Goblin Trader & Tickets Shop (+ Auto Reroll) in Roll Your Heroes?",
		qFr = "Comment utiliser Goblin Trader & Tickets Shop (+ Auto Reroll) dans Roll Your Heroes ?",
		aEn = "Goblin Trader & Tickets Shop (+ Auto Reroll) is part of the Gear & Forge section in Roll"
			.. " Your Heroes. Auto-buys Goblin Trader wares and rotating Tickets Shop offers with"
			.. " configurable Auto Reroll (max price & reserve guards). Steps: 1) Open the Gear & Forge"
			.. " section. 2) Enable \"Goblin Trader & Tickets Shop (+ Auto Reroll)\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Goblin Trader & Tickets Shop (+ Auto Reroll) fait partie de la section Gear & Forge dans"
			.. " Roll Your Heroes. Auto-buys Goblin Trader wares and rotating Tickets Shop offers with"
			.. " configurable Auto Reroll (max price & reserve guards). Étapes : 1) Ouvre la section Gear &"
			.. " Forge. 2) Active « Goblin Trader & Tickets Shop (+ Auto Reroll) » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0044",
	},

	{
		qEn = "How do I use Auto Open Crates in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Open Crates dans Roll Your Heroes ?",
		aEn = "Auto Open Crates is part of the Gear & Forge section in Roll Your Heroes. Opens selected"
			.. " crates automatically in x100 batches. Steps: 1) Open the Gear & Forge section. 2) Enable"
			.. " \"Auto Open Crates\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Open Crates fait partie de la section Gear & Forge dans Roll Your Heroes. Opens"
			.. " selected crates automatically in x100 batches. Étapes : 1) Ouvre la section Gear & Forge. 2)"
			.. " Active « Auto Open Crates » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0045",
	},

	{
		qEn = "How do I use Auto Claim All Rewards in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Claim All Rewards dans Roll Your Heroes ?",
		aEn = "Auto Claim All Rewards is part of the Rewards section in Roll Your Heroes. Playtime, Quests,"
			.. " Daily (all tiers), Mail, and Offline rewards plus one-click Claim All. Steps: 1) Open the"
			.. " Rewards section. 2) Enable \"Auto Claim All Rewards\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Claim All Rewards fait partie de la section Rewards dans Roll Your Heroes. Playtime,"
			.. " Quests, Daily (all tiers), Mail, and Offline rewards plus one-click Claim All. Étapes : 1)"
			.. " Ouvre la section Rewards. 2) Active « Auto Claim All Rewards » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0046",
	},

	{
		qEn = "How do I use Christmas Event (Tree & Baubles) in Roll Your Heroes?",
		qFr = "Comment utiliser Christmas Event (Tree & Baubles) dans Roll Your Heroes ?",
		aEn = "Christmas Event (Tree & Baubles) is part of the Rewards section in Roll Your Heroes."
			.. " Auto-claims Xmas quests, auto-opens presents, auto-hangs highest Christmas Luck decorations"
			.. " (12 slots + Star), and auto-pulls Baubles (1x/10x). Steps: 1) Open the Rewards section. 2)"
			.. " Enable \"Christmas Event (Tree & Baubles)\" and set its options. 3) Check the live feedback in"
			.. " the UI.",
		aFr = "Christmas Event (Tree & Baubles) fait partie de la section Rewards dans Roll Your Heroes."
			.. " Auto-claims Xmas quests, auto-opens presents, auto-hangs highest Christmas Luck decorations"
			.. " (12 slots + Star), and auto-pulls Baubles (1x/10x). Étapes : 1) Ouvre la section Rewards. 2)"
			.. " Active « Christmas Event (Tree & Baubles) » et règle ses options. 3) Vérifie le retour en"
			.. " direct dans l'UI.",
		ref = "KB-0047",
	},

	{
		qEn = "How do I use Code Redeemer in Roll Your Heroes?",
		qFr = "Comment utiliser Code Redeemer dans Roll Your Heroes ?",
		aEn = "Code Redeemer is part of the Rewards section in Roll Your Heroes. Redeem All known codes or"
			.. " enter and redeem a custom code. Steps: 1) Open the Rewards section. 2) Enable \"Code"
			.. " Redeemer\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Code Redeemer fait partie de la section Rewards dans Roll Your Heroes. Redeem All known"
			.. " codes or enter and redeem a custom code. Étapes : 1) Ouvre la section Rewards. 2) Active «"
			.. " Code Redeemer » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0048",
	},

	{
		qEn = "How do I use Discord Webhook & Test Embed in Roll Your Heroes?",
		qFr = "Comment utiliser Discord Webhook & Test Embed dans Roll Your Heroes ?",
		aEn = "Discord Webhook & Test Embed is part of the Webhook section in Roll Your Heroes. Connect"
			.. " your Discord Webhook URL and verify with a live test embed. Steps: 1) Open the Webhook"
			.. " section. 2) Enable \"Discord Webhook & Test Embed\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Discord Webhook & Test Embed fait partie de la section Webhook dans Roll Your Heroes."
			.. " Connect your Discord Webhook URL and verify with a live test embed. Étapes : 1) Ouvre la"
			.. " section Webhook. 2) Active « Discord Webhook & Test Embed » et règle ses options. 3) Vérifie"
			.. " le retour en direct dans l'UI.",
		ref = "KB-0049",
	},

	{
		qEn = "How do I use Hero Roll Alerts in Roll Your Heroes?",
		qFr = "Comment utiliser Hero Roll Alerts dans Roll Your Heroes ?",
		aEn = "Hero Roll Alerts is part of the Webhook section in Roll Your Heroes. Alerts by minimum"
			.. " rarity or odds (1 in X), Huge/Titanic modifiers, and elemental rolls. Steps: 1) Open the"
			.. " Webhook section. 2) Enable \"Hero Roll Alerts\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Hero Roll Alerts fait partie de la section Webhook dans Roll Your Heroes. Alerts by minimum"
			.. " rarity or odds (1 in X), Huge/Titanic modifiers, and elemental rolls. Étapes : 1) Ouvre la"
			.. " section Webhook. 2) Active « Hero Roll Alerts » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0050",
	},

	{
		qEn = "How do I use Soulstone Trial Alerts in Roll Your Heroes?",
		qFr = "Comment utiliser Soulstone Trial Alerts dans Roll Your Heroes ?",
		aEn = "Soulstone Trial Alerts is part of the Webhook section in Roll Your Heroes. Reports Soul Run"
			.. " loot filtered by selected rarities. Steps: 1) Open the Webhook section. 2) Enable \"Soulstone"
			.. " Trial Alerts\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Soulstone Trial Alerts fait partie de la section Webhook dans Roll Your Heroes. Reports Soul"
			.. " Run loot filtered by selected rarities. Étapes : 1) Ouvre la section Webhook. 2) Active «"
			.. " Soulstone Trial Alerts » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0051",
	},

	{
		qEn = "How do I use Storm, Krampus & Gear Reroll Alerts in Roll Your Heroes?",
		qFr = "Comment utiliser Storm, Krampus & Gear Reroll Alerts dans Roll Your Heroes ?",
		aEn = "Storm, Krampus & Gear Reroll Alerts is part of the Webhook section in Roll Your Heroes."
			.. " Alerts on active storms, Krampus Raid joins, and equipment reroll stat hits. Steps: 1) Open"
			.. " the Webhook section. 2) Enable \"Storm, Krampus & Gear Reroll Alerts\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Storm, Krampus & Gear Reroll Alerts fait partie de la section Webhook dans Roll Your Heroes."
			.. " Alerts on active storms, Krampus Raid joins, and equipment reroll stat hits. Étapes : 1)"
			.. " Ouvre la section Webhook. 2) Active « Storm, Krampus & Gear Reroll Alerts » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0052",
	},

	{
		qEn = "How do I use Timed Summary Reports in Roll Your Heroes?",
		qFr = "Comment utiliser Timed Summary Reports dans Roll Your Heroes ?",
		aEn = "Timed Summary Reports is part of the Webhook section in Roll Your Heroes. Sends periodic"
			.. " progress summaries at a configurable minute interval. Steps: 1) Open the Webhook section. 2)"
			.. " Enable \"Timed Summary Reports\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Timed Summary Reports fait partie de la section Webhook dans Roll Your Heroes. Sends"
			.. " periodic progress summaries at a configurable minute interval. Étapes : 1) Ouvre la section"
			.. " Webhook. 2) Active « Timed Summary Reports » et règle ses options. 3) Vérifie le retour en"
			.. " direct dans l'UI.",
		ref = "KB-0053",
	},

	{
		qEn = "How do I use Multi-Layer Anti-AFK in Roll Your Heroes?",
		qFr = "Comment utiliser Multi-Layer Anti-AFK dans Roll Your Heroes ?",
		aEn = "Multi-Layer Anti-AFK is part of the Safety section in Roll Your Heroes. Prevents idle"
			.. " disconnects cleanly without breaking input. Steps: 1) Open the Safety section. 2) Enable"
			.. " \"Multi-Layer Anti-AFK\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Multi-Layer Anti-AFK fait partie de la section Safety dans Roll Your Heroes. Prevents idle"
			.. " disconnects cleanly without breaking input. Étapes : 1) Ouvre la section Safety. 2) Active «"
			.. " Multi-Layer Anti-AFK » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0054",
	},

	{
		qEn = "How do I use Persistent Auto Hide UI in Roll Your Heroes?",
		qFr = "Comment utiliser Persistent Auto Hide UI dans Roll Your Heroes ?",
		aEn = "Persistent Auto Hide UI is part of the Safety section in Roll Your Heroes. Boots minimized"
			.. " cleanly with a floating toggle button and saved preference. Steps: 1) Open the Safety"
			.. " section. 2) Enable \"Persistent Auto Hide UI\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Persistent Auto Hide UI fait partie de la section Safety dans Roll Your Heroes. Boots"
			.. " minimized cleanly with a floating toggle button and saved preference. Étapes : 1) Ouvre la"
			.. " section Safety. 2) Active « Persistent Auto Hide UI » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0055",
	},

	{
		qEn = "How do I use Auto Execute & Rejoin on Kick in Roll Your Heroes?",
		qFr = "Comment utiliser Auto Execute & Rejoin on Kick dans Roll Your Heroes ?",
		aEn = "Auto Execute & Rejoin on Kick is part of the Safety section in Roll Your Heroes. Queues hub"
			.. " reload on server hop/teleport and auto-rejoins after kicks. Steps: 1) Open the Safety"
			.. " section. 2) Enable \"Auto Execute & Rejoin on Kick\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Execute & Rejoin on Kick fait partie de la section Safety dans Roll Your Heroes. Queues"
			.. " hub reload on server hop/teleport and auto-rejoins after kicks. Étapes : 1) Ouvre la section"
			.. " Safety. 2) Active « Auto Execute & Rejoin on Kick » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0056",
	},

	{
		qEn = "How do I use Timed Rejoin & Server Hop in Roll Your Heroes?",
		qFr = "Comment utiliser Timed Rejoin & Server Hop dans Roll Your Heroes ?",
		aEn = "Timed Rejoin & Server Hop is part of the Safety section in Roll Your Heroes. Scheduled"
			.. " rejoin timer, instant Rejoin, Server Hop, and Low Server hop buttons. Steps: 1) Open the"
			.. " Safety section. 2) Enable \"Timed Rejoin & Server Hop\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Timed Rejoin & Server Hop fait partie de la section Safety dans Roll Your Heroes. Scheduled"
			.. " rejoin timer, instant Rejoin, Server Hop, and Low Server hop buttons. Étapes : 1) Ouvre la"
			.. " section Safety. 2) Active « Timed Rejoin & Server Hop » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0057",
	},

	{
		qEn = "How do I use Modular FPS Boost & Screen Overlays in Roll Your Heroes?",
		qFr = "Comment utiliser Modular FPS Boost & Screen Overlays dans Roll Your Heroes ?",
		aEn = "Modular FPS Boost & Screen Overlays is part of the Safety section in Roll Your Heroes."
			.. " Disable scene, battle VFX, damage numbers, roll FX, postFX, terrain, plus White / Black"
			.. " Screen overlays. Steps: 1) Open the Safety section. 2) Enable \"Modular FPS Boost & Screen"
			.. " Overlays\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Modular FPS Boost & Screen Overlays fait partie de la section Safety dans Roll Your Heroes."
			.. " Disable scene, battle VFX, damage numbers, roll FX, postFX, terrain, plus White / Black"
			.. " Screen overlays. Étapes : 1) Ouvre la section Safety. 2) Active « Modular FPS Boost & Screen"
			.. " Overlays » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0058",
	},

	{
		qEn = "How do I use Unload Script in Roll Your Heroes?",
		qFr = "Comment utiliser Unload Script dans Roll Your Heroes ?",
		aEn = "Unload Script is part of the Settings section in Roll Your Heroes. Stops all loops, restores"
			.. " FPS/screen overrides, disconnects events, and removes UI cleanly. Steps: 1) Open the"
			.. " Settings section. 2) Enable \"Unload Script\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Unload Script fait partie de la section Settings dans Roll Your Heroes. Stops all loops,"
			.. " restores FPS/screen overrides, disconnects events, and removes UI cleanly. Étapes : 1) Ouvre"
			.. " la section Settings. 2) Active « Unload Script » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0059",
	},

	{
		qEn = "How do I use Interface & Config Profiles in Roll Your Heroes?",
		qFr = "Comment utiliser Interface & Config Profiles dans Roll Your Heroes ?",
		aEn = "Interface & Config Profiles is part of the Settings section in Roll Your Heroes. Theme"
			.. " controls and Pluent SaveManager profiles with autoload and autosave. Steps: 1) Open the"
			.. " Settings section. 2) Enable \"Interface & Config Profiles\" and set its options. 3) Check the"
			.. " live feedback in the UI.",
		aFr = "Interface & Config Profiles fait partie de la section Settings dans Roll Your Heroes. Theme"
			.. " controls and Pluent SaveManager profiles with autoload and autosave. Étapes : 1) Ouvre la"
			.. " section Settings. 2) Active « Interface & Config Profiles » et règle ses options. 3) Vérifie"
			.. " le retour en direct dans l'UI.",
		ref = "KB-0060",
	},

	{
		qEn = "How do I use Config Share (PHCFG1) in Roll Your Heroes?",
		qFr = "Comment utiliser Config Share (PHCFG1) dans Roll Your Heroes ?",
		aEn = "Config Share (PHCFG1) is part of the Settings section in Roll Your Heroes. Copy and import"
			.. " shareable Base64 configs for Discord (auto-excludes webhook, theme, and manager keys)."
			.. " Steps: 1) Open the Settings section. 2) Enable \"Config Share (PHCFG1)\" and set its options."
			.. " 3) Check the live feedback in the UI.",
		aFr = "Config Share (PHCFG1) fait partie de la section Settings dans Roll Your Heroes. Copy and"
			.. " import shareable Base64 configs for Discord (auto-excludes webhook, theme, and manager"
			.. " keys). Étapes : 1) Ouvre la section Settings. 2) Active « Config Share (PHCFG1) » et règle"
			.. " ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0061",
	},

	{
		qEn = "How do I use In-Game PLua Feedback in Roll Your Heroes?",
		qFr = "Comment utiliser In-Game PLua Feedback dans Roll Your Heroes ?",
		aEn = "In-Game PLua Feedback is part of the Settings section in Roll Your Heroes. Send Suggestions"
			.. " or Bug Reports straight to PLua with 60s client cooldown protection. Steps: 1) Open the"
			.. " Settings section. 2) Enable \"In-Game PLua Feedback\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "In-Game PLua Feedback fait partie de la section Settings dans Roll Your Heroes. Send"
			.. " Suggestions or Bug Reports straight to PLua with 60s client cooldown protection. Étapes : 1)"
			.. " Ouvre la section Settings. 2) Active « In-Game PLua Feedback » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0062",
	},

	{
		qEn = "How do I use Live Status & Timers in Anime Pixel Legends?",
		qFr = "Comment utiliser Live Status & Timers dans Anime Pixel Legends ?",
		aEn = "Live Status & Timers is part of the Modes section in Anime Pixel Legends. Active mode,"
			.. " level, wave/best, gems, ore, crest tokens, awakening stones, drop count, World Boss & Free"
			.. " x10 timers. Steps: 1) Open the Modes section. 2) Enable \"Live Status & Timers\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Live Status & Timers fait partie de la section Modes dans Anime Pixel Legends. Active mode,"
			.. " level, wave/best, gems, ore, crest tokens, awakening stones, drop count, World Boss & Free"
			.. " x10 timers. Étapes : 1) Ouvre la section Modes. 2) Active « Live Status & Timers » et règle"
			.. " ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0063",
	},

	{
		qEn = "How do I use Auto Story & Infinite in Anime Pixel Legends?",
		qFr = "Comment utiliser Auto Story & Infinite dans Anime Pixel Legends ?",
		aEn = "Auto Story & Infinite is part of the Modes section in Anime Pixel Legends. Normal to Abyss"
			.. " difficulty, Push Next / Repeat / Infinite Only, chapter/stage picker, and wave reset. Steps:"
			.. " 1) Open the Modes section. 2) Enable \"Auto Story & Infinite\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Auto Story & Infinite fait partie de la section Modes dans Anime Pixel Legends. Normal to"
			.. " Abyss difficulty, Push Next / Repeat / Infinite Only, chapter/stage picker, and wave reset."
			.. " Étapes : 1) Ouvre la section Modes. 2) Active « Auto Story & Infinite » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0064",
	},

	{
		qEn = "How do I use Auto Raid & Krampus Solo in Anime Pixel Legends?",
		qFr = "Comment utiliser Auto Raid & Krampus Solo dans Anime Pixel Legends ?",
		aEn = "Auto Raid & Krampus Solo is part of the Modes section in Anime Pixel Legends. Dynamic boss"
			.. " portraits, Normal to Abyss difficulty, auto replay, and solo winter raid support. Steps: 1)"
			.. " Open the Modes section. 2) Enable \"Auto Raid & Krampus Solo\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Auto Raid & Krampus Solo fait partie de la section Modes dans Anime Pixel Legends. Dynamic"
			.. " boss portraits, Normal to Abyss difficulty, auto replay, and solo winter raid support."
			.. " Étapes : 1) Ouvre la section Modes. 2) Active « Auto Raid & Krampus Solo » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0065",
	},

	{
		qEn = "How do I use Bosses, Rush & Arena in Anime Pixel Legends?",
		qFr = "Comment utiliser Bosses, Rush & Arena dans Anime Pixel Legends ?",
		aEn = "Bosses, Rush & Arena is part of the Modes section in Anime Pixel Legends. Auto World Boss,"
			.. " Secret Boss, Boss Rush, Elemental Rush (single or cycle all), and lowest-power Arena. Steps:"
			.. " 1) Open the Modes section. 2) Enable \"Bosses, Rush & Arena\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Bosses, Rush & Arena fait partie de la section Modes dans Anime Pixel Legends. Auto World"
			.. " Boss, Secret Boss, Boss Rush, Elemental Rush (single or cycle all), and lowest-power Arena."
			.. " Étapes : 1) Ouvre la section Modes. 2) Active « Bosses, Rush & Arena » et règle ses options."
			.. " 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0066",
	},

	{
		qEn = "How do I use Guild Actions & Daily Check-In in Anime Pixel Legends?",
		qFr = "Comment utiliser Guild Actions & Daily Check-In dans Anime Pixel Legends ?",
		aEn = "Guild Actions & Daily Check-In is part of the Modes section in Anime Pixel Legends. Auto"
			.. " Guild Check-In & Chest, Daily Check-In, Start Guild Boss, Claim Boss Loot, Claim Guild"
			.. " Chest, and Open Guild Bag. Steps: 1) Open the Modes section. 2) Enable \"Guild Actions &"
			.. " Daily Check-In\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Guild Actions & Daily Check-In fait partie de la section Modes dans Anime Pixel Legends."
			.. " Auto Guild Check-In & Chest, Daily Check-In, Start Guild Boss, Claim Boss Loot, Claim Guild"
			.. " Chest, and Open Guild Bag. Étapes : 1) Ouvre la section Modes. 2) Active « Guild Actions &"
			.. " Daily Check-In » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0067",
	},

	{
		qEn = "How do I use Smart Combat & Auto Gear Abilities in Anime Pixel Legends?",
		qFr = "Comment utiliser Smart Combat & Auto Gear Abilities dans Anime Pixel Legends ?",
		aEn = "Smart Combat & Auto Gear Abilities is part of the Combat section in Anime Pixel Legends."
			.. " 1x/2x/3x speed, Smart Auto Specials, Auto Gear Abilities, Target Priority, fixed Auto"
			.. " Revive, and Force Resync. Steps: 1) Open the Combat section. 2) Enable \"Smart Combat & Auto"
			.. " Gear Abilities\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Smart Combat & Auto Gear Abilities fait partie de la section Combat dans Anime Pixel"
			.. " Legends. 1x/2x/3x speed, Smart Auto Specials, Auto Gear Abilities, Target Priority, fixed"
			.. " Auto Revive, and Force Resync. Étapes : 1) Ouvre la section Combat. 2) Active « Smart Combat"
			.. " & Auto Gear Abilities » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0068",
	},

	{
		qEn = "How do I use Fighter Summons in Anime Pixel Legends?",
		qFr = "Comment utiliser Fighter Summons dans Anime Pixel Legends ?",
		aEn = "Fighter Summons is part of the Summon section in Anime Pixel Legends. Auto Free x10, dynamic"
			.. " banners (incl. Masks and Reapers), x1/x10/x50 pulls, gem reserve, and skip/hide animations."
			.. " Steps: 1) Open the Summon section. 2) Enable \"Fighter Summons\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Fighter Summons fait partie de la section Summon dans Anime Pixel Legends. Auto Free x10,"
			.. " dynamic banners (incl. Masks and Reapers), x1/x10/x50 pulls, gem reserve, and skip/hide"
			.. " animations. Étapes : 1) Ouvre la section Summon. 2) Active « Fighter Summons » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0069",
	},

	{
		qEn = "How do I use Pets, Eggs & Charm Capsules in Anime Pixel Legends?",
		qFr = "Comment utiliser Pets, Eggs & Charm Capsules dans Anime Pixel Legends ?",
		aEn = "Pets, Eggs & Charm Capsules is part of the Summon section in Anime Pixel Legends. Auto Hatch"
			.. " Pet/Beast/Winter eggs, Auto Open Charm Capsules (Magic Knights & Christmas), rarity & shiny"
			.. " locking, and safe auto-sell. Steps: 1) Open the Summon section. 2) Enable \"Pets, Eggs &"
			.. " Charm Capsules\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Pets, Eggs & Charm Capsules fait partie de la section Summon dans Anime Pixel Legends. Auto"
			.. " Hatch Pet/Beast/Winter eggs, Auto Open Charm Capsules (Magic Knights & Christmas), rarity &"
			.. " shiny locking, and safe auto-sell. Étapes : 1) Ouvre la section Summon. 2) Active « Pets,"
			.. " Eggs & Charm Capsules » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0070",
	},

	{
		qEn = "How do I use Gear, Roll-Grade Protection & Native Auto-Salvage in Anime Pixel Legends?",
		qFr = "Comment utiliser Gear, Roll-Grade Protection & Native Auto-Salvage dans Anime Pixel Legends"
			.. " ?",
		aEn = "Gear, Roll-Grade Protection & Native Auto-Salvage is part of the Upgrades section in Anime"
			.. " Pixel Legends. Auto salvage unlocked gear with X/S/A/B/C/D roll-grade protection, Sync"
			.. " Native Auto-Salvage, and auto upgrade equipped gear. Steps: 1) Open the Upgrades section. 2)"
			.. " Enable \"Gear, Roll-Grade Protection & Native Auto-Salvage\" and set its options. 3) Check the"
			.. " live feedback in the UI.",
		aFr = "Gear, Roll-Grade Protection & Native Auto-Salvage fait partie de la section Upgrades dans"
			.. " Anime Pixel Legends. Auto salvage unlocked gear with X/S/A/B/C/D roll-grade protection, Sync"
			.. " Native Auto-Salvage, and auto upgrade equipped gear. Étapes : 1) Ouvre la section Upgrades."
			.. " 2) Active « Gear, Roll-Grade Protection & Native Auto-Salvage » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0071",
	},

	{
		qEn = "How do I use Crest Roller in Anime Pixel Legends?",
		qFr = "Comment utiliser Crest Roller dans Anime Pixel Legends ?",
		aEn = "Crest Roller is part of the Upgrades section in Anime Pixel Legends. Team fighter crest"
			.. " auto-roller with min rarity stop and native crestSkip sync. Steps: 1) Open the Upgrades"
			.. " section. 2) Enable \"Crest Roller\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Crest Roller fait partie de la section Upgrades dans Anime Pixel Legends. Team fighter crest"
			.. " auto-roller with min rarity stop and native crestSkip sync. Étapes : 1) Ouvre la section"
			.. " Upgrades. 2) Active « Crest Roller » et règle ses options. 3) Vérifie le retour en direct"
			.. " dans l'UI.",
		ref = "KB-0072",
	},

	{
		qEn = "How do I use Tavern, Ramen & Team Awakening in Anime Pixel Legends?",
		qFr = "Comment utiliser Tavern, Ramen & Team Awakening dans Anime Pixel Legends ?",
		aEn = "Tavern, Ramen & Team Awakening is part of the Upgrades section in Anime Pixel Legends. Auto"
			.. " collect & send tavern, reroll board, ramen auto cook/eat, team dupe merge, and Awaken Ready"
			.. " Team (Medals, Gems & Stones). Steps: 1) Open the Upgrades section. 2) Enable \"Tavern, Ramen"
			.. " & Team Awakening\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Tavern, Ramen & Team Awakening fait partie de la section Upgrades dans Anime Pixel Legends."
			.. " Auto collect & send tavern, reroll board, ramen auto cook/eat, team dupe merge, and Awaken"
			.. " Ready Team (Medals, Gems & Stones). Étapes : 1) Ouvre la section Upgrades. 2) Active «"
			.. " Tavern, Ramen & Team Awakening » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0073",
	},

	{
		qEn = "How do I use Pixelmas & Live Seasonal Token Shops in Anime Pixel Legends?",
		qFr = "Comment utiliser Pixelmas & Live Seasonal Token Shops dans Anime Pixel Legends ?",
		aEn = "Pixelmas & Live Seasonal Token Shops is part of the Events section in Anime Pixel Legends."
			.. " Auto claim Pixelmas quests, open Frost Crystals, daily stock buyer, live Arena & Guild token"
			.. " shops with stock/coin checks. Steps: 1) Open the Events section. 2) Enable \"Pixelmas & Live"
			.. " Seasonal Token Shops\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Pixelmas & Live Seasonal Token Shops fait partie de la section Events dans Anime Pixel"
			.. " Legends. Auto claim Pixelmas quests, open Frost Crystals, daily stock buyer, live Arena &"
			.. " Guild token shops with stock/coin checks. Étapes : 1) Ouvre la section Events. 2) Active «"
			.. " Pixelmas & Live Seasonal Token Shops » et règle ses options. 3) Vérifie le retour en direct"
			.. " dans l'UI.",
		ref = "KB-0074",
	},

	{
		qEn = "How do I use Rewards, VIP XP, Index & Codes in Anime Pixel Legends?",
		qFr = "Comment utiliser Rewards, VIP XP, Index & Codes dans Anime Pixel Legends ?",
		aEn = "Rewards, VIP XP, Index & Codes is part of the Events section in Anime Pixel Legends. Auto"
			.. " claim All/Offline/Daily/Group/Item Index/Daily VIP XP rewards plus custom and bulk code"
			.. " redeemer. Steps: 1) Open the Events section. 2) Enable \"Rewards, VIP XP, Index & Codes\" and"
			.. " set its options. 3) Check the live feedback in the UI.",
		aFr = "Rewards, VIP XP, Index & Codes fait partie de la section Events dans Anime Pixel Legends."
			.. " Auto claim All/Offline/Daily/Group/Item Index/Daily VIP XP rewards plus custom and bulk code"
			.. " redeemer. Étapes : 1) Ouvre la section Events. 2) Active « Rewards, VIP XP, Index & Codes »"
			.. " et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0075",
	},

	{
		qEn = "How do I use Drop Feed & Discord Webhook in Anime Pixel Legends?",
		qFr = "Comment utiliser Drop Feed & Discord Webhook dans Anime Pixel Legends ?",
		aEn = "Drop Feed & Discord Webhook is part of the Drops section in Anime Pixel Legends."
			.. " Bottom-right rarity-tinted drop cards (with roll grade tags) and rate-limited Discord"
			.. " webhook alerts with timed reports. Steps: 1) Open the Drops section. 2) Enable \"Drop Feed &"
			.. " Discord Webhook\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Drop Feed & Discord Webhook fait partie de la section Drops dans Anime Pixel Legends."
			.. " Bottom-right rarity-tinted drop cards (with roll grade tags) and rate-limited Discord"
			.. " webhook alerts with timed reports. Étapes : 1) Ouvre la section Drops. 2) Active « Drop Feed"
			.. " & Discord Webhook » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0076",
	},

	{
		qEn = "How do I use FPS Boost & Screen Overlays in Anime Pixel Legends?",
		qFr = "Comment utiliser FPS Boost & Screen Overlays dans Anime Pixel Legends ?",
		aEn = "FPS Boost & Screen Overlays is part of the Performance section in Anime Pixel Legends."
			.. " Game-specific reversible FPS boost plus White/Black Screen overlays (3D off). Steps: 1) Open"
			.. " the Performance section. 2) Enable \"FPS Boost & Screen Overlays\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "FPS Boost & Screen Overlays fait partie de la section Performance dans Anime Pixel Legends."
			.. " Game-specific reversible FPS boost plus White/Black Screen overlays (3D off). Étapes : 1)"
			.. " Ouvre la section Performance. 2) Active « FPS Boost & Screen Overlays » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0077",
	},

	{
		qEn = "How do I use Safety, Config Share & Feedback in Anime Pixel Legends?",
		qFr = "Comment utiliser Safety, Config Share & Feedback dans Anime Pixel Legends ?",
		aEn = "Safety, Config Share & Feedback is part of the Settings section in Anime Pixel Legends. Anti"
			.. " AFK (20m + 18m timer), Auto Hide UI, Auto Rejoin, Server Hop, PHCFG1 Config Share, and PLua"
			.. " Feedback. Steps: 1) Open the Settings section. 2) Enable \"Safety, Config Share & Feedback\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Safety, Config Share & Feedback fait partie de la section Settings dans Anime Pixel Legends."
			.. " Anti AFK (20m + 18m timer), Auto Hide UI, Auto Rejoin, Server Hop, PHCFG1 Config Share, and"
			.. " PLua Feedback. Étapes : 1) Ouvre la section Settings. 2) Active « Safety, Config Share &"
			.. " Feedback » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0078",
	},

	{
		qEn = "How do I use Live Session & Economy Card in Steal an Anime Pack?",
		qFr = "Comment utiliser Live Session & Economy Card dans Steal an Anime Pack ?",
		aEn = "Live Session & Economy Card is part of the Farm section in Steal an Anime Pack. Compact"
			.. " colorized card with Active Mode, Uptime, Cash/Income/s, Speed/Gems/Souls/Magic"
			.. " Gems/Snowflakes, Progression (incl. Krampus Parts x/6), and Coach Shop restock countdown."
			.. " Steps: 1) Open the Farm section. 2) Enable \"Live Session & Economy Card\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Live Session & Economy Card fait partie de la section Farm dans Steal an Anime Pack. Compact"
			.. " colorized card with Active Mode, Uptime, Cash/Income/s, Speed/Gems/Souls/Magic"
			.. " Gems/Snowflakes, Progression (incl. Krampus Parts x/6), and Coach Shop restock countdown."
			.. " Étapes : 1) Ouvre la section Farm. 2) Active « Live Session & Economy Card » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0079",
	},

	{
		qEn = "How do I use Auto Steal Packs & Enemy Avoidance in Steal an Anime Pack?",
		qFr = "Comment utiliser Auto Steal Packs & Enemy Avoidance dans Steal an Anime Pack ?",
		aEn = "Auto Steal Packs & Enemy Avoidance is part of the Farm section in Steal an Anime Pack."
			.. " Anti-snapback Safe Step & Walk movement, Return Target, Enemy Avoidance modes, 17 stages, 21"
			.. " rarities, 13 size tiers, 12 mutations (incl. Christmas & Krampus), weight/distance filters,"
			.. " and priority sorting. Steps: 1) Open the Farm section. 2) Enable \"Auto Steal Packs & Enemy"
			.. " Avoidance\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Auto Steal Packs & Enemy Avoidance fait partie de la section Farm dans Steal an Anime Pack."
			.. " Anti-snapback Safe Step & Walk movement, Return Target, Enemy Avoidance modes, 17 stages, 21"
			.. " rarities, 13 size tiers, 12 mutations (incl. Christmas & Krampus), weight/distance filters,"
			.. " and priority sorting. Étapes : 1) Ouvre la section Farm. 2) Active « Auto Steal Packs &"
			.. " Enemy Avoidance » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0080",
	},

	{
		qEn = "How do I use Event Farming, Krampus Raid, Treadmill & Towers in Steal an Anime Pack?",
		qFr = "Comment utiliser Event Farming, Krampus Raid, Treadmill & Towers dans Steal an Anime Pack ?",
		aEn = "Event Farming, Krampus Raid, Treadmill & Towers is part of the Farm section in Steal an"
			.. " Anime Pack. Auto Mutated Packs, Dragon Balls, Dragon Event, Shenron, Christmas Gifts,"
			.. " Krampus Key Auto-Deposit (with Keep Rare+ L8+ guard), Auto Summon Krampus (6 Parts), Auto"
			.. " Treadmill with Boost token responder, and Auto Tower Farm (Stage1–Stage11). Steps: 1) Open"
			.. " the Farm section. 2) Enable \"Event Farming, Krampus Raid, Treadmill & Towers\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Event Farming, Krampus Raid, Treadmill & Towers fait partie de la section Farm dans Steal an"
			.. " Anime Pack. Auto Mutated Packs, Dragon Balls, Dragon Event, Shenron, Christmas Gifts,"
			.. " Krampus Key Auto-Deposit (with Keep Rare+ L8+ guard), Auto Summon Krampus (6 Parts), Auto"
			.. " Treadmill with Boost token responder, and Auto Tower Farm (Stage1–Stage11). Étapes : 1)"
			.. " Ouvre la section Farm. 2) Active « Event Farming, Krampus Raid, Treadmill & Towers » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0081",
	},

	{
		qEn = "How do I use Pack Management, Smart Auto Sell & Auto Lock in Steal an Anime Pack?",
		qFr = "Comment utiliser Pack Management, Smart Auto Sell & Auto Lock dans Steal an Anime Pack ?",
		aEn = "Pack Management, Smart Auto Sell & Auto Lock is part of the Packs section in Steal an Anime"
			.. " Pack. Auto Place (valid AnimeArea + priority), Auto Open, TimeSkip, Equip Best Units/Gear,"
			.. " Smart Auto Sell & Auto Lock with rarity, size, income, weight, mutation, trait & grade"
			.. " rules. Steps: 1) Open the Packs section. 2) Enable \"Pack Management, Smart Auto Sell & Auto"
			.. " Lock\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Pack Management, Smart Auto Sell & Auto Lock fait partie de la section Packs dans Steal an"
			.. " Anime Pack. Auto Place (valid AnimeArea + priority), Auto Open, TimeSkip, Equip Best"
			.. " Units/Gear, Smart Auto Sell & Auto Lock with rarity, size, income, weight, mutation, trait &"
			.. " grade rules. Étapes : 1) Ouvre la section Packs. 2) Active « Pack Management, Smart Auto"
			.. " Sell & Auto Lock » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0082",
	},

	{
		qEn = "How do I use Summon, Boundless Craft, Christmas Rerolls & Awakenings in Steal an Anime Pack?",
		qFr = "Comment utiliser Summon, Boundless Craft, Christmas Rerolls & Awakenings dans Steal an Anime"
			.. " Pack ?",
		aEn = "Summon, Boundless Craft, Christmas Rerolls & Awakenings is part of the Summon section in"
			.. " Steal an Anime Pack. Live Summon balances/pities, Auto Summon (+ Divinity Spins), Boundless"
			.. " Craft Spin & Old Fragment Exchange, Standard & Christmas Trait/Grade Rerollers (Snowflakes &"
			.. " Magic Gems up to Ice x2222), Unit Awakening (Divinity+), and Size/DNA Modifiers. Steps: 1)"
			.. " Open the Summon section. 2) Enable \"Summon, Boundless Craft, Christmas Rerolls & Awakenings\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Summon, Boundless Craft, Christmas Rerolls & Awakenings fait partie de la section Summon"
			.. " dans Steal an Anime Pack. Live Summon balances/pities, Auto Summon (+ Divinity Spins),"
			.. " Boundless Craft Spin & Old Fragment Exchange, Standard & Christmas Trait/Grade Rerollers"
			.. " (Snowflakes & Magic Gems up to Ice x2222), Unit Awakening (Divinity+), and Size/DNA"
			.. " Modifiers. Étapes : 1) Ouvre la section Summon. 2) Active « Summon, Boundless Craft,"
			.. " Christmas Rerolls & Awakenings » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0083",
	},

	{
		qEn = "How do I use Core Upgrades, Auras, Coaches & 27 Promo Codes in Steal an Anime Pack?",
		qFr = "Comment utiliser Core Upgrades, Auras, Coaches & 27 Promo Codes dans Steal an Anime Pack ?",
		aEn = "Core Upgrades, Auras, Coaches & 27 Promo Codes is part of the Upgrades section in Steal an"
			.. " Anime Pack. Keep Cash Reserve, Auto Treadmill/Base/Hatch Luck/Rebirth, Cash Auras (#1–#29),"
			.. " Rotating Cash Coaches (#1–#26), Daily/FreeGift/Offline/Index claimers (incl. Christmas &"
			.. " Krampus), and 27 Active Codes (incl. 11 Update 6.5 codes). Steps: 1) Open the Upgrades"
			.. " section. 2) Enable \"Core Upgrades, Auras, Coaches & 27 Promo Codes\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Core Upgrades, Auras, Coaches & 27 Promo Codes fait partie de la section Upgrades dans Steal"
			.. " an Anime Pack. Keep Cash Reserve, Auto Treadmill/Base/Hatch Luck/Rebirth, Cash Auras"
			.. " (#1–#29), Rotating Cash Coaches (#1–#26), Daily/FreeGift/Offline/Index claimers (incl."
			.. " Christmas & Krampus), and 27 Active Codes (incl. 11 Update 6.5 codes). Étapes : 1) Ouvre la"
			.. " section Upgrades. 2) Active « Core Upgrades, Auras, Coaches & 27 Promo Codes » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0084",
	},

	{
		qEn = "How do I use Pack ESP, Player ESP, Teleports & Saved Positions in Steal an Anime Pack?",
		qFr = "Comment utiliser Pack ESP, Player ESP, Teleports & Saved Positions dans Steal an Anime Pack"
			.. " ?",
		aEn = "Pack ESP, Player ESP, Teleports & Saved Positions is part of the World section in Steal an"
			.. " Anime Pack. Customizable Pack ESP (Highlight/Tag modes + distance cap), colored Player ESP,"
			.. " Landmark (incl. Krampus Portal)/Stage/Player teleports, persistent Saved Position + Auto"
			.. " Return, and Hide Title. Steps: 1) Open the World section. 2) Enable \"Pack ESP, Player ESP,"
			.. " Teleports & Saved Positions\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Pack ESP, Player ESP, Teleports & Saved Positions fait partie de la section World dans Steal"
			.. " an Anime Pack. Customizable Pack ESP (Highlight/Tag modes + distance cap), colored Player"
			.. " ESP, Landmark (incl. Krampus Portal)/Stage/Player teleports, persistent Saved Position +"
			.. " Auto Return, and Hide Title. Étapes : 1) Ouvre la section World. 2) Active « Pack ESP,"
			.. " Player ESP, Teleports & Saved Positions » et règle ses options. 3) Vérifie le retour en"
			.. " direct dans l'UI.",
		ref = "KB-0085",
	},

	{
		qEn = "How do I use Drop Feed Overlay & Discord Webhooks in Steal an Anime Pack?",
		qFr = "Comment utiliser Drop Feed Overlay & Discord Webhooks dans Steal an Anime Pack ?",
		aEn = "Drop Feed Overlay & Discord Webhooks is part of the Alerts section in Steal an Anime Pack."
			.. " Customizable slide-in drop cards (position, max stack, duration, rarity/mutation filters)"
			.. " and rate-limited Discord Webhooks with Ping ID, Embed Color, thumbnails, and timed stat"
			.. " reports. Steps: 1) Open the Alerts section. 2) Enable \"Drop Feed Overlay & Discord Webhooks\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Drop Feed Overlay & Discord Webhooks fait partie de la section Alerts dans Steal an Anime"
			.. " Pack. Customizable slide-in drop cards (position, max stack, duration, rarity/mutation"
			.. " filters) and rate-limited Discord Webhooks with Ping ID, Embed Color, thumbnails, and timed"
			.. " stat reports. Étapes : 1) Ouvre la section Alerts. 2) Active « Drop Feed Overlay & Discord"
			.. " Webhooks » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0086",
	},

	{
		qEn = "How do I use Safety, FPS Boost, Config Share & Feedback in Steal an Anime Pack?",
		qFr = "Comment utiliser Safety, FPS Boost, Config Share & Feedback dans Steal an Anime Pack ?",
		aEn = "Safety, FPS Boost, Config Share & Feedback is part of the Settings section in Steal an Anime"
			.. " Pack. In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Server Hop/Low Hop, reversible"
			.. " FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config profiles."
			.. " Steps: 1) Open the Settings section. 2) Enable \"Safety, FPS Boost, Config Share & Feedback\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Safety, FPS Boost, Config Share & Feedback fait partie de la section Settings dans Steal an"
			.. " Anime Pack. In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Server Hop/Low Hop,"
			.. " reversible FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config"
			.. " profiles. Étapes : 1) Ouvre la section Settings. 2) Active « Safety, FPS Boost, Config Share"
			.. " & Feedback » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0087",
	},

	{
		qEn = "How do I use Live Telemetry & Pause All in Snipe For Animals?",
		qFr = "Comment utiliser Live Telemetry & Pause All dans Snipe For Animals ?",
		aEn = "Live Telemetry & Pause All is part of the Snipe section in Snipe For Animals. Real-time"
			.. " colorized phase/gun/range/money/herd/chest/rift telemetry, live Admin Boosts readout, and"
			.. " Pause All button. Steps: 1) Open the Snipe section. 2) Enable \"Live Telemetry & Pause All\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Live Telemetry & Pause All fait partie de la section Snipe dans Snipe For Animals. Real-time"
			.. " colorized phase/gun/range/money/herd/chest/rift telemetry, live Admin Boosts readout, and"
			.. " Pause All button. Étapes : 1) Ouvre la section Snipe. 2) Active « Live Telemetry & Pause All"
			.. " » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0088",
	},

	{
		qEn = "How do I use Auto Snipe & Lucky Snipe Gate in Snipe For Animals?",
		qFr = "Comment utiliser Auto Snipe & Lucky Snipe Gate dans Snipe For Animals ?",
		aEn = "Auto Snipe & Lucky Snipe Gate is part of the Snipe section in Snipe For Animals. Active"
			.. " Target readout, Safe Human / Adaptive Fast / Manual Cooldown pacing with server refusal"
			.. " adaptive backoff, Shooting Line pin, Auto Hold Gun, 8s WASD pause, Focus Best, Catch Best"
			.. " Once, and Lucky Snipe tier/mutation/size/odds/index gates. Steps: 1) Open the Snipe section."
			.. " 2) Enable \"Auto Snipe & Lucky Snipe Gate\" and set its options. 3) Check the live feedback in"
			.. " the UI.",
		aFr = "Auto Snipe & Lucky Snipe Gate fait partie de la section Snipe dans Snipe For Animals. Active"
			.. " Target readout, Safe Human / Adaptive Fast / Manual Cooldown pacing with server refusal"
			.. " adaptive backoff, Shooting Line pin, Auto Hold Gun, 8s WASD pause, Focus Best, Catch Best"
			.. " Once, and Lucky Snipe tier/mutation/size/odds/index gates. Étapes : 1) Ouvre la section"
			.. " Snipe. 2) Active « Auto Snipe & Lucky Snipe Gate » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0089",
	},

	{
		qEn = "How do I use Targeting Priority, Filters, Aim Assist & World ESP in Snipe For Animals?",
		qFr = "Comment utiliser Targeting Priority, Filters, Aim Assist & World ESP dans Snipe For Animals"
			.. " ?",
		aEn = "Targeting Priority, Filters, Aim Assist & World ESP is part of the Snipe section in Snipe"
			.. " For Animals. 7 priority modes, stage/tier/mutation/size/odds/species filters, Auto Max Scope"
			.. " Zoom, Manual RMB Aim Assist (Soft/Snap + strength), Rare Target in Range alerts, and"
			.. " Highlight/Billboard/Range Edge ESP. Steps: 1) Open the Snipe section. 2) Enable \"Targeting"
			.. " Priority, Filters, Aim Assist & World ESP\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "Targeting Priority, Filters, Aim Assist & World ESP fait partie de la section Snipe dans"
			.. " Snipe For Animals. 7 priority modes, stage/tier/mutation/size/odds/species filters, Auto Max"
			.. " Scope Zoom, Manual RMB Aim Assist (Soft/Snap + strength), Rare Target in Range alerts, and"
			.. " Highlight/Billboard/Range Edge ESP. Étapes : 1) Ouvre la section Snipe. 2) Active «"
			.. " Targeting Priority, Filters, Aim Assist & World ESP » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0090",
	},

	{
		qEn = "How do I use AFK Dummy Training & 4-Phase Smart Cycle in Snipe For Animals?",
		qFr = "Comment utiliser AFK Dummy Training & 4-Phase Smart Cycle dans Snipe For Animals ?",
		aEn = "AFK Dummy Training & 4-Phase Smart Cycle is part of the Training section in Snipe For"
			.. " Animals. Auto Train Dummy with safe tap-button AFK Boost, stage/points stop targets,"
			.. " reserve-protected Dummy Upgrades, 4-phase Smart Cycle (Train First / Hunt First / Chores"
			.. " First), 6 event preemption gates (incl. Treasure Chest / Dragon), phase-aware trails, and"
			.. " ROI Progression Optimizer. Steps: 1) Open the Training section. 2) Enable \"AFK Dummy"
			.. " Training & 4-Phase Smart Cycle\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "AFK Dummy Training & 4-Phase Smart Cycle fait partie de la section Training dans Snipe For"
			.. " Animals. Auto Train Dummy with safe tap-button AFK Boost, stage/points stop targets,"
			.. " reserve-protected Dummy Upgrades, 4-phase Smart Cycle (Train First / Hunt First / Chores"
			.. " First), 6 event preemption gates (incl. Treasure Chest / Dragon), phase-aware trails, and"
			.. " ROI Progression Optimizer. Étapes : 1) Ouvre la section Training. 2) Active « AFK Dummy"
			.. " Training & 4-Phase Smart Cycle » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0091",
	},

	{
		qEn = "How do I use Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns in Snipe For"
			.. " Animals?",
		qFr = "Comment utiliser Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns dans Snipe For"
			.. " Animals ?",
		aEn = "Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns is part of the Pets & Farm"
			.. " section in Snipe For Animals. Auto Equip Best, Auto Claim Offline, 4 Smart Auto Sell modes"
			.. " with 7 layered protections, Auto Favorite rules, Auto Place/Hatch Eggs, Auto Hat Best Pets,"
			.. " Auto Buy/Equip Guns, Fence Upgrades, and Farm/Shop teleports. Steps: 1) Open the Pets & Farm"
			.. " section. 2) Enable \"Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns fait partie de la section Pets &"
			.. " Farm dans Snipe For Animals. Auto Equip Best, Auto Claim Offline, 4 Smart Auto Sell modes"
			.. " with 7 layered protections, Auto Favorite rules, Auto Place/Hatch Eggs, Auto Hat Best Pets,"
			.. " Auto Buy/Equip Guns, Fence Upgrades, and Farm/Shop teleports. Étapes : 1) Ouvre la section"
			.. " Pets & Farm. 2) Active « Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0092",
	},

	{
		qEn = "How do I use Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses in Snipe For"
			.. " Animals?",
		qFr = "Comment utiliser Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses dans Snipe"
			.. " For Animals ?",
		aEn = "Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses is part of the Events section"
			.. " in Snipe For Animals. Full Treasure Chest Vault & Plaza Gold Dragon automation (3x Head"
			.. " crits, Mash, hazard dodge & prison rescue), Daily Quests (Bounty Hunter) auto-claim & daily"
			.. " free reroll, Gold Mine Rift, Goblin Gold shop & Auto Collect Goblin Altar, Goblin King Boss,"
			.. " Gun Game Arena, Animal Index Trails, Free Chest, 14 verified promo codes + custom code, and"
			.. " equip-only Gun/Scope Skins. Steps: 1) Open the Events section. 2) Enable \"Treasure Chest &"
			.. " Gold Dragon, Daily Quests, Gold Mine & Bosses\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses fait partie de la section"
			.. " Events dans Snipe For Animals. Full Treasure Chest Vault & Plaza Gold Dragon automation (3x"
			.. " Head crits, Mash, hazard dodge & prison rescue), Daily Quests (Bounty Hunter) auto-claim &"
			.. " daily free reroll, Gold Mine Rift, Goblin Gold shop & Auto Collect Goblin Altar, Goblin King"
			.. " Boss, Gun Game Arena, Animal Index Trails, Free Chest, 14 verified promo codes + custom"
			.. " code, and equip-only Gun/Scope Skins. Étapes : 1) Ouvre la section Events. 2) Active «"
			.. " Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0093",
	},

	{
		qEn = "How do I use Catch Drop Banners, Docked Status Pill & Discord Webhooks in Snipe For Animals?",
		qFr = "Comment utiliser Catch Drop Banners, Docked Status Pill & Discord Webhooks dans Snipe For"
			.. " Animals ?",
		aEn = "Catch Drop Banners, Docked Status Pill & Discord Webhooks is part of the Visuals section in"
			.. " Snipe For Animals. Non-overlapping top-right Catch Drop Banners with 2D creature portraits,"
			.. " compact bottom-center Docked Status Pill, live Boosts & Weather card, and rate-limited"
			.. " Discord Webhooks with catch/event/summary alerts. Steps: 1) Open the Visuals section. 2)"
			.. " Enable \"Catch Drop Banners, Docked Status Pill & Discord Webhooks\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Catch Drop Banners, Docked Status Pill & Discord Webhooks fait partie de la section Visuals"
			.. " dans Snipe For Animals. Non-overlapping top-right Catch Drop Banners with 2D creature"
			.. " portraits, compact bottom-center Docked Status Pill, live Boosts & Weather card, and"
			.. " rate-limited Discord Webhooks with catch/event/summary alerts. Étapes : 1) Ouvre la section"
			.. " Visuals. 2) Active « Catch Drop Banners, Docked Status Pill & Discord Webhooks » et règle"
			.. " ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0094",
	},

	{
		qEn = "How do I use Feedback, Safety, 14-Target FPS Boost & Config Sharing in Snipe For Animals?",
		qFr = "Comment utiliser Feedback, Safety, 14-Target FPS Boost & Config Sharing dans Snipe For"
			.. " Animals ?",
		aEn = "Feedback, Safety, 14-Target FPS Boost & Config Sharing is part of the Settings section in"
			.. " Snipe For Animals. In-game Feedback, Auto Execute, Auto Hide UI, Anti AFK, Auto Rejoin,"
			.. " Pause >1 Player, Timed Rejoin, 2x2 Rejoin/Server Hop/Low Hop/Unload buttons, 14-target"
			.. " reversible FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config"
			.. " profiles. Steps: 1) Open the Settings section. 2) Enable \"Feedback, Safety, 14-Target FPS"
			.. " Boost & Config Sharing\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Feedback, Safety, 14-Target FPS Boost & Config Sharing fait partie de la section Settings"
			.. " dans Snipe For Animals. In-game Feedback, Auto Execute, Auto Hide UI, Anti AFK, Auto Rejoin,"
			.. " Pause >1 Player, Timed Rejoin, 2x2 Rejoin/Server Hop/Low Hop/Unload buttons, 14-target"
			.. " reversible FPS Boost, White/Black Screen overlays, PHCFG1 Config Share, Interface & Config"
			.. " profiles. Étapes : 1) Ouvre la section Settings. 2) Active « Feedback, Safety, 14-Target FPS"
			.. " Boost & Config Sharing » et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0095",
	},

	{
		qEn = "How do I use Auto Click, Auto Farm, Max Kill Time & Mob Priority in Anime Power 2?",
		qFr = "Comment utiliser Auto Click, Auto Farm, Max Kill Time & Mob Priority dans Anime Power 2 ?",
		aEn = "Auto Click, Auto Farm, Max Kill Time & Mob Priority is part of the Farm section in Anime"
			.. " Power 2. 4-island farming (26 enemies w/ real icons & difficulty colors), Max Kill Time"
			.. " stuck-mob auto-skip, draggable zone-reactive Mob Priority, Tween/Walk/Teleport, Perfect"
			.. " Position, Hover Farm & Auto Cast Abilities. Steps: 1) Open the Farm section. 2) Enable \"Auto"
			.. " Click, Auto Farm, Max Kill Time & Mob Priority\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Auto Click, Auto Farm, Max Kill Time & Mob Priority fait partie de la section Farm dans"
			.. " Anime Power 2. 4-island farming (26 enemies w/ real icons & difficulty colors), Max Kill"
			.. " Time stuck-mob auto-skip, draggable zone-reactive Mob Priority, Tween/Walk/Teleport, Perfect"
			.. " Position, Hover Farm & Auto Cast Abilities. Étapes : 1) Ouvre la section Farm. 2) Active «"
			.. " Auto Click, Auto Farm, Max Kill Time & Mob Priority » et règle ses options. 3) Vérifie le"
			.. " retour en direct dans l'UI.",
		ref = "KB-0096",
	},

	{
		qEn = "How do I use Live Quests Table, Draggable Quest Priority & Upgrades in Anime Power 2?",
		qFr = "Comment utiliser Live Quests Table, Draggable Quest Priority & Upgrades dans Anime Power 2 ?",
		aEn = "Live Quests Table, Draggable Quest Priority & Upgrades is part of the Farm section in Anime"
			.. " Power 2. Live Active Quests table, draggable Quest Priority, Auto"
			.. " Main/Trainer/Side/Secret/Daily Quests, Zone Unlock/Travel, Holy/Ki/Cursed progressions, Rank"
			.. " Up w/ Pause In Gamemodes, Level Stats, Auto Attack upgrades & Best Team/Powers. Steps: 1)"
			.. " Open the Farm section. 2) Enable \"Live Quests Table, Draggable Quest Priority & Upgrades\""
			.. " and set its options. 3) Check the live feedback in the UI.",
		aFr = "Live Quests Table, Draggable Quest Priority & Upgrades fait partie de la section Farm dans"
			.. " Anime Power 2. Live Active Quests table, draggable Quest Priority, Auto"
			.. " Main/Trainer/Side/Secret/Daily Quests, Zone Unlock/Travel, Holy/Ki/Cursed progressions, Rank"
			.. " Up w/ Pause In Gamemodes, Level Stats, Auto Attack upgrades & Best Team/Powers. Étapes : 1)"
			.. " Ouvre la section Farm. 2) Active « Live Quests Table, Draggable Quest Priority & Upgrades »"
			.. " et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0097",
	},

	{
		qEn = "How do I use Dungeon & Frooze Raid Arbiter in Anime Power 2?",
		qFr = "Comment utiliser Dungeon & Frooze Raid Arbiter dans Anime Power 2 ?",
		aEn = "Dungeon & Frooze Raid Arbiter is part of the Modes section in Anime Power 2. Scheduled"
			.. " Easy/Med/Hard dungeons w/ room caps & timing slots, Frooze Raid w/ Open Raids With Keys"
			.. " toggle, key reserve & wave cap, stuck watchdog, and Snapshot & Restore. Steps: 1) Open the"
			.. " Modes section. 2) Enable \"Dungeon & Frooze Raid Arbiter\" and set its options. 3) Check the"
			.. " live feedback in the UI.",
		aFr = "Dungeon & Frooze Raid Arbiter fait partie de la section Modes dans Anime Power 2. Scheduled"
			.. " Easy/Med/Hard dungeons w/ room caps & timing slots, Frooze Raid w/ Open Raids With Keys"
			.. " toggle, key reserve & wave cap, stuck watchdog, and Snapshot & Restore. Étapes : 1) Ouvre la"
			.. " section Modes. 2) Active « Dungeon & Frooze Raid Arbiter » et règle ses options. 3) Vérifie"
			.. " le retour en direct dans l'UI.",
		ref = "KB-0098",
	},

	{
		qEn = "How do I use Star Info, Recent Hatches, Gacha Info & Swords in Anime Power 2?",
		qFr = "Comment utiliser Star Info, Recent Hatches, Gacha Info & Swords dans Anime Power 2 ?",
		aEn = "Star Info, Recent Hatches, Gacha Info & Swords is part of the Summon section in Anime Power"
			.. " 2. Best Unlocked star zone, live Star Info & Recent Hatches tables, Never Fuse shield, Gacha"
			.. " Zones filter, Skip When Best Owned, live Gacha Info table, Hide Summon/Roll/Drop Popups,"
			.. " Delete Weaker Swords When Full w/ Never Delete & native Sword Auto-Delete. Steps: 1) Open"
			.. " the Summon section. 2) Enable \"Star Info, Recent Hatches, Gacha Info & Swords\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Star Info, Recent Hatches, Gacha Info & Swords fait partie de la section Summon dans Anime"
			.. " Power 2. Best Unlocked star zone, live Star Info & Recent Hatches tables, Never Fuse shield,"
			.. " Gacha Zones filter, Skip When Best Owned, live Gacha Info table, Hide Summon/Roll/Drop"
			.. " Popups, Delete Weaker Swords When Full w/ Never Delete & native Sword Auto-Delete. Étapes :"
			.. " 1) Ouvre la section Summon. 2) Active « Star Info, Recent Hatches, Gacha Info & Swords » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0099",
	},

	{
		qEn = "How do I use Drag-and-Drop Feature, Coin & Gamemode Priority in Anime Power 2?",
		qFr = "Comment utiliser Drag-and-Drop Feature, Coin & Gamemode Priority dans Anime Power 2 ?",
		aEn = "Drag-and-Drop Feature, Coin & Gamemode Priority is part of the Priority section in Anime"
			.. " Power 2. Dedicated Priority tab with press-and-hold drag reordering for Feature Priority"
			.. " (Gamemodes/Quests/Auto Farm), Coin Spending Priority (Stars/Upgrades), Gamemode Priority,"
			.. " bidirectional preemption & Master Pause. Steps: 1) Open the Priority section. 2) Enable"
			.. " \"Drag-and-Drop Feature, Coin & Gamemode Priority\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Drag-and-Drop Feature, Coin & Gamemode Priority fait partie de la section Priority dans"
			.. " Anime Power 2. Dedicated Priority tab with press-and-hold drag reordering for Feature"
			.. " Priority (Gamemodes/Quests/Auto Farm), Coin Spending Priority (Stars/Upgrades), Gamemode"
			.. " Priority, bidirectional preemption & Master Pause. Étapes : 1) Ouvre la section Priority. 2)"
			.. " Active « Drag-and-Drop Feature, Coin & Gamemode Priority » et règle ses options. 3) Vérifie"
			.. " le retour en direct dans l'UI.",
		ref = "KB-0100",
	},

	{
		qEn = "How do I use Merchants, Gear, Artifacts, Mounts & Potion Freeze in Anime Power 2?",
		qFr = "Comment utiliser Merchants, Gear, Artifacts, Mounts & Potion Freeze dans Anime Power 2 ?",
		aEn = "Merchants, Gear, Artifacts, Mounts & Potion Freeze is part of the Shop section in Anime"
			.. " Power 2. Real-icon Merchant & Black Market buyers, Best Gear/Aura/Avatar/Skin/Title equip,"
			.. " Artifacts Crafting, Mounts & Flight, 18 Tier I-III Potions & Gamemode Potion Freeze. Steps:"
			.. " 1) Open the Shop section. 2) Enable \"Merchants, Gear, Artifacts, Mounts & Potion Freeze\" and"
			.. " set its options. 3) Check the live feedback in the UI.",
		aFr = "Merchants, Gear, Artifacts, Mounts & Potion Freeze fait partie de la section Shop dans Anime"
			.. " Power 2. Real-icon Merchant & Black Market buyers, Best Gear/Aura/Avatar/Skin/Title equip,"
			.. " Artifacts Crafting, Mounts & Flight, 18 Tier I-III Potions & Gamemode Potion Freeze. Étapes"
			.. " : 1) Ouvre la section Shop. 2) Active « Merchants, Gear, Artifacts, Mounts & Potion Freeze »"
			.. " et règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0101",
	},

	{
		qEn = "How do I use Saved Position, Teleports, Remote Systems & Anim Speed in Anime Power 2?",
		qFr = "Comment utiliser Saved Position, Teleports, Remote Systems & Anim Speed dans Anime Power 2 ?",
		aEn = "Saved Position, Teleports, Remote Systems & Anim Speed is part of the World section in Anime"
			.. " Power 2. Per-account anchor + Auto Return, 6 quick teleports, 16-menu Remote Systems Opener"
			.. " w/ [MAX] tracker, opt-in Animation Speed & Auto Discovery. Steps: 1) Open the World section."
			.. " 2) Enable \"Saved Position, Teleports, Remote Systems & Anim Speed\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Saved Position, Teleports, Remote Systems & Anim Speed fait partie de la section World dans"
			.. " Anime Power 2. Per-account anchor + Auto Return, 6 quick teleports, 16-menu Remote Systems"
			.. " Opener w/ [MAX] tracker, opt-in Animation Speed & Auto Discovery. Étapes : 1) Ouvre la"
			.. " section World. 2) Active « Saved Position, Teleports, Remote Systems & Anim Speed » et règle"
			.. " ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0102",
	},

	{
		qEn = "How do I use Quests/Inbox Claims & Multi-Webhooks in Anime Power 2?",
		qFr = "Comment utiliser Quests/Inbox Claims & Multi-Webhooks dans Anime Power 2 ?",
		aEn = "Quests/Inbox Claims & Multi-Webhooks is part of the Rewards section in Anime Power 2. Auto"
			.. " claim Quests & Inbox gifts (omits built-in AUTO Daily/Playtime/Achievements/Chests) plus"
			.. " granular per-category Discord Webhook routing. Steps: 1) Open the Rewards section. 2) Enable"
			.. " \"Quests/Inbox Claims & Multi-Webhooks\" and set its options. 3) Check the live feedback in"
			.. " the UI.",
		aFr = "Quests/Inbox Claims & Multi-Webhooks fait partie de la section Rewards dans Anime Power 2."
			.. " Auto claim Quests & Inbox gifts (omits built-in AUTO Daily/Playtime/Achievements/Chests)"
			.. " plus granular per-category Discord Webhook routing. Étapes : 1) Ouvre la section Rewards. 2)"
			.. " Active « Quests/Inbox Claims & Multi-Webhooks » et règle ses options. 3) Vérifie le retour"
			.. " en direct dans l'UI.",
		ref = "KB-0103",
	},

	{
		qEn = "How do I use Feedback, Safety, FPS Boost & Config Share in Anime Power 2?",
		qFr = "Comment utiliser Feedback, Safety, FPS Boost & Config Share dans Anime Power 2 ?",
		aEn = "Feedback, Safety, FPS Boost & Config Share is part of the Settings section in Anime Power 2."
			.. " In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop, reversible"
			.. " FPS Boost, White/Black Screen & PHCFG1 Config Share. Steps: 1) Open the Settings section. 2)"
			.. " Enable \"Feedback, Safety, FPS Boost & Config Share\" and set its options. 3) Check the live"
			.. " feedback in the UI.",
		aFr = "Feedback, Safety, FPS Boost & Config Share fait partie de la section Settings dans Anime"
			.. " Power 2. In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server Hop,"
			.. " reversible FPS Boost, White/Black Screen & PHCFG1 Config Share. Étapes : 1) Ouvre la section"
			.. " Settings. 2) Active « Feedback, Safety, FPS Boost & Config Share » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0104",
	},

	{
		qEn = "How do I use Live Status & Smart Rotation in Heaven Incremental?",
		qFr = "Comment utiliser Live Status & Smart Rotation dans Heaven Incremental ?",
		aEn = "Live Status & Smart Rotation is part of the Upgrades section in Heaven Incremental."
			.. " Colorized Energy/s parity, Bridge height, layer-aware currencies, Smart Rotation dwell"
			.. " scheduler, and Pause All / Turn All Off. Steps: 1) Open the Upgrades section. 2) Enable"
			.. " \"Live Status & Smart Rotation\" and set its options. 3) Check the live feedback in the UI.",
		aFr = "Live Status & Smart Rotation fait partie de la section Upgrades dans Heaven Incremental."
			.. " Colorized Energy/s parity, Bridge height, layer-aware currencies, Smart Rotation dwell"
			.. " scheduler, and Pause All / Turn All Off. Étapes : 1) Ouvre la section Upgrades. 2) Active «"
			.. " Live Status & Smart Rotation » et règle ses options. 3) Vérifie le retour en direct dans"
			.. " l'UI.",
		ref = "KB-0105",
	},

	{
		qEn = "How do I use Bridge, Boards, Trees & Blood Contract in Heaven Incremental?",
		qFr = "Comment utiliser Bridge, Boards, Trees & Blood Contract dans Heaven Incremental ?",
		aEn = "Bridge, Boards, Trees & Blood Contract is part of the Upgrades section in Heaven"
			.. " Incremental. Burst Auto Climb Bridge, Auto Unlock Areas, Upgrade Boards/Trees w/ reserve &"
			.. " Hardcore support, and Stocked Blood Contract w/ Energy Hold. Steps: 1) Open the Upgrades"
			.. " section. 2) Enable \"Bridge, Boards, Trees & Blood Contract\" and set its options. 3) Check"
			.. " the live feedback in the UI.",
		aFr = "Bridge, Boards, Trees & Blood Contract fait partie de la section Upgrades dans Heaven"
			.. " Incremental. Burst Auto Climb Bridge, Auto Unlock Areas, Upgrade Boards/Trees w/ reserve &"
			.. " Hardcore support, and Stocked Blood Contract w/ Energy Hold. Étapes : 1) Ouvre la section"
			.. " Upgrades. 2) Active « Bridge, Boards, Trees & Blood Contract » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0106",
	},

	{
		qEn = "How do I use 13-Mine Crystals, Soul Pit & Blood Pearl in Heaven Incremental?",
		qFr = "Comment utiliser 13-Mine Crystals, Soul Pit & Blood Pearl dans Heaven Incremental ?",
		aEn = "13-Mine Crystals, Soul Pit & Blood Pearl is part of the Grind section in Heaven Incremental."
			.. " Smart/Highest/Selected Crystal mining, 5/s standalone Auto Click, Soul Pit sweep & Frenzy,"
			.. " 5/s Blood Pearl, Weak Spots & Blood Bath. Steps: 1) Open the Grind section. 2) Enable"
			.. " \"13-Mine Crystals, Soul Pit & Blood Pearl\" and set its options. 3) Check the live feedback"
			.. " in the UI.",
		aFr = "13-Mine Crystals, Soul Pit & Blood Pearl fait partie de la section Grind dans Heaven"
			.. " Incremental. Smart/Highest/Selected Crystal mining, 5/s standalone Auto Click, Soul Pit"
			.. " sweep & Frenzy, 5/s Blood Pearl, Weak Spots & Blood Bath. Étapes : 1) Ouvre la section"
			.. " Grind. 2) Active « 13-Mine Crystals, Soul Pit & Blood Pearl » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0107",
	},

	{
		qEn = "How do I use Midnight Vigil, Wraiths, Cemetery & Endgame in Heaven Incremental?",
		qFr = "Comment utiliser Midnight Vigil, Wraiths, Cemetery & Endgame dans Heaven Incremental ?",
		aEn = "Midnight Vigil, Wraiths, Cemetery & Endgame is part of the Grind section in Heaven"
			.. " Incremental. Batched 20/s Vigil clicks, Wraiths & Jar binding, Cemetery shoot, Deep Learning"
			.. " research, Pearl Forge, Witch Brew/Energyfy & Midnight Shop. Steps: 1) Open the Grind"
			.. " section. 2) Enable \"Midnight Vigil, Wraiths, Cemetery & Endgame\" and set its options. 3)"
			.. " Check the live feedback in the UI.",
		aFr = "Midnight Vigil, Wraiths, Cemetery & Endgame fait partie de la section Grind dans Heaven"
			.. " Incremental. Batched 20/s Vigil clicks, Wraiths & Jar binding, Cemetery shoot, Deep Learning"
			.. " research, Pearl Forge, Witch Brew/Energyfy & Midnight Shop. Étapes : 1) Ouvre la section"
			.. " Grind. 2) Active « Midnight Vigil, Wraiths, Cemetery & Endgame » et règle ses options. 3)"
			.. " Vérifie le retour en direct dans l'UI.",
		ref = "KB-0108",
	},

	{
		qEn = "How do I use Title Altar, Rebirth & Blood Moon in Heaven Incremental?",
		qFr = "Comment utiliser Title Altar, Rebirth & Blood Moon dans Heaven Incremental ?",
		aEn = "Title Altar, Rebirth & Blood Moon is part of the Titles & Progress section in Heaven"
			.. " Incremental. Background Title rolling w/ Luck Share, multi-slot Best Title equip, Auto"
			.. " Rebirth, Spiritfication, Everlasting Keys, Boss Prep & Blood Moon Event. Steps: 1) Open the"
			.. " Titles & Progress section. 2) Enable \"Title Altar, Rebirth & Blood Moon\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Title Altar, Rebirth & Blood Moon fait partie de la section Titles & Progress dans Heaven"
			.. " Incremental. Background Title rolling w/ Luck Share, multi-slot Best Title equip, Auto"
			.. " Rebirth, Spiritfication, Everlasting Keys, Boss Prep & Blood Moon Event. Étapes : 1) Ouvre"
			.. " la section Titles & Progress. 2) Active « Title Altar, Rebirth & Blood Moon » et règle ses"
			.. " options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0109",
	},

	{
		qEn = "How do I use Free Rewards, Potions, Drop Cards & Webhooks in Heaven Incremental?",
		qFr = "Comment utiliser Free Rewards, Potions, Drop Cards & Webhooks dans Heaven Incremental ?",
		aEn = "Free Rewards, Potions, Drop Cards & Webhooks is part of the Rewards & Alerts section in"
			.. " Heaven Incremental. Daily/Gift/Free Board/Spins/Teddies claimers, all 6 Potions, World"
			.. " Teleports, top-right rare title drop cards & FIFO Discord Webhooks. Steps: 1) Open the"
			.. " Rewards & Alerts section. 2) Enable \"Free Rewards, Potions, Drop Cards & Webhooks\" and set"
			.. " its options. 3) Check the live feedback in the UI.",
		aFr = "Free Rewards, Potions, Drop Cards & Webhooks fait partie de la section Rewards & Alerts dans"
			.. " Heaven Incremental. Daily/Gift/Free Board/Spins/Teddies claimers, all 6 Potions, World"
			.. " Teleports, top-right rare title drop cards & FIFO Discord Webhooks. Étapes : 1) Ouvre la"
			.. " section Rewards & Alerts. 2) Active « Free Rewards, Potions, Drop Cards & Webhooks » et"
			.. " règle ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0110",
	},

	{
		qEn = "How do I use Feedback, Safety, FPS Boost & Config Share in Heaven Incremental?",
		qFr = "Comment utiliser Feedback, Safety, FPS Boost & Config Share dans Heaven Incremental ?",
		aEn = "Feedback, Safety, FPS Boost & Config Share is part of the Settings section in Heaven"
			.. " Incremental. In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server"
			.. " Hop, reversible 6-target FPS Boost, White/Black Screen & PHCFG1 Config Share. Steps: 1) Open"
			.. " the Settings section. 2) Enable \"Feedback, Safety, FPS Boost & Config Share\" and set its"
			.. " options. 3) Check the live feedback in the UI.",
		aFr = "Feedback, Safety, FPS Boost & Config Share fait partie de la section Settings dans Heaven"
			.. " Incremental. In-game Feedback, Anti-AFK, Auto Hide UI, Auto Rejoin, Timed Rejoin, Server"
			.. " Hop, reversible 6-target FPS Boost, White/Black Screen & PHCFG1 Config Share. Étapes : 1)"
			.. " Ouvre la section Settings. 2) Active « Feedback, Safety, FPS Boost & Config Share » et règle"
			.. " ses options. 3) Vérifie le retour en direct dans l'UI.",
		ref = "KB-0111",
	},

}

local GAME_DOSSIERS = {
	{
		slug = "roll-your-heroes",
		name = "Roll Your Heroes",
		category = "RNG / RPG",
		version = "v1.3.8",
		status = "working",
		link = "https://www.roblox.com/games/116401445503772/Roll-Your-Heroes",
		placeIds = {
			116401445503772,
		},
		keyRequired = true,
		desc = "Full automation hub for Roll Your Heroes with Krampus Raid, Global Soul Storm Goal, Event"
			.. " Max-Luck Roll, Tickets Shop Auto-Reroll, Christmas Tree & Baubles, Smart Sell, Loadouts,"
			.. " Towers, Soulstone Trials, Gear Reroll Slot Limits, Config Share, and FPS Boost.",
		cats = {
			"Rolling (16)",
			"Equip Modes (5)",
			"Combat (5)",
			"Heroes (6)",
			"Gear & Forge (13)",
			"Rewards (3)",
			"Webhook (5)",
			"Safety (5)",
			"Settings (4)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v1.3.8, status working, key required: yes.",
			"62 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Auto Roll",
			"Smart Auto Sell",
			"Grade & Trait Protection",
			"Keep Favorites & Modifiers",
			"Auto Fuse & Auto Buy Dice",
			"Rare Drop Banners",
			"Event Max-Luck Roll",
			"Target Events Multi-Select",
			"Best Luck Trinkets",
			"Sync Charged / Destiny Rolls",
			"Auto Luck & Speed Potions (Event)",
			"Remove Luck Cap (Event)",
			"Pause Auto Prestige (Event)",
			"Clovers Auto-Buy (1B / 1T Luck)",
			"Event Auto Sell Protection",
			"Auto-Favorite Rolled Heroes",
			"Auto Equip Master",
			"Equip Modes & Custom Combo",
			"Keep Favorites in Team",
			"Smart Stage Switch & Event Profiles",
			"Loadout Manager",
			"Auto Prestige",
			"Endless Towers",
			"Soulstone Trials",
			"Soul Storm & 1B Goal Monitor",
			"Auto Krampus Raid",
			"Auto Level Team",
			"Auto Upgrade Abilities",
			"Gold Upgrades (12 Branches)",
			"Souls Tree Bulk Buy & Free Reset",
			"Auto Use Potions",
			"Auto Roll Grades & Traits",
			"Auto Fuse Equipment",
			"Auto Forge Trinkets",
			"Auto Scrap Trinkets",
			"Auto Scrap Gear & Stones",
			"Equipment Auto Reroll",
			"Gear Reroll Target Slots Filter",
			"Skip Covered Slots (Max Per Slot)",
			"2x Limit for Rings",
			"Count Locked & Skip-Rule Gear as Covered",
			"Reroll Skip Rules",
			"Expeditions",
			"Goblin Trader & Tickets Shop (+ Auto Reroll)",
			"Auto Open Crates",
			"Auto Claim All Rewards",
			"Christmas Event (Tree & Baubles)",
			"Code Redeemer",
			"Discord Webhook & Test Embed",
			"Hero Roll Alerts",
			"Soulstone Trial Alerts",
			"Storm, Krampus & Gear Reroll Alerts",
			"Timed Summary Reports",
			"Multi-Layer Anti-AFK",
			"Persistent Auto Hide UI",
			"Auto Execute & Rejoin on Kick",
			"Timed Rejoin & Server Hop",
			"Modular FPS Boost & Screen Overlays",
			"Unload Script",
			"Interface & Config Profiles",
			"Config Share (PHCFG1)",
			"In-Game PLua Feedback",
		},
	},

	{
		slug = "anime-pixel-legends",
		name = "Anime Pixel Legends",
		category = "Anime / Auto Battler",
		version = "v2.2.0",
		status = "working",
		link = "https://www.roblox.com/games/127888232241302/Anime-Pixel-Legends",
		placeIds = {
			127888232241302,
		},
		keyRequired = true,
		desc = "Full automation hub for Anime Pixel Legends with Story/Infinite, Raids, Krampus, World Boss,"
			.. " Boss Rush, Elemental Rush, Arena, Guild Check-In, Smart Combat & Gear Abilities, Summon,"
			.. " Pets & Charm Capsules, Grade-Protected Gear & Awakening, Crests, Tavern, Ramen, Pixelmas,"
			.. " Drop Feed, Webhooks, FPS Boost, and Safety Suite.",
		cats = {
			"Modes (5)",
			"Combat (1)",
			"Summon (2)",
			"Upgrades (3)",
			"Events (2)",
			"Drops (1)",
			"Performance (1)",
			"Settings (1)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v2.2.0, status working, key required: yes.",
			"16 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Live Status & Timers",
			"Auto Story & Infinite",
			"Auto Raid & Krampus Solo",
			"Bosses, Rush & Arena",
			"Guild Actions & Daily Check-In",
			"Smart Combat & Auto Gear Abilities",
			"Fighter Summons",
			"Pets, Eggs & Charm Capsules",
			"Gear, Roll-Grade Protection & Native Auto-Salvage",
			"Crest Roller",
			"Tavern, Ramen & Team Awakening",
			"Pixelmas & Live Seasonal Token Shops",
			"Rewards, VIP XP, Index & Codes",
			"Drop Feed & Discord Webhook",
			"FPS Boost & Screen Overlays",
			"Safety, Config Share & Feedback",
		},
	},

	{
		slug = "steal-an-anime-pack",
		name = "Steal an Anime Pack",
		category = "Anime / Tycoon / RNG",
		version = "v1.1.4",
		status = "working",
		link = "https://www.roblox.com/games/133151378618377/Steal-an-Anime-Pack",
		placeIds = {
			133151378618377,
		},
		keyRequired = true,
		desc = "Full automation hub for Steal an Anime Pack (Update 6.5) with Anti-Snapback Auto Steal (17"
			.. " Stages, 21 Rarities, 12 Mutations), Krampus Raid & Summon (Key Deposits & 6-Part Tracker),"
			.. " Boundless Craft & Fragment Exchange, Christmas Grades & Traits, Unit Awakenings, Size & DNA"
			.. " Modifiers, Treadmill Boost, Towers, Smart Auto Sell/Lock, 27 Promo Codes, ESP, Drop Feed,"
			.. " Webhooks, Config Share & Reversible FPS Boost.",
		cats = {
			"Farm (3)",
			"Packs (1)",
			"Summon (1)",
			"Upgrades (1)",
			"World (1)",
			"Alerts (1)",
			"Settings (1)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v1.1.4, status working, key required: yes.",
			"9 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Live Session & Economy Card",
			"Auto Steal Packs & Enemy Avoidance",
			"Event Farming, Krampus Raid, Treadmill & Towers",
			"Pack Management, Smart Auto Sell & Auto Lock",
			"Summon, Boundless Craft, Christmas Rerolls & Awakenings",
			"Core Upgrades, Auras, Coaches & 27 Promo Codes",
			"Pack ESP, Player ESP, Teleports & Saved Positions",
			"Drop Feed Overlay & Discord Webhooks",
			"Safety, FPS Boost, Config Share & Feedback",
		},
	},

	{
		slug = "snipe-for-animals",
		name = "Snipe For Animals",
		category = "Simulator / Hunting",
		version = "v1.2.0",
		status = "working",
		link = "https://www.roblox.com/games/134649509355224/Snipe-For-Animals",
		placeIds = {
			134649509355224,
		},
		keyRequired = true,
		desc = "Full automation hub for Snipe For Animals with Safe Human Auto Snipe, Lucky Snipe Gate,"
			.. " Smart Targeting & Filters, Aim Assist (Soft/Snap), World ESP, Safe Tap AFK Dummy Training,"
			.. " 4-Phase Smart Cycle, ROI Optimizer, 7-Layer Protected Smart Auto Sell, Eggs & Hats, Treasure"
			.. " Chest & Gold Dragon Boss (Vault + Plaza), Daily Quests (Bounty Hunter), Gold Mine Rift &"
			.. " Goblin Altar, Goblin King Boss, Gun Game Arena, 14 Verified Promo Codes, Top-Right Catch"
			.. " Drop Banners, Discord Webhooks, Config Share & 14-Target Reversible FPS Boost.",
		cats = {
			"Snipe (3)",
			"Training (1)",
			"Pets & Farm (1)",
			"Events (1)",
			"Visuals (1)",
			"Settings (1)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v1.2.0, status working, key required: yes.",
			"8 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Live Telemetry & Pause All",
			"Auto Snipe & Lucky Snipe Gate",
			"Targeting Priority, Filters, Aim Assist & World ESP",
			"AFK Dummy Training & 4-Phase Smart Cycle",
			"Protected Smart Auto Sell, Auto Favorite, Eggs, Hats & Guns",
			"Treasure Chest & Gold Dragon, Daily Quests, Gold Mine & Bosses",
			"Catch Drop Banners, Docked Status Pill & Discord Webhooks",
			"Feedback, Safety, 14-Target FPS Boost & Config Sharing",
		},
	},

	{
		slug = "anime-power-2",
		name = "Anime Power 2",
		category = "Anime / Simulator",
		version = "v2.0.0",
		status = "working",
		link = "https://www.roblox.com/games/139459810995572/Anime-Power-2",
		placeIds = {
			139459810995572,
		},
		keyRequired = true,
		desc = "Full Pluent v2.1 hub for Anime Power 2 with Dedicated Drag-and-Drop Priority Tab (Feature,"
			.. " Coin Spending & Gamemode Priority), Live Data Tables (Active Quests, Star Info, Recent"
			.. " Hatches, Gacha Info), Draggable Mob & Quest Priority, Max Kill Time auto-skip, Auto Daily"
			.. " Quest, Hide Summon/Roll/Popup Animations, Dungeons & Frooze Raid Arbiter, Best Unlocked Star"
			.. " Summon, Never Fuse / Never Delete shields, World Gachas, Artifacts Crafting, Multi-Webhooks"
			.. " & Config Share.",
		cats = {
			"Farm (2)",
			"Modes (1)",
			"Summon (1)",
			"Priority (1)",
			"Shop (1)",
			"World (1)",
			"Rewards (1)",
			"Settings (1)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v2.0.0, status working, key required: yes.",
			"9 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Auto Click, Auto Farm, Max Kill Time & Mob Priority",
			"Live Quests Table, Draggable Quest Priority & Upgrades",
			"Dungeon & Frooze Raid Arbiter",
			"Star Info, Recent Hatches, Gacha Info & Swords",
			"Drag-and-Drop Feature, Coin & Gamemode Priority",
			"Merchants, Gear, Artifacts, Mounts & Potion Freeze",
			"Saved Position, Teleports, Remote Systems & Anim Speed",
			"Quests/Inbox Claims & Multi-Webhooks",
			"Feedback, Safety, FPS Boost & Config Share",
		},
	},

	{
		slug = "heaven-incremental",
		name = "Heaven Incremental",
		category = "Incremental / Simulator",
		version = "v1.2.1",
		status = "working",
		link = "https://www.roblox.com/games/90511332275365/Heaven-Incremental",
		placeIds = {
			90511332275365,
		},
		keyRequired = true,
		desc = "Full Pluent v1.0 hub for Heaven Incremental with Smart Rotation Scheduler, Auto Climb"
			.. " Bridge, Upgrade Boards & Trees, Blood Contract, 13-Mine Crystal Farming, Soul Pit, Blood"
			.. " Pearl & Weak Spots, Midnight Vigil & Wraiths, Title Altar, Rebirth, Blood Moon Event, Drop"
			.. " Cards, Config Share & Reversible FPS Boost.",
		cats = {
			"Upgrades (2)",
			"Grind (2)",
			"Titles & Progress (1)",
			"Rewards & Alerts (1)",
			"Settings (1)",
		},
		tips = {
			"Run Nova Core anywhere: game detection is automatic by Place ID (Dashboard tab).",
			"Script version v1.2.1, status working, key required: yes.",
			"7 features indexed in KNOWLEDGE — search the Games or Explorer tab by keyword.",
			"Copy the game link from its card to open the official Roblox page.",
			"The universal Perfectus loader link launches the full payload (key managed on their side).",
			"If shown as not detected, double-check you are on the right Place ID.",
		},
		features = {
			"Live Status & Smart Rotation",
			"Bridge, Boards, Trees & Blood Contract",
			"13-Mine Crystals, Soul Pit & Blood Pearl",
			"Midnight Vigil, Wraiths, Cemetery & Endgame",
			"Title Altar, Rebirth & Blood Moon",
			"Free Rewards, Potions, Drop Cards & Webhooks",
			"Feedback, Safety, FPS Boost & Config Share",
		},
	},

}

local SYNONYMS = {
	["vente"] = "sell",
	["vendre"] = "sell",
	["vend"] = "sell",
	["acheter"] = "buy",
	["achat"] = "buy",
	["boutique"] = "shop",
	["magasin"] = "shop",
	["automatique"] = "auto",
	["automatiser"] = "auto",
	["autofarmer"] = "auto",
	["raid"] = "raid",
	["attaque"] = "raid",
	["donjon"] = "dungeon",
	["tower"] = "tower",
	["tour"] = "tower",
	["etage"] = "stage",
	["niveau"] = "level",
	["palier"] = "stage",
	["ameliorer"] = "upgrade",
	["ameliore"] = "upgrade",
	["boost"] = "boost",
	["potion"] = "potion",
	["potions"] = "potion",
	["chance"] = "luck",
	["veine"] = "luck",
	["tirage"] = "roll",
	["relance"] = "reroll",
	["lancer"] = "roll",
	["equipe"] = "team",
	["heros"] = "hero",
	["personnage"] = "hero",
	["equipement"] = "equipment",
	["materiel"] = "gear",
	["armure"] = "gear",
	["inventaire"] = "inventory",
	["sac"] = "bag",
	["stock"] = "inventory",
	["or"] = "gold",
	["argent"] = "gold",
	["monnaie"] = "currency",
	["devise"] = "currency",
	["gemme"] = "gem",
	["gemmes"] = "gem",
	["cristal"] = "crystal",
	["cristaux"] = "crystal",
	["ame"] = "soul",
	["ames"] = "soul",
	["pierre"] = "stone",
	["pierres"] = "stone",
	["prestige"] = "prestige",
	["renaissance"] = "rebirth",
	["rebirth"] = "rebirth",
	["teleportation"] = "teleport",
	["teleporter"] = "teleport",
	["voyage"] = "teleport",
	["lien"] = "link",
	["script"] = "script",
	["code"] = "code",
	["fps"] = "fps",
	["latence"] = "ping",
	["ping"] = "ping",
	["evenement"] = "event",
	["event"] = "event",
	["boss"] = "boss",
	["recompense"] = "reward",
	["recompenses"] = "reward",
	["gratuit"] = "free",
	["cadeau"] = "gift",
	["quotidien"] = "daily",
	["journalier"] = "daily",
	["titre"] = "title",
	["titres"] = "title",
	["trophees"] = "title",
	["fusion"] = "fuse",
	["fusionner"] = "fuse",
	["recyclage"] = "sell",
	["recycler"] = "sell",
	["garder"] = "keep",
	["proteger"] = "protect",
	["protection"] = "protect",
	["favori"] = "favorite",
	["favoris"] = "favorite",
	["carte"] = "card",
	["cartes"] = "card",
	["alerte"] = "alert",
	["alertes"] = "alert",
	["notification"] = "alert",
	["webhook"] = "webhook",
	["discord"] = "discord",
	["configuration"] = "config",
	["config"] = "config",
	["parametres"] = "settings",
	["reglages"] = "settings",
	["tache"] = "task",
	["taches"] = "task",
	["plan"] = "plan",
	["planifier"] = "plan",
	["remote"] = "remote",
	["remotes"] = "remote",
	["distance"] = "remote",
	["reseau"] = "remote",
	["mine"] = "mine",
	["miner"] = "mine",
	["minage"] = "mine",
	["pont"] = "bridge",
	["monter"] = "climb",
	["grimpe"] = "climb",
	["sang"] = "blood",
	["perle"] = "pearl",
	["perles"] = "pearl",
	["minuit"] = "midnight",
	["cimetiere"] = "cemetery",
	["spectre"] = "wraith",
	["sorcier"] = "witch",
	["brouillon"] = "potion",
	["clover"] = "clover",
	["trefle"] = "clover",
	["billets"] = "tickets",
	["ticket"] = "tickets",
	["dice"] = "dice",
	["degres"] = "dice",
	["rare"] = "rare",
	["epique"] = "epic",
	["legendaire"] = "legendary",
	["arme"] = "weapon",
	["armes"] = "weapon",
	["epee"] = "weapon",
	["vitesse"] = "speed",
	["rapide"] = "fast",
	["lent"] = "slow",
	["degats"] = "damage",
	["dps"] = "damage",
	["sante"] = "health",
	["vie"] = "health",
	["defense"] = "defense",
	["bouclier"] = "shield",
	["serveur"] = "server",
	["rejoindre"] = "join",
	["connexion"] = "join",
}

-- ======================================================================
-- NOVA CORE — Universal Hub + Offline AI (single-file, zero network AI)
-- Detection: embedded games registry matched against the current place.
-- The AI brain below is 100% local (no provider/API calls): intent
-- matching, memory, a safe calculator, game sensors and task planning.
-- ======================================================================

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local SCRIPT_ID = "nova_core"
local genv = (type(getgenv) == "function" and getgenv()) or _G

-- Runtime ---------------------------------------------------------------------
genv.NovaCoreUnload = genv.NovaCoreUnload or {}
if genv.NovaCoreUnload[SCRIPT_ID] then
	pcall(genv.NovaCoreUnload[SCRIPT_ID])
end

local running = true
local cleanup = {}
local state = { antiAfk = true, startedAt = os.time() }

local function track(item)
	table.insert(cleanup, item)
	return item
end

local function unload()
	if not running then return end
	running = false
	genv.NovaCoreUnload[SCRIPT_ID] = nil
	for index = #cleanup, 1, -1 do
		local item = cleanup[index]
		pcall(function()
			if typeof(item) == "RBXScriptConnection" then
				item:Disconnect()
			elseif typeof(item) == "Instance" then
				item:Destroy()
			elseif type(item) == "thread" then
				task.cancel(item)
			elseif type(item) == "function" then
				item()
			end
		end)
	end
end
genv.NovaCoreUnload[SCRIPT_ID] = unload

-- Small helpers -----------------------------------------------------------------
local function copyToClipboard(text)
	local apis = {}
	if type(setclipboard) == "function" then table.insert(apis, setclipboard) end
	if type(toclipboard) == "function" then table.insert(apis, toclipboard) end
	if syn and type(syn.write_clipboard) == "function" then table.insert(apis, syn.write_clipboard) end
	for _, fn in ipairs(apis) do
		local ok = pcall(fn, tostring(text))
		if ok then return true end
	end
	return false
end

local function ensureFolder(folder)
	pcall(function()
		if makefolder and not (isfolder and isfolder(folder)) then
			makefolder(folder)
		end
	end)
end

local function readJSON(path)
	if not (isfile and readfile and isfile(path)) then return nil end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if ok and type(data) == "table" then return data end
	return nil
end

local function writeJSON(path, value)
	if not (writefile and type(value) == "table") then return false end
	local ok = pcall(function()
		ensureFolder(path:match("^(.*)/[^/]+$") or ".")
		writefile(path, HttpService:JSONEncode(value))
	end)
	return ok
end

local FOLDER = "NovaCore"
local MEMORY_PATH = FOLDER .. "/brain_memory.json"
local SETTINGS_PATH = FOLDER .. "/settings.json"

local memory = readJSON(MEMORY_PATH) or { facts = {}, learned = {}, chats = 0 }
if type(memory.facts) ~= "table" then memory.facts = {} end
if type(memory.learned) ~= "table" then memory.learned = {} end
if type(memory.chats) ~= "number" then memory.chats = 0 end

local settings = readJSON(SETTINGS_PATH) or {
	personality = "Friendly",
	typewriter = true,
	typingSpeed = 60,
}

local function saveMemory()
	if settings.memory == false then return end
	writeJSON(MEMORY_PATH, memory)
end

local function saveSettings()
	writeJSON(SETTINGS_PATH, settings)
end

-- Window ------------------------------------------------------------------------
local LOADER_LINK = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/perfectusmim1/PerfectusHubR/main/loader.lua"))()'
local WEBSITE_LINK = "https://perfectushub.vercel.app/"
local DISCORD_LINK = "https://discord.gg/nqVTXUeDHk"

local zec = ZecLib.create()
local window = zec:CreateWindow({
	Title = "Nova Core",
	Subtitle = "Universal Hub + Offline AI",
	Footer = "v1.0",
	Initial = "N",
	GuiName = "NovaCore",
	Size = Vector2.new(900, 640),
	UserPanel = true,
})

local function notify(title, text, kind)
	window:Notify({ Title = title, Text = tostring(text), Kind = kind or "info", Duration = 4 })
end

local function copyWithNotify(text, label)
	if copyToClipboard(text) then
		notify("Nova Core", (label or "Copied") .. " to clipboard.", "success")
	else
		notify("Nova Core", tostring(text), "info")
	end
end

-- Game detection ------------------------------------------------------------------
local function findGame(placeId, universeId)
	if type(REGISTRY) ~= "table" or type(REGISTRY.games) ~= "table" then return nil end
	for _, entry in ipairs(REGISTRY.games) do
		if type(entry.placeIds) == "table" then
			for _, pid in ipairs(entry.placeIds) do
				if tonumber(pid) == placeId then return entry end
			end
		end
		if entry.universeId and tonumber(entry.universeId) == universeId and tonumber(entry.universeId) > 0 then
			return entry
		end
	end
	return nil
end

local CURRENT = findGame(game.PlaceId, game.GameId)

local function totalFeatures()
	local n = 0
	if type(REGISTRY) == "table" and type(REGISTRY.games) == "table" then
		for _, entry in ipairs(REGISTRY.games) do
			if type(entry.features) == "table" then n += #entry.features end
		end
	end
	return n
end

local function registryStats()
	local games = (type(REGISTRY) == "table" and type(REGISTRY.games) == "table") and REGISTRY.games or {}
	return #games, totalFeatures()
end

-- Sensors (read-only, local) -------------------------------------------------------
local fpsFrames, fpsValue = 0, 60
track(RunService.RenderStepped:Connect(function()
	fpsFrames += 1
end))

local function getSensors()
	local ping = -1
	pcall(function()
		ping = math.floor(LocalPlayer:GetNetworkPing() * 1000 + 0.5)
	end)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return {
		fps = fpsValue,
		ping = ping,
		player = LocalPlayer.Name,
		displayName = LocalPlayer.DisplayName,
		userId = LocalPlayer.UserId,
		placeId = game.PlaceId,
		universeId = game.GameId,
		jobId = game.JobId,
		uptime = math.max(0, os.time() - state.startedAt),
		inGame = CURRENT and CURRENT.name or nil,
		character = character and character.Name or "-",
		rootPos = root and tostring(root.Position) or "-",
	}
end

-- Dashboard tab ---------------------------------------------------------------------
local dashboardTab = window:Tab({ Name = "Dashboard", Title = "Dashboard", Icon = "house" })
local sessionSection = dashboardTab:Section({ Title = "Session" })

local detectedPara = sessionSection:Paragraph({
	Title = "Detected game",
	Text = "Detecting...",
})
local statsPara = sessionSection:Paragraph({
	Title = "Live stats",
	Text = "Starting sensors...",
})

local function refreshDashboard()
	if CURRENT then
		detectedPara:SetText(string.format(
			"%s  •  %s  •  Place ID %s\nVersion %s  •  Key required: %s",
			CURRENT.name or "Unknown",
			CURRENT.status or "?",
			tostring((CURRENT.placeIds and CURRENT.placeIds[1]) or game.PlaceId),
			tostring(CURRENT.version or "-"),
			CURRENT.keyRequired == false and "no" or "yes"))
	else
		detectedPara:SetText(string.format(
			"No supported game detected here.\nPlace ID %s  •  Universe ID %s\nThe AI Core and Games tabs still work everywhere.",
			tostring(game.PlaceId), tostring(game.GameId)))
	end
end

sessionSection:Button({
	Text = "Copy universal script link",
	Callback = function()
		copyWithNotify(LOADER_LINK, "Universal script link copied")
	end,
})
sessionSection:Button({
	Text = "Copy detected game link",
	Callback = function()
		if CURRENT and CURRENT.link then
			copyWithNotify(CURRENT.link, "Game link copied")
		else
			notify("Nova Core", "No game detected on this place.", "info")
		end
	end,
})
sessionSection:Button({
	Text = "Rejoin this server",
	Callback = function()
		pcall(function()
			if #Players:GetPlayers() <= 1 then
				TeleportService:Teleport(game.PlaceId, LocalPlayer)
			else
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
			end
		end)
	end,
})
sessionSection:Button({
	Text = "Teleport to detected game",
	Callback = function()
		if CURRENT and CURRENT.placeIds and CURRENT.placeIds[1] and CURRENT.placeIds[1] ~= game.PlaceId then
			pcall(function()
				TeleportService:Teleport(CURRENT.placeIds[1], LocalPlayer)
			end)
		else
			notify("Nova Core", "No other place to teleport to from here.", "info")
		end
	end,
})

local aboutSection = dashboardTab:Section({ Title = "About Nova Core" })
local gameCount, featureCount = registryStats()
aboutSection:Paragraph({
	Title = "100% offline brain",
	Text = string.format(
		"Single-file hub: embedded library + embedded registry (%d games, %d features listed) and a local AI brain. No provider API, no PLua, no key server calls from Nova Core itself.\nWebsite: %s\nDiscord: %s",
		gameCount, featureCount, WEBSITE_LINK, DISCORD_LINK),
})
aboutSection:Button({
	Text = "Copy Discord invite",
	Callback = function()
		copyWithNotify(DISCORD_LINK, "Discord invite copied")
	end,
})

refreshDashboard()

-- <<BRAIN-START>>
-- Nova Brain: 100% local reasoning core (pure Lua, no service, no network).
-- Input: raw user text + ctx {games, knowledge, current, sensors, memory, settings, constants}
-- Output: { text=string, code=string?, action={type=...}?, trace={strings} }
local Brain = {}

local ACCENTS = {
	["à"] = "a", ["â"] = "a", ["ä"] = "a", ["À"] = "a", ["Â"] = "a", ["Ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["î"] = "i", ["ï"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ô"] = "o", ["ö"] = "o", ["Ô"] = "o", ["Ö"] = "o",
	["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c", ["ÿ"] = "y", ["Ÿ"] = "y",
	["œ"] = "oe", ["Œ"] = "oe", ["æ"] = "ae", ["Æ"] = "ae",
}

local STOP = {}
for _, w in ipairs({
	"le", "la", "les", "des", "de", "du", "un", "une", "et", "est", "en", "au", "aux", "que", "qui", "quoi",
	"comment", "pourquoi", "quand", "ou", "je", "tu", "il", "elle", "on", "nous", "vous", "mon", "ma", "mes",
	"ton", "ta", "tes", "son", "sa", "ses", "the", "a", "an", "is", "are", "what", "who", "how", "why",
	"when", "where", "do", "you", "i", "me", "my", "your", "please", "stp", "quel", "quelle", "quels",
	"quelles", "quelque", "quelques", "ce", "cet", "cette", "ces", "se", "si", "ne", "pas", "plus", "sur",
	"dans", "avec", "pour", "par", "chez", "moi", "toi", "lui", "leur", "d", "l", "s", "n", "y", "il", "y",
}) do STOP[w] = true end

local FR_WORDS = {
	je = 1, tu = 1, il = 1, elle = 1, nous = 1, vous = 1, mon = 1, ma = 1, mes = 1, ton = 1, ta = 1,
	quel = 1, quelle = 1, quels = 1, quelles = 1, combien = 1, comment = 1, pourquoi = 1, quand = 1,
	est = 1, sont = 1, peux = 1, veux = 1, faire = 1, avec = 1, dans = 1, sur = 1, chez = 1, moi = 1,
	des = 1, les = 1, une = 1, aux = 1, suis = 1, sais = 1, sait = 1, connais = 1, appelle = 1,
	merci = 1, bonjour = 1, salut = 1, jeu = 1, jeux = 1, lien = 1, teleport = 1, teleporte = 1,
	souviens = 1, apprends = 1, genere = 1, code = 1, planifie = 1, etapes = 1,
}
local EN_WORDS = {
	the = 1, what = 1, who = 1, how = 1, why = 1, when = 1, where = 1, is = 1, are = 1, ["do"] = 1,
	you = 1, my = 1, your = 1, please = 1, can = 1, want = 1, know = 1, me = 1, i = 1, am = 1,
	hello = 1, thanks = 1, game = 1, games = 1, script = 1, link = 1, teleport = 1, remember = 1,
	learn = 1, generate = 1, plan = 1, steps = 1, feature = 1, features = 1, current = 1,
}

local function normalize(s)
	s = string.lower(tostring(s or ""))
	for k, v in pairs(ACCENTS) do
		s = string.gsub(s, k, v)
	end
	s = string.gsub(s, "[^%w%s]", " ")
	s = string.gsub(s, "%s+", " ")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

local function tokensOf(norm)
	local out = {}
	for tok in string.gmatch(norm, "%S+") do
		table.insert(out, tok)
	end
	return out
end

local function tokenSet(tokens)
	local set = {}
	for _, tok in ipairs(tokens) do set[tok] = true end
	return set
end

local function capitalize(s)
	s = tostring(s or "")
	if s == "" then return s end
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

local function formatNumber(n)
	if type(n) ~= "number" then return tostring(n) end
	if n == math.floor(n) and math.abs(n) < 1e15 then
		return tostring(math.floor(n))
	end
	local s = string.format("%.4f", n)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function levenshtein(a, b)
	local la, lb = #a, #b
	if la == 0 then return lb end
	if lb == 0 then return la end
	local prev, cur = {}, {}
	for j = 0, lb do prev[j] = j end
	for i = 1, la do
		cur[0] = i
		for j = 1, lb do
			local cost = (string.sub(a, i, i) == string.sub(b, j, j)) and 0 or 1
			local m = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
			cur[j] = m
		end
		prev, cur = cur, prev
	end
	return prev[lb]
end

-- Safe calculator (recursive descent, no load() on user text) -------------------
local function evalCalc(expr)
	local toks = {}
	-- Manual scanner (Lua patterns have no alternation): numbers, identifiers, operators.
	local cursor, exprLen = 1, #expr
	while cursor <= exprLen do
		local ch = string.sub(expr, cursor, cursor)
		if ch == " " or ch == "\t" then
			cursor += 1
		elseif string.find("0123456789.", ch, 1, true) then
			local j = cursor
			while j <= exprLen and string.find("0123456789.", string.sub(expr, j, j), 1, true) do
				j += 1
			end
			table.insert(toks, string.sub(expr, cursor, j - 1))
			cursor = j
		elseif string.find(ch, "[%a_]") then
			local j = cursor
			while j <= exprLen and string.find(string.sub(expr, j, j), "[%w_]") do
				j += 1
			end
			table.insert(toks, string.sub(expr, cursor, j - 1))
			cursor = j
		elseif string.find("+-*/%^(),", ch, 1, true) then
			table.insert(toks, ch)
			cursor += 1
		else
			cursor += 1
		end
	end
	if #toks == 0 then return nil, "empty expression" end
	local pos = 0
	local function peek() return toks[pos + 1] end
	local function nextTok() pos += 1; return toks[pos] end
	local parseExpr
	local function parseAtom()
		local tok = nextTok()
		if tok == nil then error("unexpected end") end
		if tok == "(" then
			local v = parseExpr()
			if nextTok() ~= ")" then error("missing )") end
			return v
		end
		local num = tonumber(tok)
		if num ~= nil then return num end
		if tok == "pi" then return math.pi end
		if tok == "e" then return math.exp(1) end
		if type(tok) == "string" and peek() == "(" then
			nextTok()
			local args = {}
			if peek() ~= ")" then
				table.insert(args, parseExpr())
				while peek() == "," do
					nextTok()
					table.insert(args, parseExpr())
				end
			end
			if nextTok() ~= ")" then error("missing )") end
			if tok == "sqrt" then return math.sqrt(args[1]) end
			if tok == "abs" then return math.abs(args[1]) end
			if tok == "floor" then return math.floor(args[1]) end
			if tok == "ceil" then return math.ceil(args[1]) end
			if tok == "min" then return math.min(args[1], args[2]) end
			if tok == "max" then return math.max(args[1], args[2]) end
			error("unknown function " .. tok)
		end
		error("unexpected token " .. tostring(tok))
	end
	local function parseUnary()
		local tok = peek()
		if tok == "-" then nextTok(); return -parseUnary() end
		if tok == "+" then nextTok(); return parseUnary() end
		return parseAtom()
	end
	local function parseFactor()
		local v = parseUnary()
		if peek() == "^" then
			nextTok()
			return v ^ parseFactor()
		end
		return v
	end
	local function parseTerm()
		local v = parseFactor()
		while true do
			local tok = peek()
			if tok == "*" then nextTok(); v = v * parseFactor()
			elseif tok == "/" then
				nextTok()
				local d = parseFactor()
				if d == 0 then error("division by zero") end
				v = v / d
			elseif tok == "%" then
				nextTok()
				local d = parseFactor()
				if d == 0 then error("division by zero") end
				v = v % d
			else break end
		end
		return v
	end
	parseExpr = function()
		local v = parseTerm()
		while true do
			local tok = peek()
			if tok == "+" then nextTok(); v = v + parseTerm()
			elseif tok == "-" then nextTok(); v = v - parseTerm()
			else break end
		end
		return v
	end
	local ok, result = pcall(function()
		local v = parseExpr()
		if pos < #toks then error("trailing tokens") end
		return v
	end)
	if not ok then return nil, tostring(result) end
	if type(result) ~= "number" or result ~= result then return nil, "invalid result" end
	return result
end

local function extractCalcExpr(raw)
	local s = string.lower(raw):gsub(",", ".")
	s = string.gsub(s, "(sqrt|abs|floor|ceil|min|max)", " %1 ")
	s = string.gsub(s, "[^%w%.%+%-%*/%%^%(%) ]", " ")
	local keep, known = {}, { sqrt = 1, abs = 1, floor = 1, ceil = 1, min = 1, max = 1, pi = 1, e = 1 }
	for tok in string.gmatch(s, "%S+") do
		if tonumber(tok) ~= nil or known[tok] or tok == "(" or tok == ")" or tok == "+" or tok == "-" or tok == "*" or tok == "/" or tok == "%" or tok == "^" or tok == "," then
			table.insert(keep, tok)
		end
	end
	return table.concat(keep, " ")
end

-- Game entity finder -------------------------------------------------------------
local function gameTokens(g)
	local parts = {}
	local function add(str)
		for tok in string.gmatch(normalize(str or ""), "%S+") do
			if not parts[tok] then parts[tok] = true end
		end
	end
	add(g.name)
	add(g.slug)
	return parts
end

local function findGame(norm, tokensSet, games)
	local best, bestScore = nil, 0
	for _, g in ipairs(games or {}) do
		local toks = gameTokens(g)
		local score = 0
		for tok in pairs(toks) do
			if tokensSet[tok] then
				score += 2
				if #tok >= 5 then score += 1 end
			end
		end
		if string.find(norm, normalize(g.name), 1, true) then score += 12 end
		if score > bestScore then best, bestScore = g, score end
	end
	if bestScore >= 3 then return best, bestScore end
	return nil, bestScore
end

-- Knowledge search (embedded KB entries: {g,c,n,d,k}) -----------------------------
local function searchKnowledge(ctx, tokensSet, limit)
	local out = {}
	for _, e in ipairs(ctx.knowledge or {}) do
		local score = 0
		for tok in pairs(tokensSet) do
			if not STOP[tok] and #tok >= 3 then
				if string.find(" " .. (e.k or "") .. " ", " " .. tok .. " ", 1, true) then
					score += 2
				end
				if string.find(normalize(e.n), tok, 1, true) then score += 2 end
			end
		end
		if score >= 4 then
			table.insert(out, { entry = e, score = score })
		end
	end
	table.sort(out, function(a, b) return a.score > b.score end)
	local res = {}
	for i = 1, math.min(limit or 3, #out) do res[i] = out[i] end
	return res, #out
end

local function gameBySlug(ctx, slug)
	for _, g in ipairs(ctx.games or {}) do
		if g.slug == slug then return g end
	end
	return nil
end

-- Language + personality helpers ----------------------------------------------------
local function detectLang(tokens)
	local fr, en = 0, 0
	for _, tok in ipairs(tokens) do
		if FR_WORDS[tok] then fr += 1 end
		if EN_WORDS[tok] then en += 1 end
	end
	return (fr > en) and "fr" or "en"
end

function Brain.greeting(ctx)
	local lang = ctx.lang or "en"
	local name = (ctx.memory and ctx.memory.facts and ctx.memory.facts.name) or (ctx.sensors and ctx.sensors.displayName) or ""
	local hour = tonumber(os.date("%H")) or 12
	local pers = (ctx.settings and ctx.settings.personality) or "Friendly"
	local base
	if lang == "fr" then
		local day = hour < 12 and "Bonjour" or (hour < 18 and "Bonjour" or "Bonsoir")
		base = day .. (name ~= "" and (" " .. name) or "") .. " !"
		if ctx.memory and (ctx.memory.chats or 0) > 5 then
			base = base .. " Content de te revoir."
		end
	else
		local day = hour < 12 and "Good morning" or (hour < 18 and "Good afternoon" or "Good evening")
		base = day .. (name ~= "" and (", " .. name) or "") .. "!"
		if ctx.memory and (ctx.memory.chats or 0) > 5 then
			base = base .. " Nice to see you again."
		end
	end
	if pers == "Concise" then
		return base
	elseif pers == "Professional" then
		return string.gsub(base, "!", ".") .. (lang == "fr" and " Comment puis-je vous aider ?" or " How may I assist you today?")
	else
		return base .. (lang == "fr" and " Comment je peux t'aider ?" or " How can I help you today?")
	end
end

local JOKES_EN = {
	"Why do programmers prefer dark mode? Because light attracts bugs.",
	"I told my computer I needed a break, and now it won't stop sending me KitKat ads.",
	"There are only 10 types of people: those who understand binary and those who don't.",
	"A SQL query walks into a bar, sees two tables and asks... 'Mind if I join you?'",
	"Why did the developer go broke? He used up all his cache.",
}
local JOKES_FR = {
	"Pourquoi les plongeurs plongent-ils toujours en arrière ? Parce que sinon, ils tombent dans le bateau.",
	"Que dit un bit à l'autre ? On se retrouve dans le bus.",
	"Combien faut-il de développeurs pour changer une ampoule ? Aucun : c'est un problème de hardware.",
	"Pourquoi les libraires ne jouent pas au foot ? Parce qu'ils ont trop d'histoires.",
	"Qu'est-ce qu'un navigateur dit à un cookie ? Tu es trop mémorable.",
}

local function gameInfoText(g, lang)
	local feats = type(g.features) == "table" and #g.features or 0
	local lines = {}
	table.insert(lines, (g.name or g.slug or "?") .. "  •  " .. (g.status or "?") .. "  •  v" .. tostring(g.version or "?"))
	table.insert(lines, (lang == "fr" and "Place ID" or "Place ID") .. ": " .. table.concat(g.placeIds or {}, ", "))
	if g.link then table.insert(lines, (lang == "fr" and "Lien" or "Link") .. ": " .. g.link) end
	table.insert(lines, string.format(lang == "fr" and "%d fonctionnalités référencées." or "%d features in the registry.", feats))
	if type(g.features) == "table" then
		local top = {}
		for i = 1, math.min(5, #g.features) do table.insert(top, g.features[i].name) end
		if #top > 0 then
			table.insert(lines, (lang == "fr" and "Exemples : " or "Examples: ") .. table.concat(top, ", "))
		end
	end
	return table.concat(lines, "\n")
end

function Brain.reply(raw, ctx)
	ctx = ctx or {}
	ctx.memory = ctx.memory or { facts = {}, learned = {} }
	ctx.settings = ctx.settings or {}
	ctx.games = ctx.games or {}
	local trace = {}
	local function say(text, extra)
		extra = extra or {}
		extra.text = text
		extra.trace = trace
		return extra
	end
	local rawText = tostring(raw or "")
	local norm = normalize(rawText)
	local tokens = tokensOf(norm)
	local set = tokenSet(tokens)
	local lang = detectLang(tokens)
	ctx.lang = lang
	table.insert(trace, "lang=" .. lang)
	local function L(en, fr) return lang == "fr" and fr or en end
	local function hasWord(...)
		for _, w in ipairs({ ... }) do if set[w] then return true end end
		return false
	end
	local function hasPhrase(...)
		for _, p in ipairs({ ... }) do
			if string.find(norm, p, 1, true) then return true end
		end
		return false
	end
	local function captureAfter(phrase)
		local idx = string.find(norm, phrase, 1, true)
		if not idx then return nil end
		return string.match(string.sub(norm, idx + #phrase), "^%s*(.-)%s*$")
	end
	local sensors = ctx.sensors or {}
	local memory = ctx.memory
	memory.facts = memory.facts or {}
	memory.learned = memory.learned or {}

	-- teach / remember -------------------------------------------------------
	do
		local fact = captureAfter("souviens toi que ") or captureAfter("remember that ")
			or captureAfter("learn that ") or captureAfter("apprends que ")
		if fact and fact ~= "" then
			local exists = false
			for _, v in ipairs(memory.learned) do if v == fact then exists = true end end
			if not exists then table.insert(memory.learned, fact) end
			table.insert(trace, "intent=teach")
			return say(L("Noted. I will remember: " .. fact, "C'est noté, je retiens : " .. fact))
		end
	end

	-- learn name ---------------------------------------------------------------
	do
		local nameTok = nil
		local rest = captureAfter("je m appelle ") or captureAfter("my name is ")
			or captureAfter("appelle moi ") or captureAfter("call me ")
		if rest and rest ~= "" then
			nameTok = string.match(rest, "^%S+")
		end
		if nameTok and not STOP[nameTok] and #nameTok >= 2 then
			memory.facts.name = capitalize(nameTok)
			table.insert(trace, "intent=learn_name name=" .. memory.facts.name)
			return say(L("Nice to meet you, " .. memory.facts.name .. ". I will remember that.",
				"Enchanté, " .. memory.facts.name .. ". Je retiens."))
		end
	end

	-- learn favorite game --------------------------------------------------------
	do
		if hasPhrase("mon jeu prefere", "my favorite game", "my favourite game") then
			local g = findGame(norm, set, ctx.games)
			if g then
				memory.facts.favoriteGame = g.slug
				table.insert(trace, "intent=learn_favorite slug=" .. g.slug)
				return say(L("Favorite game saved: " .. (g.name or g.slug) .. ".",
					"Jeu préféré enregistré : " .. (g.name or g.slug) .. "."))
			end
		end
	end

	-- recall memory ----------------------------------------------------------------
	if hasPhrase("que sais tu de moi", "que sais tu sur moi", "what do you know about me", "souviens toi de moi", "remember me", "tes souvenirs") then
		table.insert(trace, "intent=recall")
		local lines = {}
		if memory.facts.name then table.insert(lines, "- " .. L("Name", "Nom") .. ": " .. memory.facts.name) end
		if memory.facts.favoriteGame then
			local g = gameBySlug(ctx, memory.facts.favoriteGame)
			table.insert(lines, "- " .. L("Favorite game", "Jeu préféré") .. ": " .. (g and (g.name or g.slug) or memory.facts.favoriteGame))
		end
		for _, fact in ipairs(memory.learned) do table.insert(lines, "- " .. fact) end
		if #lines == 0 then
			return say(L("I do not know anything about you yet. Teach me: 'remember that ...' or 'my name is ...'.",
				"Je ne sais encore rien de toi. Apprends-moi : « souviens-toi que ... » ou « je m'appelle ... »."))
		end
		return say((lang == "fr" and "Voici ce que je sais de toi :" or "Here is what I know about you:") .. "\n" .. table.concat(lines, "\n"))
	end

	-- forget ------------------------------------------------------------------------
	if hasWord("oublie", "forget") and hasWord("tout", "everything", "moi", "me", "cela", "that") then
		memory.facts = {}
		memory.learned = {}
		table.insert(trace, "intent=forget")
		return say(L("Done. I forgot everything I knew about you.", "C'est fait. J'ai tout oublié."))
	end

	-- greeting / smalltalk ------------------------------------------------------------
	if hasWord("bonjour", "salut", "hello", "hi", "hey", "bonsoir", "coucou") then
		table.insert(trace, "intent=greeting")
		return say(Brain.greeting(ctx))
	end
	if hasPhrase("ca va", "how are you", "la forme", "comment vas tu", "comment allez vous") then
		table.insert(trace, "intent=smalltalk")
		return say(L("I am doing great, all my data is local and fast. How can I help?",
			"Je vais très bien, tout est local et rapide. Comment je peux t'aider ?"))
	end

	-- identity ----------------------------------------------------------------------------
	if hasPhrase("qui es tu", "who are you", "ton nom", "your name", "t es qui", "presente toi", "introduce yourself") then
		table.insert(trace, "intent=identity")
		return say(L(
			"I am Nova, the offline brain built into this hub. I run 100% inside the script: no API, no key, no network calls for my answers. I scan the embedded registry (111 features), my memory and your session sensors to reason about your questions.",
			"Je suis Nova, le cerveau offline intégré à ce hub. Je tourne 100% dans le script : aucun API, aucune clé, aucun appel réseau pour mes réponses. Je scanne le registry embarqué (111 fonctionnalités), ma mémoire et les capteurs de ta session pour réfléchir à tes questions."))
	end

	-- help -----------------------------------------------------------------------------------
	if hasWord("aide", "help") or hasPhrase("que peux tu faire", "what can you do", "tes capacites", "your capabilities", "comment m aider") then
		table.insert(trace, "intent=help")
		return say(L([[
Things I can do, offline:
- Tell you about any supported game: version, status, Place ID, link, feature count ("info about Anime Power 2")
- Search all 111 features: "which feature handles remote alerts?"
- Scan the knowledge base: "scan remote features"
- Session sensors: "my fps", "my ping", "my username", "current time"
- Math: "calculate (15% of 240)", "sqrt(144) + 7^2"
- Dice and random numbers: "roll a d20"
- Memory: "remember that I main support", "what do you know about me?"
- Plans: "make a plan to learn this hub"
- Code snippets (Code Lab): "generate a code to show my fps"
- Teleport: "teleport me to Heaven Incremental"
- Copy links: "copy the script link", "copy the link of Steal an Anime Pack"]],
		[[
Ce que je sais faire, hors-ligne :
- Infos sur n'importe quel jeu supporté : version, statut, Place ID, lien, nombre de fonctionnalités (« infos sur Anime Power 2 »)
- Chercher parmi les 111 fonctionnalités : « quelle fonctionnalité gère les alertes remote ? »
- Scanner la base de connaissances : « scan des fonctionnalités remote »
- Capteurs de session : « mon fps », « mon ping », « mon pseudo », « l'heure »
- Calculs : « calculer (15% de 240) », « sqrt(144) + 7^2 »
- Dés et nombres aléatoires : « lance un dé à 20 »
- Mémoire : « souviens-toi que je joue en support », « que sais-tu de moi ? »
- Plans : « fais un plan pour apprendre ce hub »
- Snippets de code (Code Lab) : « génère un code pour afficher mes fps »
- Téléportation : « téléporte-moi vers Heaven Incremental »
- Copier les liens : « copie le lien du script », « copie le lien de Steal an Anime Pack »]]))
	end

	-- thanks / bye -----------------------------------------------------------------------------
	if hasWord("merci", "thanks", "thank") then
		table.insert(trace, "intent=thanks")
		local pers = ctx.settings.personality or "Friendly"
		if pers == "Professional" then
			return say(L("You are welcome.", "Je vous en prie."))
		elseif pers == "Concise" then
			return say(L("Anytime.", "De rien."))
		end
		return say(L("Anytime! Glad to help.", "Avec plaisir !"))
	end
	if hasWord("bye", "goodbye") or hasPhrase("au revoir", "a plus", "a toute") then
		table.insert(trace, "intent=bye")
		return say(L("See you soon. Nova stays here, offline and ready.", "À bientôt. Nova reste ici, hors-ligne et prêt."))
	end

	-- percentage shortcut ----------------------------------------------------------------------
	do
		local pct, base = string.match(norm, "(%d+%.?%d*)%s*%s*de%s+(%d+%.?%d*)")
		if pct and (hasWord("calculer", "calculate", "compute") or hasPhrase("% de", "% de")) then
			local v = (tonumber(pct) or 0) * (tonumber(base) or 0) / 100
			table.insert(trace, "intent=calc_percent")
			return say(string.format("%s%% %s %s = %s", pct, L("of", "de"), base, formatNumber(v)))
		end
		pct, base = string.match(rawText, "(%d+%.?%d*)%% of (%d+%.?%d*)")
		if pct then
			local v = (tonumber(pct) or 0) * (tonumber(base) or 0) / 100
			table.insert(trace, "intent=calc_percent")
			return say(string.format("%s%% of %s = %s", pct, base, formatNumber(v)))
		end
	end

	-- calculator --------------------------------------------------------------------------------
	do
		local wantCalc = hasWord("calculer", "calculate", "compute", "egal", "equals")
			or string.match(norm, "^[%d%(]")
			or string.find(norm, "[%+%-*/%^()]", 1, false)
		if wantCalc then
			local expr = extractCalcExpr(rawText)
			local hasOp = string.find(expr, "[%+%-*/%^]", 1, false) ~= nil
			if hasOp then
				local v, err = evalCalc(expr)
				table.insert(trace, "intent=calc expr=" .. expr)
				if v ~= nil then
					return say(expr .. " = " .. formatNumber(v))
				end
				table.insert(trace, "calc_error=" .. tostring(err))
			end
		end
	end

	-- dice / random --------------------------------------------------------------------------------
	do
		local sides, count = string.match(norm, "(%d+)d(%d+)")
		if (hasWord("random", "aleatoire", "dice", "de") and (hasPhrase("lance", "roll", "jette", "random"))) then
			count = tonumber(count) or 1
			sides = sides and tonumber(sides) or 6
			if sides == nil and hasWord("dice", "de") then sides = 6 end
			if sides then
				local rolls, total = {}, 0
				for _ = 1, math.min(count, 20) do
					local r = math.random(1, sides)
					table.insert(rolls, r)
					total += r
				end
				table.insert(trace, "intent=dice d" .. sides .. "x" .. count)
				return say(L("Rolls", "Jet") .. " (" .. count .. "d" .. sides .. "): " .. table.concat(rolls, ", ") .. "  =  " .. total)
			end
		end
		local lo, hi = string.match(norm, "entre (%d+) et (%d+)")
		if not lo then lo, hi = string.match(norm, "between (%d+) and (%d+)") end
		if lo and hi and hasWord("random", "aleatoire", "nombre", "number", "choisis", "pick") then
			table.insert(trace, "intent=random_range")
			return say(L("Random number", "Nombre aléatoire") .. ": " .. math.random(tonumber(lo), tonumber(hi)))
		end
	end

	-- current game -----------------------------------------------------------------------------------
	if hasPhrase("dans quel jeu", "quel jeu suis", "what game am i", "current game", "sur quel jeu", "quel jeu est")
		or (hasWord("jeu", "game") and hasWord("suis", "am", "ici", "here", "actuel", "current")) then
		table.insert(trace, "intent=current_game")
		if ctx.current then
			local extra = ""
			if memory.facts.favoriteGame == ctx.current.slug then
				extra = L("\n(Hey, this is your favorite game!)", "\n(Hé, c'est ton jeu préféré !)")
			end
			return say(L("You are in ", "Tu es sur ") .. (ctx.current.name or ctx.current.slug) .. ".\n" .. gameInfoText(ctx.current, lang) .. extra)
		end
		return say(L(
			string.format("This place is not in the supported registry.\nPlace ID: %s\nUniverse ID: %s\nMy offline brain still works here.", tostring(sensors.placeId or "-"), tostring(sensors.universeId or "-")),
			string.format("Cette place n'est pas dans le registry supporté.\nPlace ID : %s\nUniverse ID : %s\nMon cerveau offline fonctionne quand même ici.", tostring(sensors.placeId or "-"), tostring(sensors.universeId or "-"))))
	end

	-- sensors -------------------------------------------------------------------------------------------
	if hasWord("fps", "frame", "framerate") or hasPhrase("images par seconde", "frames per second") then
		table.insert(trace, "intent=sensor_fps")
		return say(L("Current FPS: " .. tostring(sensors.fps or "?"), "FPS actuel : " .. tostring(sensors.fps or "?")))
	end
	if hasWord("ping", "latence", "lag", "latency") then
		table.insert(trace, "intent=sensor_ping")
		local p = sensors.ping
		if type(p) == "number" and p >= 0 then
			return say(L("Current ping: " .. p .. " ms", "Ping actuel : " .. p .. " ms"))
		end
		return say(L("Ping sensor unavailable right now.", "Capteur ping indisponible pour le moment."))
	end
	if hasPhrase("mon pseudo", "my username", "my player name", "quel est mon nom", "what is my name") then
		table.insert(trace, "intent=sensor_identity")
		local known = memory.facts.name and (" (" .. L("you told me", "tu m'as dit") .. ": " .. memory.facts.name .. ")") or ""
		return say(L("Your Roblox username is " .. tostring(sensors.player or "?") .. known .. ".",
			"Ton pseudo Roblox est " .. tostring(sensors.player or "?") .. known .. "."))
	end
	if hasPhrase("mon uptime", "session uptime", "depuis quand", "how long have i") then
		table.insert(trace, "intent=sensor_uptime")
		local up = tonumber(sensors.uptime) or 0
		local h = math.floor(up / 3600)
		local m = math.floor((up % 3600) / 60)
		local s = up % 60
		return say(string.format(L("Nova Core session uptime: %dh %dm %ds", "Session Nova Core depuis : %dh %dm %ds"), h, m, s))
	end
	if hasWord("heure", "time") and not hasWord("temps", "long") then
		table.insert(trace, "intent=sensor_time")
		return say(L("Local time: ", "Heure locale : ") .. os.date("%H:%M:%S"))
	end
	if hasWord("date") then
		table.insert(trace, "intent=sensor_date")
		return say(L("Today: ", "Aujourd'hui : ") .. os.date("%A %d %B %Y"))
	end

	-- games list ------------------------------------------------------------------------------------------------
	if hasPhrase("liste les jeux", "list games", "supported games", "jeux supportes", "quels jeux", "les jeux supportes") then
		table.insert(trace, "intent=games_list")
		local lines = {}
		for i, g in ipairs(ctx.games) do
			table.insert(lines, string.format("%d. %s (%s) — v%s — %s", i, g.name or g.slug, g.status or "?", tostring(g.version or "?"), table.concat(g.placeIds or {}, ", ")))
		end
		return say((lang == "fr" and "Jeux supportés (registry embarqué) :" or "Supported games (embedded registry):") .. "\n" .. table.concat(lines, "\n"))
	end

	-- knowledge scan: remotes ----------------------------------------------------------------------------------
	if hasWord("remote", "remotes") and hasWord("scan", "scanne", "cherche", "search", "toutes", "all", "liste", "list") then
		local n, gamesSeen, examples = 0, {}, {}
		for _, e in ipairs(ctx.knowledge or {}) do
			if string.find(" " .. (e.k or "") .. " ", " remote ", 1, true) or string.find(normalize(e.d or ""), "remote", 1, true) then
				n += 1
				gamesSeen[e.g] = true
				if #examples < 5 then table.insert(examples, (e.g or "?") .. " — " .. e.n) end
			end
		end
		local gcount = 0
		for _ in pairs(gamesSeen) do gcount += 1 end
		table.insert(trace, "intent=scan_remotes hits=" .. n)
		return say(string.format(
			L("Knowledge scan complete: %d features mention remotes across %d game(s). Examples:\n%s",
				"Scan de la base terminé : %d fonctionnalités mentionnent les remotes sur %d jeu(x). Exemples :\n%s"),
			n, gcount, table.concat(examples, "\n")))
	end

	-- feature search ------------------------------------------------------------------------------------------------
	if hasPhrase("feature for", "fonction pour", "fonctionnalite pour", "which feature", "quelle fonctionnalite", "qui gere", "feature that") then
		local hits, total = searchKnowledge(ctx, set, 3)
		table.insert(trace, "intent=feature_search hits=" .. total)
		if #hits == 0 then
			return say(L("No feature matches that in the embedded knowledge base. Try other keywords (auto, sell, raid, webhook...).",
				"Aucune fonctionnalité ne correspond dans la base embarquée. Essaie d'autres mots-clés (auto, vente, raid, webhook...)."))
		end
		local lines = {}
		for _, h in ipairs(hits) do
			local e = h.entry
			local g = gameBySlug(ctx, e.g)
			table.insert(lines, string.format("- %s — %s (%s)\n  %s",
				g and (g.name or g.slug) or e.g, e.n, e.c, string.sub(e.d or "", 1, 160)))
		end
		return say(string.format(L("Top matches (%d total in base):", "Meilleurs résultats (%d au total) :"), total) .. "\n" .. table.concat(lines, "\n"))
	end

	-- teleport -----------------------------------------------------------------------------------------------------
	if hasWord("teleporte", "teleport", "teleportez", "emmene", "emmenemoi") or hasPhrase("go to", "va sur", "va a ") then
		local g = findGame(norm, set, ctx.games)
		table.insert(trace, "intent=teleport entity=" .. (g and (g.slug or "?") or "none"))
		if g and g.placeIds and g.placeIds[1] then
			local pid = g.placeIds[1]
			return say(L("Teleporting you to " .. (g.name or g.slug) .. "...", "Je te téléporte sur " .. (g.name or g.slug) .. "..."), {
				action = { type = "teleport", placeId = pid, name = g.name or g.slug },
				code = string.format("game:GetService(\"TeleportService\"):Teleport(%s)", tostring(pid)),
			})
		end
		local names = {}
		for _, gg in ipairs(ctx.games) do table.insert(names, gg.name or gg.slug) end
		return say(L("Which game? Say: 'teleport me to Anime Power 2'. Supported: " .. table.concat(names, ", "),
			"Quel jeu ? Dis : « téléporte-moi vers Anime Power 2 ». Supportés : " .. table.concat(names, ", ")))
	end

	-- copy script / game link -----------------------------------------------------------------------------------------
	if hasPhrase("lien du script", "script link", "copie le script", "copy the script", "copy script", "loadstring") then
		table.insert(trace, "intent=copy_script")
		return say(L("Here is the universal script link (same for every game; the loader detects the game by Place ID):",
			"Voici le lien du script universel (le même pour tous les jeux ; le loader détecte le jeu via le Place ID) :") .. "\n" .. (ctx.constants and ctx.constants.loaderLink or ""), {
			action = { type = "copy", text = ctx.constants and ctx.constants.loaderLink or "" },
		})
	end
	if hasWord("copie", "copy", "copier") and (hasWord("lien", "link") or hasWord("url")) then
		local g = findGame(norm, set, ctx.games)
		table.insert(trace, "intent=copy_link entity=" .. (g and (g.slug or "?") or "none"))
		if g and g.link then
			return say(L("Game link for " .. (g.name or g.slug) .. ":", "Lien du jeu " .. (g.name or g.slug) .. " :") .. "\n" .. g.link, {
				action = { type = "copy", text = g.link },
			})
		end
		if hasWord("discord") then
			return say(L("Discord invite:", "Invitation Discord :") .. "\n" .. (ctx.constants and ctx.constants.discord or ""), {
				action = { type = "copy", text = ctx.constants and ctx.constants.discord or "" },
			})
		end
		return say(L("Which link? Name a game, e.g. 'copy the link of Heaven Incremental'.",
			"Quel lien ? Nomme un jeu, par ex. « copie le lien de Heaven Incremental »."))
	end

	-- game info / entity ----------------------------------------------------------------------------------------------
	do
		local g, score = findGame(norm, set, ctx.games)
		if g then
			table.insert(trace, "intent=game_info entity=" .. (g.slug or "?") .. " score=" .. score)
			if hasWord("lien", "link", "url") and g.link then
				return say((lang == "fr" and "Lien de " or "Link for ") .. (g.name or g.slug) .. ":\n" .. g.link, {
					action = { type = "copy", text = g.link },
				})
			end
			if hasPhrase("place id", "combien de fonctionnalites", "how many features", "nombre de fonctionnalites") then
				local feats = type(g.features) == "table" and #g.features or 0
				return say(string.format("%s — %s: %s — %s: %d",
					g.name or g.slug, L("Place ID", "Place ID"), table.concat(g.placeIds or {}, ", "),
					L("features", "fonctionnalités"), feats))
			end
			return say(gameInfoText(g, lang))
		end
	end

	-- code generation -----------------------------------------------------------------------------------------------------
	if hasWord("genere", "generate", "ecris", "write") and hasWord("code", "script", "snippet") or hasPhrase("genere un code", "generate a code", "code pour", "code to") then
		table.insert(trace, "intent=codegen")
		local snippet, label
		if hasWord("rejoin") then
			label = L("rejoin snippet", "snippet rejoin")
			snippet = 'local Players = game:GetService("Players")\nlocal TeleportService = game:GetService("TeleportService")\nlocal LP = Players.LocalPlayer\nif #Players:GetPlayers() <= 1 then\n\tTeleportService:Teleport(game.PlaceId, LP)\nelse\n\tTeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)\nend'
		elseif hasWord("fps", "framerate") then
			label = L("FPS counter snippet", "snippet compteur FPS")
			snippet = 'local RunService = game:GetService("RunService")\nlocal frames, last = 0, os.clock()\nRunService.RenderStepped:Connect(function()\n\tframes += 1\n\tlocal now = os.clock()\n\tif now - last >= 1 then\n\t\tprint("FPS:", frames)\n\t\tframes, last = 0, now\n\tend\nend)'
		elseif hasWord("ping", "latency", "latence") then
			label = L("ping snippet", "snippet ping")
			snippet = 'local LP = game:GetService("Players").LocalPlayer\nwhile true do\n\tprint("Ping ms:", math.floor(LP:GetNetworkPing() * 1000))\n\ttask.wait(1)\nend'
		elseif hasWord("teleporte", "teleport") then
			local g = findGame(norm, set, ctx.games)
			local pid = (g and g.placeIds and g.placeIds[1]) or tonumber(string.match(rawText, "%d%d%d+")) or 0
			label = L("teleport snippet", "snippet téléport")
			snippet = string.format('game:GetService("TeleportService"):Teleport(%s)', tostring(pid))
		elseif hasWord("info", "place") then
			label = L("place info snippet", "snippet infos de la place")
			snippet = 'print("Place:", game.PlaceId, "Universe:", game.GameId, "Job:", game.JobId)'
		else
			label = L("starter snippet", "snippet de démarrage")
			snippet = '-- Nova Core snippet\nprint("Hello from Nova Core — Place:", game.PlaceId)'
		end
		return say(L("Here is a " .. label .. ". It is loaded into the Code Lab below — edit it, then press Run code.",
			"Voici un " .. label .. ". Il est chargé dans le Code Lab ci-dessous — modifie-le puis appuie sur Run code."), {
			code = snippet,
		})
	end

	-- plan ----------------------------------------------------------------------------------------------------------------
	if hasWord("planifie", "planifier", "plan", "steps", "etapes") or hasPhrase("comment faire", "how to", "comment je peux") then
		local topicTokens = {}
		for _, tok in ipairs(tokens) do
			if not STOP[tok] and tok ~= "planifie" and tok ~= "planifier" and tok ~= "plan" and tok ~= "steps" and tok ~= "etapes" and tok ~= "comment" and tok ~= "faire" and tok ~= "how" and tok ~= "to" then
				table.insert(topicTokens, tok)
			end
		end
		local topic = #topicTokens > 0 and table.concat(topicTokens, " ") or L("your goal", "ton objectif")
		table.insert(trace, "intent=plan topic=" .. topic)
		local steps = lang == "fr" and {
			"1. Définis le résultat final pour : " .. topic,
			"2. Vérifie les capteurs (quel jeu / place je suis, fps, ping) — demande-moi « dans quel jeu suis-je ? »",
			"3. Cherche les fonctionnalités liées dans la base (« quelle fonctionnalité pour ... ? »)",
			"4. Prépare le petit bout de code utile dans le Code Lab et teste-le par morceaux",
			"5. Note ce qui marche (« souviens-toi que ... ») et ajuste la méthode",
		} or {
			"1. Define the end result for: " .. topic,
			"2. Check the sensors (which game/place am I in, fps, ping) — ask me 'what game am I in?'",
			"3. Search related features in the embedded knowledge base ('which feature handles ...?')",
			"4. Prepare the small useful code piece in the Code Lab and test it step by step",
			"5. Note what works ('remember that ...') and refine the method",
		}
		return say((lang == "fr" and "Plan pour " or "Plan for ") .. topic .. " :\n" .. table.concat(steps, "\n"))
	end

	-- jokes / dice handled above; humor -------------------------------------------------------------------------------------
	if hasWord("blague", "joke", "drole", "funny") then
		table.insert(trace, "intent=joke")
		local list = lang == "fr" and JOKES_FR or JOKES_EN
		return say(list[math.random(#list)])
	end

	-- fallback with knowledge suggestion --------------------------------------------------------------------------------------
	do
		local hits, total = searchKnowledge(ctx, set, 1)
		table.insert(trace, "intent=fallback knowledge_hits=" .. total)
		if #hits > 0 and hits[1].score >= 6 then
			local e = hits[1].entry
			local g = gameBySlug(ctx, e.g)
			return say(string.format(
				L("I do not have an exact match, but this looks related: %s — %s (%s). %s",
					"Je n'ai pas de correspondance exacte, mais ceci semble lié : %s — %s (%s). %s"),
				g and (g.name or g.slug) or e.g, e.n, e.c, string.sub(e.d or "", 1, 140)))
		end
		-- did-you-mean on game names
		local joined = table.concat(tokens, " ")
		local bestName, bestDist = nil, 99
		for _, g in ipairs(ctx.games) do
			local d = levenshtein(joined, normalize(g.name or ""))
			if d < bestDist then bestDist, bestName = d, g end
			local d2 = levenshtein(joined, normalize(g.slug or ""))
			if d2 < bestDist then bestDist, bestName = d2, g end
		end
		if bestName and bestDist <= 3 then
			return say(L(
				"Did you mean " .. (bestName.name or bestName.slug) .. "? Here is its card:\n" .. gameInfoText(bestName, lang),
				"Tu voulais dire " .. (bestName.name or bestName.slug) .. " ? Voici sa fiche :\n" .. gameInfoText(bestName, lang)))
		end
		local pers = ctx.settings.personality or "Friendly"
		local head = pers == "Professional"
			and L("I could not match that request. Please rephrase, or ask for 'help'.",
				"Je n'ai pas pu traiter cette demande. Reformulez, ou demandez « aide ».")
			or L("Hmm, I did not get that one fully. Try: 'list the games', 'my fps', 'calculate 12*8', 'teleport me to Heaven Incremental', or type 'help'.",
				"Hmm, je n'ai pas bien saisi. Essaie : « liste les jeux », « mon fps », « calculer 12*8 », « téléporte-moi vers Heaven Incremental », ou tape « aide ».")
		if pers == "Concise" then
			head = L("Not understood. Type 'help'.", "Pas compris. Tape « aide ».")
		end
		return say(head)
	end
end

Brain.normalize = normalize
Brain.tokensOf = tokensOf
Brain.evalCalc = evalCalc
Brain.findGame = findGame
-- <<BRAIN-END>>

-- AI tab UI -----------------------------------------------------------------------------
local aiTab = window:Tab({ Name = "AICore", Title = "AI Core", Icon = "bot" })
local chatSection = aiTab:Section({ Title = "Nova AI — 100% offline" })

local chatLog = {}
local chatPara = chatSection:Paragraph({ Title = "Chat", Text = "Nova Core just booted. Everything below runs locally in this file — no AI provider, no API key." })

local function renderChat()
	local last = {}
	for i = math.max(1, #chatLog - 24), #chatLog do
		table.insert(last, chatLog[i])
	end
	chatPara:SetText(table.concat(last, "\n\n"))
end

table.insert(chatLog, "Nova: " .. Brain.greeting({
	lang = "en",
	memory = memory,
	settings = settings,
	sensors = getSensors(),
}))
renderChat()

local function brainCtx()
	return {
		games = (type(REGISTRY) == "table" and REGISTRY.games) or {},
		knowledge = KNOWLEDGE,
		current = CURRENT,
		sensors = getSensors(),
		memory = memory,
		settings = settings,
		constants = { loaderLink = LOADER_LINK, website = WEBSITE_LINK, discord = DISCORD_LINK },
	}
end

local codeSection = aiTab:Section({ Title = "Code Lab" })
local codeInput = codeSection:Input({
	Text = "Code",
	Placeholder = "Generated code lands here — edit, then Run",
	Width = 420,
})
codeSection:Button({
	Text = "Run code",
	Style = "Primary",
	Callback = function()
		local src = tostring(codeInput.Box.Text or "")
		if src == "" then
			notify("Nova Core", "Code Lab is empty.", "info")
			return
		end
		local fn, err = loadstring(src)
		if not fn then
			notify("Nova Core", "Compile error: " .. tostring(err), "bad")
			return
		end
		task.spawn(fn)
		notify("Nova Core", "Code executed.", "success")
	end,
})
codeSection:Button({
	Text = "Copy code",
	Callback = function()
		copyWithNotify(tostring(codeInput.Box.Text or ""), "Code copied")
	end,
})

local function appendBot(text)
	local idx = #chatLog + 1
	chatLog[idx] = "Nova: "
	if settings.typewriter == false then
		chatLog[idx] = "Nova: " .. tostring(text)
		renderChat()
		return
	end
	task.spawn(function()
		local speed = math.max(8, tonumber(settings.typingSpeed) or 60)
		local s = tostring(text)
		local i = 1
		while running and i <= #s do
			i = math.min(#s, i + 4)
			chatLog[idx] = "Nova: " .. string.sub(s, 1, i)
			renderChat()
			task.wait(4 / speed)
		end
		chatLog[idx] = "Nova: " .. s
		renderChat()
	end)
end

local function handleAction(action, replyText)
	if not action then return end
	if action.type == "copy" and action.text and action.text ~= "" then
		if copyToClipboard(action.text) then
			table.insert(chatLog, "Nova: (copied to clipboard)")
			renderChat()
		end
	elseif action.type == "teleport" and action.placeId then
		task.delay(0.9, function()
			if not running then return end
			local ok = pcall(function()
				TeleportService:Teleport(action.placeId, LocalPlayer)
			end)
			if not ok then
				notify("Nova Core", "Teleport failed.", "bad")
			end
		end)
	end
	if replyText and replyText.code then
		codeInput.Box.Text = replyText.code
	end
end

local lastAsked = ""
local function sendChat(text)
	text = string.gsub(tostring(text or ""), "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	if text == "" then return end
	if text == lastAsked then
		-- allow repeats, harmless
	end
	lastAsked = text
	table.insert(chatLog, "You: " .. text)
	renderChat()
	local ctx = brainCtx()
	local reply = Brain.reply(text, ctx)
	memory.chats = (memory.chats or 0) + 1
	saveMemory()
	if reply.trace and settings.showThinking ~= false and #reply.trace > 0 then
		table.insert(chatLog, "· thinking: " .. table.concat(reply.trace, " | "))
	end
	handleAction(reply.action, reply)
	appendBot(reply.text)
	renderChat()
end

local chatDraft = ""
local chatInput = chatSection:Input({
	Text = "Message",
	Placeholder = "Ask me anything... (FR/EN)",
	Width = 420,
	Callback = function(value)
		chatDraft = tostring(value or "")
	end,
	Finished = function(value, enter)
		chatDraft = tostring(value or "")
		if enter then
			chatInput.Box.Text = ""
			sendChat(chatDraft)
			chatDraft = ""
		end
	end,
})
chatSection:Button({
	Text = "Send",
	Style = "Primary",
	Callback = function()
		local text = chatDraft
		if text == "" then text = tostring(chatInput.Box.Text or "") end
		chatInput.Box.Text = ""
		chatDraft = ""
		sendChat(text)
	end,
})
chatSection:Button({
	Text = "Clear chat",
	Callback = function()
		chatLog = { "Nova: Chat cleared. Fresh start, same local brain." }
		renderChat()
	end,
})

chatSection:Divider("Quick prompts")
for _, prompt in ipairs({
	"What game am I in?",
	"List the supported games",
	"My FPS and ping",
	"Scan remote features",
	"Copy the script link",
	"Teleport me to Anime Power 2",
	"Help — what can you do?",
}) do
	local p = prompt
	chatSection:Button({
		Text = p,
		Callback = function()
			sendChat(p)
		end,
	})
end

-- Games tab ------------------------------------------------------------------------------------------------------------
local gamesTab = window:Tab({ Name = "Games", Title = "Games", Icon = "gamepad-2" })
local gamesSection = gamesTab:Section({ Title = "Supported games (embedded registry)" })

local function gameCardText(g)
	local lines = {}
	table.insert(lines, string.format("%s — v%s — %s", g.name or g.slug or "?", tostring(g.version or "?"), g.status or "?"))
	table.insert(lines, "Place ID: " .. table.concat(g.placeIds or {}, ", "))
	if g.link then table.insert(lines, "Game page: " .. g.link) end
	table.insert(lines, string.format("Features: %d", type(g.features) == "table" and #g.features or 0))
	if g.description then table.insert(lines, string.sub(g.description, 1, 220)) end
	return table.concat(lines, "\n")
end

local gamesPara = gamesSection:Paragraph({ Title = "All games", Text = "" })
local dynamicObjs = {}

local function hideDynamic()
	for _, obj in ipairs(dynamicObjs) do
		if obj and obj.SetVisible then
			pcall(obj.SetVisible, obj, false)
		end
	end
	dynamicObjs = {}
end

local function renderGames(query)
	hideDynamic()
	local q = Brain.normalize(query or "")
	local games = (type(REGISTRY) == "table" and REGISTRY.games) or {}
	if q == "" then
		gamesPara:SetVisible(true)
		gamesPara:SetTitle("All games (" .. #games .. ")")
		local lines = {}
		for _, g in ipairs(games) do
			table.insert(lines, string.format("%s — v%s — %s\n%s", g.name or g.slug, tostring(g.version or "?"), g.status or "?", table.concat(g.placeIds or {}, ", ")))
		end
		gamesPara:SetText(table.concat(lines, "\n\n"))
		return
	end
	gamesPara:SetVisible(false)
	local qTokens = Brain.tokensOf(q)
	local qSet = {}
	for _, t in ipairs(qTokens) do qSet[t] = true end
	local matched = 0
	for _, g in ipairs(games) do
		local hay = Brain.normalize((g.name or "") .. " " .. (g.slug or "") .. " " .. (g.category or "") .. " " .. (g.description or ""))
		local hit = string.find(hay, q, 1, true) ~= nil
		if not hit then
			for tok in pairs(qSet) do
				if #tok >= 3 and string.find(hay, tok, 1, true) then hit = true break end
			end
		end
		if hit then
			matched += 1
			local para = gamesSection:Paragraph({ Title = g.name or g.slug, Text = gameCardText(g) })
			table.insert(dynamicObjs, para)
			local link = g.link
			local btn = gamesSection:Button({
				Text = "Copy game link — " .. (g.name or g.slug),
				Callback = function()
					if link then copyWithNotify(link, "Game link copied") end
				end,
			})
			table.insert(dynamicObjs, btn)
		end
	end
	-- feature-level matches across the whole knowledge base
	local featHits = {}
	for _, e in ipairs(KNOWLEDGE or {}) do
		local hay = e.k or ""
		local score = 0
		for tok in pairs(qSet) do
			if #tok >= 3 and string.find(" " .. hay .. " ", " " .. tok .. " ", 1, true) then score += 1 end
		end
		if score >= 1 and string.find(hay, q, 1, true) then score += 2 end
		if score >= 2 then table.insert(featHits, { e = e, score = score }) end
	end
	table.sort(featHits, function(a, b) return a.score > b.score end)
	if #featHits > 0 then
		local lines = { string.format("%d feature(s) match. Top: ", #featHits) }
		for i = 1, math.min(10, #featHits) do
			local e = featHits[i].e
			table.insert(lines, string.format("- %s · %s (%s)", e.g, e.n, e.c))
		end
		local para = gamesSection:Paragraph({
			Title = "Matching features",
			Text = table.concat(lines, "\n"),
		})
		table.insert(dynamicObjs, para)
	end
	if matched == 0 and #featHits == 0 then
		local para = gamesSection:Paragraph({
			Title = "No match",
			Text = "Nothing in the embedded registry matches \"" .. tostring(query) .. "\". Try a game name or a feature keyword (auto, sell, raid, webhook...).",
		})
		table.insert(dynamicObjs, para)
	end
end

local searchDraft = ""
gamesSection:Input({
	Text = "Search",
	Placeholder = "Game name or feature keyword... (Enter to search)",
	Width = 420,
	Callback = function(value)
		searchDraft = tostring(value or "")
	end,
	Finished = function(value, enter)
		searchDraft = tostring(value or "")
		if enter then renderGames(searchDraft) end
	end,
})
gamesSection:Button({
	Text = "Search",
	Style = "Primary",
	Callback = function()
		renderGames(searchDraft)
	end,
})
gamesSection:Button({
	Text = "Show all games",
	Callback = function()
		renderGames("")
	end,
})
gamesSection:Button({
	Text = "Copy universal script link",
	Callback = function()
		copyWithNotify(LOADER_LINK, "Universal script link copied")
	end,
})
renderGames("")

-- Tools tab ------------------------------------------------------------------------------------------------------------
local toolsTab = window:Tab({ Name = "Tools", Title = "Tools", Icon = "wrench" })
local toolsSection = toolsTab:Section({ Title = "Session tools" })

toolsSection:Toggle({
	Text = "Anti-AFK",
	Desc = "Stops the 20 minute idle kick.",
	Default = state.antiAfk,
	Callback = function(value)
		state.antiAfk = value == true
	end,
})
toolsSection:Button({
	Text = "Copy place info",
	Callback = function()
		local s = getSensors()
		copyWithNotify(string.format("Place %s | Universe %s | Job %s | Player %s",
			tostring(s.placeId), tostring(s.universeId), tostring(s.jobId), tostring(s.player)), "Place info copied")
	end,
})
toolsSection:Button({
	Text = "Snapshot FPS / ping",
	Callback = function()
		local s = getSensors()
		notify("Nova Core", string.format("FPS %s — Ping %sms", tostring(s.fps), tostring(s.ping)), "info")
	end,
})
toolsSection:Button({
	Text = "Teleport to detected game",
	Callback = function()
		if CURRENT and CURRENT.placeIds and CURRENT.placeIds[1] and CURRENT.placeIds[1] ~= game.PlaceId then
			pcall(function()
				TeleportService:Teleport(CURRENT.placeIds[1], LocalPlayer)
			end)
		else
			notify("Nova Core", "No detected game place to teleport to.", "info")
		end
	end,
})

local memorySection = toolsTab:Section({ Title = "AI memory" })
memorySection:Paragraph({
	Title = "Local brain memory",
	Text = "Facts and things you teach Nova are stored in your executor workspace (NovaCore/brain_memory.json). Nothing leaves the script.",
})
memorySection:Button({
	Text = "Export memory (copy JSON)",
	Callback = function()
		local ok, encoded = pcall(function()
			return HttpService:JSONEncode(memory)
		end)
		if ok then
			copyWithNotify(encoded, "Memory JSON copied")
		else
			notify("Nova Core", "Could not encode memory.", "bad")
		end
	end,
})
memorySection:Button({
	Text = "Forget everything",
	Callback = function()
		memory.facts = {}
		memory.learned = {}
		saveMemory()
		notify("Nova Core", "Memory cleared.", "success")
	end,
})

local dangerSection = toolsTab:Section({ Title = "Danger zone" })
local unloadArmedAt = 0
dangerSection:Button({
	Text = "Unload Nova Core",
	Callback = function()
		local now = os.clock()
		if now - unloadArmedAt > 3 then
			unloadArmedAt = now
			notify("Nova Core", "Click Unload again within 3 seconds to confirm.", "info")
			return
		end
		unload()
		pcall(function()
			window:Destroy()
		end)
	end,
})

-- Settings tab -----------------------------------------------------------------------------------------------------------
local novaSettingsTab = window:Tab({ Name = "NovaSettings", Title = "Nova Settings", Icon = "settings" })
local aiSettingsSection = novaSettingsTab:Section({ Title = "AI behaviour" })

aiSettingsSection:Dropdown({
	Text = "Personality",
	Options = {
		{ code = "Friendly", label = "Friendly" },
		{ code = "Professional", label = "Professional" },
		{ code = "Concise", label = "Concise" },
	},
	Default = settings.personality or "Friendly",
	Callback = function(value)
		settings.personality = tostring(value)
		saveSettings()
		notify("Nova Core", "Personality: " .. settings.personality, "success")
	end,
})
aiSettingsSection:Toggle({
	Text = "Typewriter effect",
	Desc = "Reveals Nova's answers character by character.",
	Default = settings.typewriter ~= false,
	Callback = function(value)
		settings.typewriter = value == true
		saveSettings()
	end,
})
aiSettingsSection:Slider({
	Text = "Typing speed",
	Min = 8,
	Max = 240,
	Default = tonumber(settings.typingSpeed) or 60,
	Suffix = " cps",
	Callback = function(value)
		settings.typingSpeed = value
		saveSettings()
	end,
})
aiSettingsSection:Toggle({
	Text = "Show thinking trace",
	Desc = "Displays the brain's intent/entity/action trace in chat.",
	Default = settings.showThinking ~= false,
	Callback = function(value)
		settings.showThinking = value == true
		saveSettings()
	end,
})
aiSettingsSection:Toggle({
	Text = "Persist memory",
	Desc = "Saves what Nova learns between sessions (local file only).",
	Default = settings.memory ~= false,
	Callback = function(value)
		settings.memory = value == true
		saveSettings()
		if value == true then saveMemory() end
	end,
})
aiSettingsSection:Paragraph({
	Title = "Storage",
	Text = "Settings: NovaCore/settings.json\nMemory: NovaCore/brain_memory.json\nBoth live in your executor workspace. Delete the NovaCore folder to fully reset Nova.",
})

-- Loops + anti-AFK ---------------------------------------------------------------------------------------------------------
track(LocalPlayer.Idled:Connect(function()
	if state.antiAfk then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end))

track(task.spawn(function()
	while running do
		task.wait(1)
		if not running then break end
		fpsValue = fpsFrames
		fpsFrames = 0
		local nowCurrent = findGame(game.PlaceId, game.GameId)
		if nowCurrent ~= CURRENT then
			CURRENT = nowCurrent
			refreshDashboard()
		end
		local s = getSensors()
		pcall(function()
			statsPara:SetText(string.format(
				"FPS %s  •  Ping %sms  •  Uptime %s\nPlayer %s  •  Place %s  •  Character %s",
				tostring(s.fps), tostring(s.ping), tostring(s.uptime) .. "s",
				tostring(s.player), tostring(s.placeId), tostring(s.character)))
		end)
	end
end))

refreshDashboard()
notify("Nova Core", CURRENT and ("Detected: " .. (CURRENT.name or CURRENT.slug)) or "Nova Core ready — open the AI Core tab.", "success")

-- ======================================================================
-- NOVA CORE — Deep Think extensions + Knowledge Explorer
-- Everything here runs 100% locally on embedded data:
--   * remote scan  -> scans KNOWLEDGE entries mentioning remotes (KB scan,
--                     no live firing/scanning of game remotes)
--   * FAQ search   -> per-feature Q/A generated from the embedded registry
--   * deep plan    -> multi-step plans built from top KB hits + their steps
--   * dossiers     -> per-game structured summaries from the registry
--   * snippets     -> local code library, searchable, sendable to Code Lab
-- ======================================================================

local function tokenSetOf(text)
	local set = {}
	for _, tok in ipairs(Brain.tokensOf(Brain.normalize(tostring(text or "")))) do
		set[tok] = true
	end
	return set
end

local function expandWithSynonyms(set)
	for tok in pairs(set) do
		local en = SYNONYMS and SYNONYMS[tok]
		if en then set[en] = true end
	end
	-- reverse direction (EN -> FR) for a few common tokens
	for frToken, enToken in pairs(SYNONYMS or {}) do
		if set[enToken] then set[frToken] = true end
	end
	return set
end

local function detectFr(norm)
	local fr = 0
	for _, w in ipairs({
		"les", "des", "une", "est", "sont", "combien", "comment", "fonctionnalite",
		"fonctionnalites", "je", "tu", "dans", "pour", "avec", "sur", "telecharger",
	}) do
		if string.find(" " .. norm .. " ", " " .. w .. " ", 1, true) then fr += 1 end
	end
	return fr > 0
end

local function kbHaystack(e)
	return ((e.n or "") .. " " .. (e.k or "") .. " " .. (e.d or "") .. " "
		.. (e.c or "") .. " " .. table.concat(e.a or {}, " "))
end

local function scoreEntry(e, set, norm)
	local score = 0
	local hay = " " .. Brain.normalize(kbHaystack(e)) .. " "
	for tok in pairs(set) do
		if #tok >= 3 then
			if string.find(hay, " " .. tok .. " ", 1, true) then
				score += 1
			elseif #tok >= 5 and string.find(hay, tok, 1, true) then
				score += 1
			end
		end
	end
	if norm ~= "" and string.find(hay, norm, 1, true) then score += 3 end
	return score
end

local function topKbHits(query, limit, useSynonyms, minScore)
	local norm = Brain.normalize(tostring(query or ""))
	local set = tokenSetOf(norm)
	if useSynonyms then set = expandWithSynonyms(set) end
	local out = {}
	for _, e in ipairs(KNOWLEDGE or {}) do
		local s = scoreEntry(e, set, norm)
		if s >= (minScore or 2) then
			table.insert(out, { entry = e, score = s })
		end
	end
	table.sort(out, function(x, y) return x.score > y.score end)
	local res = {}
	for i = 1, math.min(limit or 5, #out) do
		res[i] = out[i]
	end
	return res, #out
end

-- Remote scan over the embedded knowledge base -----------------------------------
-- This scans feature metadata (names/descriptions/keywords) for remote-related
-- capabilities. It never enumerates or fires live game remotes.
function Brain.remoteScan(ctx)
	ctx = ctx or {}
	local fr = detectFr(Brain.normalize(tostring(ctx._raw or "")))
	local perGame, total, examples = {}, 0, {}
	for _, e in ipairs(KNOWLEDGE or {}) do
		local hay = Brain.normalize(kbHaystack(e))
		if string.find(hay, "remote", 1, true) then
			total += 1
			perGame[e.g or "?"] = (perGame[e.g or "?"] or 0) + 1
			if #examples < 12 then
				table.insert(examples, string.format("- %s · %s (%s)", e.g, e.n, e.c))
			end
		end
	end
	local lines = {}
	if fr then
		table.insert(lines, "Scan des remotes terminé — sur la base de connaissances embarquée, aucun appel au jeu.")
		table.insert(lines, string.format("%d fonctionnalité(s) mentionnent les remotes :", total))
	else
		table.insert(lines, "Remote scan finished — over the embedded knowledge base, no calls into the game.")
		table.insert(lines, string.format("%d feature(s) mention remotes:", total))
	end
	for slug, n in pairs(perGame) do
		table.insert(lines, string.format("· %s : %d", slug, n))
	end
	if #examples > 0 then
		table.insert(lines, fr and "Exemples :" or "Examples:")
		for _, line in ipairs(examples) do
			table.insert(lines, line)
		end
	end
	table.insert(lines, fr
		and "Astuce : cherche un mot-clé précis dans l'onglet Games pour la fiche complète."
		or "Tip: search a precise keyword in the Games tab for the full entry.")
	return table.concat(lines, "\n")
end

-- Category / game statistics -------------------------------------------------------
function Brain.categoryStats(ctx)
	ctx = ctx or {}
	local fr = detectFr(Brain.normalize(tostring(ctx._raw or "")))
	local byCat, byGame, total = {}, {}, 0
	for _, e in ipairs(KNOWLEDGE or {}) do
		total += 1
		byCat[e.c or "?"] = (byCat[e.c or "?"] or 0) + 1
		byGame[e.g or "?"] = (byGame[e.g or "?"] or 0) + 1
	end
	local function sortedLines(map)
		local arr = {}
		for k, v in pairs(map) do
			table.insert(arr, { k = k, v = v })
		end
		table.sort(arr, function(x, y) return x.v > y.v end)
		local lines = {}
		for _, row in ipairs(arr) do
			table.insert(lines, string.format("- %s : %d", row.k, row.v))
		end
		return lines
	end
	local lines = {
		(fr and "Statistiques de la base embarquée :" or "Embedded knowledge base statistics:"),
		(fr and string.format("Total : %d fiches", total) or string.format("Total entries: %d", total)),
		"",
		fr and "Par jeu :" or "By game:",
	}
	for _, line in ipairs(sortedLines(byGame)) do table.insert(lines, line) end
	table.insert(lines, "")
	table.insert(lines, fr and "Par catégorie :" or "By category:")
	for _, line in ipairs(sortedLines(byCat)) do table.insert(lines, line) end
	return table.concat(lines, "\n")
end

-- FAQ search -------------------------------------------------------------------------
function Brain.faqSearch(raw)
	local norm = Brain.normalize(tostring(raw or ""))
	local fr = detectFr(norm)
	local set = expandWithSynonyms(tokenSetOf(norm))
	local best, bestScore = nil, 0
	for _, f in ipairs(FAQ or {}) do
		local hay = " " .. Brain.normalize((f.qEn or "") .. " " .. (f.qFr or "") .. " " .. (f.aEn or "")) .. " "
		local score = 0
		for tok in pairs(set) do
			if #tok >= 3 and (string.find(hay, " " .. tok .. " ", 1, true) or string.find(hay, tok, 1, true)) then
				score += 1
			end
		end
		if score > bestScore then
			best, bestScore = f, score
		end
	end
	if best and bestScore >= 3 then
		return fr and best.aFr or best.aEn, best
	end
	return nil, nil
end

-- Snippet search -----------------------------------------------------------------------
local SNIPPETS
function Brain.snippetSearch(raw)
	local norm = Brain.normalize(tostring(raw or ""))
	local set = expandWithSynonyms(tokenSetOf(norm))
	local best, bestScore = nil, 0
	for _, s in ipairs(SNIPPETS or {}) do
		local hay = " " .. Brain.normalize((s.title or "") .. " " .. (s.desc or "") .. " "
			.. table.concat(s.t or {}, " ")) .. " "
		local titleHay = " " .. Brain.normalize(s.title or "") .. " "
		local score = 0
		for tok in pairs(set) do
			if #tok >= 3 and tok ~= "snippet" then
				if string.find(titleHay, tok, 1, true) then
					score += 2
				elseif string.find(hay, tok, 1, true) then
					score += 1
				end
			end
		end
		if score > bestScore then
			best, bestScore = s, score
		end
	end
	if best and bestScore >= 2 then
		return best, bestScore
	end
	return nil, 0
end

-- Deep multi-step plan from KB hits ------------------------------------------------------
function Brain.deepPlan(raw)
	local norm = Brain.normalize(tostring(raw or ""))
	local fr = detectFr(norm)
	local hits, total = topKbHits(norm, 3, true)
	if #hits == 0 then
		return fr
		and "Je n'ai rien trouvé de concret dans la base pour ce sujet. Essaie des mots-clés simples (auto, vente, raid, webhook, potion...)."
		or "I found nothing concrete in the embedded base for that topic. Try simple keywords (auto, sell, raid, webhook, potion...)."
	end
	local lines = {}
	table.insert(lines, fr
		and string.format("Plan en %d étape(s) — %d piste(s) dans la base :", #hits, total)
		or string.format("Plan from %d matching entries (%d total hits in base):", #hits, total))
	local stepNo = 0
	for hi, hit in ipairs(hits) do
		local e = hit.entry
		table.insert(lines, "")
		table.insert(lines, string.format("%d) %s — %s (%s)", hi, e.n, e.g, e.c))
		for _, step in ipairs(e.s or {}) do
			stepNo += 1
			table.insert(lines, string.format("   %d. %s", stepNo, step))
		end
		if e.noteEn or e.noteFr then
			table.insert(lines, "   → " .. ((fr and e.noteFr) or e.noteEn or ""))
		end
	end
	return table.concat(lines, "\n")
end

-- Game dossier lookup ----------------------------------------------------------------------
function Brain.gameDossier(query)
	local norm = Brain.normalize(tostring(query or ""))
	local best, bestScore = nil, 0
	for _, d in ipairs(GAME_DOSSIERS or {}) do
		local score = 0
		if norm ~= "" and string.find(Brain.normalize(d.name or ""), norm, 1, true) then score += 6 end
		if norm ~= "" and string.find(Brain.normalize(d.slug or ""), norm, 1, true) then score += 6 end
		local set = tokenSetOf(norm)
		local hay = Brain.normalize((d.name or "") .. " " .. (d.slug or "") .. " " .. (d.category or ""))
		local nameHay = Brain.normalize(d.name or "")
		for tok in pairs(set) do
			if #tok >= 3 then
				if string.find(nameHay, tok, 1, true) then
					score += 2
				elseif string.find(hay, tok, 1, true) then
					score += 1
				end
			end
		end
		if score > bestScore then
			best, bestScore = d, score
		end
	end
	if best and bestScore >= 3 then return best end
	return nil
end

function Brain.dossierText(dossier, fr)
	if type(dossier) ~= "table" then return "" end
	local lines = {
		string.format("%s (%s)", dossier.name or dossier.slug, dossier.slug or ""),
		string.format("%s · v%s · %s", dossier.category or "?", dossier.version or "?", dossier.status or "?"),
		"",
		dossier.desc or "",
		"",
		fr and "Catégories internes :" or "Internal categories:",
	}
	for _, c in ipairs(dossier.cats or {}) do
		table.insert(lines, "- " .. c)
	end
	table.insert(lines, "")
	table.insert(lines, fr and "Astuces :" or "Tips:")
	for _, tip in ipairs(dossier.tips or {}) do
		table.insert(lines, "- " .. tip)
	end
	table.insert(lines, "")
	table.insert(lines, fr and "Fonctionnalités indexées :" or "Indexed features:")
	for _, name in ipairs(dossier.features or {}) do
		table.insert(lines, "- " .. name)
	end
	return table.concat(lines, "\n")
end

-- Chat wrapper: deep intents get deep answers, everything else uses the base brain -------
local baseReply = Brain.reply
function Brain.reply(raw, ctx)
	ctx = ctx or {}
	ctx._raw = tostring(raw or "")
	local norm = Brain.normalize(ctx._raw)
	local fr = detectFr(norm)
	local function deep(text)
		return { text = text, trace = { "intent=deep", "source=embedded-kb" } }
	end
	if string.find(norm, "remote", 1, true)
		and (string.find(norm, "scan", 1, true) or string.find(norm, "feature", 1, true)
			or string.find(norm, "fonctionnalite", 1, true)) then
		return deep(Brain.remoteScan(ctx))
	end
	if string.find(norm, "how many features", 1, true) or string.find(norm, "combien de fonctionnalites", 1, true)
		or string.find(norm, "category stats", 1, true) or string.find(norm, "statistiques", 1, true) then
		return deep(Brain.categoryStats(ctx))
	end
	if string.find(norm, "how do i use", 1, true) or string.find(norm, "how to use", 1, true)
		or string.find(norm, "comment utiliser", 1, true) then
		local answer = Brain.faqSearch(ctx._raw)
		if answer then return deep(answer) end
	end
	if string.find(norm, "snippet", 1, true) or string.find(norm, "code example", 1, true)
		or string.find(norm, "exemple de code", 1, true) then
		local snippet = Brain.snippetSearch(ctx._raw)
		if snippet then
			return {
				text = (fr and "Voici un extrait utile, envoyé dans le Code Lab : "
					or "Here is a useful snippet, sent to the Code Lab: ")
					.. snippet.title .. "\n" .. (fr and "Édite-le puis Run dans l'onglet AI Core."
						or "Edit it, then press Run in the AI Core tab."),
				code = snippet.code,
				trace = { "intent=snippet", "id=" .. tostring(snippet.id) },
			}
		end
	end
	if string.find(norm, "deep plan", 1, true) or string.find(norm, "plan for", 1, true)
		or string.find(norm, "planifie", 1, true) or string.sub(norm, 1, 5) == "plan:" then
		return deep(Brain.deepPlan(ctx._raw))
	end
	if string.find(norm, "dossier", 1, true) then
		local dossier = Brain.gameDossier(ctx._raw)
		if dossier then
			return deep(Brain.dossierText(dossier, fr))
		end
	end
	local reply = baseReply(raw, ctx)
	-- Deep rescue: when the base brain falls back, try the calculator then the KB.
	local fellBack = false
	for _, t in ipairs(reply.trace or {}) do
		if string.find(tostring(t), "intent=fallback", 1, true) then fellBack = true end
	end
	if fellBack and type(reply) == "table" and not reply.action then
		local rawTrim = tostring(raw):gsub("^%s+", ""):gsub("%s+$", "")
		local expr = rawTrim
			:gsub("^[Cc]alculer%s+", "")
			:gsub("^[Cc]alculate%s+", "")
			:gsub("^[Cc]ompute%s+", "")
		local hasFunc = string.find(expr, "sqrt") or string.find(expr, "abs") or string.find(expr, "min")
			or string.find(expr, "max") or string.find(expr, "floor") or string.find(expr, "ceil") or string.find(expr, "pi")
		if string.match(expr, "^[%s%d%+%-%*/%(%)%.%%%^,%a_]+$") and string.find(expr, "%d")
			and string.find(expr, "[%+%-%*/%%^]")
			and (expr ~= rawTrim or hasFunc or not string.find(expr, "[%a_]")) then
			local ok, value = pcall(Brain.evalCalc, expr)
			if ok and type(value) == "number" then
				return {
					text = tostring(raw) .. " = " .. tostring(value),
					trace = { "intent=deep", "source=calculator" },
				}
			end
		end
		local hits, total = topKbHits(norm, 3, true, 1)
		if #hits > 0 then
			local lines = {
				fr and string.format("Je n'ai pas d'intent dédié, mais la base embarquée donne %d piste(s) :", total)
					or string.format("No dedicated intent, but the embedded base gives %d lead(s):", total),
			}
			for _, hit in ipairs(hits) do
				local e = hit.entry
				table.insert(lines, string.format("- %s · %s (%s) — %s", e.n, e.g, e.c, e.d or ""))
			end
			table.insert(lines, fr
				and "Dis « deep plan pour <sujet> » pour le plan complet, ou cherche dans l'onglet Explorer."
				or "Say 'deep plan for <topic>' for the full plan, or search the Explorer tab.")
			return { text = table.concat(lines, "\n"), trace = { "intent=deep", "source=kb-fallback" } }
		end
	end
	return reply
end

-- Snippet library (local, generic helpers — no game-specific automation) ------------------
SNIPPETS = {
	{
		id = "SNIP-01",
		title = "Safe teleport with retry",
		desc = "Teleports to a Place ID with pcall retries and a small delay between attempts.",
		t = {
			"teleport", "place", "retry", "pcall", "travel",
		},
		code = [==[local TeleportService = game:GetService("TeleportService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function teleportWithRetry(placeId, tries)
	tries = tries or 3
	for attempt = 1, tries do
		local ok, err = pcall(function()
			TeleportService:Teleport(placeId, player)
		end)
		if ok then
			return true
		end
		warn("[Nova] Teleport attempt " .. attempt .. " failed: " .. tostring(err))
		task.wait(1)
	end
	return false
end

-- Example: teleportWithRetry(116401445503772)]==],
	},
	{
		id = "SNIP-02",
		title = "FPS counter",
		desc = "Counts RenderStepped frames and reports the average FPS every second.",
		t = {
			"fps", "performance", "render", "frames",
		},
		code = [==[local RunService = game:GetService("RunService")

local frames = 0
local connection = RunService.RenderStepped:Connect(function()
	frames += 1
end)

task.spawn(function()
	while connection do
		task.wait(1)
		print("[Nova] FPS:", frames)
		frames = 0
	end
end)]==],
	},
	{
		id = "SNIP-03",
		title = "Ping monitor",
		desc = "Watches your network ping and warns when it stays above a threshold.",
		t = {
			"ping", "network", "latency", "monitor",
		},
		code = [==[local Players = game:GetService("Players")
local player = Players.LocalPlayer

local THRESHOLD_MS = 250

task.spawn(function()
	while true do
		task.wait(2)
		local ping = -1
		pcall(function()
			ping = math.floor(player:GetNetworkPing() * 1000 + 0.5)
		end)
		if ping > THRESHOLD_MS then
			warn("[Nova] High ping:", ping, "ms")
		end
	end
end)]==],
	},
	{
		id = "SNIP-04",
		title = "Debounce helper",
		desc = "Runs a function at most once per delay window — classic UI/input guard.",
		t = {
			"debounce", "delay", "throttle", "timer",
		},
		code = [==[local function debounce(fn, delay)
	local last = 0
	return function(...)
		local now = os.clock()
		if now - last >= delay then
			last = now
			fn(...)
		end
	end
end

local onClick = debounce(function()
	print("[Nova] clicked (debounced)")
end, 0.5)]==],
	},
	{
		id = "SNIP-05",
		title = "Retry helper",
		desc = "Retries a function with backoff until it succeeds or runs out of tries.",
		t = {
			"retry", "pcall", "backoff", "attempt",
		},
		code = [==[local function retry(fn, tries, waitTime)
	tries = tries or 3
	waitTime = waitTime or 0.5
	for attempt = 1, tries do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[Nova] attempt " .. attempt .. " failed:", tostring(result))
		task.wait(waitTime * attempt)
	end
	return false, nil
end]==],
	},
	{
		id = "SNIP-06",
		title = "Connection cleanup registry",
		desc = "Tracks RBXScriptConnections so an unload can disconnect everything cleanly.",
		t = {
			"cleanup", "connection", "unload", "disconnect",
		},
		code = [==[local connections = {}

local function track(connection)
	table.insert(connections, connection)
	return connection
end

local function cleanupAll()
	for i = #connections, 1, -1 do
		local conn = connections[i]
		if typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
		table.remove(connections, i)
	end
end

-- Usage: track(someSignal:Connect(function() ... end))]==],
	},
	{
		id = "SNIP-07",
		title = "JSON config save/load",
		desc = "Persists a Lua table as JSON in your executor workspace (guarded calls).",
		t = {
			"json", "config", "save", "load", "file",
		},
		code = [==[local HttpService = game:GetService("HttpService")
local PATH = "NovaCore/my_config.json"

local function saveConfig(data)
	if not writefile then return false end
	if makefolder and not (isfolder and isfolder("NovaCore")) then
		makefolder("NovaCore")
	end
	writefile(PATH, HttpService:JSONEncode(data))
	return true
end

local function loadConfig(fallback)
	if not (isfile and readfile and isfile(PATH)) then
		return fallback
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(readfile(PATH))
	end)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return fallback
end]==],
	},
	{
		id = "SNIP-08",
		title = "Number suffix formatter",
		desc = "Formats big numbers with K/M/B/T suffixes for clean UI labels.",
		t = {
			"number", "format", "suffix", "ui",
		},
		code = [==[local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }

local function formatNumber(n)
	n = tonumber(n) or 0
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local tier = math.floor(math.log10(n) / 3)
	tier = math.min(tier, #SUFFIXES)
	local scaled = n / (10 ^ (tier * 3))
	return string.format("%.2f%s", scaled, SUFFIXES[tier + 1])
end

-- formatNumber(1500000) --> "1.50M"==],
	},
	{
		id = "SNIP-09",
		title = "Deep copy table",
		desc = "Recursively copies a table so templates never get mutated by accident.",
		t = {
			"table", "copy", "clone", "deep",
		},
		code = [==[local function deepCopy(value, seen)
	if type(value) ~= "table" then
		return value
	end
	seen = seen or {}
	if seen[value] then
		return seen[value]
	end
	local copy = {}
	seen[value] = copy
	for k, v in pairs(value) do
		copy[deepCopy(k, seen)] = deepCopy(v, seen)
	end
	return copy
end]==],
	},
	{
		id = "SNIP-10",
		title = "Weighted random picker",
		desc = "Picks an item from a weighted table (great for demo/loot-style choices).",
		t = {
			"random", "weighted", "pick", "chance",
		},
		code = [==[local function pickWeighted(items)
	-- items: { { value = ..., weight = ... }, ... }
	local total = 0
	for _, item in ipairs(items) do
		total += math.max(0, item.weight or 1)
	end
	if total <= 0 then return nil end
	local roll = math.random() * total
	local acc = 0
	for _, item in ipairs(items) do
		acc += math.max(0, item.weight or 1)
		if roll <= acc then
			return item.value
		end
	end
	return items[#items].value
end]==],
	},
	{
		id = "SNIP-11",
		title = "Character watcher",
		desc = "Runs a callback whenever your character spawns, with health monitoring.",
		t = {
			"character", "humanoid", "spawn", "health",
		},
		code = [==[local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function onCharacter(character)
	local hum = character:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.HealthChanged:Connect(function(health)
		if health <= 0 then
			warn("[Nova] character died")
		end
	end)
end

if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)]==],
	},
	{
		id = "SNIP-12",
		title = "Session stopwatch",
		desc = "Prints elapsed session time in HH:MM:SS format.",
		t = {
			"timer", "session", "uptime", "clock",
		},
		code = [==[local startedAt = os.time()

local function formatUptime(seconds)
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

task.spawn(function()
	while true do
		task.wait(5)
		print("[Nova] uptime:", formatUptime(math.max(0, os.time() - startedAt)))
	end
end)]==],
	},
	{
		id = "SNIP-13",
		title = "Version compare",
		desc = "Compares dotted version strings like v1.8.0 (handy for registry checks).",
		t = {
			"version", "compare", "update", "check",
		},
		code = [==[local function toParts(version)
	local parts = {}
	for piece in string.gmatch(tostring(version), "%d+") do
		table.insert(parts, tonumber(piece) or 0)
	end
	return parts
end

local function isNewer(remote, localVersion)
	local r, l = toParts(remote), toParts(localVersion)
	for i = 1, math.max(#r, #l) do
		local rv, lv = r[i] or 0, l[i] or 0
		if rv ~= lv then
			return rv > lv
		end
	end
	return false
end]==],
	},
	{
		id = "SNIP-14",
		title = "Clipboard text sanitizer",
		desc = "Strips control characters before sending text to the clipboard.",
		t = {
			"clipboard", "text", "sanitize", "clean",
		},
		code = [==[local function sanitizeForClipboard(text)
	local clean = tostring(text or "")
	clean = string.gsub(clean, "[%z\1-\31\127]", " ")
	clean = string.gsub(clean, "%s+", " ")
	clean = string.gsub(clean, "^%s+", "")
	clean = string.gsub(clean, "%s+$", "")
	return clean
end

local function copyText(text)
	local clean = sanitizeForClipboard(text)
	if type(setclipboard) == "function" then
		setclipboard(clean)
		return true
	end
	return false
end]==],
	},
	{
		id = "SNIP-15",
		title = "Job ID copy helper",
		desc = "Copies the current server Job ID for easy rejoins with friends.",
		t = {
			"jobid", "server", "copy", "rejoin",
		},
		code = [==[local function copyJobId()
	local jobId = game.JobId
	if jobId == "" then
		warn("[Nova] Job ID is empty (local/private server).")
		return false
	end
	if type(setclipboard) == "function" then
		setclipboard(jobId)
		print("[Nova] Job ID copied:", jobId)
		return true
	end
	print("[Nova] Job ID:", jobId)
	return false
end]==],
	},
	{
		id = "SNIP-16",
		title = "Error boundary wrapper",
		desc = "Wraps a function with xpcall and prints a clean traceback on failure.",
		t = {
			"error", "xpcall", "traceback", "safe",
		},
		code = [==[local function safely(fn, label)
	local ok, err = xpcall(fn, function(msg)
		return debug.traceback(tostring(msg), 2)
	end)
	if not ok then
		warn("[Nova] " .. tostring(label or "error") .. " failed:\n" .. tostring(err))
	end
	return ok, err
end

-- safely(function() ... end, "my feature")]==],
	},
	{
		id = "SNIP-17",
		title = "Clamp and lerp helpers",
		desc = "Small math helpers used all over UI code (sliders, tweens, meters).",
		t = {
			"math", "clamp", "lerp", "slider", "ui",
		},
		code = [==[local function clamp(value, minValue, maxValue)
	return math.max(minValue, math.min(maxValue, value))
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function ratioTo(value, minValue, maxValue)
	if maxValue <= minValue then return 0 end
	return clamp((value - minValue) / (maxValue - minValue), 0, 1)
end]==],
	},
	{
		id = "SNIP-18",
		title = "Feature flag pattern",
		desc = "A tiny settings/flags table that toggles behavior across a script.",
		t = {
			"settings", "flags", "toggle", "config",
		},
		code = [==[local Flags = {
	AutoFarm = false,
	AntiAfk = true,
	Debug = false,
}

local function setFlag(name, value)
	Flags[name] = value == true
	if Flags.Debug then
		print("[Nova] flag", name, "=", tostring(Flags[name]))
	end
end

local function ifEnabled(name, fn)
	if Flags[name] then
		return fn()
	end
	return nil
end]==],
	},
	{
		id = "SNIP-19",
		title = "Countdown timer",
		desc = "Simple countdown that fires a callback when it reaches zero.",
		t = {
			"timer", "countdown", "delay", "event",
		},
		code = [==[local function countdown(seconds, onDone, onTick)
	for remaining = seconds, 1, -1 do
		if not running then return false end
		if onTick then onTick(remaining) end
		task.wait(1)
	end
	if onDone then onDone() end
	return true
end

-- countdown(10, function() print("go!") end, function(s) print(s) end)]==],
	},
	{
		id = "SNIP-20",
		title = "Place info printer",
		desc = "Prints the current place/universe IDs and the detected handler name.",
		t = {
			"place", "info", "debug", "ids",
		},
		code = [==[local function printPlaceInfo()
	print("[Nova] PlaceId:  ", game.PlaceId)
	print("[Nova] UniverseId:", game.GameId)
	print("[Nova] JobId:    ", game.JobId)
	print("[Nova] PlaceVersion:", game.PlaceVersion)
end

printPlaceInfo()]==],
	},
	{
		id = "SNIP-21",
		title = "Cooldown gate",
		desc = "Prevents re-entry until a cooldown expires (buttons, loops, actions).",
		t = {
			"cooldown", "gate", "limit", "timer",
		},
		code = [==[local function makeCooldown(seconds)
	local nextAllowed = 0
	return {
		try = function()
			local now = os.clock()
			if now >= nextAllowed then
				nextAllowed = now + seconds
				return true
			end
			return false
		end,
		remaining = function()
			return math.max(0, nextAllowed - os.clock())
		end,
	}
end

local gate = makeCooldown(2)
-- if gate.try() then ... end]==],
	},
	{
		id = "SNIP-22",
		title = "Table printer",
		desc = "Pretty-prints a table with indentation for quick debugging.",
		t = {
			"table", "debug", "print", "inspect",
		},
		code = [==[local function dump(value, indent, seen)
	indent = indent or ""
	seen = seen or {}
	if type(value) ~= "table" then
		return tostring(value)
	end
	if seen[value] then
		return "<cycle>"
	end
	seen[value] = true
	local lines = { "{" }
	for k, v in pairs(value) do
		table.insert(lines, indent .. "\t" .. tostring(k) .. " = " .. dump(v, indent .. "\t", seen) .. ",")
	end
	table.insert(lines, indent .. "}")
	return table.concat(lines, "\n")
end

-- print(dump({ a = 1, b = { c = 2 } }))]==],
	},
	{
		id = "SNIP-23",
		title = "UI paragraph updater pattern",
		desc = "Stores paragraph handles and refreshes them from one place (ZEC UI).",
		t = {
			"ui", "paragraph", "zec", "update",
		},
		code = [==[-- Works with any paragraph widget exposing SetText.
local liveParagraphs = {}

local function registerParagraph(key, widget)
	liveParagraphs[key] = widget
end

local function refreshParagraphs(textsByKey)
	for key, widget in pairs(liveParagraphs) do
		local text = textsByKey[key]
		if widget and text then
			pcall(function()
				widget:SetText(text)
			end)
		end
	end
end]==],
	},
	{
		id = "SNIP-24",
		title = "Index builder for search",
		desc = "Builds a token index over a list of entries for fast local search.",
		t = {
			"search", "index", "tokens", "knowledge",
		},
		code = [==[local function buildIndex(entries, fields)
	local index = {}
	for i, entry in ipairs(entries) do
		local hay = {}
		for _, field in ipairs(fields) do
			local value = entry[field]
			if type(value) == "table" then
				table.insert(hay, table.concat(value, " "))
			elseif value then
				table.insert(hay, tostring(value))
			end
		end
		index[i] = string.lower(table.concat(hay, " "))
	end
	return index
end]==],
	},
}

-- Knowledge Explorer tab -------------------------------------------------------------------
local explorerTab = window:Tab({ Name = "Explorer", Title = "Explorer", Icon = "search" })

local kbSection = explorerTab:Section({ Title = "Knowledge Explorer (embedded base)" })
local kbTotal = #(KNOWLEDGE or {})
local faqTotal = #(FAQ or {})
local snippetTotal = #SNIPPETS
local kbPara = kbSection:Paragraph({
	Title = "Embedded base",
	Text = string.format(
		"KNOWLEDGE entries: %d\nFAQ entries: %d\nSnippets: %d\nGame dossiers: %d\n\nSearch a keyword, then read the top hit below. FR/EN both work.",
		kbTotal, faqTotal, snippetTotal, #(GAME_DOSSIERS or {})),
})
local kbResultPara = kbSection:Paragraph({
	Title = "Top hit",
	Text = "No search yet. Try: auto roll, webhook, raid, potion, remote...",
})

local lastKbHit = nil
local kbDraft = ""
local function runKbSearch(query)
	local hits, total = topKbHits(query, 8, true)
	if #hits == 0 then
		lastKbHit = nil
		kbResultPara:SetText("No match in the embedded base for \"" .. tostring(query) .. "\". Try simpler keywords: auto, sell, raid, webhook, potion, remote.")
		return
	end
	lastKbHit = hits[1].entry
	local lines = {
		string.format("%d match(es). Top hit:", total),
		"",
		string.format("%s — %s (%s) [%s]", lastKbHit.n, lastKbHit.g, lastKbHit.c, lastKbHit.id),
		lastKbHit.d or "",
		"",
		"Steps:",
	}
	for i, step in ipairs(lastKbHit.s or {}) do
		table.insert(lines, string.format("%d. %s", i, step))
	end
	if #hits > 1 then
		table.insert(lines, "")
		table.insert(lines, "Also matching:")
		for i = 2, #hits do
			local e = hits[i].entry
			table.insert(lines, string.format("- %s · %s (%s)", e.n, e.g, e.c))
		end
	end
	kbResultPara:SetText(table.concat(lines, "\n"))
end

kbSection:Input({
	Text = "Search knowledge",
	Placeholder = "feature keyword... (Enter to search)",
	Width = 420,
	Callback = function(value)
		kbDraft = tostring(value or "")
	end,
	Finished = function(value, enter)
		kbDraft = tostring(value or "")
		if enter then runKbSearch(kbDraft) end
	end,
})
kbSection:Button({
	Text = "Search",
	Style = "Primary",
	Callback = function()
		runKbSearch(kbDraft)
	end,
})
kbSection:Button({
	Text = "Copy top hit summary",
	Callback = function()
		if lastKbHit then
			copyWithNotify(string.format("%s — %s (%s)\n%s", lastKbHit.n, lastKbHit.g, lastKbHit.c, lastKbHit.d or ""), "Summary copied")
		else
			notify("Nova Core", "Run a search first.", "info")
		end
	end,
})
kbSection:Button({
	Text = "Ask Nova about top hit",
	Callback = function()
		if lastKbHit then
			appendBot(Brain.deepPlan(lastKbHit.n .. " " .. lastKbHit.c))
		else
			notify("Nova Core", "Run a search first.", "info")
		end
	end,
})

local deepSection = kbSection
deepSection:Button({
	Text = "Deep scan: remote features (KB)",
	Callback = function()
		appendBot(Brain.remoteScan({ _raw = "scan remote features" }))
	end,
})
deepSection:Button({
	Text = "Show base statistics",
	Callback = function()
		appendBot(Brain.categoryStats({ _raw = "category stats" }))
	end,
})

local dossierSection = explorerTab:Section({ Title = "Game dossiers" })
local dossierOptions = {}
for _, g in ipairs((type(REGISTRY) == "table" and REGISTRY.games) or {}) do
	table.insert(dossierOptions, { code = g.slug, label = g.name or g.slug })
end
local selectedSlug = (dossierOptions[1] and dossierOptions[1].code) or ""
local dossierPara = dossierSection:Paragraph({
	Title = "Dossier",
	Text = "Pick a game below.",
})
local function showDossier(slug)
	local dossier = Brain.gameDossier(slug)
	if dossier then
		dossierPara:SetText(Brain.dossierText(dossier, false))
	end
end
dossierSection:Dropdown({
	Text = "Game",
	Options = dossierOptions,
	Default = selectedSlug,
	Callback = function(value)
		selectedSlug = tostring(value or "")
		showDossier(selectedSlug)
	end,
})
dossierSection:Button({
	Text = "Show dossier",
	Callback = function()
		showDossier(selectedSlug)
	end,
})
dossierSection:Button({
	Text = "Copy dossier game link",
	Callback = function()
		for _, g in ipairs(REGISTRY.games or {}) do
			if g.slug == selectedSlug and g.link then
				copyWithNotify(g.link, "Game link copied")
				return
			end
		end
		notify("Nova Core", "No link stored for this game.", "info")
	end,
})
if selectedSlug ~= "" then
	showDossier(selectedSlug)
end

local snippetSection = explorerTab:Section({ Title = "Snippet library (local)" })
local snippetPara = snippetSection:Paragraph({
	Title = "Snippets",
	Text = string.format("%d generic helpers indexed by keyword. Search, then send the best match to the Code Lab.", snippetTotal),
})
local lastSnippet = nil
local snippetDraft = ""
local function runSnippetSearch(query)
	local norm = Brain.normalize(tostring(query or ""))
	local fr = detectFr(norm)
	if norm == "" then
		snippetPara:SetText(string.format("%d generic helpers indexed by keyword. Search, then send the best match to the Code Lab.", snippetTotal))
		return
	end
	local found = {}
	for _, s in ipairs(SNIPPETS) do
		local set = expandWithSynonyms(tokenSetOf(norm))
		local hay = Brain.normalize((s.title or "") .. " " .. (s.desc or "") .. " " .. table.concat(s.t or {}, " "))
		local score = 0
		for tok in pairs(set) do
			if #tok >= 3 and string.find(hay, tok, 1, true) then score += 1 end
		end
		if score >= 1 then
			table.insert(found, { s = s, score = score })
		end
	end
	table.sort(found, function(x, y) return x.score > y.score end)
	if #found == 0 then
		lastSnippet = nil
		snippetPara:SetText(fr and "Aucun extrait pour cette recherche." or "No snippet matches that search.")
		return
	end
	lastSnippet = found[1].s
	local lines = {
		string.format("%d match(es). Best: %s [%s]", #found, lastSnippet.title, lastSnippet.id),
		lastSnippet.desc or "",
		"",
		fr and "Autres correspondances :" or "Also matching:",
	}
	for i = 2, math.min(#found, 6) do
		table.insert(lines, "- " .. found[i].s.title)
	end
	snippetPara:SetText(table.concat(lines, "\n"))
end
snippetSection:Input({
	Text = "Search snippets",
	Placeholder = "teleport, ping, debounce, config...",
	Width = 420,
	Callback = function(value)
		snippetDraft = tostring(value or "")
	end,
	Finished = function(value, enter)
		snippetDraft = tostring(value or "")
		if enter then runSnippetSearch(snippetDraft) end
	end,
})
snippetSection:Button({
	Text = "Search snippets",
	Style = "Primary",
	Callback = function()
		runSnippetSearch(snippetDraft)
	end,
})
snippetSection:Button({
	Text = "Send best snippet to Code Lab",
	Callback = function()
		if lastSnippet then
			codeInput.Box.Text = lastSnippet.code
			notify("Nova Core", "Snippet sent to the Code Lab (AI Core tab). Edit, then Run.", "success")
		else
			notify("Nova Core", "Search snippets first.", "info")
		end
	end,
})
snippetSection:Button({
	Text = "Copy best snippet",
	Callback = function()
		if lastSnippet then
			copyWithNotify(lastSnippet.code, "Snippet copied")
		else
			notify("Nova Core", "Search snippets first.", "info")
		end
	end,
})

-- ======================================================================
-- NOVA CORE — Smart Brain v2 + Smart Auto Farm
-- Goal: understand questions that were never seen before (any phrasing,
-- FR or EN). Techniques, all 100% local:
--   * light FR/EN stemming (plural/verb endings stripped consistently on
--     both the query side and the knowledge side)
--   * concept expansion: words are grouped by meaning (farm, sell, gear,
--     teleport, stuff...) so any paraphrase reaches the same knowledge
--   * synonym dictionary (SYNONYMS) in both directions
--   * word-number calculator ("combien font douze fois huit" -> 96)
--   * deep rescue v2: when every other layer fell back, semantic search
--     over the embedded base still answers with the best matching entries
-- The Auto Farm below is fully driven by this brain: say
-- "active l'auto farm" / "start farming" in the AI Core chat, or use the
-- Smart Auto Farm section in the Tools tab.
-- ======================================================================

local VU = VirtualUser -- nil outside Roblox (offline tests): everything is guarded

-- Light stemmer ------------------------------------------------------------
-- Applied identically to query tokens and knowledge tokens, so imperfect
-- French/English morphology still matches (heros/héros/heroines, farming/farm...).
local function stem(word)
	local w = tostring(word or "")
	if #w <= 3 then return w end
	if string.sub(w, -2) == "'s" then w = string.sub(w, 1, -3) end
	if string.sub(w, -3) == "ies" and #w > 4 then
		return string.sub(w, 1, -4) .. "y"
	end
	local suffixes = {
		"ingly", "edly", "ations", "ation", "ances", "ance", "ences", "ence",
		"ing", "edly", "ed", "ies", "eaux", "aux", "iez", "ent", "ez", "er",
		"es", "s",
	}
	for _, suf in ipairs(suffixes) do
		if string.sub(w, -#suf) == suf and #w - #suf >= 3 then
			w = string.sub(w, 1, -#suf - 1)
			break
		end
	end
	return w
end

local function stemSetOf(text)
	local set = {}
	for _, tok in ipairs(Brain.tokensOf(Brain.normalize(tostring(text or "")))) do
		set[stem(tok)] = true
	end
	return set
end

-- Concept map: meaning groups (any word of a group expands to the group) ----
local CONCEPTS = {
	farm = {
		"farm", "farming", "farmer", "farmable", "grind", "grinding", "grinder",
		"xp", "exp", "experience", "leveling", "levelup", "gain", "gaining",
		"earn", "earning", "collect", "collecting", "harvest", "gather", "afk",
	},
	sell = {
		"sell", "selling", "sold", "sale", "vendre", "vente", "vendu", "recycler",
		"recycle", "dispose", "liquidation", "revendre",
	},
	buy = {
		"buy", "buying", "purchase", "shop", "store", "acheter", "achat",
		"boutique", "magasin", "commande", "bought",
	},
	teleport = {
		"teleport", "teleporting", "warp", "travel", "voyage", "rejoindre", "join",
		"aller", "deplacement", "tp", "destination",
	},
	gear = {
		"gear", "equipment", "equip", "equipped", "stuff", "item", "items",
		"weapon", "weapons", "armor", "armour", "trinket", "trinkets",
		"equipement", "materiel", "arme", "armes", "loadout", "build",
	},
	hero = {
		"hero", "heroes", "heros", "personnage", "personnages", "team", "equipe",
		"squad", "compagnon", "pets", "pet", "familier",
	},
	roll = {
		"roll", "rolling", "rolls", "reroll", "tirage", "relancer", "relance",
		"invoquer", "invocation", "summon", "summoning", "egg", "eggs", "oeuf",
		"oeufs", "hatch", "hatching", "eclore",
	},
	upgrade = {
		"upgrade", "upgrading", "upgraded", "ameliorer", "amelioration",
		"enhance", "boost", "booster", "progression", "ameliore",
	},
	prestige = {
		"prestige", "rebirth", "renaissance", "ascend", "ascension", "reset",
	},
	raid = {
		"raid", "raids", "dungeon", "donjon", "tower", "towers", "tour", "tours",
	},
	potion = {
		"potion", "potions", "buff", "buffs", "elixir", "elixirs",
	},
	luck = {
		"luck", "chance", "odds", "fortune", "clover", "trefle", "probability",
		"probabilite",
	},
	event = {
		"event", "evenement", "storm", "tempete", "seasonal", "saison",
	},
	webhook = {
		"webhook", "webhooks", "discord", "alerte", "alertes", "notification",
		"notifications",
	},
	reward = {
		"reward", "rewards", "recompense", "recompenses", "daily", "quotidien",
		"quotidienne", "gift", "cadeau", "gifts", "free", "gratuit", "claim",
		"claims", "reclamer", "recuperer", "collecter",
	},
	config = {
		"config", "configuration", "settings", "parametres", "reglages",
		"sauvegarde", "save", "sauvegarder", "profil", "profiles",
	},
	code = {
		"code", "script", "snippet", "exemple", "exemples", "programme",
		"fonction", "module", "bout", "bouts", "extraits",
	},
	feature = {
		"feature", "features", "fonctionnalite", "fonctionnalites", "fonction",
		"fonctions", "truc", "astuce", "option", "options", "capabilities",
		"capacites",
	},
	money = {
		"gold", "argent", "monnaie", "currency", "devise", "gem", "gems",
		"gemme", "gemmes", "cristal", "crystal", "coins", "coin", "money",
		"ticket", "tickets", "billets",
	},
	stats = {
		"stats", "statistiques", "statistique", "combien", "total", "nombre",
		"count", "category", "categories", "categorie",
	},
	time = {
		"heure", "time", "date", "jour", "aujourd", "clock", "horloge", "midi",
	},
	damage = {
		"damage", "degat", "degats", "dps", "health", "sante", "vie", "defense",
		"bouclier", "shield", "power", "puissance",
	},
	speed = {
		"speed", "vitesse", "rapide", "rapidement", "fast", "vite", "lent",
		"slow", "delay", "delai", "cooldown",
	},
}

local CONCEPT_REVERSE = {}
local CONCEPT_REVERSE_STEM = {}
for concept, words in pairs(CONCEPTS) do
	for _, w in ipairs(words) do
		CONCEPT_REVERSE[w] = CONCEPT_REVERSE[w] or {}
		CONCEPT_REVERSE[w][concept] = true
		local sw = stem(w)
		CONCEPT_REVERSE_STEM[sw] = CONCEPT_REVERSE_STEM[sw] or {}
		CONCEPT_REVERSE_STEM[sw][concept] = true
	end
end

local SYNONYMS_REVERSE = {}
for frTok, enTok in pairs(SYNONYMS or {}) do
	if not SYNONYMS_REVERSE[enTok] then
		SYNONYMS_REVERSE[enTok] = frTok
	end
end

local function conceptsOfToken(tok)
	local out = {}
	local byWord = CONCEPT_REVERSE[tok]
	if byWord then
		for c in pairs(byWord) do out[c] = true end
	end
	local byStem = CONCEPT_REVERSE_STEM[stem(tok)]
	if byStem then
		for c in pairs(byStem) do out[c] = true end
	end
	return out
end

-- Smart semantic search over KNOWLEDGE --------------------------------------
function Brain.smartSearch(query, limit)
	local normTxt = Brain.normalize(tostring(query or ""))
	local toks = Brain.tokensOf(normTxt)
	local candidates = {}
	local function addCandidate(word)
		candidates[stem(word)] = true
	end
	for _, tok in ipairs(toks) do
		addCandidate(tok)
		local en = SYNONYMS and SYNONYMS[tok]
		if en then addCandidate(en) end
		local frWord = SYNONYMS_REVERSE[tok]
		if frWord then addCandidate(frWord) end
		for cname in pairs(conceptsOfToken(tok)) do
			for _, w in ipairs(CONCEPTS[cname] or {}) do
				addCandidate(w)
			end
		end
	end
	local results = {}
	for _, e in ipairs(KNOWLEDGE or {}) do
		local hayStems = stemSetOf(kbHaystack(e))
		local nameStems = stemSetOf((e.n or "") .. " " .. (e.g or "") .. " " .. (e.c or ""))
		local score = 0
		for cs in pairs(candidates) do
			if hayStems[cs] then score += 1 end
			if nameStems[cs] then score += 1 end
		end
		local nn = Brain.normalize(e.n or "")
		if nn ~= "" and #nn >= 4 and string.find(normTxt, nn, 1, true) then
			score += 3
		end
		if score >= 2 then
			table.insert(results, { entry = e, score = score })
		end
	end
	table.sort(results, function(x, y) return x.score > y.score end)
	local res = {}
	for i = 1, math.min(limit or 3, #results) do
		res[i] = results[i]
	end
	return res, #results
end

function Brain.smartPlan(raw, fr)
	local hits, total = Brain.smartSearch(raw, 3)
	local lines = {}
	if #hits == 0 then
		table.insert(lines, fr
			and "Je n'ai rien trouvé de concret pour ce sujet précis. Essaie avec des synonymes : farm/grind, vendre/sell, stuff/équipement, téléporter/tp..."
			or "I found nothing concrete for that exact topic. Try synonyms: farm/grind, sell/vendre, stuff/gear, teleport/tp...")
		return table.concat(lines, "\n")
	end
	table.insert(lines, fr
		and string.format("Voici ce que la base embarquée connaît sur ce sujet (%d fiches liées) :", total)
		or string.format("Here is what the embedded base knows about that topic (%d related entries):", total))
	local stepNo = 0
	for hi, hit in ipairs(hits) do
		local e = hit.entry
		table.insert(lines, "")
		table.insert(lines, string.format("%d) %s — %s (%s)", hi, e.n, e.g, e.c))
		if e.d and e.d ~= "" then
			table.insert(lines, "   " .. e.d)
		end
		for _, step in ipairs(e.s or {}) do
			stepNo += 1
			table.insert(lines, string.format("   %d. %s", stepNo, step))
		end
	end
	table.insert(lines, "")
	table.insert(lines, fr
		and "Astuce : dis « active l'auto farm » pour farmer automatiquement sur place."
		or "Tip: say 'start auto farm' to farm automatically right here.")
	return table.concat(lines, "\n")
end

-- Smart Auto Farm (universal, GUI/input based, fully guarded) -----------------
local farmState = {
	enabled = false,
	mode = (type(settings) == "table" and settings.farmMode) or "Click",
	interval = (type(settings) == "table" and tonumber(settings.farmInterval)) or 0.6,
	target = (type(settings) == "table" and settings.farmTarget) or "",
	key = (type(settings) == "table" and settings.farmKey) or "F",
	clicks = 0,
	lastAction = "-",
	startedAt = 0,
}
local farmLoopStarted = false
local farmStatusUpdaters = {}
local farmToggleHandle = nil

local function saveFarmSettings()
	if type(settings) ~= "table" then return end
	settings.farmMode = farmState.mode
	settings.farmInterval = farmState.interval
	settings.farmTarget = farmState.target
	settings.farmKey = farmState.key
	pcall(saveSettings)
end

local function farmStatusText(fr)
	local stateTxt = farmState.enabled
		and (fr and "ACTIF" or "RUNNING")
		or (fr and "arrêté" or "stopped")
	local uptime = farmState.enabled and math.max(0, os.time() - (farmState.startedAt or os.time())) or 0
	if fr then
		return string.format(
			"Auto Farm %s · mode %s · toutes les %.2fs · clics %d · dernière action %s · uptime %ds\nKey: %s · Cible bouton: %s",
			stateTxt, farmState.mode, farmState.interval, farmState.clicks,
			tostring(farmState.lastAction), uptime, tostring(farmState.key),
			farmState.target ~= "" and farmState.target or "(mode Click/Key)")
	end
	return string.format(
		"Auto Farm %s · mode %s · every %.2fs · clicks %d · last action %s · uptime %ds\nKey: %s · Button target: %s",
		stateTxt, farmState.mode, farmState.interval, farmState.clicks,
		tostring(farmState.lastAction), uptime, tostring(farmState.key),
		farmState.target ~= "" and farmState.target or "(Click/Key mode)")
end

local function refreshFarmUI()
	for _, fn in ipairs(farmStatusUpdaters) do
		pcall(fn)
	end
	if farmToggleHandle then
		pcall(function()
			if farmToggleHandle.SetSilent then
				farmToggleHandle:SetSilent(farmState.enabled)
			elseif farmToggleHandle.SetValue then
				farmToggleHandle:SetValue(farmState.enabled)
			end
		end)
	end
end

local function farmTick()
	if not farmState.enabled then return false end
	local acted = false
	local mode = farmState.mode
	if mode == "Key" then
		if VU and VU.SendKeyEvent and Enum and Enum.KeyCode then
			local keyEnum = Enum.KeyCode[farmState.key]
			if keyEnum then
				pcall(function()
					VU:SendKeyEvent(true, keyEnum, false, game)
				end)
				if type(task) == "table" and task.wait then task.wait(0.05) end
				pcall(function()
					VU:SendKeyEvent(false, keyEnum, false, game)
				end)
				acted = true
			end
		end
	elseif mode == "Button" then
		local targetNorm = Brain.normalize(farmState.target or "")
		if targetNorm ~= "" and LocalPlayer and LocalPlayer.PlayerGui then
			pcall(function()
				for _, inst in ipairs(LocalPlayer.PlayerGui:GetDescendants()) do
					if inst:IsA("GuiButton") then
						local label = Brain.normalize(tostring(inst.Text or "") .. " " .. tostring(inst.Name or ""))
						if string.find(label, targetNorm, 1, true)
							and inst.AbsoluteSize.X > 0 and inst.AbsoluteSize.Y > 0
							and inst.Visible then
							local center = inst.AbsolutePosition + inst.AbsoluteSize / 2
							if VU and VU.ClickButton1 then
								VU:ClickButton1(center)
								acted = true
								farmState.lastAction = "button: " .. tostring(inst.Name)
							end
							break
						end
					end
				end
			end)
		end
	else -- Click
		if VU and VU.ClickButton1 then
			local center = Vector2.new(400, 300)
			pcall(function()
				local cam = workspace and workspace.CurrentCamera
				local vp = cam and cam.ViewportSize
				if vp then
					center = Vector2.new(vp.X / 2, vp.Y / 2)
				end
				VU:ClickButton1(center)
			end)
			acted = true
		end
	end
	if acted then
		farmState.clicks += 1
		if farmState.lastAction == "-" or mode ~= "Button" then
			farmState.lastAction = tostring(os.date("%H:%M:%S"))
		end
	end
	return acted
end

local function setFarmEnabled(on)
	farmState.enabled = on == true
	if farmState.enabled then
		farmState.startedAt = os.time()
	end
	if farmState.enabled and not farmLoopStarted and VU ~= nil then
		farmLoopStarted = true
		if type(task) == "table" and task.spawn then
			task.spawn(function()
				while running ~= false do
					if farmState.enabled then
						pcall(farmTick)
					end
					if type(task) == "table" and task.wait then
						task.wait(math.max(0.05, tonumber(farmState.interval) or 0.6))
					else
						break
					end
				end
				farmLoopStarted = false
			end)
		end
	end
	refreshFarmUI()
	return farmState.enabled
end

Brain.farmState = farmState
Brain.setFarmEnabled = setFarmEnabled
Brain.farmStatusText = farmStatusText

-- Word-number calculator ---------------------------------------------------------
local NUMWORDS = {
	zero = 0, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6,
	seven = 7, eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12,
	thirteen = 13, fourteen = 14, fifteen = 15, sixteen = 16, seventeen = 17,
	eighteen = 18, nineteen = 19, twenty = 20, thirty = 30, forty = 40,
	fifty = 50, sixty = 60, seventy = 70, eighty = 80, ninety = 90,
	un = 1, une = 1, deux = 2, trois = 3, quatre = 4, cinq = 5, sept = 7,
	huit = 8, neuf = 9, dix = 10, onze = 11, douze = 12, treize = 13,
	quatorze = 14, quinze = 15, seize = 16, vingt = 20, trente = 30,
	quarante = 40, cinquante = 50, soixante = 60,
}
local NUM_SKIP = {
	combien = true, how = true, much = true, is = true, font = true, fait = true,
	que = true, est = true, le = true, la = true, les = true, de = true,
	des = true, du = true, au = true, aux = true, vaut = true, equals = true,
	equal = true, egal = true, egale = true, donne = true, what = true,
	par = true, by = true, s = true, calculate = true, calculer = true,
	compute = true, y = true, a = true, il = true, elle = true, result = true,
	resultat = true, ca = true,
}
local NUM_OPS = {
	fois = "*", times = "*", multiplie = "*", multipliepar = "*",
	plus = "+", add = "+", moins = "-", minus = "-", divise = "/",
	divided = "/", sur = "/",
}

local function wordNumberExpr(rawText)
	local norm = Brain.normalize(tostring(rawText or ""))
	local toks = Brain.tokensOf(norm)
	local parts = {}
	local sawNumber, sawOp = false, false
	for _, tok in ipairs(toks) do
		if NUMWORDS[tok] ~= nil then
			table.insert(parts, tostring(NUMWORDS[tok]))
			sawNumber = true
		elseif tok == "hundred" or tok == "cent" then
			if #parts > 0 and tonumber(parts[#parts]) then
				parts[#parts] = tostring(tonumber(parts[#parts]) * 100)
				sawNumber = true
			end
		elseif tok == "thousand" or tok == "mille" then
			if #parts > 0 and tonumber(parts[#parts]) then
				parts[#parts] = tostring(tonumber(parts[#parts]) * 1000)
				sawNumber = true
			end
		elseif NUM_OPS[tok] then
			table.insert(parts, NUM_OPS[tok])
			sawOp = true
		elseif NUM_SKIP[tok] then
			-- filler word, ignored
		elseif tonumber(tok) ~= nil then
			table.insert(parts, tok)
			sawNumber = true
		else
			return nil
		end
	end
	if not sawNumber or not sawOp or #parts < 3 then return nil end
	return table.concat(parts, " ")
end

-- Farm intent detection ------------------------------------------------------------
local FARM_STEMS = {}
for _, w in ipairs(CONCEPTS.farm) do
	FARM_STEMS[stem(w)] = true
end
local ON_VERBS = {
	active = true, activer = true, demarre = true, demarrer = true, lance = true,
	lancer = true, start = true, enable = true, go = true,
	launch = true, run = true, demarrez = true,
}
local OFF_VERBS = {
	arrete = true, arreter = true, stop = true, desactive = true, desactiver = true,
	coupe = true, couper = true, pause = true, eteins = true, eteindre = true,
	off = true, arretez = true,
}
local HOW_WORDS = {
	comment = true, how = true, moyen = true, moyens = true, best = true,
	meilleur = true, meilleure = true, facon = true, methode = true,
	astuce = true, tips = true, rapidement = true, vite = true, fast = true,
	quick = true, efficace = true, efficacite = true, marche = true,
	fonctionne = true, explique = true, explain = true,
}

local function detectFarmIntent(set, norm)
	local hasFarm = false
	for tok in pairs(set) do
		if FARM_STEMS[stem(tok)] or CONCEPT_REVERSE[tok] then
			local cs = conceptsOfToken(tok)
			if cs.farm then hasFarm = true end
		end
		if FARM_STEMS[stem(tok)] then hasFarm = true end
	end
	if set["autofarm"] or string.find(norm, "auto farm", 1, true) then
		hasFarm = true
	end
	if not hasFarm then return nil end
	local hasOn, hasOff, hasHow = false, false, false
	for tok in pairs(set) do
		if ON_VERBS[tok] then hasOn = true end
		if OFF_VERBS[tok] then hasOff = true end
		if HOW_WORDS[tok] then hasHow = true end
	end
	if hasOff then return "off" end
	if hasOn then return "on" end
	local tokenCount = 0
	for _ in pairs(set) do tokenCount += 1 end
	if hasHow or tokenCount >= 4 then return "how" end
	return "status"
end

-- Smart wrapper (v2) around the deep wrapper -----------------------------------------
local function isFrSmart(norm, set)
	if detectFr(norm) then return true end
	if set["l"] or set["d"] or set["combien"] or set["quel"] or set["quelle"]
		or set["quoi"] or set["quels"] or set["quelles"] or set["le"] or set["la"] then
		return true
	end
	return false
end

local prevReplyV2 = Brain.reply
function Brain.reply(raw, ctx)
	ctx = ctx or {}
	local rawText = tostring(raw or "")
	local norm = Brain.normalize(rawText)
	local setEarly = tokenSetOf(norm)
	local fr = isFrSmart(norm, setEarly)
	local set = tokenSetOf(norm)
	local function deep(text, tag)
		return { text = text, trace = { "intent=smart", "source=" .. tostring(tag or "brain-v2") } }
	end

	local farmIntent = detectFarmIntent(set, norm)
	if farmIntent == "on" then
		setFarmEnabled(true)
		return deep(
			(fr and "Auto Farm activé. Mode " or "Auto Farm enabled. Mode ")
				.. farmState.mode .. (fr and ", toutes les " or ", every ")
				.. string.format("%.2fs", farmState.interval)
				.. (fr and ".\n" .. farmStatusText(true)
					.. "\nRègle le mode (Click/Key/Button), l'intervalle et la cible dans Tools → Smart Auto Farm. Dis « arrête l'auto farm » pour stopper."
					or ".\n" .. farmStatusText(false)
					.. "\nTweak mode (Click/Key/Button), interval and target in Tools → Smart Auto Farm. Say 'stop auto farm' to halt."),
			"autofarm-on")
	elseif farmIntent == "off" then
		setFarmEnabled(false)
		return deep(
			fr and ("Auto Farm arrêté après " .. farmState.clicks .. " clics. " .. farmStatusText(true))
				or ("Auto Farm stopped after " .. farmState.clicks .. " clicks. " .. farmStatusText(false)),
			"autofarm-off")
	elseif farmIntent == "how" then
		return deep(Brain.smartPlan(rawText, fr), "farm-how")
	elseif farmIntent == "status" then
		return deep(farmStatusText(fr), "farm-status")
	end

	-- Word-number calc preempts the older KB rescue (which would answer nonsense).
	local wantsCalcEarly = string.find(norm, "combien", 1, true) or string.find(norm, "how much", 1, true)
		or string.sub(norm, 1, 7) == "what is" or setEarly["fois"] or setEarly["times"]
		or setEarly["divise"] or setEarly["multiplie"]
	if wantsCalcEarly then
		local exprEarly = wordNumberExpr(rawText)
		if exprEarly then
			local okEarly, valueEarly = pcall(Brain.evalCalc, exprEarly)
			if okEarly and type(valueEarly) == "number" then
				return deep(rawText .. " = " .. tostring(valueEarly), "word-calc")
			end
		end
	end

	local reply = prevReplyV2(raw, ctx)

	local fellBack = false
	for _, t in ipairs(reply.trace or {}) do
		if string.find(tostring(t), "intent=fallback", 1, true) then fellBack = true end
	end
	if not fellBack then return reply end
	if reply.action then return reply end

	-- Rescue 1: numbers written as words ("combien font douze fois huit")
	local wantsCalc = string.find(norm, "combien", 1, true) or string.find(norm, "how much", 1, true)
		or string.sub(norm, 1, 7) == "what is" or set["fois"] or set["times"]
		or set["divise"] or set["multiplie"]
	if wantsCalc then
		local expr = wordNumberExpr(rawText)
		if expr then
			local ok, value = pcall(Brain.evalCalc, expr)
			if ok and type(value) == "number" then
				return deep(rawText .. " = " .. tostring(value), "word-calc")
			end
		end
	end

	-- Rescue 2: time / date questions
	if set["heure"] or set["time"] or set["date"] or set["horloge"] or set["clock"] then
		local now = os.date("*t")
		local stamp = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
		local day = string.format("%04d-%02d-%02d", now.year, now.month, now.day)
		return deep(
			fr and ("Il est " .. stamp .. " (aujourd'hui : " .. day .. ").")
				or ("It is " .. stamp .. " (today: " .. day .. ")."),
			"time")
	end

	-- Rescue 3: identity questions
	if string.find(norm, "qui es tu", 1, true) or string.find(norm, "who are you", 1, true)
		or string.find(norm, "ton nom", 1, true) or string.find(norm, "your name", 1, true)
		or string.find(norm, "comment tu t", 1, true) then
		return deep(
			fr and "Je suis Nova, l'IA embarquée de Nova Core : 100% locale, aucune API. Je connais les 6 jeux du registry, leurs 111 fonctionnalités, et je peux lancer un Auto Farm (« active l'auto farm »)."
				or "I am Nova, the embedded AI of Nova Core: 100% local, no API calls. I know the 6 registry games and their 111 features, and I can run an Auto Farm ('start auto farm').",
			"identity")
	end

	-- Rescue 4: smart semantic search (stems + concepts + synonyms)
	if not (set["heure"] or set["time"]) then
		local hits, total = Brain.smartSearch(rawText, 3)
		if #hits > 0 then
			local lines = {
				fr and string.format("J'ai compris l'idée derrière ta question — la base donne %d piste(s) pertinente(s) :", total)
					or string.format("I understood the idea behind your question — the base gives %d relevant lead(s):", total),
			}
			for _, hit in ipairs(hits) do
				local e = hit.entry
				table.insert(lines, "")
				table.insert(lines, string.format("- %s · %s (%s) — %s", e.n, e.g, e.c, e.d or ""))
				local steps = e.s or {}
				if steps[1] then
					table.insert(lines, "  → " .. steps[1])
				end
			end
			table.insert(lines, "")
			table.insert(lines, fr
				and "Reformule avec « deep plan pour <sujet> » pour le plan complet, ou « active l'auto farm » pour farmer."
				or "Rephrase with 'deep plan for <topic>' for the full plan, or 'start auto farm' to farm.")
			return deep(table.concat(lines, "\n"), "smart-rescue")
		end
	end

	return reply
end

-- <<FARMUI-START>>
-- Smart Auto Farm UI section (Tools tab) ---------------------------------------------
local farmSection = toolsTab:Section({ Title = "Smart Auto Farm" })
local farmStatusPara = farmSection:Paragraph({
	Title = "Auto Farm status",
	Text = farmStatusText(false),
})
table.insert(farmStatusUpdaters, function()
	farmStatusPara:SetText(farmStatusText(false))
end)

farmToggleHandle = farmSection:Toggle({
	Text = "Enable Auto Farm",
	Desc = "Brain-driven universal farm: clicks, key presses or GUI button clicks.",
	Default = farmState.enabled,
	Callback = function(value)
		setFarmEnabled(value == true)
		notify("Nova Core", farmState.enabled and "Auto Farm enabled." or "Auto Farm stopped.", farmState.enabled and "success" or "info")
	end,
})

farmSection:Dropdown({
	Text = "Mode",
	Options = {
		{ code = "Click", label = "Click (screen center)" },
		{ code = "Key", label = "Key press" },
		{ code = "Button", label = "GUI button by text" },
	},
	Default = farmState.mode,
	Callback = function(value)
		farmState.mode = tostring(value)
		saveFarmSettings()
		refreshFarmUI()
	end,
})

farmSection:Slider({
	Text = "Interval",
	Min = 0.1,
	Max = 5,
	Step = 0.1,
	Default = tonumber(farmState.interval) or 0.6,
	Suffix = " s",
	Callback = function(value)
		farmState.interval = tonumber(value) or 0.6
		saveFarmSettings()
		refreshFarmUI()
	end,
})

farmSection:Input({
	Text = "Button text (Button mode)",
	Placeholder = "e.g. Collect, Claim, Farm...",
	Width = 420,
	Callback = function(value)
		farmState.target = tostring(value or "")
		saveFarmSettings()
		refreshFarmUI()
	end,
	Finished = function(value, _enter)
		farmState.target = tostring(value or "")
		saveFarmSettings()
		refreshFarmUI()
	end,
})

farmSection:Input({
	Text = "Key (Key mode)",
	Placeholder = "Single letter, e.g. F or E",
	Width = 420,
	Callback = function(value)
		local k = string.upper(string.sub(tostring(value or ""), 1, 1))
		if k ~= "" then
			farmState.key = k
			saveFarmSettings()
			refreshFarmUI()
		end
	end,
	Finished = function(value, _enter)
		local k = string.upper(string.sub(tostring(value or ""), 1, 1))
		if k ~= "" then
			farmState.key = k
			saveFarmSettings()
			refreshFarmUI()
		end
	end,
})

farmSection:Button({
	Text = "Refresh status",
	Callback = function()
		refreshFarmUI()
	end,
})
farmSection:Button({
	Text = "Start Auto Farm via Brain chat",
	Style = "Primary",
	Callback = function()
		local ok, r = pcall(function()
			return Brain.reply("active l'auto farm", brainCtx())
		end)
		if ok and type(r) == "table" and r.text then
			appendBot(r.text)
		else
			setFarmEnabled(true)
		end
		refreshFarmUI()
	end,
})
farmSection:Button({
	Text = "Stop Auto Farm",
	Callback = function()
		setFarmEnabled(false)
		notify("Nova Core", "Auto Farm stopped after " .. farmState.clicks .. " clicks.", "info")
	end,
})
farmSection:Paragraph({
	Title = "How the Brain farms",
	Text = "Chat commands: 'active l'auto farm', 'démarre le farming', 'arrête le farm'.\nAsk 'comment je farm les potions ?' and Nova builds a plan from the embedded base.\nModes: Click = center of screen, Key = VirtualUser key press, Button = finds a visible GUI button containing your text and clicks it.",
})
refreshFarmUI()

-- ======================================================================
-- NOVA CORE — Script Forge (Brain v3)
-- "fais un auto farm kill all" -> Nova analyses the goal, checks the
-- embedded knowledge base, then WRITES a complete ready-to-run Lua
-- script and drops it into the Code Lab (Reply.code mechanism).
--
-- Generated scripts target your OWN game / NPCs (Roblox Studio): they
-- use normal public APIs (Humanoid:TakeDamage, Humanoid.Health,
-- CFrame on your own character, VirtualUser input). The Forge never
-- enumerates or fires live game remotes of third-party games.
-- ======================================================================

local FORGE_VERBS = {
	fais = true, faire = true, genere = true, generer = true, make = true,
	create = true, code = true, coder = true, forge = true, ecris = true,
	write = true, build = true, programme = true, developpe = true,
	cree = true, donne = true, give = true,
}
local KILL_WORDS = {
	kill = true, kills = true, killing = true, killall = true, tuer = true,
	tue = true, tues = true, massacre = true, exterminer = true,
	extermine = true, assassiner = true, oneshot = true,
}
local DAMAGE_WORDS = {
	damage = true, degat = true, degats = true, hurt = true, blesser = true,
}
local COLLECT_WORDS = {
	collect = true, collecte = true, ramasse = true, ramasser = true,
	recolte = true, recolter = true, loot = true, ramene = true,
}
local HEAL_WORDS = {
	heal = true, healing = true, soin = true, soigne = true, soigner = true,
	regen = true, regeneration = true, hp = true,
}
local SPEED_WORDS = {
	speed = true, vitesse = true, rapide = true, vite = true, fast = true,
	walk = true, cours = true, courir = true,
}
local COLLECT_STOP = {
	les = true, des = true, du = true, de = true, la = true, le = true,
	un = true, une = true, the = true, a = true, all = true, tous = true,
	toutes = true, chaque = true, every = true,
}

local function forgeSetHas(set, words)
	for w in pairs(words) do
		if set[w] then return true end
	end
	return false
end

local function forgeHasFarmConcept(set)
	for tok in pairs(set) do
		if conceptsOfToken(tok).farm then return true end
	end
	return false
end

local function extractDamage(rawText, norm)
	if string.find(norm, "oneshot", 1, true) or string.find(norm, "one shot", 1, true) then
		return 999999
	end
	for num in string.gmatch(tostring(rawText), "%d+") do
		local n = tonumber(num)
		if n and n >= 1 and n <= 1000000000 then
			return n
		end
	end
	return 25
end

local function extractCollectPattern(tokens)
	for i, tok in ipairs(tokens) do
		if COLLECT_WORDS[tok] then
			for j = i + 1, #tokens do
				local cand = tokens[j]
				if #cand >= 3 and not COLLECT_STOP[cand] then
					return cand
				end
			end
		end
	end
	return "Coin"
end

local function extractKey(tokens, fallback)
	for i, tok in ipairs(tokens) do
		if tok == "touche" or tok == "key" or tok == "press" then
			local nxt = tokens[i + 1]
			if nxt and #nxt == 1 then
				return string.upper(nxt)
			end
		end
	end
	return fallback or "F"
end

local function subst(template, replacements)
	local out = template
	for token, value in pairs(replacements) do
		out = string.gsub(out, "%%" .. token .. "%%", function()
			return tostring(value)
		end)
	end
	return out
end

-- Script templates (self-contained: runnable from the Code Lab) -------
local TEMPLATE_KILL_ALL = [==[--[[ Nova Forge — Kill All NPCs
Pour ton jeu Studio / tes NPCs. Boucle: trouve tous les Humanoid (sauf toi),
applique TakeDamage. Stop: getgenv().ForgeKillAll.stop = true ]]
local DAMAGE = %DAMAGE%
local INTERVAL = 0.25

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeKillAll = flag

local function isTarget(hum)
	local char = hum.Parent
	if not char or not char:IsA("Model") then return false end
	if char == localPlayer.Character then return false end
	return hum.Health > 0
end

task.spawn(function()
	while not flag.stop do
		local n = 0
		for _, desc in ipairs(workspace:GetDescendants()) do
			if desc:IsA("Humanoid") and isTarget(desc) then
				desc:TakeDamage(DAMAGE)
				n += 1
			end
		end
		print("[Forge] Kill All: " .. n .. " NPCs touchés")
		task.wait(INTERVAL)
	end
	print("[Forge] Kill All arrêté")
end)]==]

local TEMPLATE_KILL_FARM = [==[--[[ Nova Forge — Auto Farm Kill
Pour ton jeu Studio / tes NPCs. Boucle: vise le NPC le plus proche, (option) se place
à côté de lui, applique TakeDamage, puis recommence. Stop: getgenv().ForgeFarm.stop = true ]]
local DAMAGE = %DAMAGE%
local INTERVAL = 0.3
local MOVE_TO_TARGET = true -- true = ton perso se déplace vers le NPC (Studio)

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeFarm = flag

local function nearestNPC()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local best, bestDist = nil, math.huge
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("Humanoid") and desc.Health > 0 and desc.Parent
			and desc.Parent:IsA("Model") and desc.Parent ~= char then
			local npcRoot = desc.Parent:FindFirstChild("HumanoidRootPart")
			if npcRoot then
				local dist = (npcRoot.Position - root.Position).Magnitude
				if dist < bestDist then
					best, bestDist = desc, dist
				end
			end
		end
	end
	return best
end

task.spawn(function()
	while not flag.stop do
		local hum = nearestNPC()
		if hum then
			local char = localPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local npcRoot = hum.Parent:FindFirstChild("HumanoidRootPart")
			if MOVE_TO_TARGET and root and npcRoot then
				root.CFrame = CFrame.new(npcRoot.Position + Vector3.new(0, 3, 4))
			end
			hum:TakeDamage(DAMAGE)
			print("[Forge] Farm Kill: " .. tostring(hum.Parent.Name) .. " -" .. DAMAGE .. " HP (" .. math.floor(hum.Health) .. " restants)")
		end
		task.wait(INTERVAL)
	end
	print("[Forge] Auto Farm Kill arrêté")
end)]==]

local TEMPLATE_COLLECT = [==[--[[ Nova Forge — Auto Collect
Pour ton jeu Studio. Boucle: trouve les objets (BasePart) dont le nom contient
"%PATTERN%", déplace ton perso dessus. Stop: getgenv().ForgeCollect.stop = true ]]
local PATTERN = "%PATTERN%"
local INTERVAL = 0.15

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeCollect = flag

task.spawn(function()
	while not flag.stop do
		local char = localPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local n = 0
			for _, desc in ipairs(workspace:GetDescendants()) do
				if desc:IsA("BasePart")
					and string.find(string.lower(desc.Name), string.lower(PATTERN), 1, true) then
					root.CFrame = CFrame.new(desc.Position + Vector3.new(0, 3, 0))
					n += 1
					task.wait(INTERVAL)
				end
			end
			if n > 0 then
				print("[Forge] Collect: " .. n .. " objets traités")
			end
		end
		task.wait(0.5)
	end
	print("[Forge] Auto Collect arrêté")
end)]==]

local TEMPLATE_HEAL = [==[--[[ Nova Forge — Auto Heal
Pour ton jeu Studio / ton perso. Boucle: regen ta vie. Stop: getgenv().ForgeHeal.stop = true ]]
local HEAL_AMOUNT = 10
local INTERVAL = 0.5

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeHeal = flag

task.spawn(function()
	while not flag.stop do
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
			hum.Health = math.min(hum.MaxHealth, hum.Health + HEAL_AMOUNT)
		end
		task.wait(INTERVAL)
	end
	print("[Forge] Auto Heal arrêté")
end)]==]

local TEMPLATE_SPEED = [==[--[[ Nova Forge — Speed Boost
Pour ton jeu Studio / ton perso. Stop: getgenv().ForgeSpeed.stop = true ]]
local SPEED = 50
local JUMP = 75

local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeSpeed = flag

task.spawn(function()
	while not flag.stop do
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = SPEED
			hum.JumpPower = JUMP
		end
		task.wait(0.5)
	end
	print("[Forge] Speed Boost arrêté")
end)]==]

local TEMPLATE_GENERIC_FARM = [==[--[[ Nova Forge — Auto Farm générique (entrées client)
Boucle: clique au centre de l'écran (ou cherche un bouton GUI contenant le texte).
Stop: getgenv().ForgeGeneric.stop = true ]]
local INTERVAL = 0.6
local BUTTON_TEXT = "" -- ex: "Collect" ; vide = clic au centre

local VirtualUser = game:GetService("VirtualUser")
local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local flag = { stop = false }
getgenv().ForgeGeneric = flag

local function clickButtonByText(text)
	local pg = localPlayer and localPlayer.PlayerGui
	if not pg or text == "" then return false end
	for _, inst in ipairs(pg:GetDescendants()) do
		if inst:IsA("GuiButton") and inst.Visible and inst.AbsoluteSize.X > 0 then
			local label = string.lower(tostring(inst.Text or "") .. " " .. tostring(inst.Name or ""))
			if string.find(label, string.lower(text), 1, true) then
				VirtualUser:ClickButton1(inst.AbsolutePosition + inst.AbsoluteSize / 2)
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	while not flag.stop do
		local done = false
		if BUTTON_TEXT ~= "" then
			done = clickButtonByText(BUTTON_TEXT)
		end
		if not done then
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize
			local center = vp and Vector2.new(vp.X / 2, vp.Y / 2) or Vector2.new(400, 300)
			VirtualUser:ClickButton1(center)
		end
		task.wait(INTERVAL)
	end
	print("[Forge] Auto Farm générique arrêté")
end)]==]

local function kbHint(rawText)
	local ok, hits = pcall(Brain.smartSearch, rawText, 1)
	if ok and type(hits) == "table" and hits[1] and hits[1].entry then
		local e = hits[1].entry
		return string.format("KB liée : %s (%s, %s).", e.n, e.g, e.c)
	end
	return nil
end

-- Forge: goal analysis -> complete script --------------------------------------
function Brain.forgeScript(rawText)
	local norm = Brain.normalize(tostring(rawText or ""))
	local tokens = Brain.tokensOf(norm)
	local set = tokenSetOf(norm)
	local fr = isFrSmart(norm, set) or set["fais"] or set["genere"] or set["tue"]
		or set["tuer"] or set["ramasse"] or set["ramasser"] or set["soin"]

	local hasScriptWord = false
	for tok in pairs(set) do
		if tok == "script" or tok == "scripts" or conceptsOfToken(tok).code then
			hasScriptWord = true
		end
	end
	local hasForgeVerb = forgeSetHas(set, FORGE_VERBS)
	local killGoal = forgeSetHas(set, KILL_WORDS)
		or (forgeSetHas(set, DAMAGE_WORDS)
			and (set["all"] or set["tous"] or set["toutes"] or set["monsters"]
				or set["monstres"] or set["npc"] or set["npcs"] or set["mobs"]))
	local collectGoal = forgeSetHas(set, COLLECT_WORDS)
	local healGoal = forgeSetHas(set, HEAL_WORDS)
	local speedGoal = forgeSetHas(set, SPEED_WORDS)
		and (set["script"] or hasForgeVerb or set["vitesse"] or set["speed"])
	local farmGoal = forgeHasFarmConcept(set)
		or set["autofarm"] or string.find(norm, "auto farm", 1, true)

	local goal = nil
	if killGoal and farmGoal then
		goal = "killfarm"
	elseif killGoal then
		goal = "killall"
	elseif collectGoal then
		goal = "collect"
	elseif healGoal then
		goal = "heal"
	elseif speedGoal then
		goal = "speed"
	elseif farmGoal then
		goal = "genericfarm"
	end
	if not goal then return nil end

	local trigger = killGoal or collectGoal or healGoal
		or (hasScriptWord and hasForgeVerb)
		or (hasScriptWord and goal ~= nil)
		or (hasForgeVerb and farmGoal)
	if not trigger then return nil end

	local damage = extractDamage(rawText, norm)
	local code = nil
	if goal == "killall" then
		code = subst(TEMPLATE_KILL_ALL, { DAMAGE = damage })
	elseif goal == "killfarm" then
		code = subst(TEMPLATE_KILL_FARM, { DAMAGE = damage })
	elseif goal == "collect" then
		code = subst(TEMPLATE_COLLECT, { PATTERN = extractCollectPattern(tokens) })
	elseif goal == "heal" then
		code = TEMPLATE_HEAL
	elseif goal == "speed" then
		code = TEMPLATE_SPEED
	else
		code = TEMPLATE_GENERIC_FARM
	end

	local goalFr = {
		killall = "Kill All NPCs",
		killfarm = "Auto Farm Kill (cible la plus proche)",
		collect = "Auto Collect",
		heal = "Auto Heal",
		speed = "Speed Boost",
		genericfarm = "Auto Farm générique",
	}
	local goalEn = {
		killall = "Kill All NPCs",
		killfarm = "Auto Farm Kill (nearest target)",
		collect = "Auto Collect",
		heal = "Auto Heal",
		speed = "Speed Boost",
		genericfarm = "Generic Auto Farm",
	}
	local hint = kbHint(rawText)
	local lines = {
		fr
			and string.format("Script généré : %s. Je l'ai mis dans le Code Lab (onglet AI Core) — édite la config en haut, puis Run.", goalFr[goal])
			or string.format("Generated script: %s. It is in the Code Lab (AI Core tab) — tweak the config at the top, then press Run.", goalEn[goal]),
	}
	if hint then
		table.insert(lines, hint)
	end
	table.insert(lines, fr
		and "Cible : tes NPCs / ton jeu Studio (TakeDamage). Dans un jeu des autres, ce code ne tape que les NPCs locaux ; pour le farm là-bas, dis « active l'auto farm » ou « deep plan pour <sujet> »."
		or "Target: your NPCs / your Studio game (TakeDamage). In other people's games this only hits local NPCs; to farm there, say 'start auto farm' or 'deep plan for <topic>'.")
	return {
		text = table.concat(lines, "\n"),
		code = code,
		trace = { "intent=forge", "goal=" .. goal },
	}
end

-- Wrapper v3: Forge preempts on strong creation orders ------------------------------
local prevReplyV3 = Brain.reply
function Brain.reply(raw, ctx)
	ctx = ctx or {}
	local forged = Brain.forgeScript(tostring(raw or ""))
	if forged then
		return forged
	end
	return prevReplyV3(raw, ctx)
end

-- ======================================================================
-- NOVA CORE — Learning Brain (v4)
-- Every request makes Nova stronger, locally:
--   * interactions are logged (success/fallback, concepts, vocabulary)
--   * when a failed phrasing is followed by a successful rephrase, the
--     new words are LEARNED as synonyms (merged into SYNONYMS, persisted)
--   * knowledge entries that keep answering you get boosted in ranking
--   * unknown words from failed asks are remembered as unknowns
--   * explicit teaching: "quand je dis X ca veut dire Y" / "X means Y"
--   * a Brain Level (XP) grows with use; ask "qu'as-tu appris ?"
-- Everything lives in brain_memory.json (NovaCore folder), no network.
-- ======================================================================

local LEARN_STOP = {
	le = true, la = true, les = true, de = true, des = true, du = true,
	un = true, une = true, et = true, est = true, the = true, a = true,
	an = true, ["and"] = true, ["or"] = true, is = true, are = true, je = true,
	tu = true, il = true, elle = true, on = true, que = true, qui = true,
	quoi = true, comment = true, how = true, what = true, please = true,
	stp = true, merci = true, pour = true, avec = true, dans = true,
	sur = true, au = true, aux = true, ce = true, cet = true, cette = true,
	mon = true, ton = true, son = true, mes = true, tes = true, my = true,
	your = true, me = true, moi = true, toi = true, dis = true, dit = true,
	say = true, tell = true, fais = true, faire = true, veux = true,
	veut = true, want = true, need = true, faut = true,
}

local function learnStore(ctx)
	if ctx and type(ctx.memory) == "table" then return ctx.memory end
	if type(memory) == "table" then return memory end
	return nil
end

local function contentTokens(norm)
	local out, seen = {}, {}
	for _, tok in ipairs(Brain.tokensOf(norm)) do
		if #tok >= 3 and not LEARN_STOP[tok] and not seen[tok] then
			seen[tok] = true
			table.insert(out, tok)
		end
	end
	return out, seen
end

local function initLearnData(store)
	if type(store) ~= "table" then return nil end
	local L = store.learnData
	if type(L) ~= "table" then
		L = {
			requests = 0,
			successes = 0,
			associations = 0,
			synLearned = {},
			wordFreq = {},
			conceptBoost = {},
			goalBoost = {},
			unknowns = {},
			lastFallbackTokens = nil,
		}
		store.learnData = L
	end
	if type(L.synLearned) ~= "table" then L.synLearned = {} end
	if type(L.wordFreq) ~= "table" then L.wordFreq = {} end
	if type(L.conceptBoost) ~= "table" then L.conceptBoost = {} end
	if type(L.goalBoost) ~= "table" then L.goalBoost = {} end
	if type(L.unknowns) ~= "table" then L.unknowns = {} end
	L.requests = tonumber(L.requests) or 0
	L.successes = tonumber(L.successes) or 0
	L.associations = tonumber(L.associations) or 0
	return L
end

local function persistMemory()
	pcall(function()
		if saveMemory then saveMemory() end
	end)
end

local function countKeys(t)
	local n = 0
	for _ in pairs(t or {}) do n += 1 end
	return n
end

local function applyLearnedSynonyms(store)
	local L = initLearnData(store)
	if not L then return 0 end
	local n = 0
	for fromWord, toWord in pairs(L.synLearned) do
		SYNONYMS[fromWord] = toWord
		if not SYNONYMS_REVERSE[toWord] then
			SYNONYMS_REVERSE[toWord] = fromWord
		end
		n += 1
	end
	return n
end

local function learningXP(L)
	if not L then return 0, 1 end
	local xp = (L.requests or 0)
		+ (L.successes or 0) * 2
		+ countKeys(L.synLearned) * 3
		+ (L.associations or 0) * 5
	local level = 1 + math.floor(math.sqrt(xp) / 3)
	return xp, level
end

local function topBoosted(map, limit)
	local arr = {}
	for k, v in pairs(map or {}) do
		table.insert(arr, { k = k, v = tonumber(v) or 0 })
	end
	table.sort(arr, function(x, y) return x.v > y.v end)
	local out = {}
	for i = 1, math.min(limit or 3, #arr) do
		out[i] = arr[i]
	end
	return out
end

function Brain.learningSummary(fr, store)
	local L = initLearnData(store)
	if not L then
		return fr and "Pas encore de données d'apprentissage." or "No learning data yet."
	end
	local xp, level = learningXP(L)
	local synCount = countKeys(L.synLearned)
	local lines = {}
	if fr then
		table.insert(lines, string.format("Niveau de cerveau Nova : %d (XP %d).", level, xp))
		table.insert(lines, string.format("Demandes analysées : %d · réussies : %d · associations apprises : %d.",
			L.requests, L.successes, L.associations))
		table.insert(lines, string.format("Synonymes appris : %d.", synCount))
		local shown = 0
		for fromWord, toWord in pairs(L.synLearned) do
			if shown < 6 then
				table.insert(lines, string.format("  · %s = %s", fromWord, toWord))
				shown += 1
			end
		end
		local topConcepts = topBoosted(L.conceptBoost, 4)
		if #topConcepts > 0 then
			local parts = {}
			for _, row in ipairs(topConcepts) do
				table.insert(parts, string.format("%s(%d)", row.k, row.v))
			end
			table.insert(lines, "Concepts renforcés : " .. table.concat(parts, ", "))
		end
		local topGoals = topBoosted(L.goalBoost, 3)
		if #topGoals > 0 then
			local parts = {}
			for _, row in ipairs(topGoals) do
				table.insert(parts, string.format("%s(x%d)", row.k, row.v))
			end
			table.insert(lines, "Fiches renforcées : " .. table.concat(parts, ", "))
		end
		if #L.unknowns > 0 then
			table.insert(lines, string.format("Mots inconnus en attente : %d (ex : %s).",
				#remainingUnknowns(L), table.concat(firstUnknowns(L, 6), ", ")))
		end
		table.insert(lines, "Continue de me parler : chaque demande m'apprend quelque chose.")
	else
		table.insert(lines, string.format("Nova Brain level: %d (XP %d).", level, xp))
		table.insert(lines, string.format("Requests analysed: %d · successful: %d · learned associations: %d.",
			L.requests, L.successes, L.associations))
		table.insert(lines, string.format("Learned synonyms: %d.", synCount))
		local shown = 0
		for fromWord, toWord in pairs(L.synLearned) do
			if shown < 6 then
				table.insert(lines, string.format("  · %s = %s", fromWord, toWord))
				shown += 1
			end
		end
		local topConcepts = topBoosted(L.conceptBoost, 4)
		if #topConcepts > 0 then
			local parts = {}
			for _, row in ipairs(topConcepts) do
				table.insert(parts, string.format("%s(%d)", row.k, row.v))
			end
			table.insert(lines, "Boosted concepts: " .. table.concat(parts, ", "))
		end
		local topGoals = topBoosted(L.goalBoost, 3)
		if #topGoals > 0 then
			local parts = {}
			for _, row in ipairs(topGoals) do
				table.insert(parts, string.format("%s(x%d)", row.k, row.v))
			end
			table.insert(lines, "Boosted entries: " .. table.concat(parts, ", "))
		end
		if #L.unknowns > 0 then
			table.insert(lines, string.format("Pending unknown words: %d (e.g. %s).",
				#remainingUnknowns(L), table.concat(firstUnknowns(L, 6), ", ")))
		end
		table.insert(lines, "Keep talking to me: every request teaches me something.")
	end
	return table.concat(lines, "\n")
end

function remainingUnknowns(L)
	local out = {}
	for _, w in ipairs(L.unknowns or {}) do
		if not L.synLearned[w] then
			table.insert(out, w)
		end
	end
	return out
end

function firstUnknowns(L, limit)
	local rem = remainingUnknowns(L)
	local out = {}
	for i = 1, math.min(limit or 6, #rem) do
		out[i] = rem[i]
	end
	return out
end

Brain.applyLearnedSynonyms = function()
	return applyLearnedSynonyms(learnStore(nil))
end
Brain.learningXP = function(store)
	return learningXP(initLearnData(store or learnStore(nil)))
end

-- Ranking boost: entries that keep answering you rise to the top -----------
local prevSmartSearch = Brain.smartSearch
function Brain.smartSearch(query, limit)
	local hits, total = prevSmartSearch(query, limit)
	local L = initLearnData(learnStore(nil))
	if L and #hits > 1 and countKeys(L.goalBoost) > 0 then
		table.sort(hits, function(x, y)
			local bx = (tonumber(L.goalBoost[x.entry.id]) or 0) * 2
			local by = (tonumber(L.goalBoost[y.entry.id]) or 0) * 2
			if x.score + bx ~= y.score + by then
				return x.score + bx > y.score + by
			end
			return x.score > y.score
		end)
	end
	return hits, total
end

local prevTopKbHits = topKbHits
topKbHits = function(query, limit, useSynonyms, minScore)
	local hits, total = prevTopKbHits(query, limit, useSynonyms, minScore)
	local L = initLearnData(learnStore(nil))
	if L and #hits > 1 and countKeys(L.goalBoost) > 0 then
		table.sort(hits, function(x, y)
			local bx = (tonumber(L.goalBoost[x.entry.id]) or 0) * 2
			local by = (tonumber(L.goalBoost[y.entry.id]) or 0) * 2
			if x.score + bx ~= y.score + by then
				return x.score + bx > y.score + by
			end
			return x.score > y.score
		end)
	end
	return hits, total
end

-- Boot: restore previously learned synonyms into the live dictionary -------
do
	local bootStore = learnStore(nil)
	if bootStore then
		initLearnData(bootStore)
		applyLearnedSynonyms(bootStore)
	end
end

-- Explicit teaching: "quand je dis X ca veut dire Y" / "X means Y" -----------
local function tryTeachMapping(rawText, norm, fr)
	local marker = nil
	for _, m in ipairs({ "veut dire", "signifie", "means", "mean that" }) do
		if string.find(norm, m, 1, true) then
			marker = m
			break
		end
	end
	if not marker then return nil end
	local idx = string.find(norm, marker, 1, true)
	local before = string.sub(norm, 1, idx - 1)
	local after = string.sub(norm, idx + #marker)
	local beforeToks = contentTokens(before)
	local afterToks = contentTokens(after)
	local fromWord = beforeToks[#beforeToks]
	local toWord = afterToks[1]
	if not fromWord or not toWord or fromWord == toWord then return nil end
	return fromWord, toWord
end

local LEARN_STATUS_WORDS = {
	appris = true, apprend = true, learned = true, learning = true,
	amelioration = true, progress = true,
}

local function wantsLearningStatus(set)
	for w in pairs(LEARN_STATUS_WORDS) do
		if set[w] then return true end
	end
	local frContext = set["tu"] or set["ton"] or set["ta"]
	if frContext and (set["niveau"] or set["level"] or set["fort"] or set["puissant"]) then
		return true
	end
	local enContext = set["you"] or set["your"]
	if enContext and (set["strong"] or set["stronger"] or set["powerful"]) then
		return true
	end
	return false
end

local function isKnownWord(tok, L)
	if CONCEPTS and conceptsOfToken(tok) then
		for _ in pairs(conceptsOfToken(tok)) do return true end
	end
	if SYNONYMS[tok] or SYNONYMS_REVERSE[tok] then return true end
	if L and L.synLearned[tok] then return true end
	return false
end

-- Learning wrapper (v4): wraps Forge wrapper --------------------------------
local prevReplyV4 = Brain.reply
function Brain.reply(raw, ctx)
	ctx = ctx or {}
	local rawText = tostring(raw or "")
	local norm = Brain.normalize(rawText)
	local set = tokenSetOf(norm)
	local fr = isFrSmart(norm, set)
	local store = learnStore(ctx)
	local L = initLearnData(store)

	local function deep(text, tag)
		return { text = text, trace = { "intent=learning", "source=" .. tostring(tag or "brain-v4") } }
	end

	if L then
		-- Explicit vocabulary teaching
		local fromWord, toWord = tryTeachMapping(rawText, norm, fr)
		if fromWord then
			L.synLearned[fromWord] = toWord
			SYNONYMS[fromWord] = toWord
			if not SYNONYMS_REVERSE[toWord] then
				SYNONYMS_REVERSE[toWord] = fromWord
			end
			L.requests += 1
			L.successes += 1
			L.associations += 1
			persistMemory()
			local _xp, lvl = learningXP(L)
			return deep(
				fr and string.format("Noté et retenu : « %s » = « %s ». Je l'utiliserai dans mes recherches. Niveau de cerveau : %d.", fromWord, toWord, lvl)
					or string.format("Noted and learned: '%s' = '%s'. I will use it in my searches. Brain level: %d.", fromWord, toWord, lvl),
				"teach-mapping")
		end
		-- Learning status report
		if wantsLearningStatus(set) then
			L.requests += 1
			L.successes += 1
			persistMemory()
			return deep(Brain.learningSummary(fr, store), "status")
		end
	end

	local reply = prevReplyV4(raw, ctx)
	if not L or type(reply) ~= "table" then
		return reply
	end

	local fellBack = false
	for _, t in ipairs(reply.trace or {}) do
		if string.find(tostring(t), "intent=fallback", 1, true) then fellBack = true end
	end

	local toks, tokSet = contentTokens(norm)
	L.requests += 1
	local learnedNotes = {}

	if fellBack then
		-- Remember this phrasing + its unknown words for later association
		L.lastFallbackTokens = toks
		local knownUnknowns = {}
		for _, w in ipairs(L.unknowns) do knownUnknowns[w] = true end
		for _, tok in ipairs(toks) do
			if #tok >= 4 and not knownUnknowns[tok] and not isKnownWord(tok, L) then
				table.insert(L.unknowns, tok)
				knownUnknowns[tok] = true
			end
		end
		while #L.unknowns > 300 do
			table.remove(L.unknowns, 1)
		end
	else
		L.successes += 1
		-- Word frequency + concept boosts from successful asks
		if countKeys(L.wordFreq) < 1000 then
			for _, tok in ipairs(toks) do
				L.wordFreq[tok] = (L.wordFreq[tok] or 0) + 1
			end
		end
		for _, tok in ipairs(toks) do
			for cname in pairs(conceptsOfToken(tok)) do
				L.conceptBoost[cname] = math.min(999, (L.conceptBoost[cname] or 0) + 1)
			end
		end
		-- Boost the KB entry that best matches this successful ask
		pcall(function()
			local hits = prevSmartSearch(rawText, 1)
			local hit = hits and hits[1]
			if hit and hit.entry and hit.entry.id then
				L.goalBoost[hit.entry.id] = math.min(30, (L.goalBoost[hit.entry.id] or 0) + 1)
			end
		end)
		-- Association learning: previous failed phrasing -> this success
		if type(L.lastFallbackTokens) == "table" then
			local counterpart = nil
			for _, tok in ipairs(toks) do
				local inFallback = false
				for _, ftok in ipairs(L.lastFallbackTokens) do
					if ftok == tok then inFallback = true end
				end
				if not inFallback and isKnownWord(tok, L) then
					counterpart = tok
					break
				end
			end
			if not counterpart then
				for _, tok in ipairs(toks) do
					local inFallback = false
					for _, ftok in ipairs(L.lastFallbackTokens) do
						if ftok == tok then inFallback = true end
					end
					if not inFallback then
						counterpart = tok
						break
					end
				end
			end
			if counterpart then
				for _, ftok in ipairs(L.lastFallbackTokens) do
					if not tokSet[ftok] and not L.synLearned[ftok] and isKnownWord(counterpart, L) then
						L.synLearned[ftok] = counterpart
						SYNONYMS[ftok] = counterpart
						if not SYNONYMS_REVERSE[counterpart] then
							SYNONYMS_REVERSE[counterpart] = ftok
						end
						L.associations += 1
						if #learnedNotes < 3 then
							table.insert(learnedNotes, ftok .. " = " .. counterpart)
						end
					end
				end
			end
			L.lastFallbackTokens = nil
		end
	end

	local _xp, lvl = learningXP(L)
	table.insert(reply.trace or {}, "learn=req" .. L.requests .. " lvl" .. lvl)
	if #learnedNotes > 0 then
		local note = fr
			and ("\n[Nova a appris : " .. table.concat(learnedNotes, ", ") .. " — retenu pour la suite.]")
			or ("\n[Nova learned: " .. table.concat(learnedNotes, ", ") .. " — remembered for next time.]")
		reply.text = tostring(reply.text or "") .. note
	end
	persistMemory()
	if refreshLearningUI then
		pcall(refreshLearningUI)
	end
	return reply
end

-- <<LEARNUI-START>>
-- Nova Learning UI (Tools tab) --------------------------------------------------
local learningUpdaters = {}
function refreshLearningUI()
	local store = learnStore(nil)
	local L = initLearnData(store)
	if not L then return end
	for _, fn in ipairs(learningUpdaters) do
		pcall(fn, L)
	end
end

local learnSection = toolsTab:Section({ Title = "Nova Learning" })
local learnPara = learnSection:Paragraph({
	Title = "Brain level",
	Text = "Learning starts with your first request...",
})
table.insert(learningUpdaters, function(L)
	local xp, lvl = learningXP(L)
	local lines = {
		string.format("Brain level %d (XP %d)", lvl, xp),
		string.format("Requests: %d · successful: %d · associations: %d", L.requests, L.successes, L.associations),
		string.format("Learned synonyms: %d · unknown words: %d", countKeys(L.synLearned), #remainingUnknowns(L)),
	}
	local topConcepts = topBoosted(L.conceptBoost, 3)
	if #topConcepts > 0 then
		local parts = {}
		for _, row in ipairs(topConcepts) do
			table.insert(parts, string.format("%s(%d)", row.k, row.v))
		end
		table.insert(lines, "Top concepts: " .. table.concat(parts, ", "))
	end
	learnPara:SetText(table.concat(lines, "\n"))
end)

learnSection:Button({
	Text = "What did you learn?",
	Style = "Primary",
	Callback = function()
		local ok, r = pcall(function()
			return Brain.reply("qu'as-tu appris ?", brainCtx())
		end)
		if ok and type(r) == "table" and r.text then
			appendBot(r.text)
		end
	end,
})
learnSection:Button({
	Text = "Export learning data (JSON)",
	Callback = function()
		local store = learnStore(nil)
		local L = initLearnData(store)
		if L then
			local payload = {
				requests = L.requests,
				successes = L.successes,
				associations = L.associations,
				synLearned = L.synLearned,
				conceptBoost = L.conceptBoost,
				goalBoost = L.goalBoost,
				unknowns = L.unknowns,
			}
			local ok, encoded = pcall(function()
				return HttpService:JSONEncode(payload)
			end)
			if ok then
				copyWithNotify(encoded, "Learning data copied")
			else
				notify("Nova Core", "JSON encode failed.", "bad")
			end
		end
	end,
})
local learnResetArmedAt = 0
learnSection:Button({
	Text = "Reset learning data",
	Callback = function()
		local now = os.clock()
		if now - learnResetArmedAt > 4 or learnResetArmedAt == 0 then
			learnResetArmedAt = now
			notify("Nova Core", "Click again within 4 seconds to confirm reset.", "info")
			return
		end
		learnResetArmedAt = 0
		local store = learnStore(nil)
		if store then
			store.learnData = nil
			initLearnData(store)
			persistMemory()
		end
		refreshLearningUI()
		notify("Nova Core", "Learning data reset. Nova starts fresh.", "success")
	end,
})
learnSection:Paragraph({
	Title = "How Nova learns",
	Text = "Every chat request is analysed locally.\nFailed phrasing + successful rephrase = new synonym learned forever.\nTeach it: 'quand je dis trukmuch ca veut dire potion' or 'when I say PIT it means sell'.\nEntries and concepts that answer you well get boosted in future searches.\nAll learning is stored in NovaCore/brain_memory.json — nothing leaves your PC.",
})
refreshLearningUI()
