--[[
	ZecUI v2.0.0 — Library UI universelle style Pulse Hub (dark, sidebar, accent)
	Réplique l'interface de Pulse Hub : palette exacte, cartes arrondies, sidebar
	avec recherche, sons d'interface, loading screen, watermark FPS/ping,
	notifications avec barre de progression — en library publique utilisable par
	tout le monde dans ses scripts.

	Syntaxe 100% Lua 5.1-compatible, aucune dépendance : conçue pour être chargée
	par loadstring sur n'importe quel executor, comme Rayfield ou WindUI.

	Usage:
		local ZecUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/ZecUI.lua"))()
		local Window = ZecUI:CreateWindow({ Title = "ZEC Hub", ToggleKey = Enum.KeyCode.LeftControl })
		local Tab = Window:Tab({ Name = "Combat", Icon = "swords" })
		local Section = Tab:Section({ Name = "Silent Aim" })
		Section:Toggle({ Text = "Enabled", Default = false, Callback = function(v) end })

	Alias style Rayfield / WindUI également supportés :
		Window:CreateTab("Combat"), Tab:CreateSection("Combat"), Tab:CreateToggle(...),
		Section:CreateToggle({ Name = "...", CurrentValue = true }),
		Section:CreateSlider({ Name = "...", Range = {0, 100}, Increment = 1 }),
		Section:CreateDropdown({ Name = "...", Options = {...}, CurrentOption = {...} }),
		Section:CreateKeybind({ Name = "...", CurrentKeybind = "Q" }), ... et Title= accepté partout.

	Sons / config / thème sans handle :
		ZecUI.Sounds.Enabled = false
		ZecUI:SaveConfig("default") ; ZecUI:LoadConfig("default")
		ZecUI.SetTheme("Light") ; ZecUI.SetAccent(Color3.fromRGB(255, 122, 26))
		ZecUI:Notify({ Title = "Hi", Kind = "success", Buttons = { { Text = "OK" } } })

	Voir README.md + example.lua pour l'API complète.
]]

-- ============================================================================
-- CHANGELOG
--   v2.2.0 -- correspondance Pulse Hub verifiee contre le vrai client : onglet
--            actif = TUILE d'icone orange (plus de bandeau), header de carte
--            avec tuile orange + icone blanche, chip de valeur des dropdowns,
--            footer sidebar (version + chip touche type "LCtrl"), knob toggle
--            blanc, noirs plus profonds, lignes compactees 30/31. THEME
--            INFAILLIBLE : tokens appliques des le chargement du module,
--            Theme.Get ne retourne jamais nil, Theme.Bind pcall avec fallback
--            litteral -- les couleurs grises par defaut de Roblox ne peuvent
--            plus apparaitre (cause du rendu gris clair/texte sombre en jeu).
--   v2.1.0 — VISUEL répliqué à l'identique de Pulse Hub : sections en cartes
--            sombres collapsibles (icône + chevron), palette noire + accent
--            orange chaud + onglet actif rouge sombre, page header titre/desc,
--            logo image (Logo/LogoGlow), bouton maximize, métriques compactes,
--            fenêtre 812x584 / sidebar 208, SearchText, preset Crimson.
--            FIX crash réel : New() blindé (pcall par propriété — AutoButtonColor
--            sur Frame etc.), FontWeight via Font.fromEnum (plus de
--            "Temp read failed" sur les chemins .json).
--   v2.0.1 — FIX en jeu : FontWeight passait Enum.Font.Gotham (EnumItem) à
--            Font.new qui exige un string -> "invalid argument #1 to 'new'".
--            Family = rbxasset://fonts/families/GothamSSi.json avec fallbacks
--            (fromEnum -> SourceSansPro). Ids de sons remplacés par des assets
--            natifs vérifiés (clickfast/snap/button/swoosh/electronicping).
--   v2.0.0 — rename PulseUI -> ZecUI ; sons d'interface (rbxasset natifs) ;
--            loading screen ; sidebar search ; resize grip ; watermark FPS/ping ;
--            keybind modes Always/Toggle/Hold ; panneau KEYBINDS ; tooltips ;
--            badges d'onglets ; dropdown search + Tout/Aucun ; slider Suffix/
--            InputBox/Live ; colorpicker couleurs récentes ; notifications avec
--            icône + barre de progression + boutons d'action ; Label/MultiButton ;
--            GetFlag/SetFlag/DeleteConfig/ListConfigs ; SetTheme/GetTheme/
--            SetAccent ; Unload ; alias Rayfield/WindUI élargis ; docs intégrées.
--   v1.1.0 — alias Rayfield/WindUI (Create*, CurrentValue, Range, CurrentOption) ;
--            syntaxe 100% Lua 5.1 ; Tab/Section acceptent des strings.
--   v1.0.0 — version initiale : style Pulse Hub, widgets complets, flags,
--            notifications, config JSON, icônes lucide intégrées.

-- TABLE DES MATIÈRES
--   1. services & helpers            : New, Corner, Stroke, Pad, List, Tween, Safe
--   2. sons                          : Sounds.Play (click/switch/swoosh/notify/...)
--   3. icônes                        : 124 icônes lucide + alias, resolveIcon
--   4. thème                         : presets Dark/Light, tokens, Register, SetAccent
--   5. flags                         : registry Get/Set par widget (Flag=)
--   6. notifications                 : icône kind + barre de progression + boutons
--   7. fenêtre                       : CreateWindow, topbar, drag, toggle, resize,
--                                      loading screen, watermark, panneau keybinds
--   8. onglets                       : sidebar + recherche, badges, colonnes
--   9. sections                      : headers réutilisables, Container, Note
--  10. éléments                      : Toggle/Slider/Dropdown/Keybind/Colorpicker/
--                                      Input/Label/Paragraph/Divider/Button
--  11. alias Rayfield / WindUI       : Create*, CurrentValue, Range, CurrentOption...
--  12. config                        : GetFlags/SetFlags/SaveConfig/LoadConfig/
--                                      GetFlag/SetFlag/DeleteConfig/ListConfigs
--  13. exports                       : Theme, Sounds, Icons, Unload, Destroy
-- ============================================================================

-- Racine du module : la table ZecUI retournée expose tout l'API public.
-- ZecUI.Version / ZecUI.API : vérifiez la compat depuis vos scripts
-- (ex: assert(ZecUI.API >= 2, "ZecUI trop ancien")).
local ZecUI = {
	Version = "2.2.0",
	-- VersionAPI : niveau d'API exposé (utile pour vérifier la compat de vos scripts)
	API = 2,
}

-- ============================================================================
-- services & helpers
-- ============================================================================

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

-- New : construit une Instance, applique les propriétés puis les enfants
-- (Parent appliqué en dernier pour éviter les recomptes de layout).
local function New(class, properties, children)
	local object = Instance.new(class)
	if properties then
		for key, value in pairs(properties) do
			if key ~= "Parent" then
				-- pcall par propriété : une propriété invalide pour ce type
				-- d'Instance (ex: AutoButtonColor sur Frame) ne crash jamais
				pcall(function() object[key] = value end)
			end
		end
	end
	if children then
		for _, child in ipairs(children) do child.Parent = object end
	end
	if properties and properties.Parent ~= nil then
		object.Parent = properties.Parent
	end
	return object
end

-- Corner : UICorner arrondi (radius en px).
local function Corner(object, radius)
	New("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = object })
	return object
end

-- Stroke : UIStroke de bordure (mode Border).
local function Stroke(object, color, thickness, transparency)
	return New("UIStroke", {
		Color = color, Thickness = thickness or 1, Transparency = transparency or 0.8,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = object,
	})
end

-- Pad : UIPadding en pixels (haut, bas, gauche, droite).
local function Pad(object, top, bottom, left, right)
	New("UIPadding", {
		PaddingTop = UDim.new(0, top or 0), PaddingBottom = UDim.new(0, bottom or 0),
		PaddingLeft = UDim.new(0, left or 0), PaddingRight = UDim.new(0, right or 0),
		Parent = object,
	})
	return object
end

-- List : UIListLayout vertical (ou direction custom) trié par LayoutOrder.
local function List(object, padding, direction)
	New("UIListLayout", {
		Padding = UDim.new(0, padding or 6), FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = object,
	})
	return object
end

local function Tween(object, time, properties, style, direction, repeatCount)
	local tween = TweenService:Create(object, TweenInfo.new(time or 0.18,
		style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out,
		repeatCount or 0, false, 0), properties)
	tween:Play()
	return tween
end

-- Safe : pcall un callback utilisateur ; les erreurs warn sans casser l'UI.
local function Safe(callback, ...)
	if type(callback) ~= "function" then return nil end
	local ok, result = pcall(callback, ...)
	if not ok then warn("[ZecUI] " .. tostring(result)) end
	return result
end

-- FontWeight : FontFace Gotham (Medium par défaut).
local function FontWeight(weight)
	-- Font.fromEnum d'abord : construit le Font objet natif SANS chemin custom
	-- (les chemins rbxasset://fonts/families/*.json peuvent échouer au chargement
	-- selon l'executor : "Temp read failed"). Pas d'EnumItem en argument direct
	-- de Font.new (family doit être un string).
	local fontEnum = Enum.Font.GothamMedium
	if weight == Enum.FontWeight.SemiBold or weight == Enum.FontWeight.Bold then
		fontEnum = Enum.Font.GothamSemibold
	end
	if weight == Enum.FontWeight.Bold then
		fontEnum = Enum.Font.GothamBold
	end
	local ok, font = pcall(Font.fromEnum, fontEnum)
	if ok and typeof(font) == "Font" then return font end
	local ok2, fallback = pcall(Font.new, "rbxasset://fonts/families/GothamSSi.json",
		weight or Enum.FontWeight.Medium)
	if ok2 and typeof(fallback) == "Font" then return fallback end
	local ok3, last = pcall(Font.new, "rbxasset://fonts/families/SourceSansPro.json")
	if ok3 then return last end
	return nil
end

-- hostGui : parent idéal pour l'UI : gethui() -> CoreGui -> PlayerGui.
local function hostGui()
	local ok, ui = pcall(function() return gethui and gethui() or nil end)
	if ok and ui then return ui end
	local ok2, coreGui = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and coreGui then return coreGui end
	return Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

-- protect : tente syn.protect_gui / protectgui pour rendre l'UI intouchable.
local function protect(gui)
	pcall(function()
		if syn and syn.protect_gui then syn.protect_gui(gui) end
	end)
	pcall(function()
		if protectgui then protectgui(gui) end
	end)
end

-- ============================================================================
-- sons d'interface (style Pulse Hub : clics, switches, whoosh, notifications)
-- Tout est joué localement via SoundService, avec des sons natifs Roblox
-- (rbxasset) — aucun asset externe, aucune requête. Désactivable par fenêtre
-- (Sounds = false dans CreateWindow) ou globalement (ZecUI.Sounds.Enabled).
-- ============================================================================

local activeWindow -- fenêtre active (déclaré tôt : Sounds.Play la consulte)

-- Enabled : coupe/restaure tous les sons ; Volume : gain global (0-1).
-- Ids : sons natifs Roblox (rbxasset, zéro requête) — remplaçables par vos assets :
--   click   = clic générique (boutons, onglets, options)
--   tick    = validation courte (slider, keybind, notification error)
--   switch  = toggle on/off (pitch modulé selon l'état)
--   swoosh  = ouverture/fermeture (fenêtre, dropdown, popup, colorpicker)
--   notify  = notification info/warning
--   success = notification success
local Sounds = {
	Enabled = true,
	Volume = 0.6,
	Ids = {
		-- assets natifs du client Roblox (tous vérifiés, zéro requête) :
		click = "rbxasset://sounds/clickfast.wav",
		tick = "rbxasset://sounds/snap.mp3",
		switch = "rbxasset://sounds/button.wav",
		swoosh = "rbxasset://sounds/swoosh.wav",
		notify = "rbxasset://sounds/electronicpingshort.wav",
		success = "rbxasset://sounds/electronicpingshort.wav",
	},
}

-- Sounds.Play(nom, vitesse, volume) : joue un son d'interface
-- (click/tick/switch/swoosh/notify/success). Sons natifs rbxasset.
function Sounds.Play(name, speed, volume)
	if not Sounds.Enabled then return end
	if activeWindow and activeWindow._Sounds == false then return end
	local id = Sounds.Ids[name]
	if not id then return end
	pcall(function()
		local sound = Instance.new("Sound")
		sound.Name = "ZecUISound"
		sound.SoundId = id
		sound.Volume = math.clamp((volume or 1) * Sounds.Volume, 0, 10)
		sound.PlaybackSpeed = speed or 1
		sound.Parent = SoundService
		sound:Play()
		task.delay(4, function()
			if sound.Parent then sound:Destroy() end
		end)
	end)
end

local function playSound(name, speed, volume)
	return Sounds.Play(name, speed, volume)
end

-- Sounds.Toggle() : coupe/active tous les sons, retourne le nouvel état.
function Sounds.Toggle()
	Sounds.Enabled = not Sounds.Enabled
	return Sounds.Enabled
end

-- ============================================================================
-- icons (lucide sprite assets)
-- ============================================================================

-- Catalogue d'icônes : 124 sprites lucide officiels (assets Roblox publics).
-- Utilisation : Icon = "swords" (nom), Icon = "map-pin" (alias), ou
-- Icon = "rbxassetid://123456" (asset direct), Icon = "none" (aucun).
-- Résolution : ZecUI.Icons.Resolve(nom) / liste : ZecUI.Icons.List().
-- Si un nom est inconnu, un cercle neutre est utilisé (jamais de crash).
local Icons = {
	["activity"] = "rbxassetid://94212016861936",
	["atom"] = "rbxassetid://71152862734395",
	["award"] = "rbxassetid://132740088158419",
	["ban"] = "rbxassetid://81039427320809",
	["basket"] = "rbxassetid://136980815977159",
	["bell"] = "rbxassetid://78246583582436",
	["biohazard"] = "rbxassetid://95956532900432",
	["bomb"] = "rbxassetid://139223800924636",
	["bookmark"] = "rbxassetid://92062140569721",
	["bot"] = "rbxassetid://80451686744860",
	["box"] = "rbxassetid://75012424452065",
	["bug"] = "rbxassetid://98670706168887",
	["camera"] = "rbxassetid://81803093224716",
	["cart"] = "rbxassetid://133175339639140",
	["check"] = "rbxassetid://103056138350584",
	["circle"] = "rbxassetid://137383572905673",
	["clock"] = "rbxassetid://95091173743042",
	["code"] = "rbxassetid://127032800584061",
	["cog"] = "rbxassetid://116544501716299",
	["coins"] = "rbxassetid://116510979641930",
	["compass"] = "rbxassetid://111538538589488",
	["copy"] = "rbxassetid://122456870046625",
	["cpu"] = "rbxassetid://85871203780132",
	["crosshair"] = "rbxassetid://134242818164054",
	["crown"] = "rbxassetid://78589470483895",
	["document"] = "rbxassetid://132233084740467",
	["download"] = "rbxassetid://134814648082393",
	["drama"] = "rbxassetid://110297795801577",
	["eye"] = "rbxassetid://120707831495409",
	["file"] = "rbxassetid://107833047300916",
	["flag"] = "rbxassetid://123555524822059",
	["flame"] = "rbxassetid://118156841707888",
	["focus"] = "rbxassetid://87493973153317",
	["footprints"] = "rbxassetid://139192589041315",
	["gamepad"] = "rbxassetid://121607283959010",
	["gauge"] = "rbxassetid://110273524101447",
	["gear"] = "rbxassetid://130653350850377",
	["ghost"] = "rbxassetid://106544313918701",
	["gift"] = "rbxassetid://88942366605587",
	["globe"] = "rbxassetid://124472253147461",
	["grid"] = "rbxassetid://111491139579443",
	["hand"] = "rbxassetid://88875046551218",
	["headphones"] = "rbxassetid://103286933144222",
	["heart"] = "rbxassetid://113973336125121",
	["house"] = "rbxassetid://84017953453024",
	["image"] = "rbxassetid://112751259236831",
	["info"] = "rbxassetid://78205748034374",
	["joystick"] = "rbxassetid://99416790224739",
	["key"] = "rbxassetid://103889368375394",
	["keyboard"] = "rbxassetid://130539369569844",
	["laptop"] = "rbxassetid://111387063244975",
	["layers"] = "rbxassetid://129316465231678",
	["link"] = "rbxassetid://127654461623913",
	["list"] = "rbxassetid://113179976918783",
	["loader"] = "rbxassetid://78408734580845",
	["location"] = "rbxassetid://134476578092024",
	["lock"] = "rbxassetid://132362477716273",
	["mail"] = "rbxassetid://105939349870846",
	["map"] = "rbxassetid://77254637350950",
	["medal"] = "rbxassetid://77629794806774",
	["menu"] = "rbxassetid://77021539815611",
	["mic"] = "rbxassetid://89640799126523",
	["minus"] = "rbxassetid://108872870188126",
	["monitor"] = "rbxassetid://72664649203050",
	["moon"] = "rbxassetid://133378404835359",
	["mouse"] = "rbxassetid://73096068864710",
	["move"] = "rbxassetid://116138709011735",
	["music"] = "rbxassetid://113343203848535",
	["navigation"] = "rbxassetid://79308213542922",
	["package"] = "rbxassetid://97261141732706",
	["palette"] = "rbxassetid://91973234300212",
	["pause"] = "rbxassetid://121534471795622",
	["phone"] = "rbxassetid://89377495296496",
	["pin"] = "rbxassetid://98714172077933",
	["play"] = "rbxassetid://87316717636842",
	["plus"] = "rbxassetid://80662775071567",
	["power"] = "rbxassetid://138353101694958",
	["puzzle"] = "rbxassetid://95674201006671",
	["radar"] = "rbxassetid://138528222906635",
	["radio"] = "rbxassetid://94707485607355",
	["rocket"] = "rbxassetid://72732501782164",
	["save"] = "rbxassetid://126116963775616",
	["scan"] = "rbxassetid://123104789658180",
	["search"] = "rbxassetid://121018724060431",
	["send"] = "rbxassetid://127751956873796",
	["settings"] = "rbxassetid://80758916183665",
	["share"] = "rbxassetid://87340985053299",
	["shield"] = "rbxassetid://126492969629387",
	["signal"] = "rbxassetid://90913466131390",
	["siren"] = "rbxassetid://134210267818039",
	["skull"] = "rbxassetid://83420758450923",
	["sliders"] = "rbxassetid://122721161727239",
	["smartphone"] = "rbxassetid://86886555582618",
	["smile"] = "rbxassetid://105880397565283",
	["snowflake"] = "rbxassetid://110909689744928",
	["sparkle"] = "rbxassetid://87494085497692",
	["sparkles"] = "rbxassetid://128421724798018",
	["square"] = "rbxassetid://122997226258883",
	["star"] = "rbxassetid://82714530610376",
	["store"] = "rbxassetid://90338129673705",
	["sun"] = "rbxassetid://73708402464015",
	["sword"] = "rbxassetid://124448418211665",
	["swords"] = "rbxassetid://81872698913435",
	["tablet"] = "rbxassetid://128403991264386",
	["tag"] = "rbxassetid://73313248079703",
	["target"] = "rbxassetid://83246673249608",
	["terminal"] = "rbxassetid://82516228510416",
	["theater"] = "rbxassetid://108558145549163",
	["timer"] = "rbxassetid://74942700794594",
	["trash"] = "rbxassetid://115335545782295",
	["trophy"] = "rbxassetid://138638383151437",
	["upload"] = "rbxassetid://138212042425501",
	["user"] = "rbxassetid://81589895647169",
	["users"] = "rbxassetid://115398113982385",
	["video"] = "rbxassetid://94409367676512",
	["volume"] = "rbxassetid://77672150892068",
	["wallet"] = "rbxassetid://132331555762628",
	["wand"] = "rbxassetid://114580617777835",
	["watch"] = "rbxassetid://130544621618405",
	["wifi"] = "rbxassetid://96841190260716",
	["wind"] = "rbxassetid://123315741626672",
	["wrench"] = "rbxassetid://124105097858234",
	["x"] = "rbxassetid://110786993356448",
	["zap"] = "rbxassetid://130551565616516",
}

-- Alias legacy : anciens noms lucide ou raccourcis acceptés par Icon=.
local IconAliases = {
	["badge-check"] = "check",
	["bar-chart"] = "activity",
	["chart-no-axes-column"] = "activity",
	["circle-check"] = "check",
	["face-winking"] = "smile",
	["home"] = "house",
	["layout-grid"] = "grid",
	["lightning-bolt"] = "zap",
	["location-pin-map"] = "pin",
	["map-pin"] = "pin",
	["more-horizontal"] = "menu",
	["person-running"] = "footprints",
	["refresh-cw"] = "power",
	["shield-check"] = "shield",
	["shopping-cart"] = "cart",
	["sliders-horizontal"] = "sliders",
	["triangle-alert"] = "siren",
	["user-round"] = "user",
}

-- résout un nom d'icône -> asset rbxassetid (alias legacy inclus).
local function resolveIcon(name)
	if name == nil then return nil end
	name = tostring(name)
	if string.match(name, "^rbxasset") then return name end
	name = IconAliases[name] or name
	if name == "none" then return nil end
	return Icons[name] or Icons.circle
end

-- construit un ImageLabel d'icône avec fallback cercle.
local function iconImage(parent, name, size, color, layoutOrder)
	local holder = New("Frame", {
		Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size or 16, size or 16),
		LayoutOrder = layoutOrder or 1, Parent = parent,
	})
	New("ImageLabel", {
		Name = "IconImage", BackgroundTransparency = 1, Image = resolveIcon(name) or "",
		Size = UDim2.fromScale(1, 1), ImageColor3 = color, Parent = holder,
	})
	return holder
end

-- ============================================================================
-- theme
-- ============================================================================

-- Presets de tokens : Background/Sidebar/Surface/Surface2/Elevated/Line sont les
-- surfaces, Text/Muted/Faint les textes, Accent la couleur d'action, OnAccent le
-- texte posé sur l'accent, Success/Warning/Danger les états. La palette Dark est
-- celle de Pulse Hub (0c0d10 -> 22252d). Theme.Register ajoute vos presets.
local ThemePresets = {
	-- Palette Dark = réplique de l'interface Pulse Hub : fond noir profond,
	-- cartes sombres, accent orange chaud (toggles/sliders), onglet actif sur
	-- fond rouge sombre (125,0,12) avec texte/icône orange. Active = fond des
	-- onglets sélectionnés ; chaque preset expose Background, Sidebar, Surface,
	-- Surface2, Elevated, Line, Text, Muted, Faint, OnAccent, Success, Warning,
	-- Danger, Active (+ Accent ajouté au load).
	Dark = {
		Background = Color3.fromHex("0a0a0d"), Sidebar = Color3.fromHex("0a0a0d"),
		Surface = Color3.fromHex("131316"), Surface2 = Color3.fromHex("1a1a1f"),
		Elevated = Color3.fromHex("26262b"), Line = Color3.fromHex("202024"),
		Text = Color3.fromHex("f2f2f5"), Muted = Color3.fromHex("8f8f98"),
		Faint = Color3.fromHex("5a5a63"), OnAccent = Color3.fromHex("ffffff"),
		Success = Color3.fromHex("3ddc97"), Warning = Color3.fromHex("f5b94a"),
		Danger = Color3.fromHex("ff4050"), Active = Color3.fromRGB(125, 0, 12),
	},
	-- Crimson = l'accent rouge cardinal que Pulse Hub passe en option
	-- (Accent = 214,68,88).
	Crimson = {
		Background = Color3.fromHex("0a0a0d"), Sidebar = Color3.fromHex("0a0a0d"),
		Surface = Color3.fromHex("131316"), Surface2 = Color3.fromHex("1a1a1f"),
		Elevated = Color3.fromHex("26262b"), Line = Color3.fromHex("202024"),
		Text = Color3.fromHex("f2f2f5"), Muted = Color3.fromHex("8f8f98"),
		Faint = Color3.fromHex("5a5a63"), OnAccent = Color3.fromHex("ffffff"),
		Success = Color3.fromHex("3ddc97"), Warning = Color3.fromHex("f5b94a"),
		Danger = Color3.fromHex("ff4050"), Active = Color3.fromRGB(125, 0, 12),
	},
	Light = {
		Background = Color3.fromHex("f2f4f8"), Sidebar = Color3.fromHex("ffffff"),
		Surface = Color3.fromHex("ffffff"), Surface2 = Color3.fromHex("e8ecf3"),
		Elevated = Color3.fromHex("dde3ed"), Line = Color3.fromHex("d9dfe9"),
		Text = Color3.fromHex("12141a"), Muted = Color3.fromHex("5c6472"),
		Faint = Color3.fromHex("9aa2b1"), OnAccent = Color3.fromHex("ffffff"),
		Success = Color3.fromHex("3ddc97"), Warning = Color3.fromHex("f5b94a"),
		Danger = Color3.fromHex("ff4050"), Active = Color3.fromRGB(255, 226, 226),
	},
}

local Theme = { Tokens = {}, Registry = {}, Presets = ThemePresets }

-- enregistre un preset de thème personnalisé utilisable via Theme.Load(name)
-- Theme.Register(nom, tokens) : ajoute un preset personnalisé (loadable ensuite).
function Theme.Register(name, tokens)
	if type(name) == "string" and type(tokens) == "table" then
		ThemePresets[name] = tokens
	end
end

-- Theme.Load(preset, accent?) : applique un preset ("Dark"/"Light"/custom)
-- et repeint tous les éléments ouverts.
function Theme.Load(name, accent)
	local source = ThemePresets[name] or ThemePresets.Dark
	Theme.CurrentName = ThemePresets[name] and name or "Dark"
	table.clear(Theme.Tokens)
	for key, value in pairs(source) do Theme.Tokens[key] = value end
	Theme.Tokens.Accent = typeof(accent) == "Color3" and accent or Color3.fromRGB(255, 150, 60)
	for object, bound in pairs(Theme.Registry) do
		if object.Parent then
			for property, key in pairs(bound) do
				pcall(function() object[property] = Theme.Get(key) end)
			end
		end
	end
end

-- Theme.Get(clef) : couleur courante d'un token (Accent, Surface, Text...).
-- couleurs litterales de dernier recours : meme si les tokens sont perdus
-- (Load echoue, executor exotique), aucun widget ne rendra jamais avec les
-- couleurs par defaut de Roblox (gris clair + texte sombre).
local FALLBACK_COLORS = {
	Background = Color3.fromRGB(10, 10, 13), Sidebar = Color3.fromRGB(10, 10, 13),
	Surface = Color3.fromRGB(19, 19, 22), Surface2 = Color3.fromRGB(26, 26, 31),
	Elevated = Color3.fromRGB(38, 38, 43), Line = Color3.fromRGB(32, 32, 36),
	Text = Color3.fromRGB(242, 242, 245), Muted = Color3.fromRGB(143, 143, 152),
	Faint = Color3.fromRGB(90, 90, 99), OnAccent = Color3.fromRGB(255, 255, 255),
	Success = Color3.fromRGB(61, 220, 151), Warning = Color3.fromRGB(245, 185, 74),
	Danger = Color3.fromRGB(255, 64, 80), Active = Color3.fromRGB(125, 0, 12),
	Accent = Color3.fromRGB(255, 150, 60),
}

function Theme.Get(key)
	local value = Theme.Tokens[key]
	if typeof(value) == "Color3" then return value end
	return FALLBACK_COLORS[key] or FALLBACK_COLORS.Text
end

-- interne : lie une propriété d'Instance à un token (repeint au changement).
function Theme.Bind(object, property, key)
	local bound = Theme.Registry[object]
	if not bound then bound = {} Theme.Registry[object] = bound end
	bound[property] = key
	local value = Theme.Get(key)
	if not pcall(function() object[property] = value end) then
		pcall(function() object[property] = FALLBACK_COLORS[key] or FALLBACK_COLORS.Text end)
	end
	return object
end

local function paint(object, property, key)
	return Theme.Bind(object, property, key)
end

-- Theme.SetAccent(color) : change uniquement l'accent (repeint les éléments liés).
function Theme.SetAccent(color)
	if typeof(color) ~= "Color3" then return end
	Theme.Tokens.Accent = color
	for object, bound in pairs(Theme.Registry) do
		for property, key in pairs(bound) do
			if key == "Accent" then
				pcall(function() object[property] = color end)
			end
		end
	end
end

-- tokens par defaut appliques des le chargement du module : Theme.Get ne peut
-- plus jamais retourner nil, meme si CreateWindow n'a pas encore ete appele.
pcall(Theme.Load, "Dark")

-- ============================================================================
-- flags (config save/load)
-- ============================================================================

-- Registry des flags : chaque widget déclaré avec Flag="nom" enregistre ici
-- son getter et son setter. GetFlags/SetFlags/SaveConfig/LoadConfig s'appuient
-- dessus ; les valeurs sérialisées restent des types JSON (bool/number/string/
-- table pour colorpicker {hex, alpha} et keybind {key, mode}).
local FlagGetters, FlagSetters = {}, {}

-- registerFlag : enregistre un widget dans le registry des flags (si Flag=).
local function registerFlag(options, get, set)
	if type(options.Flag) ~= "string" or options.Flag == "" then return end
	FlagGetters[options.Flag] = get
	FlagSetters[options.Flag] = set
end

-- ============================================================================
-- notifications
-- ============================================================================

local NotifyGui, NotifyHolder
local KIND_COLORS = { info = "Accent", success = "Success", warning = "Warning", error = "Danger" }
local KIND_ICONS = { info = "info", success = "check", warning = "siren", error = "x" }
-- KIND_SOUNDS : { son, vitesse, volume } par kind de notification.
local KIND_SOUNDS = {
	info = { "notify", 1, 0.7 }, success = { "success", 1.3, 0.7 },
	warning = { "notify", 0.75, 0.8 }, error = { "tick", 0.7, 0.9 },
}

-- notifyHolder : ScreenGui + colonne de notifications (haut-droit, largeur 320).
local function notifyHolder()
	if NotifyGui and NotifyGui.Parent then return NotifyHolder end
	NotifyGui = New("ScreenGui", { Name = "ZecUINotifications", ResetOnSpawn = false,
		IgnoreGuiInset = true, DisplayOrder = 10000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = hostGui() })
	protect(NotifyGui)
	NotifyHolder = New("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 18), Size = UDim2.new(0, 320, 0, 600), Parent = NotifyGui,
	})
	List(NotifyHolder, 8)
	return NotifyHolder
end

local function ShowNotification(options)
	options = options or {}
	local holder = notifyHolder()
	local kindName = tostring(options.Kind or "info")
	local kind = KIND_COLORS[kindName] or "Accent"
	local kindSound = KIND_SOUNDS[kindName] or KIND_SOUNDS.info
	local actions = type(options.Buttons) == "table" and options.Buttons or nil
	local cardHeight = 88 + (actions and #actions * 26 or 0)

	local card = New("Frame", {
		Size = UDim2.new(1, 0, 0, cardHeight), BackgroundTransparency = 1,
		BorderSizePixel = 0, LayoutOrder = #holder:GetChildren() + 1, Parent = holder,
	})
	paint(card, "BackgroundColor3", "Surface")
	Corner(card, 10)
	Stroke(card, Theme.Get("Line"), 1, 0.75)
	Tween(card, 0.18, { BackgroundTransparency = 0.04 })

	local bar = New("Frame", { BackgroundTransparency = 0, BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 1, -16), Position = UDim2.new(0, 8, 0, 8), Parent = card })
	Corner(bar, 2)
	paint(bar, "BackgroundColor3", kind)

	-- icône du kind (info/success/warning/error), comme Pulse Hub
	iconImage(card, KIND_ICONS[kindName] or "info", 18, Theme.Get(kind)).Position = UDim2.new(0, 20, 0, 12)

	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Title or "Notification"),
		TextColor3 = Theme.Get("Text"), Size = UDim2.new(1, -70, 0, 18),
		Position = UDim2.new(0, 46, 0, 10), Parent = card,
	})
	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = tostring(options.Content or options.Text or options.Description or ""), TextColor3 = Theme.Get("Muted"),
		Size = UDim2.new(1, -70, 0, 34), Position = UDim2.new(0, 46, 0, 30), Parent = card,
	})

	-- boutons d'action optionnels ({ Text = "...", Callback = function() end })
	if actions then
		for index, action in ipairs(actions) do
			local actionButton = New("TextButton", {
				Text = tostring(action.Text or "OK"), FontFace = FontWeight(Enum.FontWeight.SemiBold),
				TextSize = 12, AutoButtonColor = false, BackgroundTransparency = 0.2,
				TextColor3 = Theme.Get("Text"), BorderSizePixel = 0,
				Size = UDim2.new(1, -56, 0, 22), Position = UDim2.new(0, 46, 0, 62 + (index - 1) * 26),
				Parent = card,
			})
			paint(actionButton, "BackgroundColor3", "Elevated")
			Corner(actionButton, 6)
			actionButton.MouseButton1Click:Connect(function()
				playSound("click", 1.1, 0.7)
				Safe(action.Callback)
				card:Destroy()
			end)
		end
	end

	local closeButton = New("TextButton", { Text = "✕", FontFace = FontWeight(), TextSize = 12,
		TextColor3 = Theme.Get("Faint"), BackgroundTransparency = 1,
		Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -28, 0, 6), Parent = card })
	closeButton.MouseButton1Click:Connect(function()
		playSound("click", 1.2, 0.5)
		Tween(card, 0.18, { BackgroundTransparency = 1 }).Completed:Once(function() card:Destroy() end)
	end)

	local duration = tonumber(options.Duration) or 4

	-- barre de progression (compte à rebours visuel, style Pulse Hub)
	local progress = New("Frame", {
		BackgroundTransparency = 0.25, BorderSizePixel = 0,
		Size = UDim2.new(1, -56, 0, 2), Position = UDim2.new(0, 46, 1, -8), Parent = card,
	})
	Corner(progress, 1)
	paint(progress, "BackgroundColor3", kind)
	pcall(function()
		Tween(progress, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
			.Completed:Once(function()
				if card.Parent then
					Tween(card, 0.22, { BackgroundTransparency = 1 }).Completed:Once(function() card:Destroy() end)
				end
			end)
	end)

	task.delay(duration, function()
		if card.Parent then
			Tween(card, 0.22, { BackgroundTransparency = 1 }).Completed:Once(function() card:Destroy() end)
		end
	end)

	playSound(kindSound[1], kindSound[2], kindSound[3])
	return card
end

-- Notify({ Title, Content, Kind, Duration, Buttons }) : notification empilée.
-- Kind : "info"/"success"/"warning"/"error" (icône + son dédiés) ;
-- Buttons : { { Text = "...", Callback = function() end } }. Handle : le card.
function ZecUI:Notify(options)
	return ShowNotification(options)
end

-- ============================================================================
-- shared row builder
-- ============================================================================

-- buildRow : ligne de base d'un élément (Frame ou TextButton, hauteur donnée).
local function buildRow(container, order, height, class)
	local rowClass = class or "Frame"
	local row = New(rowClass, {
		Size = UDim2.new(1, 0, 0, height or 31), BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order, Parent = container,
	})
	-- Text/AutoButtonColor n'existent que sur les boutons — jamais sur Frame
	if rowClass == "TextButton" or rowClass == "ImageButton" then
		pcall(function() row.Text = "" end)
		pcall(function() row.AutoButtonColor = false end)
	end
	return row
end

-- Tooltip flottant au survol (option Tooltip = "texte" sur les widgets).
local function attachTooltip(row, text)
	if text == nil or type(row) ~= "table" then return end
	local card
	row.MouseEnter:Connect(function()
		if card or not activeWindow or activeWindow.Destroyed then return end
		local ok, mouse = pcall(function() return UserInputService:GetMouseLocation() end)
		if not ok or not mouse then return end
		card = New("Frame", {
			BorderSizePixel = 0, Size = UDim2.fromOffset(210, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(math.min(mouse.X + 14, 1800), math.min(mouse.Y + 14, 1000)),
			ZIndex = 300, Parent = activeWindow._Gui,
		})
		paint(card, "BackgroundColor3", "Elevated")
		Corner(card, 8)
		Stroke(card, Theme.Get("Line"), 1, 0.6)
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
			Text = tostring(text), TextColor3 = Theme.Get("Text"),
			Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(8, 6), Parent = card,
		})
	end)
	row.MouseLeave:Connect(function()
		if card then card:Destroy() card = nil end
	end)
end

local function rowTitle(row, options, width)
	local title = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(options.Text or options.Title or options.Name or ""), TextColor3 = Theme.Get("Text"),
		Size = width or UDim2.new(1, -140, 1, 0), Parent = row,
	})
	if options.Desc or options.Description then
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Text = tostring(options.Desc or options.Description), TextColor3 = Theme.Get("Muted"),
			Size = UDim2.new(1, -140, 0, 12), Position = UDim2.new(0, 0, 1, -12), Parent = row,
		})
		title.Size = UDim2.new(1, -140, 0, 16)
		title.Position = UDim2.new(0, 0, 0, 2)
	end
	attachTooltip(row, options.Tooltip)
	return title
end

-- ============================================================================
-- fenêtre / onglets / sections
--   CreateWindow construit : ScreenGui -> Root (drag, resize) -> Topbar (logo,
--   titre, minimize, close) + Sidebar (recherche + onglets) + Content (pages
--   scrollables) + bouton flottant + loading screen + watermark + keybinds.
--   Les classes exposent l'API publique documentée méthode par méthode.
-- ============================================================================

local WindowClass = {}
WindowClass.__index = WindowClass
local TabClass = {}
TabClass.__index = TabClass
local SectionClass = {}
SectionClass.__index = SectionClass

-- CreateWindow(options) : fenêtre principale (une seule à la fois).
-- Title          string  défaut "ZEC Hub"  titre topbar (+ initiale logo/bouton)
-- Subtitle       string?                    sous-titre sous le titre
-- Footer         string?                    texte version en bas à gauche
-- GuiName        string  défaut "ZecUI"     nom du ScreenGui
-- Theme          string  défaut "Dark"      "Dark" / "Light" / preset Register
-- Accent         Color3  défaut bleu        couleur d'accent
-- ToggleKey      Enum.KeyCode?              touche open/close (ignorée en saisie)
-- Size           UDim2   défaut 676x585     taille initiale (redimensionnable)
-- SidebarWidth   number  défaut 196         largeur de la sidebar
-- OpenButton     boolean défaut true        bouton flottant de réouverture
-- Sounds         boolean défaut true        sons d'interface (voir ZecUI.Sounds)
-- LoadingEnabled boolean défaut true        écran de chargement style Pulse Hub
-- LoadingDuration number défaut 1.4         durée du loading (secondes)
-- LoadingTitle / LoadingSubtitle  string?    textes du loading (défaut Title/Subtitle)
-- Watermark      boolean défaut false       HUD FPS/ping/version déplaçable
-- KeybindList    boolean défaut true        panneau KEYBINDS bas-gauche
function ZecUI:CreateWindow(options)
	options = options or {}
	if activeWindow then
		warn("[ZecUI] an active window already exists; destroy it first")
		return activeWindow
	end

	Theme.Load(options.Theme or "Dark", options.Accent)

	local size = options.Size or UDim2.fromOffset(812, 584)
	local gui = New("ScreenGui", {
		Name = tostring(options.GuiName or "ZecUI"), ResetOnSpawn = false,
		IgnoreGuiInset = true, DisplayOrder = 9999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = hostGui(),
	})
	protect(gui)

	local root = New("Frame", {
		Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = size, BorderSizePixel = 0, Parent = gui,
	})
	paint(root, "BackgroundColor3", "Background")
	Corner(root, 14)
	Stroke(root, Theme.Get("Line"), 1, 0.7)

	-- topbar -------------------------------------------------------------
	local topbar = New("Frame", {
		Name = "Topbar", Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1,
		Parent = root,
	})

	local logo = New("Frame", {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 12, 0.5, -14),
		BorderSizePixel = 0, Parent = topbar,
	})
	paint(logo, "BackgroundColor3", "Accent")
	Corner(logo, 8)
	-- glow autour du logo (LogoGlow = couleur), comme Pulse Hub
	Stroke(logo, options.LogoGlow or Theme.Get("Accent"), 1.5, 0.35)
	local logoLabel
	if options.Logo then
		-- logo image (rbxassetid) : prioritaire sur l'initiale
		New("ImageLabel", {
			Name = "LogoImage", BackgroundTransparency = 1, Image = tostring(options.Logo),
			Size = UDim2.fromScale(1, 1), Parent = logo,
		})
		logoLabel = nil
	else
		logoLabel = New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.Bold), TextSize = 15,
			Text = string.sub(tostring(options.Title or "P"), 1, 1),
			TextColor3 = Theme.Get("OnAccent"), Size = UDim2.fromScale(1, 1), Parent = logo,
		})
	end

	local titleLabel = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Title or "ZEC Hub"),
		TextColor3 = Theme.Get("Text"), Position = UDim2.new(0, 50, 0, 7),
		Size = UDim2.new(0, 260, 0, 18), Parent = topbar,
	})
	local subtitleLabel
	if options.Subtitle then
		subtitleLabel = New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Subtitle),
			TextColor3 = Theme.Get("Muted"), Position = UDim2.new(0, 50, 0, 24),
			Size = UDim2.new(0, 260, 0, 12), Parent = topbar,
		})
	end

	local closeButton = New("TextButton", {
		Text = "✕", FontFace = FontWeight(), TextSize = 14, BackgroundTransparency = 1,
		TextColor3 = Theme.Get("Muted"), Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -34, 0, 5), Parent = topbar,
	})
	local maximizeButton = New("TextButton", {
		Text = "⛶", FontFace = FontWeight(), TextSize = 14, BackgroundTransparency = 1,
		TextColor3 = Theme.Get("Muted"), Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -62, 0, 5), Parent = topbar,
	})
	local minimizeButton = New("TextButton", {
		Text = "—", FontFace = FontWeight(), TextSize = 14, BackgroundTransparency = 1,
		TextColor3 = Theme.Get("Muted"), Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -90, 0, 5), Parent = topbar,
	})

	-- sidebar ------------------------------------------------------------
	local sidebarWidth = tonumber(options.SidebarWidth) or 208
	local sidebar = New("Frame", {
		Name = "Sidebar", Size = UDim2.new(0, sidebarWidth, 1, -44),
		Position = UDim2.new(0, 0, 0, 44), BorderSizePixel = 0, Parent = root,
	})
	paint(sidebar, "BackgroundColor3", "Sidebar")
	New("UIStroke", { Color = Theme.Get("Line"), Thickness = 1, Transparency = 0.72,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = sidebar })

	-- barre de recherche de la sidebar (filtre les onglets en temps réel)
	local searchBox = New("TextBox", {
		Name = "Search", Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 0, 8),
		BackgroundTransparency = 0.25, TextColor3 = Theme.Get("Text"),
		FontFace = FontWeight(), TextSize = 12, Text = "", PlaceholderText = tostring(options.SearchText or "Rechercher..."),
		ClearTextOnFocus = false, BorderSizePixel = 0, TextXAlignment = Enum.TextXAlignment.Left,
		Parent = sidebar,
	})
	paint(searchBox, "BackgroundColor3", "Surface2")
	Corner(searchBox, 8)
	Stroke(searchBox, Theme.Get("Line"), 1, 0.85)
	Pad(searchBox, 0, 0, 26, 8)
	iconImage(sidebar, "search", 14, Theme.Get("Faint")).Position = UDim2.new(0, 16, 0, 16)

	local tabHolder = New("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
		ScrollBarImageColor3 = Theme.Get("Faint"), CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 1, -50),
		Position = UDim2.new(0, 4, 0, 44), Parent = sidebar,
	})
	List(tabHolder, 3)

	-- content ------------------------------------------------------------
	local content = New("Frame", {
		Name = "Content", Position = UDim2.new(0, sidebarWidth, 0, 44),
		Size = UDim2.new(1, -sidebarWidth, 1, -44), BackgroundTransparency = 1,
		Parent = root,
	})


	local window = setmetatable({
		_Gui = gui, _Root = root, _Topbar = topbar, _TabHolder = tabHolder,
		_Content = content, _Tabs = {}, _Options = options, _ToggleKey = options.ToggleKey,
		_Visible = true, _TabCount = 0, Destroyed = false,
		_Sounds = options.Sounds ~= false, _Connections = {}, _BaseSize = size,
		_TitleLabel = titleLabel, _SubtitleLabel = subtitleLabel, _LogoLabel = logoLabel,
		_SearchBox = searchBox,
	}, WindowClass)

	activeWindow = window

	-- footer de la sidebar style Pulse Hub : version a gauche + chip touche a droite
	if options.Footer then
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Footer),
			TextColor3 = Theme.Get("Faint"), Position = UDim2.new(0, 12, 1, -26),
			Size = UDim2.new(0, 120, 0, 14), Parent = sidebar,
		})
	end
	if options.ToggleKey then
		local keyChip = New("TextButton", {
			Name = "KeyChip", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
			Size = UDim2.fromOffset(68, 24), Position = UDim2.new(1, -74, 1, -30),
			Parent = sidebar,
		})
		paint(keyChip, "BackgroundColor3", "Surface2")
		Corner(keyChip, 8)
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 11,
			Text = tostring(options.ToggleKey.Name or options.ToggleKey),
			TextColor3 = Theme.Get("Muted"), Size = UDim2.fromScale(1, 1), Parent = keyChip,
		})
		keyChip.MouseButton1Click:Connect(function()
			window:Toggle()
		end)
	end

	-- filtre de la sidebar : tape pour trouver un onglet
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(searchBox.Text)
		for name, tab in pairs(window._Tabs) do
			tab._Button.Visible = query == ""
				or string.find(string.lower(name), query, 1, true) ~= nil
		end
	end)

	-- dragging -----------------------------------------------------------
	do
		local dragging, dragStart, startPos
		topbar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				startPos = root.Position
			end
		end)
		table.insert(window._Connections, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - dragStart
				root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end))
		table.insert(window._Connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
	end

	-- toggle key ---------------------------------------------------------
	table.insert(window._Connections, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if UserInputService:GetFocusedTextBox() then return end
		if not window._ToggleKey then return end
		if input.UserInputType == Enum.UserInputType.Keyboard
			and input.KeyCode == window._ToggleKey then
			window:Toggle()
		end
	end))

	closeButton.MouseButton1Click:Connect(function()
		window:Destroy()
	end)
	minimizeButton.MouseButton1Click:Connect(function()
		window:Toggle()
	end)
	-- maximize : bascule entre la taille de base et plein écran élargi
	maximizeButton.MouseButton1Click:Connect(function()
		if window.Destroyed then return end
		local maximized = window._Maximized
		window._Maximized = not maximized
		if not maximized then
			window._RestoreSize = window._BaseSize or window._Root.Size
			window._BaseSize = UDim2.fromOffset(1100, 660)
			Tween(window._Root, 0.24, { Size = window._BaseSize })
		else
			window._BaseSize = window._RestoreSize or UDim2.fromOffset(812, 584)
			Tween(window._Root, 0.24, { Size = window._BaseSize })
		end
		playSound("swoosh", 1.05, 0.5)
	end)

	-- optional floating open button ---------------------------------------
	if options.OpenButton ~= false then
		local button = New("TextButton", {
			Name = "OpenButton", AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0), Size = UDim2.fromOffset(44, 44),
			Text = string.sub(tostring(options.Title or "P"), 1, 1),
			FontFace = FontWeight(Enum.FontWeight.Bold), TextSize = 18,
			TextColor3 = Theme.Get("OnAccent"), BorderSizePixel = 0, AutoButtonColor = false,
			Parent = gui,
		})
		paint(button, "BackgroundColor3", "Accent")
		Corner(button, 12)
		Stroke(button, Theme.Get("Background"), 2, 0.35)
		button.MouseButton1Click:Connect(function() window:Toggle() end)
		window._OpenButton = button
	end

	-- poignée de redimensionnement (coin bas-droit) ------------------------
	do
		local resizing, dragStart, startSize
		local grip = New("TextButton", {
			Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 0.5,
			Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -18, 1, -18),
			BorderSizePixel = 0, ZIndex = 60, Parent = root,
		})
		paint(grip, "BackgroundColor3", "Muted")
		Corner(grip, 4)
		grip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				resizing = true
				dragStart = input.Position
				startSize = root.Size
			end
		end)
		table.insert(window._Connections, UserInputService.InputChanged:Connect(function(input)
			if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - dragStart
				local width = math.clamp(startSize.X.Offset + delta.X, sidebarWidth + 240, 1500)
				local height = math.clamp(startSize.Y.Offset + delta.Y, 420, 950)
				window._BaseSize = UDim2.new(0, width, 0, height)
				root.Size = window._BaseSize
			end
		end))
		table.insert(window._Connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				resizing = false
			end
		end))
	end

	-- loading screen (style Pulse Hub) : logo + titre + spinner ------------
	do
		local loadingDuration = tonumber(options.LoadingDuration) or 1.4
		if options.LoadingEnabled ~= false then
			root.Visible = false
			if window._OpenButton then window._OpenButton.Visible = false end
			local card = New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(300, 132), BorderSizePixel = 0, ZIndex = 200, Parent = gui,
			})
			paint(card, "BackgroundColor3", "Surface")
			Corner(card, 14)
			Stroke(card, Theme.Get("Line"), 1, 0.7)
			local logoTile = New("Frame", {
				Size = UDim2.fromOffset(42, 42), Position = UDim2.new(0.5, -21, 0, 20),
				BorderSizePixel = 0, Parent = card,
			})
			paint(logoTile, "BackgroundColor3", "Accent")
			Corner(logoTile, 10)
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.Bold), TextSize = 20,
				Text = string.sub(tostring(options.LoadingTitle or options.Title or "Z"), 1, 1),
				TextColor3 = Theme.Get("OnAccent"), Size = UDim2.fromScale(1, 1), Parent = logoTile,
			})
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 15,
				Text = tostring(options.LoadingTitle or options.Title or "ZEC Hub"),
				TextColor3 = Theme.Get("Text"), Size = UDim2.new(1, -20, 0, 18),
				Position = UDim2.new(0, 10, 0, 70), Parent = card,
			})
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12,
				Text = tostring(options.LoadingSubtitle or options.Subtitle or "Chargement..."),
				TextColor3 = Theme.Get("Muted"), Size = UDim2.new(1, -20, 0, 14),
				Position = UDim2.new(0, 10, 0, 88), Parent = card,
			})
			local spinner = New("ImageLabel", {
				BackgroundTransparency = 1, Image = resolveIcon("loader"), ImageColor3 = Theme.Get("Accent"),
				Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0.5, -9, 1, -28), Parent = card,
			})
			Tween(spinner, 1.1, { Rotation = 360 }, Enum.EasingStyle.Linear, nil, -1)
			window._LoadingCard = card
			task.delay(loadingDuration, function()
				if window.Destroyed then return end
				pcall(function()
					local fade = Tween(card, 0.28, { BackgroundTransparency = 1 })
					fade.Completed:Once(function() card:Destroy() end)
				end)
				root.Visible = true
				window:_playOpen()
			end)
		end
	end

	-- watermark FPS / ping (option Watermark = true) ------------------------
	if options.Watermark then
		local frames, elapsed = 0, 0
		local wm = New("Frame", {
			Name = "Watermark", BorderSizePixel = 0, Size = UDim2.fromOffset(190, 30),
			Position = UDim2.fromOffset(14, 14), ZIndex = 80, Parent = gui,
		})
		paint(wm, "BackgroundColor3", "Surface")
		Corner(wm, 8)
		Stroke(wm, Theme.Get("Line"), 1, 0.75)
		local wmLabel = New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12, Text = "...",
			TextColor3 = Theme.Get("Muted"), Size = UDim2.fromScale(1, 1), Parent = wm,
		})
		do
			local moving, offset
			wm.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch then
					moving = true
					offset = Vector2.new(input.Position.X - wm.AbsolutePosition.X,
						input.Position.Y - wm.AbsolutePosition.Y)
				end
			end)
			table.insert(window._Connections, UserInputService.InputChanged:Connect(function(input)
				if moving and (input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch) then
					wm.Position = UDim2.fromOffset(input.Position.X - offset.X, input.Position.Y - offset.Y)
				end
			end))
			table.insert(window._Connections, UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch then
					moving = false
				end
			end))
		end
		table.insert(window._Connections, RunService.Heartbeat:Connect(function(step)
			frames = frames + 1
			elapsed = elapsed + step
			if elapsed >= 0.5 then
				local fps = math.floor(frames / elapsed + 0.5)
				frames, elapsed = 0, 0
				local ping = 0
				pcall(function()
					ping = math.floor(Players.LocalPlayer:GetNetworkPing() * 1000 + 0.5)
				end)
				wmLabel.Text = fps .. " fps | " .. ping .. " ms | v" .. ZecUI.Version
			end
		end))
	end

	ShowNotification({
		Title = options.Title or "ZEC Hub", Kind = "success",
		Content = "ZecUI v" .. ZecUI.Version .. " loaded", Duration = 3,
	})

	return window
end

-- Toggle() : ouvre/ferme la fenêtre (avec pop + son).
function WindowClass:Toggle()
	if self.Destroyed then return end
	self:SetVisible(not self._Visible)
end

-- petite animation d'ouverture (pop + whoosh), style Pulse Hub
function WindowClass:_playOpen()
	local base = self._BaseSize or self._Root.Size
	self._BaseSize = base
	self._Root.Size = UDim2.new(base.X.Scale, math.max(base.X.Offset - 24, 80),
		base.Y.Scale, math.max(base.Y.Offset - 24, 60))
	Tween(self._Root, 0.24, { Size = base }, Enum.EasingStyle.Back)
	playSound("swoosh", 1, 0.8)
end

-- SetVisible(bool) : force l'état visible (animé).
function WindowClass:SetVisible(visible)
	if self.Destroyed then return end
	visible = visible and true or false
	self._Visible = visible
	self._Root.Visible = visible
	if visible then
		self:_playOpen()
	else
		playSound("swoosh", 0.85, 0.55)
	end
	if self._OpenButton then self._OpenButton.Visible = not visible end
end

-- Destroy() : détruit l'UI complète, déconnecte les connexions globales,
-- appelle OnDestroy avant. Après Destroy, CreateWindow redevient possible.
function WindowClass:Destroy()
	if self.Destroyed then return end
	self.Destroyed = true
	Safe(self.OnDestroy, self)
	if activeWindow == self then activeWindow = nil end
	for _, connection in ipairs(self._Connections or {}) do
		pcall(function() connection:Disconnect() end)
	end
	if self._LoadingCard and self._LoadingCard.Parent then
		self._LoadingCard:Destroy()
	end
	playSound("swoosh", 0.8, 0.5)
	self._Gui:Destroy()
end

-- SetAccent(color) : change la couleur d'accent partout, à chaud.
function WindowClass:SetAccent(color)
	Theme.SetAccent(color)
end

-- changement de titre/sous-titre à chaud (met à jour topbar + logo + bouton)
-- SetTitle(titre, sousTitre?) : change le titre (topbar + logo + bouton flottant).
function WindowClass:SetTitle(title, subtitle)
	title = tostring(title or "")
	if self._TitleLabel then self._TitleLabel.Text = title end
	if self._LogoLabel then self._LogoLabel.Text = string.sub(title, 1, 1) end
	if self._OpenButton then self._OpenButton.Text = string.sub(title, 1, 1) end
	if subtitle ~= nil then self:SetSubtitle(subtitle) end
end

-- SetSubtitle(texte) : change le sous-titre de la topbar.
function WindowClass:SetSubtitle(subtitle)
	if self._SubtitleLabel then self._SubtitleLabel.Text = tostring(subtitle or "") end
end

-- panneau des keybinds actifs (bas-gauche, style Pulse Hub ; KeybindList=false pour désactiver)
-- interne : enregistre/met à jour un bind dans le panneau KEYBINDS (bas-gauche).
function WindowClass:_setBind(name, label)
	if self._Options and self._Options.KeybindList == false then return end
	if not self._BindFrame then
		local frame = New("Frame", {
			Name = "KeybindList", AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -14), Size = UDim2.fromOffset(200, 0),
			AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
			Visible = false, ZIndex = 90, Parent = self._Gui,
		})
		paint(frame, "BackgroundColor3", "Surface")
		Corner(frame, 10)
		Stroke(frame, Theme.Get("Line"), 1, 0.7)
		Pad(frame, 8, 8, 10, 10)
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left, Text = "KEYBINDS",
			TextColor3 = Theme.Get("Faint"), Size = UDim2.new(1, 0, 0, 16), Parent = frame,
		})
		New("UIListLayout", {
			Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame,
		})
		self._BindFrame = frame
		self._BindRows = {}
	end
	local frame = self._BindFrame
	local rows = self._BindRows
	local key = tostring(name or "Bind")
	if label == nil or label == "" or label == "—" then
		if rows[key] then
			rows[key].frame:Destroy()
			rows[key] = nil
		end
	else
		local row = rows[key]
		if not row then
			local holder = New("Frame", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16),
				LayoutOrder = 2, Parent = frame,
			})
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
				Text = key, TextColor3 = Theme.Get("Muted"), Size = UDim2.new(1, -62, 1, 0),
				Parent = holder,
			})
			local valueLabel = New("TextLabel", {
				Name = "Value", BackgroundTransparency = 1,
				FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Right, Text = tostring(label),
				TextColor3 = Theme.Get("Accent"), Size = UDim2.new(0, 58, 1, 0),
				Position = UDim2.new(1, -58, 0, 0), Parent = holder,
			})
			row = { frame = holder, label = valueLabel }
			rows[key] = row
		else
			row.label.Text = tostring(label)
		end
	end
	frame.Visible = next(rows) ~= nil
end

-- liste des binds actifs { nom = touche } (lecture seule)
-- GetBinds() : table { nomDuBind = touche } des binds actifs.
function WindowClass:GetBinds()
	local binds = {}
	for name, row in pairs(self._BindRows or {}) do
		binds[name] = row.label.Text
	end
	return binds
end

-- ShowKeybindList(bool) : force l'affichage (ou le masquage) du panneau KEYBINDS.
-- ShowKeybindList(bool) : force l'affichage du panneau KEYBINDS (si non vide).
function WindowClass:ShowKeybindList(visible)
	if self._BindFrame then
		self._BindFrame.Visible = visible and next(self._BindRows or {}) ~= nil
	end
end

function WindowClass:Notify(options)
	return ShowNotification(options)
end

-- TabGroup(nom) : label de groupe dans la sidebar (texte capitales, séparateur).
function WindowClass:TabGroup(name)
	local label = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(tostring(name or "")),
		TextColor3 = Theme.Get("Faint"), Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = self._TabCount * 1000, Parent = self._TabHolder,
	})
	Pad(label, 6, 0, 10, 0)
	return label
end

-- Tab({ Name, Icon, Badge }) ou Tab("Nom", "icone") : nouvel onglet.
-- Icon : nom lucide intégré, alias legacy, "rbxassetid://..." ou "none".
-- Badge : pastille d'accent (tab:SetBadge(bool) ensuite).
function WindowClass:Tab(options, icon)
	if type(options) == "string" then options = { Name = options, Icon = icon } end
	options = options or {}
	local name = tostring(options.Name or "Tab")
	self._TabCount = self._TabCount + 1

	local button = New("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 36), LayoutOrder = self._TabCount * 1000 + 1,
		Parent = self._TabHolder,
	})
	-- style Pulse Hub : pas de fond de ligne ; l'icone vit dans une tuile
	-- carree qui s'allume en orange quand l'onglet est actif
	local tile = New("Frame", {
		Name = "TabTile", BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 8, 0.5, -14),
		Parent = button,
	})
	Corner(tile, 8)
	local holder = iconImage(tile, options.Icon, 16, Theme.Get("Muted"))
	holder.Position = UDim2.new(0.5, -8, 0.5, -8)
	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = name, TextColor3 = Theme.Get("Muted"),
		Position = UDim2.new(0, 44, 0, 0), Size = UDim2.new(1, -52, 1, 0), Parent = button,
	})

	local page = New("ScrollingFrame", {
		Name = name .. "Page", BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Get("Faint"),
		CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -24, 1, -20), Position = UDim2.new(0, 12, 0, 10),
		Visible = false, Parent = self._Content,
	})
	List(page, 4)

	-- header de page style Pulse Hub : titre + description de la tab
	if options.Desc then
		local pageHeader = New("Frame", {
			Name = "PageHeader", BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 40), LayoutOrder = -10, Parent = page,
		})
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.Bold), TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Left, Text = name,
			TextColor3 = Theme.Get("Text"), Size = UDim2.new(1, 0, 0, 20), Parent = pageHeader,
		})
		New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Desc),
			TextColor3 = Theme.Get("Muted"), Size = UDim2.new(1, 0, 0, 14),
			Position = UDim2.new(0, 0, 0, 22), Parent = pageHeader,
		})
	end

	local tab = setmetatable({
		_Window = self, _Name = name, _Button = button, _Page = page, _Icon = holder, _Tile = tile,
		_LastSection = nil, _Sections = {}, _ColumnsFrame = nil,
	}, TabClass)
	self._Tabs[name] = tab

	if options.Badge then tab:SetBadge(true) end

	button.MouseButton1Click:Connect(function()
		playSound("click", 1, 0.7)
		self:SelectTab(tab)
	end)
	if self._TabCount == 1 then
		self:SelectTab(tab)
	end

	return tab
end

-- SelectTab(objetOuDNom) : sélectionne un onglet (objet renvoyé par Tab, ou nom).
function WindowClass:SelectTab(tab)
	if type(tab) == "string" then tab = self._Tabs[tab] end
	if not tab then return end
	for name, other in pairs(self._Tabs) do
		local selected = other == tab
		other._Page.Visible = selected
		-- style Pulse Hub : onglet actif = fond rouge sombre + texte/icône orange
		if other._Tile then
			Tween(other._Tile, 0.14, { BackgroundTransparency = selected and 0 or 1 })
			pcall(function() other._Tile.BackgroundColor3 = Theme.Get("Accent") end)
		end
		local label = other._Button:FindFirstChildOfClass("TextLabel")
		if label then
			Tween(label, 0.14, {
				TextColor3 = selected and Theme.Get("Accent") or Theme.Get("Muted"),
			})
		end
		local icon = other._Icon and other._Icon:FindFirstChild("IconImage")
		if icon then
			Tween(icon, 0.14, {
				ImageColor3 = selected and Theme.Get("OnAccent") or Theme.Get("Muted"),
			})
		end
	end
end

-- SelectTabByName(nom) : variante string explicite de SelectTab.
function WindowClass:SelectTabByName(name)
	self:SelectTab(name)
end

-- pastille d'accent sur l'onglet (notification visuelle, style Pulse Hub)
-- SetBadge(bool) : affiche/cache la pastille d'accent de l'onglet.
function TabClass:SetBadge(enabled)
	if not self._Badge then
		self._Badge = New("Frame", {
			Size = UDim2.fromOffset(8, 8), Position = UDim2.new(1, -14, 0.5, -4),
			BorderSizePixel = 0, Parent = self._Button,
		})
		paint(self._Badge, "BackgroundColor3", "Accent")
		Corner(self._Badge, 4)
	end
	self._Badge.Visible = enabled and true or false
end

-- ============================================================================
-- tab: sections & columns
-- ============================================================================

-- Columns() : passe l'onglet en 2 colonnes ; Side = "Left"/"Right" ensuite.
function TabClass:Columns()
	if self._ColumnsFrame then return self end
	local columnsFrame = New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = self._Page,
		LayoutOrder = 900,
	})
	New("UIListLayout", {
		Padding = UDim.new(0, 10), FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = columnsFrame,
	})
	self._ColumnsLeft = New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(0.5, -5, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = columnsFrame,
	})
	List(self._ColumnsLeft, 6)
	self._ColumnsRight = New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(0.5, -5, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = columnsFrame,
	})
	List(self._ColumnsRight, 6)
	self._ColumnsFrame = columnsFrame
	return self
end

-- interne : host des sections selon la colonne demandée.
function TabClass:sectionHost(side)
	if self._ColumnsFrame and side then
		return side == "Right" and self._ColumnsRight or self._ColumnsLeft
	end
	return self._Page
end

-- Section({ Name, Side }) ou Section("Nom") : nouvelle section de widgets.
-- Réutilise automatiquement le dernier header encore vide (comme Pulse Hub).
function TabClass:Section(options)
	if type(options) == "string" then options = { Name = options } end
	options = options or {}
	local host = self:sectionHost(options.Side)
	local name = tostring(options.Name or options.Title or "Section")

	local last = self._LastSection
	if last and not last._Used and last._Host == host then
		last:SetTitle(name)
		return last
	end

	-- style Pulse Hub : la section est une CARTE sombre arrondie avec un
	-- header (icône + titre + chevron) et le body des widgets. Cliquable sur
	-- le header pour replier/déplier.
	local section = New("Frame", {
		Name = name, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = host,
	})
	paint(section, "BackgroundColor3", "Surface")
	Corner(section, 10)
	Stroke(section, Theme.Get("Line"), 1, 0.88)
	Pad(section, 6, 8, 4, 10)

	local header = New("TextButton", {
		Name = "CardHeader", Text = "", AutoButtonColor = false,
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 0, Parent = section,
	})
	local headerIconHolder
	if options.Icon then
		local headerTile = New("Frame", {
			Name = "HeaderTile", BorderSizePixel = 0,
			Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 4, 0.5, -10),
			Parent = header,
		})
		paint(headerTile, "BackgroundColor3", "Accent")
		Corner(headerTile, 6)
		headerIconHolder = iconImage(headerTile, options.Icon, 13, Theme.Get("OnAccent"))
		headerIconHolder.Position = UDim2.new(0.5, -6, 0.5, -6)
	end
	local headerLabel = New("TextLabel", {
		Name = "CardTitle", BackgroundTransparency = 1,
		FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, Text = name,
		TextColor3 = Theme.Get("Text"),
		Size = UDim2.new(1, options.Icon and -54 or -34, 1, 0),
		Position = UDim2.new(0, options.Icon and 30 or 4, 0, 0), Parent = header,
	})
	local chevron = New("TextLabel", {
		Name = "Chevron", BackgroundTransparency = 1,
		FontFace = FontWeight(Enum.FontWeight.Bold), TextSize = 12, Text = "⌄",
		TextColor3 = Theme.Get("Faint"), Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(1, -24, 0.5, -10), Parent = header,
	})

	local body = New("Frame", {
		Name = "CardBody", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = section,
	})
	New("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

	local collapsed = false
	local function setCollapsed(nextCollapsed)
		collapsed = nextCollapsed and true or false
		body.Visible = not collapsed
		chevron.Text = collapsed and "›" or "⌄"
		chevron.Rotation = collapsed and 0 or 0
		playSound("swoosh", collapsed and 0.95 or 1.2, 0.45)
	end
	header.MouseButton1Click:Connect(function()
		setCollapsed(not collapsed)
	end)
	if options.Collapsed then setCollapsed(true) end

	local handle = setmetatable({
		_Tab = self, _Section = section, _Body = body, _Host = host, _Header = header,
		_HeaderLabel = headerLabel, _HeaderIcon = headerIconHolder,
		_SetCollapsed = setCollapsed,
		_Used = false, _Count = 0,
	}, SectionClass)
	self._LastSection = handle
	table.insert(self._Sections, handle)
	return handle
end

-- Group(...) : alias de Section (compat anciens scripts).
function TabClass:Group(options)
	return self:Section(options)
end

-- Header(nom, side?) : alias de Section.
function TabClass:Header(name, side)
	return self:Section({ Name = name, Side = side })
end

-- Note(texte, side?) : paragraphe d'information.
function TabClass:Note(text, side)
	return self:Section({ Name = "Note", Side = side }):Paragraph({ Title = tostring(text) })
end

-- SetTitle(nom) : renomme le header de la section.
function SectionClass:SetTitle(name)
	if self._HeaderLabel then
		self._HeaderLabel.Text = tostring(name or "")
	end
end

-- SetCollapsed(bool) : replie/déplie la carte (chevron Pulse Hub).
function SectionClass:SetCollapsed(collapsed)
	if self._SetCollapsed then self._SetCollapsed(collapsed) end
end

-- Container({ Height, Size }) : frame libre pour héberger vos propres GUIs
-- (listes de joueurs, grids custom...). Retourne l'Instance Frame.
-- Container({ Height, Size }) — frame libre pour vos propres GUIs.
-- Exemple : local f = sec:Container({ Height = 150 }) ; vos Instances -> f
function SectionClass:Container(options)
	options = options or {}
	self._Used = true
	self._Count = self._Count + 1
	return New("Frame", {
		Name = "Container", BackgroundTransparency = 1,
		Size = options.Size or UDim2.new(1, 0, 0, options.Height or 120),
		LayoutOrder = self._Count, Parent = self._Body,
	})
end

-- ============================================================================
-- éléments de section
--   Chaque élément construit sa ligne dans self._Body, s'enregistre (ordre),
--   expose un handle colon-only (Get/Set/SetSilent...) et s'inscrit dans les
--   flags si Flag= est fourni. Sons d'interface joués sur les interactions.
-- ============================================================================

-- register : marque la section "utilisée" (empêche la réutilisation du header).
local function register(handle, element)
	handle._Used = true
	handle._Count = handle._Count + 1
	return element
end

-- Paragraph({ Title, Text, Icon, Desc }) : bloc de texte (RichText supporté).
-- Handle : :Set(nouveauTexte).
-- Paragraph({ Title, Text, Icon }) — bloc de texte RichText (gras, couleurs).
-- Exemple : sec:Paragraph({ Title = "Info", Text = "Supporte <b>RichText</b>" })
function SectionClass:Paragraph(options)
	options = options or {}
	local order = self._Count + 1
	local card = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.35, BorderSizePixel = 0, LayoutOrder = order, Parent = self._Body,
	})
	paint(card, "BackgroundColor3", "Surface2")
	register(self, card)
	Corner(card, 9)
	Pad(card, 9, 9, 11, 11)
		local text = New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12, TextWrapped = true,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
			Text = tostring(options.Text or options.Desc or ""), TextColor3 = Theme.Get("Muted"),
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
		})
		if options.Title then
			local titleX = 0
			if options.Icon then
				iconImage(card, options.Icon, 16, Theme.Get("Accent")).Position = UDim2.new(0, 0, 0, 0)
				titleX = 24
			end
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Title),
				TextColor3 = Theme.Get("Text"), Size = UDim2.new(1, -titleX, 0, 16),
				Position = UDim2.new(0, titleX, 0, 0), Parent = card,
			})
			text.Position = UDim2.new(0, titleX, 0, 20)
		end
	local handle = { _Card = card }
	function handle:Set(value)
		text.Text = tostring(value or "")
	end
	registerFlag(options, function() return text.Text end, function(value) handle:Set(value) end)
	return handle
end

-- Divider() : ligne séparatrice.
function SectionClass:Divider()
	local line = New("Frame", {
		Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Get("Line"),
		BackgroundTransparency = 0.4, BorderSizePixel = 0,
		LayoutOrder = self._Count + 1, Parent = self._Body,
	})
	register(self, line)
	return line
end

-- Button({ Text, Icon, Callback }) : bouton pleine largeur.
-- Handle : :SetText("...").
-- Button({ Text, Icon, Callback }) — bouton pleine largeur, hover animé.
-- Exemple : sec:Button({ Text = "Rejoin", Icon = "zap" })
function SectionClass:Button(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 30, "TextButton")
	register(self, row)
	Corner(row, 9)
	paint(row, "BackgroundColor3", "Surface2")
	row.BackgroundTransparency = 0.3

	if options.Icon then
		local holder = iconImage(row, options.Icon, 15, Theme.Get("Muted"))
		holder.Position = UDim2.new(0, 12, 0.5, -7)
	end
	local label = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(options.Text or options.Title or options.Name or "Button"), TextColor3 = Theme.Get("Text"),
		Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, options.Icon and 36 or 12, 0, 0),
		Parent = row,
	})
	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 13, Text = "→",
		TextColor3 = Theme.Get("Faint"), Size = UDim2.fromOffset(16, 16),
		Position = UDim2.new(1, -22, 0.5, -8), Parent = row,
	})

	local handle = { _Row = row, _Label = label }
	row.MouseEnter:Connect(function()
		Tween(row, 0.12, { BackgroundTransparency = 0.05 })
	end)
	row.MouseLeave:Connect(function()
		Tween(row, 0.12, { BackgroundTransparency = 0.3 })
	end)
	row.MouseButton1Click:Connect(function()
		playSound("click", 1, 0.9)
		Safe(options.Callback, row)
	end)
	function handle:SetText(value)
		label.Text = tostring(value or "")
	end
	return handle
end

-- Toggle({ Text, Desc, Default, Callback, Flag, Tooltip }) : interrupteur.
-- Handle : Get(), Set(v, silent), SetSilent(v).
-- Toggle({ Text, Desc, Default, Callback, Flag, Tooltip }) : interrupteur.
-- Exemple : sec:Toggle({ Text = "Aim", Default = false, Flag = "aim" })
function SectionClass:Toggle(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, options.Desc and 40 or 31)
	register(self, row)
	rowTitle(row, options)

	local track = New("Frame", {
		Size = UDim2.fromOffset(36, 18), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), BorderSizePixel = 0, Parent = row,
	})
	paint(track, "BackgroundColor3", "Elevated")
	Corner(track, 9)
	local knob = New("Frame", {
		Size = UDim2.fromOffset(12, 12), Position = UDim2.new(0, 3, 0.5, -6),
		BorderSizePixel = 0, Parent = track,
	})
	paint(knob, "BackgroundColor3", "Text")
	Corner(knob, 6)

	local button = New("TextButton", {
		Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row,
	})

	local value = options.Default and true or false
	local handle = { _Row = row, _Track = track, _Knob = knob, _Value = value }

	local function render(instant)
		local properties = {
			BackgroundColor3 = value and Theme.Get("Accent") or Theme.Get("Elevated"),
			Position = value and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6),
		}
		if instant then
			track.BackgroundColor3 = properties.BackgroundColor3
			knob.Position = properties.Position
		else
			Tween(track, 0.14, { BackgroundColor3 = properties.BackgroundColor3 })
			Tween(knob, 0.14, { Position = properties.Position })
		end
	end

	function handle:Get() return value end
	function handle:Set(nextValue, silent)
		value = nextValue and true or false
		handle._Value = value
		render()
		if not silent then Safe(options.Callback, value) end
	end
	function handle:SetSilent(nextValue) handle:Set(nextValue) end

	button.MouseButton1Click:Connect(function()
		playSound("switch", not value and 1 or 0.82, 0.9)
		handle:Set(not value)
	end)
	render(true)
	registerFlag(options, function() return value end, function(nextValue) handle:Set(nextValue) end)
	return handle
end

-- ToggleKey({ Text, Default, Bind, Callback, OnBind }) : toggle + bind ;
-- appuyer sur la touche inverse le toggle. Retourne (toggle, keybind).
-- ToggleKey({ Text, Default, Bind, Callback, OnBind }) — la touche inverse le
-- toggle. Exemple : sec:ToggleKey({ Text = "Noclip", Bind = Enum.KeyCode.V })
function SectionClass:ToggleKey(options)
	options = options or {}
	local toggle = self:Toggle({
		Text = options.Text, Desc = options.Desc, Default = options.Default, Flag = options.Flag,
	})
	local keybind = self:Keybind({
		Text = tostring(options.Text or "Key") .. " Bind", Default = options.Bind,
		Callback = function(label, input)
			Safe(options.OnBind, input, label)
			toggle:Set(not toggle:Get())
		end,
	})
	return toggle, keybind
end

-- Slider({ Text, Min, Max, Default, Decimals, Callback, Flag, Tooltip,
--   Live (callback à chaque mouvement), InputBox (champ éditable) }).
-- Handle : Get(), Set(v, silent), SetSilent(v), Refresh().
-- Slider({ Text, Min, Max, Default, Decimals, Suffix, InputBox, Live, ... }).
-- Exemple : sec:Slider({ Text = "FOV", Min = 30, Max = 360, Default = 120,
--   Suffix = "deg", InputBox = true, Live = true })
function SectionClass:Slider(options)
	options = options or {}
	local minimum = tonumber(options.Min) or 0
	local maximum = tonumber(options.Max) or 100
	local decimals = math.max(0, math.floor(tonumber(options.Decimals) or 0))
	local factor = 10 ^ decimals

	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, BorderSizePixel = 0,
		LayoutOrder = self._Count + 1, Parent = self._Body,
	})
	register(self, row)
	attachTooltip(row, options.Tooltip)
	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, Text = tostring(options.Text or options.Title or options.Name or "Slider"),
		TextColor3 = Theme.Get("Text"), Size = UDim2.new(1, -70, 0, 15), Parent = row,
	})
	local valueLabel = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right, Text = "",
		TextColor3 = Theme.Get("Accent"), Size = UDim2.new(0, 60, 0, 16),
		Position = UDim2.new(1, -60, 0, 0), Parent = row,
	})

	-- champ éditable à la place du label (InputBox = true, style WindUI)
	local valueBox
	if options.InputBox then
		valueBox = New("TextBox", {
			Size = UDim2.new(0, 60, 0, 20), Position = UDim2.new(1, -60, 0, -2),
			BackgroundTransparency = 0.3, TextColor3 = Theme.Get("Accent"),
			FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12, Text = "",
			ClearTextOnFocus = false, BorderSizePixel = 0, Parent = row,
		})
		paint(valueBox, "BackgroundColor3", "Elevated")
		Corner(valueBox, 5)
	end

	local track = New("Frame", {
		Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 0, 28),
		BackgroundColor3 = Theme.Get("Elevated"), BorderSizePixel = 0, Parent = row,
	})
	Corner(track, 3)
	local fill = New("Frame", {
		Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = track,
	})
	paint(fill, "BackgroundColor3", "Accent")
	Corner(fill, 3)
	local knob = New("Frame", {
		Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = Theme.Get("Text"),
		BorderSizePixel = 0, ZIndex = 2, Parent = track,
	})
	Corner(knob, 7)

	local value = math.clamp(tonumber(options.Default) or minimum, minimum, maximum)
	local handle = { _Row = row, _Value = value }

	local suffix = options.Suffix and (" " .. tostring(options.Suffix)) or ""
	local function format(input)
		return tostring(math.floor(input * factor + 0.5) / factor) .. suffix
	end
	local function render()
		local alpha = (value - minimum) / math.max(maximum - minimum, 1e-6)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = format(value)
		if valueBox then
			local focused = false
			pcall(function()
				focused = UserInputService:GetFocusedTextBox() == valueBox
			end)
			if not focused then valueBox.Text = format(value) end
		end
	end
	if valueBox then
		valueBox.FocusLost:Connect(function(enterPressed)
			if not enterPressed then return end
			local parsed = tonumber(string.match(valueBox.Text, "[-%d%.]+"))
			if parsed then
				handle:Set(parsed)
			else
				valueBox.Text = format(value)
			end
		end)
	end

	local dragging = false
	local function fromX(x)
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		value = math.floor((minimum + alpha * (maximum - minimum)) * factor + 0.5) / factor
		handle._Value = value
		render()
		if options.Live then Safe(options.Callback, value) end
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				dragging = false
				playSound("tick", 1.15, 0.7)
				Safe(options.Callback, value)
			end
		end
	end)

	function handle:Get() return value end
	function handle:Set(nextValue, silent)
		value = math.clamp(tonumber(nextValue) or minimum, minimum, maximum)
		handle._Value = value
		render()
		if not silent then Safe(options.Callback, value) end
	end
	function handle:SetSilent(nextValue) handle:Set(nextValue) end
	function handle:Refresh() render() end

	render()
	registerFlag(options, function() return value end, function(nextValue) handle:Set(nextValue) end)
	return handle
end

-- Dropdown({ Text, Options, Default, Multi, Callback, Flag, Tooltip }).
-- Options : strings ou { { code = "Head", label = "Head" } } ;
-- Multi : callback reçoit { [code] = true } ; boutons Tout/Aucun ;
-- recherche intégrée dès 8 options. Handle : Get/Set/SetOptions/Open/Close/Toggle.
-- Dropdown({ Text, Options, Default, Multi, PlaceHolder, ... }).
-- Exemple : sec:Dropdown({ Text = "Part", Options = {"Head","Torso"},
--   Default = "Head" }) ; multi -> boutons Tout/Aucun + recherche >= 8 options.
function SectionClass:Dropdown(options)
	options = options or {}
	local multi = options.Multi and true or false

	local row = buildRow(self._Body, self._Count + 1, 31)
	register(self, row)
	rowTitle(row, options, UDim2.new(1, -160, 1, 0))

	-- chip de valeur style Pulse Hub : fond sombre arrondi + valeur + chevron
	local valueChip = New("Frame", {
		Name = "ValueChip", BorderSizePixel = 0, BackgroundTransparency = 0.15,
		Size = UDim2.fromOffset(128, 24), Position = UDim2.new(1, -36, 0.5, -12),
		Parent = row,
	})
	paint(valueChip, "BackgroundColor3", "Surface2")
	Corner(valueChip, 8)
	local selectedLabel = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(options.PlaceHolder or options.Placeholder or "—"),
		TextColor3 = Theme.Get("Muted"), Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.new(0, 6, 0, 0), Parent = valueChip,
	})
	New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 11, Text = "▼",
		TextColor3 = Theme.Get("Faint"), Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(1, -18, 0.5, -7), Parent = valueChip,
	})

	local list = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 0.25, BorderSizePixel = 0,
		ClipsDescendants = true, LayoutOrder = self._Count + 2, Visible = false,
		Parent = self._Body,
	})
	paint(list, "BackgroundColor3", "Surface2")
	Corner(list, 9)
	Pad(list, 5, 5, 5, 5)
	local listHolder = New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = list,
	})
	List(listHolder, 2)

	local value = multi and (type(options.Default) == "table" and options.Default or {}) or options.Default
	local entries = {}

	-- recherche interne quand la liste est longue (>= 8 options)
	local listSearch = New("TextBox", {
		Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 5),
		BackgroundTransparency = 0.3, TextColor3 = Theme.Get("Text"),
		FontFace = FontWeight(), TextSize = 12, Text = "", PlaceholderText = "Rechercher...",
		ClearTextOnFocus = false, BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = list,
	})
	paint(listSearch, "BackgroundColor3", "Elevated")
	Corner(listSearch, 6)

	-- boutons Tout / Aucun pour la sélection multiple
	if multi then
		local bulkRow = New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = 99999, Visible = false, Parent = listHolder,
		})
		local selectAllButton = New("TextButton", {
			Text = "Tout", FontFace = FontWeight(), TextSize = 12, AutoButtonColor = false,
			BackgroundTransparency = 0.3, TextColor3 = Theme.Get("Text"), BorderSizePixel = 0,
			Size = UDim2.new(0.5, -3, 1, 0), Parent = bulkRow,
		})
		paint(selectAllButton, "BackgroundColor3", "Elevated")
		Corner(selectAllButton, 6)
		local clearAllButton = New("TextButton", {
			Text = "Aucun", FontFace = FontWeight(), TextSize = 12, AutoButtonColor = false,
			BackgroundTransparency = 0.3, TextColor3 = Theme.Get("Muted"), BorderSizePixel = 0,
			Size = UDim2.new(0.5, -3, 1, 0), Position = UDim2.new(0.5, 3, 0, 0), Parent = bulkRow,
		})
		paint(clearAllButton, "BackgroundColor3", "Elevated")
		Corner(clearAllButton, 6)
		selectAllButton.MouseButton1Click:Connect(function()
			for code, entry in pairs(entries) do
				value[code] = true
				entry.check.Text = "✓"
			end
			selectedLabel.Text = selectedText()
			playSound("click", 1.15, 0.8)
			Safe(options.Callback, value)
		end)
		clearAllButton.MouseButton1Click:Connect(function()
			for code, entry in pairs(entries) do
				value[code] = nil
				entry.check.Text = ""
			end
			selectedLabel.Text = selectedText()
			playSound("click", 0.95, 0.8)
			Safe(options.Callback, value)
		end)
		bulkRow.Visible = true
	end

	listSearch:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(listSearch.Text)
		for _, entry in pairs(entries) do
			entry.button.Visible = query == ""
				or string.find(string.lower(entry.label), query, 1, true) ~= nil
		end
	end)

	local handle = { _Row = row, _List = list, _Entries = entries }

	local function selectedText()
		if multi then
			local count = 0
			for _ in pairs(value) do count = count + 1 end
			return (count == 0 and "—" or count .. " selected")
		end
		return value == nil and "—" or tostring(value)
	end

	local function rebuild()
		for _, entry in pairs(entries) do entry.button:Destroy() end
		table.clear(entries)
		local hasSearch = #(options.Options or {}) >= 8
		listSearch.Visible = hasSearch
		listHolder.Position = hasSearch and UDim2.fromOffset(0, 30) or UDim2.new()
		for index, item in ipairs(options.Options or {}) do
			local label, code
			if type(item) == "table" then
				code = tostring(item.code)
				label = tostring(item.label or item.code)
			else
				code = tostring(item)
				label = tostring(item)
			end
			local entryButton = New("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 26), LayoutOrder = index, Parent = listHolder,
			})
			Corner(entryButton, 6)
			New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
				Text = label, TextColor3 = Theme.Get("Text"),
				Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(1, -30, 1, 0), Parent = entryButton,
			})
			local check = New("TextLabel", {
				BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 12, Text = "",
				TextColor3 = Theme.Get("Accent"), Size = UDim2.fromOffset(16, 16),
				Position = UDim2.new(1, -20, 0.5, -8), Parent = entryButton,
			})
			entries[code] = { button = entryButton, check = check, label = label }
			entryButton.MouseEnter:Connect(function()
				entryButton.BackgroundColor3 = Theme.Get("Elevated")
				entryButton.BackgroundTransparency = 0.35
			end)
			entryButton.MouseLeave:Connect(function()
				entryButton.BackgroundTransparency = 1
			end)
			entryButton.MouseButton1Click:Connect(function()
				if multi then
					if value[code] then
						value[code] = nil
						check.Text = ""
					else
						value[code] = true
						check.Text = "✓"
					end
					selectedLabel.Text = selectedText()
					playSound("click", 1.15, 0.8)
					Safe(options.Callback, value)
				else
					value = code
					for code2, entry2 in pairs(entries) do
						entry2.check.Text = code2 == code and "✓" or ""
					end
					selectedLabel.Text = selectedText()
					playSound("click", 1.15, 0.8)
					handle:Close()
					Safe(options.Callback, code)
				end
			end)
		end
		if multi then
			for code, entry in pairs(entries) do
				entry.check.Text = value[code] and "✓" or ""
			end
		elseif value ~= nil then
			for code, entry in pairs(entries) do
				entry.check.Text = code == tostring(value) and "✓" or ""
			end
		end
		selectedLabel.Text = selectedText()
	end

	local open = false
	function handle:Open()
		if open then return end
		open = true
		list.Visible = true
		playSound("swoosh", 1.35, 0.5)
		list.Size = UDim2.new(1, 0, 0,
			math.min(listHolder.AbsoluteSize.Y + (listSearch.Visible and 40 or 10), 220))
	end
	function handle:Close()
		if not open then return end
		open = false
		list.Visible = false
		playSound("swoosh", 1.1, 0.4)
		list.Size = UDim2.new(1, 0, 0, 0)
	end
	function handle:Toggle()
		if open then handle:Close() else handle:Open() end
	end

	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then handle:Toggle() end
	end)

	function handle:Get() return value end
	function handle:Set(nextValue, silent)
		if multi then
			value = type(nextValue) == "table" and nextValue or {}
			for code, entry in pairs(entries) do
				entry.check.Text = value[code] and "✓" or ""
			end
		else
			value = nextValue
			for code, entry in pairs(entries) do
				entry.check.Text = code == tostring(nextValue) and "✓" or ""
			end
		end
		selectedLabel.Text = selectedText()
		if not silent then Safe(options.Callback, value) end
	end
	function handle:SetSilent(nextValue) handle:Set(nextValue) end
	function handle:SetOptions(nextOptions)
		options.Options = nextOptions
		rebuild()
	end

	rebuild()
	registerFlag(options, function() return value end, function(nextValue) handle:Set(nextValue) end)
	return handle
end

-- Keybind({ Text, Default, Callback, Flag, Mode, OnPressed, OnModeChanged, Tooltip }).
-- Default : EnumItem ("Enum.KeyCode.E") ou rien ; Escape efface.
-- Mode : "Always"/"Toggle"/"Hold" (chip cliquable, style Rayfield) ;
-- OnPressed(bool) est appelé selon le mode. Handle : Get/GetLabel/Set/GetMode/SetMode.
-- Keybind({ Text, Default, Mode, OnPressed, OnModeChanged, ... }).
-- Exemple : sec:Keybind({ Text = "Fly", Mode = "Toggle", Default = Enum.KeyCode.F,
--   OnPressed = function(pressed) end }) ; Always/Toggle/Hold par clic chip.
function SectionClass:Keybind(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 30)
	register(self, row)
	rowTitle(row, options, UDim2.new(1, -170, 1, 0))

	local chip = New("TextButton", {
		Size = UDim2.fromOffset(84, 22), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), BackgroundTransparency = 0.3,
		BorderSizePixel = 0, AutoButtonColor = false, Text = "", Parent = row,
	})
	paint(chip, "BackgroundColor3", "Elevated")
	Corner(chip, 6)
	local chipLabel = New("TextLabel", {
		BackgroundTransparency = 1, FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12,
		Text = "—", TextColor3 = Theme.Get("Muted"), Size = UDim2.fromScale(1, 1), Parent = chip,
	})

	-- mode de déclenchement, style Rayfield : Always / Toggle / Hold
	local MODES = { "Always", "Toggle", "Hold" }
	local mode = options.Mode
	if mode ~= nil and table.find(MODES, mode) == nil then mode = nil end
	local modeChip, modeLabel
	if mode ~= nil then
		modeChip = New("TextButton", {
			Size = UDim2.fromOffset(58, 18), AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -104, 0.5, 0), BackgroundTransparency = 0.5,
			BorderSizePixel = 0, AutoButtonColor = false, Text = "", Parent = row,
		})
		paint(modeChip, "BackgroundColor3", "Surface2")
		Corner(modeChip, 6)
		modeLabel = New("TextLabel", {
			BackgroundTransparency = 1, FontFace = FontWeight(), TextSize = 11,
			Text = tostring(mode), TextColor3 = Theme.Get("Faint"),
			Size = UDim2.fromScale(1, 1), Parent = modeChip,
		})
	end

	local value = options.Default
	local capturing = false
	local window = self._Tab and self._Tab._Window

	local function keyLabel(input)
		if not input then return "—" end
		if typeof(input) == "EnumItem" then return input.Name end
		-- fallback : certains environnements représentent les EnumItem en tables
		if type(input) == "table" and input.EnumType ~= nil and input.Name ~= nil then
			return tostring(input.Name)
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then return "MouseLeft" end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then return "MouseRight" end
		if input.UserInputType == Enum.UserInputType.MouseButton3 then return "MouseMiddle" end
		return input.KeyCode and input.KeyCode.Name or tostring(input)
	end

	local function render()
		chipLabel.Text = capturing and "..." or keyLabel(value)
	end

	local function commit(input)
		local cleared = input.UserInputType == Enum.UserInputType.Keyboard
			and (input.KeyCode == Enum.KeyCode.Unknown or input.KeyCode == Enum.KeyCode.Escape)
		value = cleared and nil or input
		render()
		playSound("tick", 1.2, 0.7)
		if window then
			window:_setBind(tostring(options.Text or options.Name or "Bind"), cleared and nil or keyLabel(value))
		end
		Safe(options.Callback, cleared and nil or keyLabel(value), value)
	end

	chip.MouseButton1Click:Connect(function()
		playSound("click", 0.9, 0.7)
		capturing = true
		render()
		local connection
		connection = UserInputService.InputBegan:Connect(function(input, processed)
			if processed then return end
			if input.UserInputType == Enum.UserInputType.Keyboard
				or input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.MouseButton3 then
				capturing = false
				connection:Disconnect()
				commit(input)
			end
		end)
	end)

	local handle = { _Row = row, _Chip = chip }

	-- comportement du mode : Hold = appuyé/relâché, Toggle = inverse à chaque pression
	if mode ~= nil then
		local pressed = false
		local function syncModeLabel()
			if modeLabel then modeLabel.Text = tostring(mode) end
		end
		modeChip.MouseButton1Click:Connect(function()
			local index = table.find(MODES, mode) or 1
			mode = MODES[(index % #MODES) + 1]
			syncModeLabel()
			playSound("click", 1.1, 0.6)
			Safe(options.OnModeChanged, mode)
		end)
		if window then
			table.insert(window._Connections, UserInputService.InputBegan:Connect(function(input, processed)
				if processed or capturing then return end
				if typeof(value) ~= "EnumItem" then return end
				if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == value then
					if mode == "Hold" then
						pressed = true
						Safe(options.OnPressed, true)
					elseif mode == "Toggle" then
						pressed = not pressed
						Safe(options.OnPressed, pressed)
					end
				end
			end))
			table.insert(window._Connections, UserInputService.InputEnded:Connect(function(input)
				if mode == "Hold" and typeof(value) == "EnumItem"
					and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == value then
					pressed = false
					Safe(options.OnPressed, false)
				end
			end))
		end
		function handle:GetMode() return mode end
		function handle:SetMode(nextMode)
			if table.find(MODES, nextMode) ~= nil then
				mode = nextMode
				syncModeLabel()
			end
		end
	end

	function handle:Get() return value end
	function handle:GetLabel() return keyLabel(value) end
	function handle:Set(nextInput, silent)
		value = nextInput
		render()
		if window then
			window:_setBind(tostring(options.Text or options.Name or "Bind"),
				(value == nil) and nil or keyLabel(value))
		end
		if not silent then Safe(options.Callback, keyLabel(value), value) end
	end
	render()
	if value ~= nil and window then
		window:_setBind(tostring(options.Text or options.Name or "Bind"), keyLabel(value))
	end
	registerFlag(options,
		function()
			if value == nil then
				return (mode ~= nil) and { key = "", mode = mode } or ""
			end
			if mode ~= nil then return { key = keyLabel(value), mode = mode } end
			return keyLabel(value)
		end,
		function(data)
			local label, nextMode = data, nil
			if type(data) == "table" then
				label = data.key
				nextMode = data.mode
			end
			if type(label) == "string" and label ~= "" then
				local ok, keyCode = pcall(function() return Enum.KeyCode[label] end)
				if ok then value = keyCode render() end
			elseif label == nil or label == "" then
				value = nil
				render()
			end
			if nextMode ~= nil and mode ~= nil and table.find(MODES, nextMode) ~= nil then
				mode = nextMode
				if modeLabel then modeLabel.Text = tostring(mode) end
			end
		end)
	return handle
end

-- Colorpicker({ Text, Default, Alpha/Transparency, Callback, Flag, Tooltip }).
-- Popup : carré S/V + teinte + alpha + couleurs récentes + champ hex.
-- Callback reçoit (Color3, transparence). Handle : Get/GetAlpha/Set/SetSilent.
-- Colorpicker({ Text, Default, Alpha/Transparency, Callback, Flag, ... }).
-- Exemple : sec:Colorpicker({ Text = "ESP", Default = Color3.new(1,0,0),
--   Alpha = true }) -> callback(color, transparency).
function SectionClass:Colorpicker(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 30)
	register(self, row)
	rowTitle(row, options, UDim2.new(1, -70, 1, 0))

	local transparency = tonumber(options.Transparency) or (options.Alpha and 0.5 or 0)
	local value = typeof(options.Default) == "Color3" and options.Default or Color3.fromRGB(138, 99, 255)

	local swatch = New("TextButton", {
		Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), BorderSizePixel = 0, Text = "",
		AutoButtonColor = false, Parent = row,
	})
	paint(swatch, "BackgroundColor3", "Surface2")
	Corner(swatch, 7)
	Stroke(swatch, Theme.Get("Line"), 1, 0.6)

	local window = self._Tab._Window
	local handle = { _Row = row, _Swatch = swatch, _Color = value, _Alpha = transparency }
	local popup
	local recents = {}

	local function render()
		swatch.BackgroundColor3 = value
	end

	local function destroyPopup()
		if popup then popup:Destroy() popup = nil end
	end

	swatch.MouseButton1Click:Connect(function()
		if popup then destroyPopup() return end
		playSound("swoosh", 1.25, 0.5)
		popup = New("Frame", {
			Size = UDim2.fromOffset(240, options.Alpha and 260 or 240), BorderSizePixel = 0,
			ZIndex = 50, Parent = window._Root, Position = UDim2.new(1, -256, 0.5, -110),
		})
		paint(popup, "BackgroundColor3", "Surface")
		Corner(popup, 10)
		Stroke(popup, Theme.Get("Line"), 1, 0.6)

		local svBox = New("TextButton", {
			Size = UDim2.new(1, -20, 0, 120), Position = UDim2.new(0, 10, 0, 10),
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 51, Parent = popup,
		})
		Corner(svBox, 8)
		local whiteFade = New("Frame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0, ZIndex = 52, Parent = svBox,
		})
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1),
			}), Parent = whiteFade,
		})
		local blackFade = New("Frame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0, ZIndex = 53, Parent = svBox,
		})
		New("UIGradient", {
			Rotation = 90, Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0),
			}), Parent = blackFade,
		})
		local cursor = New("Frame", {
			Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 54, Parent = svBox,
		})
		Corner(cursor, 5)

		local hueBar = New("TextButton", {
			Size = UDim2.new(1, -20, 0, 12), Position = UDim2.new(0, 10, 0, 140),
			Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 51, Parent = popup,
		})
		Corner(hueBar, 6)
		New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
				ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
				ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
				ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
			}), Parent = hueBar,
		})
		local hueCursor = New("Frame", {
			Size = UDim2.fromOffset(4, 16), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 52, Parent = hueBar,
		})
		Corner(hueCursor, 2)

		local alphaBar
		if options.Alpha then
			alphaBar = New("TextButton", {
				Size = UDim2.new(1, -20, 0, 12), Position = UDim2.new(0, 10, 0, 158),
				Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 51, Parent = popup,
			})
			Corner(alphaBar, 6)
			local alphaFade = New("Frame", {
				Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0, ZIndex = 52, Parent = alphaBar,
			})
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1),
				}), Parent = alphaFade,
			})
		end

		-- couleurs récentes (cliquables, mémorisées pendant la session)
		local recentButtons = {}
		local recentsRow = New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, -20, 0, 18),
			Position = UDim2.new(0, 10, 0, 178), Parent = popup,
		})
		for index = 1, 6 do
			local recentSwatch = New("TextButton", {
				Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, (index - 1) * 22, 0, 0),
				Text = "", AutoButtonColor = false, BorderSizePixel = 0,
				BackgroundTransparency = 0.05, ZIndex = 52, Parent = recentsRow,
			})
			Corner(recentSwatch, 5)
			Stroke(recentSwatch, Theme.Get("Line"), 1, 0.6)
			recentButtons[index] = recentSwatch
			recentSwatch.MouseButton1Click:Connect(function()
				local color = recents[index]
				if color then
					value = color
					hue, saturation, brightness = value:ToHSV()
					renderAll()
					Safe(options.Callback, value, transparency)
				end
			end)
		end
		local function pushRecent(color)
			for index, existing in ipairs(recents) do
				if existing == color then
					table.remove(recents, index)
					break
				end
			end
			table.insert(recents, 1, color)
			if #recents > 6 then table.remove(recents) end
			for index = 1, 6 do
				recentButtons[index].BackgroundColor3 = recents[index] or Theme.Get("Elevated")
			end
		end

		local hexBox = New("TextBox", {
			Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 10, 0, 202),
			BackgroundTransparency = 0.25, TextColor3 = Theme.Get("Text"),
			FontFace = FontWeight(Enum.FontWeight.SemiBold), TextSize = 12, Text = "",
			PlaceholderText = "#FFFFFF", ClearTextOnFocus = false, BorderSizePixel = 0,
			ZIndex = 51, Parent = popup,
		})
		paint(hexBox, "BackgroundColor3", "Elevated")
		Corner(hexBox, 6)

		local hue, saturation, brightness = value:ToHSV()

		local function hsvFromPosition(x, y)
			local relativeX = math.clamp((x - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
			local relativeY = math.clamp((y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
			saturation, brightness = relativeX, 1 - relativeY
			value = Color3.fromHSV(hue, saturation, brightness)
		end
		local function renderAll()
			render()
			svBox.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			if alphaBar then alphaBar.BackgroundColor3 = value end
			cursor.Position = UDim2.new(saturation, 0, 1 - brightness, 0)
			hueCursor.Position = UDim2.new(hue, 0, 0.5, 0)
			pcall(function() hexBox.Text = "#" .. value:ToHex() end)
		end

		local svDragging, hueDragging, alphaDragging = false, false, false
		svBox.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				svDragging = true
				hsvFromPosition(input.Position.X, input.Position.Y)
				renderAll()
			end
		end)
		hueBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				hueDragging = true
				hue = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
				value = Color3.fromHSV(hue, saturation, brightness)
				renderAll()
			end
		end)
		if alphaBar then
			alphaBar.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					alphaDragging = true
					transparency = 1 - math.clamp((input.Position.X - alphaBar.AbsolutePosition.X) / math.max(alphaBar.AbsoluteSize.X, 1), 0, 1)
					renderAll()
				end
			end)
		end
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseMovement
				and input.UserInputType ~= Enum.UserInputType.Touch then return end
			if svDragging then
				hsvFromPosition(input.Position.X, input.Position.Y)
				renderAll()
			elseif hueDragging then
				hue = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
				value = Color3.fromHSV(hue, saturation, brightness)
				renderAll()
			elseif alphaDragging and alphaBar then
				transparency = 1 - math.clamp((input.Position.X - alphaBar.AbsolutePosition.X) / math.max(alphaBar.AbsoluteSize.X, 1), 0, 1)
				renderAll()
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				and (svDragging or hueDragging or alphaDragging) then
				svDragging, hueDragging, alphaDragging = false, false, false
				playSound("click", 1.1, 0.6)
				pushRecent(value)
				Safe(options.Callback, value, transparency)
			end
		end)
		hexBox.FocusLost:Connect(function(enterPressed)
			if not enterPressed then return end
			local text = string.gsub(hexBox.Text, "^#", "")
			local ok, color = pcall(Color3.fromHex, text)
			if ok and typeof(color) == "Color3" then
				value = color
				hue, saturation, brightness = value:ToHSV()
				renderAll()
				pushRecent(value)
				Safe(options.Callback, value, transparency)
			end
		end)

		renderAll()
	end)

	function handle:Get() return value end
	function handle:GetAlpha() return transparency end
	function handle:Set(color, alpha, silent)
		if typeof(color) == "Color3" then
			value = color
			render()
		end
		if type(alpha) == "number" then transparency = alpha end
		if not silent then Safe(options.Callback, value, transparency) end
	end
	function handle:SetSilent(color, alpha) handle:Set(color, alpha, true) end
	registerFlag(options,
		function() return { hex = value:ToHex(), alpha = transparency } end,
		function(data)
			if type(data) == "table" then
				local ok, color = pcall(Color3.fromHex, tostring(data.hex or data))
				if ok and typeof(color) == "Color3" then
					value = color
					render()
				end
				if type(data.alpha) == "number" then transparency = data.alpha end
			end
		end)
	return handle
end

-- Input({ Text, Placeholder, Default, Callback }) : champ texte
-- (callback à l'appui sur Entrée). Handle : Get(), Set(texte).
-- Input({ Text, Placeholder, Default, Callback }) — callback sur Entrée.
-- Exemple : sec:Input({ Text = "Webhook", Placeholder = "https://..." })
function SectionClass:Input(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 31)
	register(self, row)
	rowTitle(row, options, UDim2.new(1, -160, 1, 0))
	local box = New("TextBox", {
		Size = UDim2.fromOffset(150, 24), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), BackgroundTransparency = 0.25,
		TextColor3 = Theme.Get("Text"), FontFace = FontWeight(), TextSize = 12,
		Text = tostring(options.Default or ""), PlaceholderText = tostring(options.Placeholder or ""),
		ClearTextOnFocus = false, BorderSizePixel = 0, Parent = row,
	})
	paint(box, "BackgroundColor3", "Elevated")
	Corner(box, 6)
	local handle = { _Row = row, _Box = box }
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then Safe(options.Callback, box.Text) end
	end)
	function handle:Get() return box.Text end
	function handle:Set(text) box.Text = tostring(text or "") end
	registerFlag(options, function() return box.Text end, function(text) box.Text = tostring(text or "") end)
	return handle
end

-- label simple (texte muet sur une ligne, style Rayfield Label)
-- Label({ Text, Desc }) ou Label("texte") : texte muet sur une ligne.
-- Handle : :Set(nouveauTexte).
-- Label({ Text }) ou Label("texte") — texte muet sur une ligne.
-- Exemple : sec:Label("Statut : connecté")
function SectionClass:Label(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 30)
	register(self, row)
	local title = rowTitle(row, options)
	title.TextColor3 = Theme.Get("Muted")
	local handle = { _Row = row }
	function handle:Set(value)
		title.Text = tostring(value or "")
	end
	registerFlag(options, function() return title.Text end, function(value) handle:Set(value) end)
	return handle
end

-- MultiButton({ Buttons = { { Text = "...", Callback = ... }, ... } }) :
-- plusieurs boutons côte à côte sur une même ligne (utile pour Save/Load/Delete).
-- MultiButton({ Buttons = { { Text, Callback }, ... }, Tooltip }) — boutons
-- côte à côte. Exemple : sec:MultiButton({ Buttons = { { Text = "Save" } } })
function SectionClass:MultiButton(options)
	options = options or {}
	local row = buildRow(self._Body, self._Count + 1, 32, "Frame")
	register(self, row)
	attachTooltip(row, options.Tooltip)
	local buttons = type(options.Buttons) == "table" and options.Buttons or {}
	local count = #buttons
	if count == 0 then return { _Row = row } end
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = row,
	})
	for index, definition in ipairs(buttons) do
		local button = New("TextButton", {
			Text = tostring(definition.Text or "Button"), FontFace = FontWeight(), TextSize = 13,
			AutoButtonColor = false, BackgroundTransparency = 0.3, TextColor3 = Theme.Get("Text"),
			BorderSizePixel = 0,
			Size = UDim2.new(1 / count, -(4 * (count - 1)) / count, 1, 0),
			LayoutOrder = index, Parent = row,
		})
		paint(button, "BackgroundColor3", "Surface2")
		Corner(button, 8)
		button.MouseEnter:Connect(function()
			Tween(button, 0.12, { BackgroundTransparency = 0.05 })
		end)
		button.MouseLeave:Connect(function()
			Tween(button, 0.12, { BackgroundTransparency = 0.3 })
		end)
		button.MouseButton1Click:Connect(function()
			playSound("click", 1, 0.9)
			Safe(definition.Callback, button)
		end)
	end
	return { _Row = row, _Buttons = buttons }
end

-- ============================================================================
-- compatibilité Rayfield / WindUI
--   WIDGETS boucle générique : Section:CreateX(...) == Section:X(...) avec
--   Name/Title -> Text ; les spécialisations mappent les options Rayfield
--   (CurrentValue, Range, Increment, CurrentOption, MultipleOptions,
--   CurrentKeybind, PlaceholderText, Content). TabClass:CreateX pose le widget
--   dans une section implicite "Options" (sans voler un header vide).
-- ============================================================================

-- normalizeLabel : accepte un string ou Name/Title et normalise vers le label natif.
local function normalizeLabel(options, labelKey)
	if type(options) == "string" then return { [labelKey] = options } end
	options = options or {}
	if options[labelKey] == nil and (options.Title or options.Name) then
		options[labelKey] = options.Title or options.Name
	end
	return options
end

-- CreateTab(...) : alias style Rayfield de Window:Tab (string ou table).
function WindowClass:CreateTab(options, icon)
	if type(options) == "string" then options = { Name = options, Icon = icon } end
	return self:Tab(options)
end

-- CreateSection(...) : alias style Rayfield de Tab:Section (string ou table).
function TabClass:CreateSection(options)
	if type(options) == "string" then options = { Name = options } end
	return self:Section(options)
end

-- [tab] = section "Options" implicite pour Tab:CreateX (créée à la demande,
-- recréée si détruite ; marque le header vide précédent comme utilisé).
local TabImplicitSections = {}

-- implicitSection : section "Options" auto pour les widgets posés sur l'onglet
-- (style Rayfield) sans voler un header vide en attente.
local function implicitSection(tab)
	local section = TabImplicitSections[tab]
	if not section or not section._Section.Parent then
		if tab._LastSection then tab._LastSection._Used = true end
		section = tab:Section({ Name = "Options" })
		TabImplicitSections[tab] = section
	end
	return section
end

-- keybindFromText : "Q" -> Enum.KeyCode.Q (nil si inconnu).
local function keybindFromText(text)
	if type(text) ~= "string" or text == "" then return nil end
	local ok, key = pcall(function() return Enum.KeyCode[text] end)
	if ok then return key end
	return nil
end

-- génériques : Section:CreateX(...) == Section:X(...)  (string => Text=string)
local WIDGETS = { "Toggle", "Slider", "Dropdown", "Button", "Input", "Colorpicker", "Keybind", "Paragraph", "Divider", "ToggleKey", "Container", "Note" }
for _, widgetName in ipairs(WIDGETS) do
	SectionClass["Create" .. widgetName] = function(self, options)
		return self[widgetName](self, normalizeLabel(options, "Text"))
	end
	TabClass["Create" .. widgetName] = function(self, options)
		local section = implicitSection(self)
		return section["Create" .. widgetName](section, options)
	end
end

-- spécialisations Rayfield : mapping des noms d'options de Rayfield
-- CreateToggle({ Name, CurrentValue, Flag, Callback }) : mapping Rayfield.
function SectionClass:CreateToggle(options)
	if type(options) == "table" and options.CurrentValue ~= nil then
		options.Default = options.Default or options.CurrentValue
	end
	return self:Toggle(normalizeLabel(options, "Text"))
end

-- CreateSlider({ Name, Range = {min,max}, Increment, CurrentValue }) : mapping
-- Rayfield (Range->Min/Max, Increment->Decimals, callback live par défaut).
function SectionClass:CreateSlider(options)
	if type(options) == "table" then
		if options.Live == nil then options.Live = true end
		if type(options.Range) == "table" then
			if options.Min == nil then options.Min = options.Range[1] end
			if options.Max == nil then options.Max = options.Range[2] end
		end
		if options.Increment ~= nil and options.Decimals == nil then
			local increment = tonumber(options.Increment) or 1
			local decimals = 0
			while increment < 1 and decimals < 3 do
				increment = increment * 10
				decimals = decimals + 1
			end
			options.Decimals = decimals
		end
		if options.CurrentValue ~= nil then options.Default = options.CurrentValue end
	end
	return self:Slider(normalizeLabel(options, "Text"))
end

-- CreateDropdown({ Name, Options, CurrentOption, MultipleOptions }) : mapping
-- Rayfield (CurrentOption array ou map, MultipleOptions->Multi).
function SectionClass:CreateDropdown(options)
	if type(options) == "table" then
		if options.MultipleOptions ~= nil and options.Multi == nil then
			options.Multi = options.MultipleOptions
		end
		if options.CurrentOption ~= nil then
			if options.Multi then
				if options.Default == nil then options.Default = options.CurrentOption end
			elseif options.Default == nil then
				local first = options.CurrentOption[1]
				if type(first) == "table" then first = first.code or first[1] end
				options.Default = first
			end
		end
		if options.Multi and type(options.Default) == "table" then
			local map = {}
			for _, item in ipairs(options.Default) do
				if type(item) == "table" then
					map[tostring(item.code or item[1])] = true
				else
					map[tostring(item)] = true
				end
			end
			if next(map) ~= nil then options.Default = map end
		end
	end
	return self:Dropdown(normalizeLabel(options, "Text"))
end

-- CreateInput({ Name, PlaceholderText, Value }) : mapping Rayfield/WindUI.
function SectionClass:CreateInput(options)
	if type(options) == "table" then
		if options.Placeholder == nil then options.Placeholder = options.PlaceholderText end
		if options.Default == nil then options.Default = options.Value end
	end
	return self:Input(normalizeLabel(options, "Text"))
end

-- CreateKeybind({ Name, CurrentKeybind = "Q", Mode }) : mapping Rayfield
-- (CurrentKeybind string -> Enum.KeyCode).
function SectionClass:CreateKeybind(options)
	if type(options) == "table" and options.Default == nil and options.CurrentKeybind ~= nil then
		options.Default = keybindFromText(options.CurrentKeybind) or options.CurrentKeybind
	end
	return self:Keybind(normalizeLabel(options, "Text"))
end

-- CreateParagraph({ Title, Content }) : mapping Rayfield (Content->Text).
function SectionClass:CreateParagraph(options)
	if type(options) == "string" then options = { Text = options } end
	if type(options) == "table" and options.Text == nil then
		options.Text = options.Content or options.Instruction or options.Desc
	end
	return self:Paragraph(options)
end

-- CreateLabel("texte" ou { Name }) : label style Rayfield.
function SectionClass:CreateLabel(options)
	if type(options) == "string" then options = { Text = options } end
	options = options or {}
	if options.Text == nil then options.Text = options.Name or options.Title or "" end
	return self:Label(options)
end

-- Destroy() : détruit la fenêtre active (raccourci ZecUI-level).
function ZecUI:Destroy()
	if activeWindow then activeWindow:Destroy() end
end

ZecUI.CreateNotification = ZecUI.Notify

-- ============================================================================
-- config (flags + fichiers)
--   Les widgets déclarés avec Flag="nom" alimentent GetFlags/SetFlags ;
--   SaveConfig/LoadConfig serialisent en JSON dans ZecUI/configs/<nom>.json.
--   GetFlag/SetFlag agissent sur un flag individuel ; DeleteConfig/ListConfigs
--   gèrent les fichiers (delfile/listfiles requis, dégradation silencieuse).
-- ============================================================================

-- GetFlags() : table de toutes les valeurs des widgets déclarés avec Flag=.
function ZecUI:GetFlags()
	local flags = {}
	for name, get in pairs(FlagGetters) do
		local ok, value = pcall(get)
		if ok then flags[name] = value end
	end
	return flags
end

-- SetFlags({ flag = valeur }) : applique des valeurs sans fichier.
function ZecUI:SetFlags(flags)
	for name, value in pairs(flags or {}) do
		local set = FlagSetters[name]
		if set then pcall(set, value) end
	end
end

-- lecture/écriture d'un flag individuel
-- GetFlag(nom) : valeur d'un seul flag (nil si inconnu).
function ZecUI:GetFlag(name)
	local get = FlagGetters[name]
	if not get then return nil end
	local ok, value = pcall(get)
	if ok then return value end
	return nil
end

-- SetFlag(nom, valeur) : écrit un seul flag.
function ZecUI:SetFlag(name, value)
	local set = FlagSetters[name]
	if set then pcall(set, value) end
end

-- SaveConfig(nom) : écrit ZecUI/configs/<nom>.json (writefile requis).
function ZecUI:SaveConfig(name)
	if not writefile then
		warn("[ZecUI] writefile unavailable: config not saved")
		return false
	end
	local ok = pcall(function()
		makefolder("ZecUI")
		makefolder("ZecUI/configs")
		writefile("ZecUI/configs/" .. tostring(name) .. ".json", HttpService:JSONEncode(ZecUI:GetFlags()))
	end)
	return ok
end

-- LoadConfig(nom) : lit et applique une config (readfile requis).
function ZecUI:LoadConfig(name)
	if not readfile then return false end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile("ZecUI/configs/" .. tostring(name) .. ".json"))
	end)
	if ok and type(data) == "table" then
		ZecUI:SetFlags(data)
		return true
	end
	return false
end

-- supprime un fichier de config (delfile requis)
-- DeleteConfig(nom) : supprime un fichier de config (delfile requis).
function ZecUI:DeleteConfig(name)
	if not delfile then return false end
	return pcall(delfile, "ZecUI/configs/" .. tostring(name) .. ".json")
end

-- liste des configs sauvegardées (listfiles requis)
-- ListConfigs() : liste des noms de configs (listfiles requis).
function ZecUI:ListConfigs()
	if not listfiles then return {} end
	local ok, files = pcall(listfiles, "ZecUI/configs")
	local names = {}
	if ok and type(files) == "table" then
		for _, path in ipairs(files) do
			local base = string.match(tostring(path), "([^/\\]+)$") or tostring(path)
			names[#names + 1] = string.match(base, "(.*)%.json$") or base
		end
	end
	table.sort(names)
	return names
end

-- ============================================================================
-- NOTES COMPATIBILITÉ EXECUTEURS
--   Syntaxe      : Lua 5.1 strict (pas de +=, continue, backticks, itération
--                  généralisée, attribute types) — compile partout où loadstring
--                  + game:HttpGet existent.
--   Parenting    : gethui() si présent, sinon CoreGui (pcall), sinon PlayerGui.
--                  syn.protect_gui / protectgui appelés si disponibles.
--   Sons         : assets rbxasset:// natifs du client Roblox — aucune requête
--                  réseau, aucun ID de catalogue risqué, silence si non trouvés.
--   Config       : writefile/readfile/makefolder/isfile/delfile/listfiles tous
--                  optionnels et pcall-és — absence = fonction désactivée, jamais
--                  de crash.
--   Input        : UserInputService uniquement (clavier, souris, touch) ;
--                  GetFocusedTextBox protège la saisie ; Touch supporté partout
--                  (drag, sliders, dropdowns, resize).
--   Math/API     : math.clamp, table.find/table.clear (Luau builtin) ; typeof
--                  avec fallback table pour les EnumItem exotiques.
--   Charge       : une seule fenêtre active ; Destroy puis CreateWindow possible ;
--                  Unload nettoie fenêtre + notifications + connexions globales.
-- ============================================================================

-- ============================================================================
-- exports publics
--   ZecUI.Theme (Load/Register/Tokens/SetAccent), ZecUI.Sounds (Enabled/Volume/
--   Ids/Play), ZecUI.Icons (List/Resolve), ZecUI.ShowNotification, Notify,
--   Destroy, Unload, config, Version. Une seule fenêtre active à la fois.
-- ============================================================================

-- fiche d'identité de la library (affichable dans vos scripts/hubs)
ZecUI.Metadata = {
	Name = "ZecUI",
	Version = ZecUI.Version,
	Style = "Pulse Hub",
	Compatibility = { "Lua 5.1 executors", "Rayfield API aliases", "WindUI API aliases" },
	Features = {
		"sounds", "loading screen", "sidebar search", "resize grip", "watermark",
		"keybind modes", "keybind list", "tooltips", "tab badges", "dropdown search",
		"multi dropdown bulk", "colorpicker recents", "notifications + progress",
		"flags + config files", "columns", "icons 124 lucide", "multi button",
		"input box sliders", "slider suffix", "colorpicker recents", "theme presets",
		"top-level theme shortcuts", "notification action buttons", "rich text",
	},
}

ZecUI.Theme = Theme
ZecUI.Sounds = Sounds
ZecUI.ShowNotification = ShowNotification
ZecUI.Icons = {
	-- liste/résolution des icônes intégrées (124 lucide + alias)
	List = function()
		local names = {}
		for name in pairs(Icons) do names[#names + 1] = name end
		table.sort(names)
		return names
	end,
	Resolve = resolveIcon,
}

-- déchargement complet : fenêtre + notifications + UI nettoyée
-- Unload() : décharge tout (fenêtre + notifications). Sans danger si déjà fait.
function ZecUI:Unload()
	if activeWindow then activeWindow:Destroy() end
	if NotifyGui and NotifyGui.Parent then NotifyGui:Destroy() end
	NotifyGui, NotifyHolder = nil, nil
end

-- raccourcis de thème sans handle de fenêtre
-- SetTheme(preset, accent?) : applique un preset sans handle de fenêtre.
function ZecUI.SetTheme(name, accent)
	Theme.Load(name, accent)
end

-- GetTheme() : nom du preset courant ("Dark" par défaut).
function ZecUI.GetTheme()
	return Theme.CurrentName or "Dark"
end

-- SetAccent(color) : change l'accent partout sans handle de fenêtre.
function ZecUI.SetAccent(color)
	Theme.SetAccent(color)
end

-- ============================================================================
-- QUICK REFERENCE (anti-sèche)
--
--   local ZecUI = loadstring(game:HttpGet("URL"))()
--   local win = ZecUI:CreateWindow({ Title = "ZEC Hub", ToggleKey = Enum.KeyCode.RightControl })
--   local tab = win:Tab({ Name = "Combat", Icon = "swords" })
--   local sec = tab:Section("Silent Aim")            -- ou tab:Section({ Name = "...", Side = "Right" })
--
--   sec:Toggle({ Text = "Enabled", Default = false, Flag = "aim",
--                Tooltip = "Active le silent aim", Callback = function(v) end })
--   sec:Slider({ Text = "FOV", Min = 30, Max = 360, Default = 120, Suffix = "deg",
--                InputBox = true, Live = true, Callback = function(v) end })
--   sec:Dropdown({ Text = "Part", Options = {"Head","Torso"}, Default = "Head" })
--   sec:Dropdown({ Text = "Filters", Multi = true, Options = {"A","B"} })
--   sec:Colorpicker({ Text = "ESP Color", Default = Color3.new(1,0,0), Alpha = true })
--   sec:Keybind({ Text = "Fly", Mode = "Toggle", Default = Enum.KeyCode.F,
--                 OnPressed = function(pressed) end })
--   sec:ToggleKey({ Text = "Noclip", Bind = Enum.KeyCode.V })
--   sec:Button({ Text = "Rejoin", Icon = "zap", Callback = function() end })
--   sec:MultiButton({ Buttons = { { Text = "Save", Callback = function() end },
--                                  { Text = "Load", Callback = function() end } } })
--   sec:Input({ Text = "Webhook", Placeholder = "https://..." })
--   sec:Label("info") ; sec:Paragraph({ Title = "Note", Text = "..." }) ; sec:Divider()
--   sec:Container({ Height = 150 })                  -- frame libre pour vos GUIs
--
--   tab:CreateToggle({ Name = "Rayfield style", CurrentValue = true })  -- alias
--   tab:Columns() ; sec = tab:Section({ Name = "Droite", Side = "Right" })
--
--   ZecUI:Notify({ Title = "Hi", Content = "Loaded", Kind = "success", Duration = 4,
--                  Buttons = { { Text = "OK", Callback = function() end } } })
--   ZecUI:SaveConfig("default") ; ZecUI:LoadConfig("default")
--   ZecUI:GetFlag("aim") ; ZecUI:SetFlag("aim", true)
--   ZecUI:DeleteConfig("default") ; ZecUI:ListConfigs()
--   ZecUI.Icons.List() ; ZecUI.Sounds.Toggle()
--   win:SetAccent(Color3.fromRGB(255, 122, 26)) ; win:SetTitle("Nouveau titre")
--   win:SelectTab("Combat") ; win:GetBinds() ; win:Toggle()
--   ZecUI.Sounds.Enabled = false ; ZecUI.Sounds.Toggle()
--   ZecUI.SetTheme("Light") ; ZecUI.GetTheme() ; ZecUI.SetAccent(color)
--   print(ZecUI.Version, ZecUI.API, ZecUI.Metadata.Name)
--   ZecUI:Unload()                                   -- décharge tout proprement
-- ============================================================================

return ZecUI
