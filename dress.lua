--[=[
	Starlight DTI GUI -- UI portee sur la librairie ZEC (library/Zec.lua)
	=====================================================================
	Portage UI UNIQUEMENT : toute la logique metier (remotes, tables de
	donnees, loadstring distants, clipboard...) est reprise mot pour mot
	de l'ancien fichier converti G2L. Seule la couche d'affichage change :
	
	Ancienne UI (G2L, ~10 500 lignes d Instance.new) -> ZEC
	----------------------------------------------------------
	ScreenGui "Starlight" + Main/Categories .......... window + onglets ZEC
	Category "B" / "B_O" / "B_M" (+ sous-pages) ....... sections de l onglet Boutique
	                                                    (switchCategory affiche/masque les sections)
	Boutons texte .................................... section:Button
	Boutons a texte On/Off (Rainbow, fermiers...) .... section:Toggle
	TextBox .......................................... section:Input
	Dropdowns Types/Prix du Catalog .................. section:Dropdown
	Grilles du Catalog / PATTERNS / MAKEUPS .......... section:Container + UIGridLayout
	Frame InfoUI ..................................... fenetre ZEC secondaire (InfoUIWidgets)
	Frame UPDATELOG .................................. fenetre ZEC secondaire
	Hide avec [ et ] ................................. Key = LeftBracket (ZEC) + listener RightBracket
	Sizes (Small/Default/Large) ...................... window:SetScale
	Themes (couleurs d'origine) ...................... window:SetAccent (TextStroke du theme)
	Min / Decals / tween d intro ..................... equivalents ZEC (sections pliables, launcher, Intro)
	
	Elements caches (Visible=false) dans l original et rendus visibles ici :
	FloristGame, SSFarm, IdolCollect, DecalCustom, CustomPatterns,
	MakeupIndex + MAKEUP_OPTIONS.
	
	Note : le bouton "Reset Character" n avait AUCUN handler dans le fichier
	d origine (bouton decoratif). Il est branche ici sur le reset classique
	(Humanoid.Health = 0).
]=]

-- =====================================================================
-- 0) Chargement de la librairie ZEC
-- =====================================================================
local Zec = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()
local zec = Zec.create()

-- =====================================================================
-- 1) Globaux repris de l original : sons (C_2 Sounds), config (C_7)
-- =====================================================================
local gController = game.ReplicatedFirst:FindFirstChild("Showdown _GController") or game.ReplicatedFirst:FindFirstChild("_GController")
	getgenv().playSound = function(name)
		if not gController then return end
		local sound = gController:FindFirstChild(name)
		if sound then
			sound:Play()
		end
	end
	


task.spawn(function()
	local httpService = game:GetService("HttpService")
	local folderName = "StarlightDTI-Config"
	local fileName = folderName.."/settings.json"
	
	getgenv().StarlightConfig = {
		Theme = "Pink",
		Size = "Default"
	}
	
	if not isfolder(folderName) then
		makefolder(folderName)
	end
	
	getgenv().saveConfig = function()
		if getgenv().StarlightConfig then
			local success, json = pcall(function()
				return httpService:JSONEncode(getgenv().StarlightConfig)
			end)
	
			if success then
				writefile(fileName, json)
			end
		end
	end
	
	local function loadConfig()
		if isfile(fileName) then
			local raw = readfile(fileName)
			local success, data = pcall(function()
				return httpService:JSONDecode(raw)
			end)
	
			if success then
				for key, val in pairs(data) do
					getgenv().StarlightConfig[key] = val
				end
			end
		else
			getgenv().saveConfig()
		end
	end
	
	loadConfig()
	getgenv().ConfigLoaded = true
end)

	loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/logs.lua"))()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/count-log.lua"))()

-- =====================================================================
-- 2) Garde anti double-execution + accueil (logique d origine, C_b Intro)
--    Le tween d intro de l ancienne GUI est remplace par l Intro ZEC.
-- =====================================================================
if not game.ReplicatedStorage:FindFirstChild("Content") then
	if game.CreatorId ~= 17264167 and game.CreatorType == Enum.CreatorType.Group then
		return
	end
end

if SLexecuted then
	local notifCont
	local success = pcall(function()
		notifCont = require(game.ReplicatedStorage.Client.Controllers.NotificationController)
	end)
	if notifCont then
		notifCont:Notify("Starlight GUI has already been executed!")
	end
	return
else
	getgenv().SLexecuted = true
	local confetti = require(game.ReplicatedStorage.LocalModules.ConfettiEffect)
	confetti()
end

if not getgenv().ConfigLoaded then
	repeat task.wait() until getgenv().ConfigLoaded
end
local notifCont
local success = pcall(function()
	notifCont = require(game.ReplicatedStorage.Client.Controllers.NotificationController)
end)
if notifCont then
	notifCont:Notify("Welcome to Starlight DTI GUI! Please read the Main tab for some info.")
end
if not playSound then
	repeat task.wait() until playSound
end
playSound("PosNotif")

-- =====================================================================
-- 3) Fenetre ZEC + onglets/sections (remplace l arbre G2L)
-- =====================================================================
local window = zec:CreateWindow({
	Title = "Starlight", Subtitle = "Dress To Impress", Footer = "v1.1.0", Initial = "S",
	GuiName = "ZecStarlight",
	LogoGlow = Color3.fromRGB(255, 134, 205), Accent = Color3.fromRGB(255, 134, 205),
	Size = Vector2.new(860, 600), Key = Enum.KeyCode.LeftBracket,
	SidebarWidth = 208, Scale = 0.86, Density = "Compact", SearchText = "Search", Blur = false,
	Intro = { Title = "Starlight", Subtitle = "Dress To Impress", Duration = 1.8 },
	UserPanel = true,
	Launcher = false,
})
window:SetLauncher(false)

-- Fenetres secondaires des anciens Frames InfoUI / UPDATELOG
local popupWindows = {}
local function makePopupWindow(title, guiName, width, height)
	local w = zec:CreateWindow({
		Title = title, Subtitle = "", GuiName = guiName, Initial = string.sub(title, 1, 1),
		Key = Enum.KeyCode.Unknown, Size = Vector2.new(width or 560, height or 460),
		Scale = 0.86, Density = "Compact", Intro = false, Launcher = false,
	})
	w:SetLauncher(false)
	w.LauncherOn = false
	table.insert(popupWindows, w)
	local t = w:Tab({ Name = title, Icon = "layout-grid" })
	local sec = t:Section({ Title = title })
	pcall(function() w:Close() end)
	return w, sec
end

local infoWindow, infoSection = makePopupWindow("Item Info", "ZecStarlightInfo", 560, 520)
local infoRenderFrame = infoSection:Container({ Gap = 4, Pad = 4 })
local infoNameLabel = infoSection:Label({ Text = "ItemName" })
local infoPriceLabel = infoSection:Label({ Text = "$000" })
local infoCurrentName = nil
local infoBuyBtn = infoSection:Button({
	Text = "Buy",
	Callback = function()
		if getgenv().firePurchase and infoCurrentName then
			getgenv().firePurchase(infoCurrentName)
		end
	end,
})
local infoPatternsBtn = infoSection:Button({
	Text = "View Patterns",
	Callback = function()
		if getgenv().loadPatternPack and infoCurrentName then
			getgenv().loadPatternPack(infoCurrentName)
		end
	end,
})
local infoMakeupsBtn = infoSection:Button({
	Text = "View Makeups",
	Callback = function()
		if getgenv().loadMakeupPack and infoCurrentName then
			getgenv().loadMakeupPack(infoCurrentName)
		end
	end,
})
infoSection:Button({ Text = "Close", Callback = function() infoWindow:Close() end })
local InfoUIWidgets = {
	Window = infoWindow,
	Render = infoRenderFrame,
	ItemName = infoNameLabel,
	Price = infoPriceLabel,
	Buy = infoBuyBtn,
	ViewPatterns = infoPatternsBtn,
	ViewMakeups = infoMakeupsBtn,
}

local updateLogWindow, updateLogSection = makePopupWindow("Update Log", "ZecStarlightUpdateLog", 560, 460)
updateLogSection:Paragraph({
	Title = "Starlight DTI GUI Update Log!",
	Text = "Current Version: v1.1.0\n- Fixed Item Infos not loading.\n- Advent Item Renders now show in catalog & Info panels (If items are owned !! )\n- [v1.0.9] Added Back Free Custom Makeup Gamepass.\n- [v1.0.9] Patched GUI re-executing.",
})
updateLogSection:Button({ Text = "Close", Callback = function() updateLogWindow:Close() end })

window:TabGroup("Starlight")

-- Main
local mainTab = window:Tab({ Name = "Main", Icon = "house" })
local mainSection = mainTab:Section({ Title = "Welcome" })
local welcomeLabel = mainSection:Label({ Text = "Welcome!" })
mainSection:Label({ Text = "This is starlight dti gui, an exploit for dti with advanced features like free toy code faces, preset outfits, custom patterns and more!" })
mainSection:Label({ Text = "Choose a category from the side and pick an exploit to see it happen instantly ingame." })
mainSection:Button({ Text = "Open Update Log", Callback = function() updateLogWindow:Open() end })
local uiSection = mainTab:Section({ Title = "UI" })

-- Faces (DLC Faces + ancienne page Faces_Old)
local facesTab = window:Tab({ Name = "Faces", Icon = "sparkles" })
local facesInfoSection = facesTab:Section({ Title = "DLC Makeup" })
facesInfoSection:Label({ Text = "! DLC Makeup has moved !" })
facesInfoSection:Label({ Text = "you can now use the catalog combined with the \"outfit extras\" section to equip any locked makeup you want ♥" })
local facesS1Section = facesTab:Section({ Title = "Mystery Models Series 1:" })
local facesS2Section = facesTab:Section({ Title = "Mysery Models Series 2:" })
local facesHalloweenSection = facesTab:Section({ Title = "Halloween Limited 3 Pack:" })

-- Anim Packs
local animsTab = window:Tab({ Name = "Anims", Icon = "footprints" })
local animsSection = animsTab:Section({ Title = "Animation Packs" })

-- Save / Steal
local presetTab = window:Tab({ Name = "MakePreset", Title = "Save/Steal", Icon = "save" })
local presetSection = presetTab:Section({ Title = "Copy / Steal" })
presetSection:Label({ Text = "Copy Yours:" })
local stealNameBox = presetSection:Input({ Text = "Username", Placeholder = "Player Name" })
presetSection:Label({ Text = "Steal Others:" })
presetSection:Label({ Text = "Can't see names?" })

-- Boutique (anciennes categories B, B_O, B_M et leurs sous-pages)
local boutiqueTab = window:Tab({ Name = "B", Title = "Boutique", Icon = "shopping-bag" })
local boutiqueHubSection = boutiqueTab:Section({ Title = "Presets:" })
local outfitHubSection = boutiqueTab:Section({ Title = "Outfit Presets" })
local makeupHubSection = boutiqueTab:Section({ Title = "Makeup Presets" })
local outfitDevSection = boutiqueTab:Section({ Title = "Outfit - Developer Presets" })
local outfitCommunitySection = boutiqueTab:Section({ Title = "Outfit - Community Presets" })
local makeupDevSection = boutiqueTab:Section({ Title = "Makeup - Developer Presets" })
local makeupCommunitySection = boutiqueTab:Section({ Title = "Makeup - Community Presets" })

-- Free Stuff
local freeStuffTab = window:Tab({ Name = "FreeStuff", Title = "Free Stuff", Icon = "gift" })
local freeStuffSection = freeStuffTab:Section({ Title = "Unlock Stuff:" })
local freePassesSection = freeStuffTab:Section({ Title = "Free Gamepasses:" })

-- Teleport
local teleportTab = window:Tab({ Name = "Teleport", Icon = "map-pin" })
local teleportSection = teleportTab:Section({ Title = "Teleport" })

-- Troll
local trollTab = window:Tab({ Name = "Troll", Title = "Trolls", Icon = "smile" })
local trollLoopsSection = trollTab:Section({ Title = "Loops" })
local trollVfxSection = trollTab:Section({ Title = "VFX Trolls:" })
local trollOutfitSection = trollTab:Section({ Title = "Outfit Trolls:" })
local trollMiscSection = trollTab:Section({ Title = "Misc:" })

-- Game Utilities
local gameUtilsTab = window:Tab({ Name = "GameUtils", Title = "Game Utilities", Icon = "wrench" })
local cashSection = gameUtilsTab:Section({ Title = "Farming:" })
local shoppingSection = gameUtilsTab:Section({ Title = "Shopping:" })
local purchaseNameInput = shoppingSection:Input({ Text = "Item Name", Placeholder = "Item/Pack Name" })
local boutiqueItemsSection = shoppingSection
local scriptsSection = gameUtilsTab:Section({ Title = "Other Scripts:" })
local shopUtilsSection = gameUtilsTab:Section({ Title = "Spoofing:" })

-- Settings
local settingsTab = window:Tab({ Name = "Settings", Icon = "settings" })
local settingsSection = settingsTab:Section({ Title = "Size & Theme" })

-- Outfit Extras
local outfitTab = window:Tab({ Name = "Outfit", Title = "Outfit Extras", Icon = "shirt" })
local outfitRemoteSection = outfitTab:Section({ Title = "Remote Events:" })
local outfitPatternSection = outfitTab:Section({ Title = "Custom Patterns:" })

-- Emotes
local emotesTab = window:Tab({ Name = "Emotes", Icon = "play" })
local emotesCustomSection = emotesTab:Section({ Title = "Custom Animation:" })
local emotesListSection = emotesTab:Section({ Title = "UGC Emotes:" })

-- =====================================================================
-- 4) Sizes globaux (C_202), navigation (C_10 + switching Boutique),
--    nettoyage a la destruction (remplace les Destroying de l original)
-- =====================================================================
getgenv().sizes = {
	Default = 1,
	Small = 0.75,
	Large = 1.25
}

local boutiquePages = {
	B = boutiqueHubSection,
	B_O = outfitHubSection,
	B_O_Dev = outfitDevSection,
	B_O_Community = outfitCommunitySection,
	B_M = makeupHubSection,
	B_M_Dev = makeupDevSection,
	B_M_Community = makeupCommunitySection,
}
local categoryTabs = {
	Main = mainTab,
	Faces = facesTab,
	Anims = animsTab,
	MakePreset = presetTab,
	B = boutiqueTab,
	FreeStuff = freeStuffTab,
	Teleport = teleportTab,
	Troll = trollTab,
	GameUtils = gameUtilsTab,
	Settings = settingsTab,
	Outfit = outfitTab,
	Emotes = emotesTab,
}
getgenv().switchCategory = function(targetName)
	if boutiquePages[targetName] then
		for name, sec in pairs(boutiquePages) do
			sec:SetVisible(name == targetName)
		end
		return
	end
	if categoryTabs[targetName] then
		window:SelectTab(categoryTabs[targetName])
	end
end

-- Boutons de navigation Boutique (logique Switching / !BACK d origine)
boutiqueHubSection:Button({ Text = "Makeup Presets", Callback = function() switchCategory("B_M") end })
boutiqueHubSection:Button({ Text = "Outfit Presets", Callback = function() switchCategory("B_O") end })
local function boutiqueBackButton(section, start)
	section:Button({
		Text = "Go Back",
		Callback = function()
			local split = start:split("_")
			local max = #split
			local toRemove = "_"..split[max]
			local target = start:gsub(toRemove, "")
			switchCategory(target)
		end,
	})
end
boutiqueBackButton(outfitHubSection, "B_O")
boutiqueBackButton(makeupHubSection, "B_M")
boutiqueBackButton(outfitDevSection, "B_O_Dev")
boutiqueBackButton(outfitCommunitySection, "B_O_Community")
boutiqueBackButton(makeupDevSection, "B_M_Dev")
boutiqueBackButton(makeupCommunitySection, "B_M_Community")
outfitHubSection:Button({ Text = "Community Presets", Callback = function() switchCategory("B_O_Community") end })
outfitHubSection:Button({ Text = "Developer Presets", Callback = function() switchCategory("B_O_Dev") end })
makeupHubSection:Button({ Text = "Developer Presets", Callback = function() switchCategory("B_M_Dev") end })
makeupHubSection:Button({ Text = "Community Presets", Callback = function() switchCategory("B_M_Community") end })
for name, sec in pairs(boutiquePages) do
	sec:SetVisible(name == "B")
end

local destroyCleanups = {}
local function onDestroy(fn)
	table.insert(destroyCleanups, fn)
end

-- Bouton Close d origine (X) : detruit l UI ZEC et permet la re-execution
uiSection:Button({
	Text = "Destroy Starlight UI",
	Callback = function()
		for _, fn in ipairs(destroyCleanups) do
			pcall(fn)
		end
		getgenv().SLexecuted = nil
		for _, w in ipairs(popupWindows) do
			pcall(function() w:Destroy() end)
		end
		window:Destroy()
	end,
})

-- Hiding d origine : [ et ] (ZEC gere deja LeftBracket via Key)
game:GetService("UserInputService").InputBegan:Connect(function(inp, proc)
	if proc then return end
	if inp.KeyCode == Enum.KeyCode.RightBracket then
		window:Toggle()
	end
end)

-- Texte de bienvenue (C_45 Welcome.Edit compile dans l UI ZEC)
welcomeLabel:SetText("Welcome, "..game.Players.LocalPlayer.DisplayName.."!")

-- Ads d origine (C_9), conserve mot pour mot, lance en parallele
task.spawn(function()
	assert(require)
	if not game.ReplicatedStorage.Client.Controllers:FindFirstChild("PopupController") then
		return
	end
	local v_u_7 = require(game:GetService("ReplicatedStorage").Client.Controllers.PopupController)
	local original = v_u_7.Prompt
	
	if not StarlightConfig then
		repeat task.wait() until StarlightConfig
	end
	
	local copied = StarlightConfig.CopiedDiscord or nil
	
	if copied then
		local timeSince = os.time() - copied
		if timeSince >= ((60 * 60) * 24) then
			getgenv().CopiedDiscord = nil
			copied = nil
		else
			return
		end
	end
	
	local function copy()
		if copied then
			return
		end
		copied = os.time()
		getgenv().StarlightConfig.CopiedDiscord = copied
		print("discord param set to "..StarlightConfig.CopiedDiscord)
		saveConfig()
		if setclipboard then
			setclipboard("https://discord.gg/X7YsnPEEzM")
			local success, notifController = pcall(function()
				return require(game.ReplicatedStorage.Client.Controllers.NotificationController)
			end)
			if success then
				notifController:Notify("Copied Starlight Scripts Discord Invite!")
			end
		end
	end
	
	local function showAd()
		if copied then return end
		v_u_7.Prompt = function(_, p9, p10, p11, p_u_12)
			local v_u_8 = {
				["Teleport"] = {
					["buttonAmount"] = 1,
					["buttonTxt"] = {
						["Close"] = "Teleport"
					}
				},
				["Starlight"] = {
					["buttonAmount"] = 2,
					["buttonTxt"] = {
						["Accept"] = "Copy Link",
						["Close"] = "Close"
					}
				}
			}
			local v_u_2 = require(game:GetService("ReplicatedStorage").LocalModules.ButtonHandler)
			local v_u_3 = require(game:GetService("ReplicatedStorage").LocalModules.Spring)
			local v_u_5 = game:GetService("ReplicatedStorage").Assets.UI.Templates.Popup
			local v_u_6 = game:GetService("Players").LocalPlayer.PlayerGui.Popups
			local v_u_13 = v_u_8[p10]
			if v_u_13 then
				local v_u_14 = v_u_5:Clone()
				v_u_14.LayoutOrder = 0
				v_u_14.Content.TextLabel.Text = p9
				for v15, v16 in pairs(v_u_13.buttonTxt) do
					v_u_14.Content.Options[v15].Label.Text = v16
				end
				v_u_14.Content.Options.Accept.Visible = v_u_13.buttonAmount > 1
				if v_u_13.buttonAmount > 1 then
					v_u_2(v_u_14.Content.Options.Accept, function()
						p_u_12()
						v_u_7:ClosePopup(v_u_14)
					end)
				end
				v_u_2(v_u_14.Content.Options.Close, function()
					-- upvalues: (copy) v_u_13, (copy) p_u_12, (ref) v_u_7, (copy) v_u_14
					if v_u_13.buttonAmount == 1 then
						p_u_12()
					end
					v_u_7:ClosePopup(v_u_14)
				end)
				v_u_14.Parent = v_u_6:FindFirstChild("Container")
				task.wait(0.05)
				v_u_3.target(v_u_14.Content, 1, 3, {
					["Position"] = UDim2.fromScale(0.025, 0.5)
				})
				if p11 then
					task.delay(p11, function()
						-- upvalues: (ref) v_u_7, (copy) v_u_14
						v_u_7:ClosePopup(v_u_14)
					end)
				end
				return v_u_14
			end
		end
		v_u_7.Prompt(v_u_7, "Enjoying Starlight GUI? Join our Discord!", "Starlight", nil, copy)
		v_u_7.Prompt = original
	end
	
	while true do
		task.wait(180)
		showAd()
	end
end)

-- Popup Discord d origine (C_368 DCPopup), version Dialog ZEC :
-- ZEC possede deja son bouton Discord integre dans la sidebar ;
-- ceci conserve l invitation Starlight d origine.
task.spawn(function()
	if not getgenv().ConfigLoaded then
		repeat task.wait() until getgenv().ConfigLoaded
	end
	if not getgenv().sizes then
		repeat task.wait() until getgenv().sizes
	end

	if StarlightConfig.CopiedDiscord then
		local copiedTime = StarlightConfig.CopiedDiscord
		local timeSince = os.time() - copiedTime
		if timeSince >= ((60 * 60) * 24) then
			getgenv().CopiedDiscord = nil
		else
			return
		end
	end

	task.wait(0.5)
	window:Dialog({
		Title = "Starlight Discord",
		Text = "Enjoying Starlight GUI? Join our Discord!",
		Buttons = {
			{
				Text = "Copy Link", Primary = true,
				Callback = function()
					if setclipboard then
						setclipboard("https://discord.gg/X7YsnPEEzM")
					end
					getgenv().StarlightConfig.CopiedDiscord = os.time()
					print("discord param set to "..StarlightConfig.CopiedDiscord)
					saveConfig()
				end,
			},
			{ Text = "Close" },
		},
	})
end)

task.spawn(function()
	local faceIndexes = {
		-- mm series 1:
		["Y2KPopstar"] = 156,
		["GalaGirl"] = 157,
		["StardustSoftie"] = 158,
		["SweetRomance"] = 159,
		["TropicalSummer"] = 160,
		["DreamySparkle"] = 161,
		["ChicAcademia"] = 162,
		["LovelyValentine"] = 163,
		["Lana"] = 164,
		["Lana2"] = 165,
		["Lina"] = 166,
		["Lina2"] = 167,
		-- mm series 2:
		["MysticMermaid"] = 193,
		["MagicalGirl"] = 194,
		["GothicRomance"] = 195,
		["DenimY2K"] = 196,
		["ChicCowgirl"] = 197,
		["CasualSoftie"] = 198,
		["BubblegumGal"] = 199,
		["StylishStreetware"] = 200,
		["LanaSS"] = 201,
		["LanaSS2"] = 202,
		["Serena"] = 203,
		["Serena2"] = 204,
		-- lana dx playset:
		["LanaDXSet"] = 211,
		-- bubblegum gal fashion doll:
		["BubblegumGalFashionDoll"] = 210,
		-- halloween ltd 3pk:
		["ShipwreckedSiren3PK"] = 213,
		["PumpkinWitch3PK"] = 214,
		["TransformedLina3PK"] = 212
	}
	

	local equipMode = "Light"
	local equipModeBtn
	equipModeBtn = facesInfoSection:Button({
		Text = "Equip Mode: Light",
		Callback = function()
			if equipMode == "Light" then
				equipMode = "Dark"
			elseif equipMode == "Dark" then
				equipMode = "Light"
			end
			equipModeBtn:SetText("Equip Mode: "..equipMode)
		end,
	})

	local function faceButton(section, name, text)
		local index = faceIndexes[name]
		section:Button({
			Text = text,
			Callback = function()
				if index then
					game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("ClassicMakeup"):FireServer(index, equipMode)
				end
			end,
		})
	end

	faceButton(facesS1Section, "Y2KPopstar", "Y2K Popstar")
	faceButton(facesS1Section, "ChicAcademia", "Chic Academia")
	faceButton(facesS1Section, "DreamySparkle", "Dreamy Sparkle")
	faceButton(facesS1Section, "GalaGirl", "Gala Girl")
	faceButton(facesS1Section, "Lana", "Lana")
	faceButton(facesS1Section, "Lana2", "Lana V2")
	faceButton(facesS1Section, "Lina", "Lina")
	faceButton(facesS1Section, "Lina2", "Lina V2")
	faceButton(facesS1Section, "LovelyValentine", "Lovely Valentine")
	faceButton(facesS1Section, "StardustSoftie", "Stardust Softie")
	faceButton(facesS1Section, "SweetRomance", "Sweet Romance")
	faceButton(facesS1Section, "TropicalSummer", "Tropical Summer")
	faceButton(facesS2Section, "Serena", "Serena")
	faceButton(facesS2Section, "Serena2", "Serena V2")
	faceButton(facesS2Section, "LanaSS", "Lana (Style Showdown)")
	faceButton(facesS2Section, "LanaSS2", "Lana (Style Showdown) V2")
	faceButton(facesS2Section, "StylishStreetware", "Stylish Streetwear")
	faceButton(facesS2Section, "BubblegumGal", "Bubblegum Gal")
	faceButton(facesS2Section, "CasualSoftie", "Casual Softie")
	faceButton(facesS2Section, "ChicCowgirl", "Chic Cowgirl")
	faceButton(facesS2Section, "DenimY2K", "Denim Y2K")
	faceButton(facesS2Section, "GothicRomance", "Gothic Romance")
	faceButton(facesS2Section, "MagicalGirl", "Magical Girl")
	faceButton(facesS2Section, "MysticMermaid", "Mystic Mermaid")
	faceButton(facesS2Section, "LanaDXSet", "Lana Scars")
	faceButton(facesS2Section, "BubblegumGalFashionDoll", "Bubblegum Gal V2")
	faceButton(facesHalloweenSection, "ShipwreckedSiren3PK", "Shipwrecked Siren")
	faceButton(facesHalloweenSection, "PumpkinWitch3PK", "Pumpkin Witch")
	faceButton(facesHalloweenSection, "TransformedLina3PK", "Transformed Lina")
end)

task.spawn(function()
	local packs = {
		{
			Name = "Default Walk Pack",
			Fem = {
				Idle = "rbxassetid://18110807486",
				Walk = "rbxassetid://18322253389",
				Jump = "rbxassetid://71742020385396"
			},
			Masc = {
				Idle = "rbxassetid://16054158840",
				Walk = "rbxassetid://17502846275",
				Jump = "rbxassetid://123309199443159"
			}
		},
		{
			Name = "Diva Walk Pack",
			Fem = {
				Idle = "rbxassetid://78610587759609",
				Walk = "rbxassetid://120851727243033",
				Run = "rbxassetid://110080273003288",
			},
			Masc = {
				Idle = "rbxassetid://119763197272175",
				Walk = "rbxassetid://119388116153997",
				Run = "rbxassetid://91187652675795",
			}
		},
		{
			Name = "Peace Walk Pack",
			Fem = {
				Idle = "rbxassetid://92715061600274",
				Walk = "rbxassetid://122458462611050",
				Run = "rbxassetid://118217821048440",
			},
			Masc = {
				Idle = "rbxassetid://129581193403603",
				Walk = "rbxassetid://111625093993701",
				Run = "rbxassetid://71340026818106",
			}
		},
		{
			Name = "Attitude Walk Pack",
			Fem = {
				Idle = "rbxassetid://86325198711977",
				Walk = "rbxassetid://119284888648433",
				Run = "rbxassetid://119292299490669",
			},
			Masc = {
				Idle = "rbxassetid://82868090079880",
				Walk = "rbxassetid://120419852347313",
				Run = "rbxassetid://90332225414852",
			}
		},
		{
			Name = "Cutesy Walk Pack",
			Fem = {
				Idle = "rbxassetid://97957403393572",
				Walk = "rbxassetid://75520053040702",
				Run = "rbxassetid://84557553989934",
			},
			Masc = {
				Idle = "rbxassetid://130501917836482",
				Walk = "rbxassetid://105797531633206",
				Run = "rbxassetid://92447561003206",
			}
		},
		{
			Name = "Icy Walk Pack",
			Fem = {
				Idle = "rbxassetid://95631880817523",
				Walk = "rbxassetid://133454408824231",
				Run = "rbxassetid://108006471675069",
			},
			Masc = {
				Idle = "rbxassetid://95631880817523",
				Walk = "rbxassetid://133454408824231",
				Run = "rbxassetid://108006471675069",
			}
		},
		{
			Name = "Elegant Walk Pack",
			Fem = {
				Idle = "rbxassetid://115213228481134",
				Walk = "rbxassetid://125409531946131",
				Run = "rbxassetid://115727928825573",
			},
			Masc = {
				Idle = "rbxassetid://106889436886296",
				Walk = "rbxassetid://128114837768863",
				Run = "rbxassetid://125081437206448",
			}
		},
		{
			Name = "Ivy League Walk Pack",
			Fem = {
				Idle = "rbxassetid://126840737140413",
				Walk = "rbxassetid://125158215820571",
				Run = "rbxassetid://95989230739156",
			},
			Masc = {
				Idle = "rbxassetid://126323653217061",
				Walk = "rbxassetid://134052400436679",
				Run = "rbxassetid://108016501873294",
			}
		},
		{
			Name = "Superhero Walk Pack",
			Fem = {
				Idle = "rbxassetid://76747291945939",
				Walk = "rbxassetid://104867112818403",
				Run = "rbxassetid://81703235515092",
			},
			Masc = {
				Idle = "rbxassetid://82688232486329",
				Walk = "rbxassetid://120723679004864",
				Run = "rbxassetid://95672765999480",
			}
		},
		{
			Name = "Fresh Walk Pack",
			Fem = {
				Idle = "rbxassetid://128371003368276",
				Walk = "rbxassetid://95451054851350",
				Run = "rbxassetid://72041488845692",
			},
			Masc = {
				Idle = "rbxassetid://97354203040369",
				Walk = "rbxassetid://89492166743234",
				Run = "rbxassetid://90005512130478",
			}
		},
		{
			Name = "Dragged Out Walk Pack",
			Fem = {
				Idle = "rbxassetid://75563750373094",
				Walk = "rbxassetid://138914906647136",
				Run = "rbxassetid://70778776725319",
			},
			Masc = {
				Idle = "rbxassetid://102605419679577",
				Walk = "rbxassetid://123578655890842",
				Run = "rbxassetid://82110556871100",
			}
		},
		{
			Name = "Star Baby Walk Pack",
			Fem = {
				Idle = "rbxassetid://110544584398129",
				Walk = "rbxassetid://94867740653651",
				Run = "rbxassetid://113115113711976",
			},
			Masc = {
				Idle = "rbxassetid://104323875826867",
				Walk = "rbxassetid://86701000894924",
				Run = "rbxassetid://109074684978555",
			}
		},
		{
			Name = "Nightmare Walk Pack",
			Fem = {
				Idle = "rbxassetid://133184465214410",
				Walk = "rbxassetid://128025222193415",
				Run = "rbxassetid://73126764428362",
			},
			Masc = {
				Idle = "rbxassetid://104361237637765",
				Walk = "rbxassetid://139469993155661",
				Run = "rbxassetid://87528783583618",
			}
		},
		{
			Name = "Possessed Walk Pack",
			Fem = {
				Idle = "rbxassetid://81765485632962",
				Walk = "rbxassetid://100107683554530",
				Run = "rbxassetid://99799076355173",
			},
			Masc = {
				Idle = "rbxassetid://78035941886429",
				Walk = "rbxassetid://76705799378115",
				Run = "rbxassetid://98192248093199",
			}
		},
		{
			Name = "Ghost Walk Pack",
			Fem = {
				Idle = "rbxassetid://122539012122081",
				Walk = "rbxassetid://100037886505519",
				Run = "rbxassetid://110045858740176",
			},
			Masc = {
				Idle = "rbxassetid://122539012122081",
				Walk = "rbxassetid://136813874246114",
				Run = "rbxassetid://101892372768326",
			}
		},
		{
			Name = "Freezing Walk Pack",
			Fem = {
				Idle = "rbxassetid://103085054677775",
				Walk = "rbxassetid://87743561202574",
				Run = "rbxassetid://99603594613219",
			},
			Masc = {
				Idle = "rbxassetid://114267625182986",
				Walk = "rbxassetid://125635241953601",
				Run = "rbxassetid://112447426990019",
			}
		},
		{
			Name = "Sassy Walk Pack",
			Fem = {
				Idle = "rbxassetid://79859274009700",
				Walk = "rbxassetid://73536065724673",
				Run = "rbxassetid://104645055468876",
			},
			Masc = {
				Idle = "rbxassetid://79859274009700",
				Walk = "rbxassetid://124049059496280",
				Run = "rbxassetid://138696735120158",
			}
		},
		{
			Name = "Ice Skating Walk Pack",
			Fem = {
				Idle = "rbxassetid://139605597354191",
				Walk = "rbxassetid://73854393766327",
				Run = "rbxassetid://102525222122404",
				Jump = "rbxassetid://102400662266143",
			},
			Masc = {
				Idle = "rbxassetid://139605597354191",
				Walk = "rbxassetid://73854393766327",
				Run = "rbxassetid://102525222122404",
				Jump = "rbxassetid://102400662266143",
			}
		},
		{
			Name = "Zombieboy Walk Pack",
			Fem = {
				Idle = "rbxassetid://130839862287784",
				Walk = "rbxassetid://115466083893527",
				Run = "rbxassetid://91344086587560",
			},
			Masc = {
				Idle = "rbxassetid://130839862287784",
				Walk = "rbxassetid://115466083893527",
				Run = "rbxassetid://91344086587560",
			}
		},
		{
			Name = "Mermaid Walk Pack",
			Fem = {
				Idle = "rbxassetid://18181341155",
				Walk = "rbxassetid://17865618121",
				Run = "rbxassetid://17865621216",
			},
			Masc = {
				Idle = "rbxassetid://18181341155",
				Walk = "rbxassetid://17865618121",
				Run = "rbxassetid://17865621216",
			}
		},
		{
			Name = "Lovestruck Walk Pack",
			Fem = {
				Idle = "rbxassetid://128920144018109",
				Walk = "rbxassetid://110680991399344",
				Run = "rbxassetid://88056615881892"
			},
			Masc = {
				Idle = "rbxassetid://100918495134776",
				Walk = "rbxassetid://87870461821983",
				Run = "rbxassetid://97915005786925"
			}
		},
		{
			Name = "Ballet Walk Pack",
			Fem = {
				Idle = "rbxassetid://79232077448765",
				Walk = "rbxassetid://76474735010581",
				Run = "rbxassetid://136784294863584"
			},
			Masc = {
				Idle = "rbxassetid://129357109748874",
				Walk = "rbxassetid://75031306834986",
				Run = "rbxassetid://70734070593514"
			}
		},
		{
			Name = "Ballet Walk Pack V2",
			Fem = {
				Idle = "rbxassetid://113361393561021",
				Walk = "rbxassetid://115918200262448",
				Run = "rbxassetid://135363813833938"
			},
			Masc = {
				Idle = "rbxassetid://123745320949383",
				Walk = "rbxassetid://115918200262448",
				Run = "rbxassetid://135363813833938"
			}
		},
		{
			Name = "Superstar Walk Pack",
			Fem = {
				Idle = "rbxassetid://118884820994131",
				Walk = "rbxassetid://116738829851066",
				Run = "rbxassetid://116132020677976"
			},
			Masc = {
				Idle = "rbxassetid://71371800894153",
				Walk = "rbxassetid://116764629301813",
				Run = "rbxassetid://136572381575213"
			}
		}
	}
	

	if not playSound then
		repeat task.wait() until playSound
	end

	for i, packInfo in ipairs(packs) do
		local packName = packInfo.Name

		local femAnims = packInfo.Fem
		local mascAnims = packInfo.Masc

		animsSection:Divider(packName)

		for animName, _ in pairs(femAnims) do
			if animName == "Run" then
				continue
			end
			animsSection:Button({
				Text = "Equip "..animName,
				Callback = function()
				local char = game.Players.LocalPlayer.Character
				local anim = char:WaitForChild("Animate")
				local gen = char:WaitForChild("Gender").Value
	
				local hum = char:FindFirstChildOfClass("Humanoid")
				local animat = hum:FindFirstChildOfClass("Animator")
	
				for i, track in animat:GetPlayingAnimationTracks() do
					if track.Priority ~= Enum.AnimationPriority.Action and track.Priority ~= Enum.AnimationPriority.Action2 and track.Priority ~= Enum.AnimationPriority.Action3 and track.Priority ~= Enum.AnimationPriority.Action4 then
						track:Stop()
					end
				end
	
				if gen == "Woman" then
					local id = femAnims[animName]
					local animVal = anim:FindFirstChild(string.lower(animName))
					if animVal then
						for i, child in animVal:GetChildren() do
							if child:IsA("Animation") then
								child.AnimationId = id
							end
						end
					end
					if animName == "Walk" then
						animVal = anim:FindFirstChild("run")
						if animVal then
							for i, child in animVal:GetChildren() do
								if child:IsA("Animation") then
									child.AnimationId = id
								end
							end
						end
					end
				elseif gen == "Man" then
					local id = mascAnims[animName]
					local animVal = anim:FindFirstChild(string.lower(animName))
					if animVal then
						for i, child in animVal:GetChildren() do
							if child:IsA("Animation") then
								child.AnimationId = id
							end
						end
					end
					if animName == "Walk" then
						animVal = anim:FindFirstChild("run")
						if animVal then
							for i, child in animVal:GetChildren() do
								if child:IsA("Animation") then
									child.AnimationId = id
								end
							end
						end
					end
				end
	
				anim:Clone().Parent = char
				anim:Destroy()
				end,
			})
		end
	end
end)

task.spawn(function()
	local remotePref = "game.ReplicatedStorage:WaitForChild('RemoteEvents'):WaitForChild('CustomMakeup')"
	local colorPref = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ApplyMakeupColor')"
	
	local nailMeshes = {
		Default = "rbxassetid://87314606407072",
		Short = "rbxassetid://90163885387454",
		["Box 1"] = "rbxassetid://83360311393035",
		["Box 2"] = "rbxassetid://105623517017453",
		Coffin = "rbxassetid://93358606851400",
		Duck = "rbxassetid://76729928119808",
		["Claws 1"] = "rbxassetid://132334350927763" ,
		["Claws 2"] = "rbxassetid://114731927706987",
		["Baddie 1"]  = "rbxassetid://78068931489653",
		["Baddie 2"] = "rbxassetid://137541547279581",
		["Curved Long"] = "rbxassetid://121415189879464",
	}
	local nailEvent = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ChangeNailStyle')"
	
	local function getDecalIn(char, decalName)
		local head = char:WaitForChild("Head")
	
		local decal = head:FindFirstChild(decalName)
		if not decal then
			return nil
		end
	
		local index = decal:GetAttribute("Index") or nil
		local color = decal.Color3 or Color3.fromRGB(255, 255, 255)
		
		return index, color
	end
	
	local function getColorKey(char, decalName)
		local head = char:WaitForChild("Head")
	
		local decal = head:FindFirstChild(decalName)
		if not decal then
			return nil
		end
	
		local key = decal:GetAttribute("ColorKey") or nil
	
		return key
	end
	
	local function getPieceIndexes(username)
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
		
		local tbl = {}
		
		for _, decal in pairs(char.Head:GetChildren()) do
			if decal:IsA("Decal") then
				local name = decal.Name
				if name ~= "face" then
					local index, color = getDecalIn(char, name)
					if index then
						tbl[name] = {Index = index, Color = color, Key = getColorKey(char, name), Feature = decal:GetAttribute("Feature")}
					end
				end
			end
		end
		
		return tbl
	end
	
	local function getOpacities(username)
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
		
		local function collect(name)
			local t = {}
			local _, color = getDecalIn(char, name)
			if color then
				local decal = char.Head:FindFirstChild(name)
				if not decal or not decal:IsA("Decal") then return end
				t[1] = decal.Transparency
				if t[1] == 0 then return end
				local key = getColorKey(char, name)
				if not key then return end
				t[2] = key
			end
			return t
		end
		
		local tbl = {}
	
		for _, decal in pairs(char.Head:GetChildren()) do
			if decal:IsA("Decal") then
				local name = decal.Name
				if name ~= "face" then
					local data = collect(name)
					if not data then continue end
					if decal:GetAttribute("Feature") then
						data[3] = decal:GetAttribute("Feature")
					end
					tbl[name] = data
				end
			end
		end
	
		return tbl
	end
	
	local function getPieceColors(username)
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
	
		local function collect(name)
			local t = {}
			local _, color = getDecalIn(char, name)
			local decal = char.Head:FindFirstChild(name)
			if not decal:GetAttribute("Feature") then return end
			if color then
				local makeupIn, _ = getDecalIn(char, name)
				local key = getColorKey(char, name)
				if not key then return end
				t = {color, makeupIn, key, decal:GetAttribute("Feature")}
			end
			return t
		end
	
		local tbl = {}
		
		for _, decal in pairs(char.Head:GetChildren()) do
			if decal:IsA("Decal") then
				local name = decal.Name
				if name ~= "face" then
					local data = collect(name)
					if not data then continue end
					tbl[name] = data
				end
			end
		end
		
		return tbl
	end
	
	local opacityPref = 'game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("MakeupOpacity")'
	
	local function getCMPreset(username)
		local lines = {}
		local pieces = getPieceIndexes(username)
		local pieceColors = getPieceColors(username)
		local opacities = getOpacities(username)
		
		for pieceName, data in pairs(pieces) do
			if data and data.Index and data.Feature then
				local cleanName = data["Feature"]:gsub("%d+", "")
				local pieceIndex = tonumber(string.gsub(data["Feature"], "%D", ""))
				
				if cleanName == "Touches" then
					table.insert(
						lines,
						remotePref
							.. ":FireServer([["
							.. cleanName
							.. "]], "
							.. data.Index
							.. ", "
							.. pieceIndex
							.. ")"
					)
				else
					table.insert(
						lines,
						remotePref
							.. ":FireServer([["
							.. cleanName
							.. "]], "
							.. data.Index
							.. ", "
							.. "false"
							.. ")"
					)
				end
			end
		end
	
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
	
		for pieceName, colorData in pairs(pieceColors) do
			local color = colorData[1]
			local makeupIndex = colorData[2]
			local pieceIndex = colorData[3]
			local cleanName = colorData[4]:gsub("%d+", "")
			local touchIndex = tonumber(string.gsub(colorData[4], "%D", ""))
			if not pieceIndex then continue end
	
			if cleanName == "Touches" then
				table.insert(
					lines,
					colorPref
						.. ":FireServer([["
						.. cleanName
						.. "]], "
						.. makeupIndex
						.. ", "
						.. touchIndex
						.. ", "
						.. pieceIndex
						.. ", Color3.new("
						.. color.R .. ", "
						.. color.G .. ", "
						.. color.B
						.. "))"
				)
			else
				table.insert(
					lines,
					colorPref
						.. ":FireServer([["
						.. cleanName
						.. "]], "
						.. makeupIndex
						.. ", false, "
						.. pieceIndex
						.. ", Color3.new("
						.. color.R .. ", "
						.. color.G .. ", "
						.. color.B
						.. "))"
				)
			end
		end
		
		for pieceName, opacity in pairs(opacities) do
			local transparency = opacity[1]
			local pieceIndex = opacity[2]
			local feature = opacity[3]
			local cleanName = feature:gsub("%d+", "")
			local touchIndex = tonumber(string.gsub(feature, "%D", ""))
			if cleanName == "Touches" then
				table.insert(
					lines,
					opacityPref
						.. ":FireServer([["
						.. cleanName
						.. "]], "
						.. pieceIndex
						.. ", "
						.. touchIndex
						.. ", "
						.. transparency
						.. ")"
				)
			else
				table.insert(
					lines,
					opacityPref
						.. ":FireServer([["
						.. cleanName
						.. "]], "
						.. pieceIndex
						.. ", "
						.. "false"
						.. ", "
						.. transparency
						.. ")"
				)
			end
		end
		
		return table.concat(lines, "\n")
	end
	
	local function getItemInfo(char, itemName)
		local item = char:WaitForChild("EquippedAccessories"):FindFirstChild(itemName)
		if item then
			local customizationData = item:WaitForChild("CustomizationData")
			if customizationData then
				local itemInfo = {}
				local colors = customizationData:WaitForChild("Colors")
				for i, v in colors:GetChildren() do
					if v:IsA("Configuration") then
						local partIndex = v.Name
						local partColor = v:GetAttribute("Color")
						local partPattern = v:GetAttribute("Pattern")
						local partMaterial = v:GetAttribute("Material")
						if partPattern == "" then
							partPattern = nil
						end
						if partMaterial == "" then
							partMaterial = nil
						end
						local partData = {Index = partIndex, Color = partColor, Pattern = partPattern, Material = partMaterial}
						table.insert(itemInfo, partData)
					end
				end
				
				return itemInfo
			end
		end
	end
	
	local function getItemAdjustments(char, itemName)
		local item = char:WaitForChild("EquippedAccessories"):FindFirstChild(itemName)
		if item then
			local customizationData = item:WaitForChild("CustomizationData")
			if customizationData then
				local position = customizationData:WaitForChild("Position")
				local posX = position:WaitForChild("X").Value
				local posY = position:WaitForChild("Y").Value
				local posZ = position:WaitForChild("Z").Value
				local rotation = customizationData:WaitForChild("Rotation")
				local rotX = rotation:WaitForChild("X").Value
				local rotY = rotation:WaitForChild("Y").Value
				local rotZ = rotation:WaitForChild("Z").Value
				local scale = customizationData:WaitForChild("Scale")
				local scaleVal = scale:WaitForChild("Scale").Value
	
				local adjustments = {Position = {X = posX, Y = posY, Z = posZ}, Rotation = {X = rotX, Y = rotY, Z = rotZ}, Scale = scaleVal}
				return adjustments
			end
		end
	end
	
	local function getGender(char)
		local gender = char:WaitForChild("Gender")
		return gender.Value
	end
	
	local function getItemToggles(char, itemName)
		local item = char:WaitForChild("EquippedAccessories"):FindFirstChild(itemName)
		if item then
			local customizationData = item:WaitForChild("CustomizationData")
			if customizationData then
				local toggleInfo = {}
				local mainToggle = customizationData:WaitForChild("Toggle")
				toggleInfo["Main"] = mainToggle.Value
				local subToggles = customizationData:WaitForChild("SubToggles")
				local stInfo = {}
				for i, stVal in subToggles:GetChildren() do
					if stVal:IsA("StringValue") then
						local stName = stVal.Name
						local state = stVal.Value
						stInfo[stName] = state
					end
				end
				toggleInfo["Subs"] = stInfo
				local switchToggles = customizationData:WaitForChild("SwitchToggles")
				local swInfo = {}
				if switchToggles then
					local success, togglesModule = pcall(function()
						return require(game.ReplicatedStorage.Content.Toggles)
					end)
					if success then
						local itemToggles = togglesModule[itemName]
						if itemToggles then
							if tonumber(mainToggle.Value) and itemToggles.Toggles then
								local swapsInfo = itemToggles.Toggles[tonumber(mainToggle.Value)].SwapToggles
								if swapsInfo and typeof(swapsInfo) == "table" then
									print("getting swaps for "..itemName)
									for _, stVal in ipairs(switchToggles:GetChildren()) do
										if stVal:IsA("StringValue") then
											local stIndex = tonumber(stVal.Name)
	
											if not stIndex then
												continue
											end
	
											local data = swapsInfo[stIndex]
											if not data then
												continue
											end
	
											table.insert(swInfo, {
												ofType = data.displayName,
												index = tonumber(stVal.Value)
											})
										end
									end
								else
									print(itemName.." no swaps")
								end
							end
						end
					else
						print("could not require toggles module.")
					end
				end
				toggleInfo["Switch"] = swInfo
				return toggleInfo
			end
		end
	end
	
	local function getNailsInfo(char)
		local def = char:WaitForChild("DefaultAccessories")
		local nailsFolder = def:WaitForChild("Nails")
		local nailsPart = nailsFolder:FindFirstChildOfClass("MeshPart")
		
		local nailShape
		
		for shapeName, shapeMesh in pairs(nailMeshes) do
			if shapeMesh == nailsPart.MeshId then
				nailShape = shapeName
			end
		end
		
		local nailColor = nailsPart.Color
		local nailPattern = nailsPart.TextureID
		local nailMaterial
		local customizationData = nailsFolder:FindFirstChild("CustomizationData")
		if customizationData then
			local colors = customizationData:WaitForChild("Colors")
			local colorOne = colors:WaitForChild("1")
			if colorOne then
				nailMaterial  = colorOne:GetAttribute("Material")
			end
		end
		if nailPattern == "" then
			nailPattern = nil
		end
		if not nailMaterial then
			nailMaterial = ""
		end
		
		return {Shape = nailShape, Color = nailColor, Pattern = nailPattern, Material = nailMaterial}
	end
	
	local function getClearFace()
		local classicM = require(game.ReplicatedStorage:WaitForChild("Content"):WaitForChild("ClassicMakeup"))
	
		for i, faceInfo in ipairs(classicM) do
			if i == #classicM then
				return i
			end
		end
	end
	
	local function getClassicIn(char)
		local head = char:WaitForChild("Head")
		local face = head:WaitForChild("face")
		local tex = face.Texture
		local success, classicM = pcall(function()
			return require(game.ReplicatedStorage:WaitForChild("Content"):WaitForChild("ClassicMakeup"))
		end)
		
		local found = false
		
		if success then
			for i, faceInfo in ipairs(classicM) do
				local textures = faceInfo[1]
				if typeof(textures) == "table" then
					if textures[1] == tex then
						found = true
						return i, "Light"
					elseif textures[2] == tex then
						found = true
						return i, "Dark"
					end
				else
					if textures == tex then
						found = true
						return i, "Light"
					end
				end
			end
		end
		
		if not found then
			return getClearFace(), "Light"
		end
	end
	
	local function getMakeup(username)
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
		local head = char:WaitForChild("Head")
		local custom = false
		
		for i, dec in head:GetChildren() do
			if dec:IsA("Decal") then
				if dec.Name ~= "face" then
					custom = true
					break
				end
			end
		end
		
		if custom == true then
			return getCMPreset(username)
		else
			local inx, tone = getClassicIn(char)
			return "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ClassicMakeup'):FireServer("..inx..", '"..tone.."')"
		end
	end
	
	local equipRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('EquipItem')"
	local unEquipRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('UnequipItem')"
	local colorRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ColorAccessory')"
	local toggleRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('DressUpToggle')"
	local skinRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ChangeSkintone')"
	local matRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('MaterialAccessory')"
	local adjustRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory')"
	local vitilgoRemote = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('VitiligoSkin')"
	
	local function getOutfit(username)
		local lines = {}
		
		local char
		if not username then
			char = game.Players.LocalPlayer.Character or game.Players.LocalPlayer.CharacterAdded:Wait()
		else
			local plr
			for i, v in game.Players:GetPlayers() do
				if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
					plr = v
				elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
					plr = v
				end
			end
			if plr then
				char = plr.Character or plr.CharacterAdded:Wait()
			else
				return
			end
		end
		
		local gender = getGender(char)
		
		table.insert(lines, string.format("game.ReplicatedStorage.RemoteEvents.ChangeGender:FireServer(\"%s\")", gender))
		
		local equipped = char:WaitForChild("EquippedAccessories")
		
		for i, item in equipped:GetChildren() do
			table.insert(lines,
				equipRemote
					..":FireServer([["..item.Name.."]])"
			)
			local toggleInfo = getItemToggles(char, item.Name)
			if toggleInfo then
				local main = toggleInfo.Main
				local subs = toggleInfo.Subs
				local switch = toggleInfo.Switch
				
				local parts = {}
	
				for key, value in pairs(subs) do
					table.insert(parts, string.format('[%q] = %q', key, value))
				end
	
				local subsString = '{' .. table.concat(parts, ', ') .. '}'
				
				if typeof(switch) ~= "table" then
					switch = {}
				end
	
				local swapParts = {}
	
				for _, swapInfo in ipairs(switch) do
					if swapInfo and swapInfo.ofType and swapInfo.index then
						table.insert(
							swapParts,
							string.format(
								'{ofType = [[%s]], index = %d}',
								swapInfo.ofType or "",
								tonumber(swapInfo.index) or 0
							)
						)
					end
				end
	
				local swapsString = '{' .. table.concat(swapParts, ', ') .. '}'
				
				table.insert(lines,
					toggleRemote
						..":FireServer([["..item.Name.."]]"
						..", "..main
						..", "..subsString
						..", nil, nil"
						..", "..swapsString
						..")"
				)
			end
			local adjustments = getItemAdjustments(char, item.Name)
			if adjustments then
				local positionInfo = adjustments.Position
				local rotationInfo = adjustments.Rotation
				local scale = adjustments.Scale
	
				for axis, value in pairs(positionInfo) do
					if value == 0 then continue end
					table.insert(lines,
						adjustRemote
							..":FireServer([["..item.Name.."]]"
							..", [[Position]]"
							..", [["..axis.."]]"
							..", "..value..")"
					)
				end
	
				for axis, value in pairs(rotationInfo) do
					if value == 0 then continue end
					table.insert(lines,
						adjustRemote
							..":FireServer([["..item.Name.."]]"
							..", [[Rotation]]"
							..", [["..axis.."]]"
							..", "..value..")"
					)
				end
	
				if scale ~= 1 then
					table.insert(lines,
						adjustRemote
							..":FireServer([["..item.Name.."]]"
							..", [[Scale]]"
							..", _"
							..", "..scale..")"
					)
				end
			end
			local itemInfo = getItemInfo(char, item.Name)
			if itemInfo then
				for i, partData in pairs(itemInfo) do
					table.insert(lines,
						colorRemote
						..":FireServer([["..item.Name.."]]"
						..", [["..partData.Index.."]]"
						..", Color3.new("..partData.Color.R..", "..partData.Color.G..", "..partData.Color.B.."))"
					)
					if partData.Pattern then
						table.insert(lines,
							colorRemote
							..":FireServer([["..item.Name.."]]"
							..", [["..partData.Index.."]]"
							..", [["..partData.Pattern.."]])"
						)
					end
					if partData.Material then
						table.insert(lines,
							matRemote
							..":FireServer([["..item.Name.."]]"
							..", [["..partData.Index.."]]"
							..", [["..partData.Material.."]])"
						)
					end
				end
			end
		end
		
		local nailsInfo = getNailsInfo(char)
		if nailsInfo then
			if nailsInfo.Shape then
				table.insert(lines,
					nailEvent
					..":FireServer([["..nailsInfo.Shape.."]])"
				)
			end
			if nailsInfo.Color then
				table.insert(lines,
					colorRemote
					..":FireServer([[Nails]]"
					..", [[1]]"
					..", Color3.new("..nailsInfo.Color.R..", "..nailsInfo.Color.G..", "..nailsInfo.Color.B.."))"
				)
			end
			if nailsInfo.Pattern then
				table.insert(lines,
					colorRemote
					..":FireServer([[Nails]]"
					..", [[1]]"
					..", [["..nailsInfo.Pattern.."]])"
				)
			end
			if nailsInfo.Material then
				table.insert(lines,
					matRemote
					..":FireServer('Nails'"
					..", [[1]]"
					..", [["..nailsInfo.Material.."]])"
				)
			end
		end
		
		local skinColor = char:WaitForChild("Head").Color
		table.insert(lines,
			skinRemote
			..":FireServer(Color3.new("..skinColor.R..", "..skinColor.G..", "..skinColor.B.."))"
		)
		local vitiligo = char:GetAttribute("Vitiligo") or "Off"
		if vitiligo then
			table.insert(lines,
				vitilgoRemote
				..":FireServer('"..tostring(vitiligo).."')"
			)
		end
		
		return table.concat(lines, "\n")
	end
	
	local clearMakeup = "game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ClassicMakeup'):FireServer("..getClearFace()..", 'Light')\n"
	local clearOutfit = "for i, v in game.Players.LocalPlayer.Character:WaitForChild('EquippedAccessories'):GetChildren() do "..unEquipRemote..":FireServer(v.Name) end\n"
	
	local notifCont
	local success = pcall(function()
		notifCont = require(game:GetService("ReplicatedStorage").Client.Controllers.NotificationController)
	end)
	
	presetSection:Button({ Text = "Copy Your Makeup To Clipboard", Callback = function()
		if setclipboard then
			local mu = getMakeup()
			if not mu then
				if notifCont then
					notifCont:Notify("Error Copying Makeup.")
				end
				return
			end
			setclipboard(clearMakeup..getMakeup())
			if notifCont then
				notifCont:Notify("Copied Your Makeup To Clipboard!")
			end
		else
			if not notifCont then return end
			notifCont:Notify("Your executor does not support this feature.")
		end
	end})
	
	presetSection:Button({ Text = "Copy Your Outfit To Clipboard", Callback = function()
		if setclipboard then
			local fit = getOutfit()
			local mu = getMakeup()
			if not mu or not fit then
				if notifCont then
					notifCont:Notify("Error Copying Outfit.")
				end
				return
			end
			setclipboard(clearOutfit..getOutfit()..clearMakeup..getMakeup())
			if notifCont then
				notifCont:Notify("Copied Your Outfit To Clipboard!")
			end
		else
			if not notifCont then return end
			notifCont:Notify("Your executor does not support this feature.")
		end
	end})
	
	presetSection:Button({ Text = "Copy Makeup To Clipboard", Callback = function()
		if stealNameBox:Get() then
			local username = string.lower(stealNameBox:Get())
			if not username then return end
			if setclipboard then
				local mu = getMakeup(username)
				if not mu then
					if notifCont then
						notifCont:Notify("Player Not Found.")
					end
					return
				end
				setclipboard(clearMakeup..getMakeup(username))
				if notifCont then
					local plr
					for i, v in game.Players:GetPlayers() do
						if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
							plr = v
						elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
							plr = v
						end
					end
					if plr then
						notifCont:Notify("Copied "..plr.Name.."'s Makeup To Clipboard!")
					end
				end
			else
				if not notifCont then return end
				notifCont:Notify("Your executor does not support this feature.")
			end
		end
	end})
	
	presetSection:Button({ Text = "Equip Makeup", Callback = function()
		if stealNameBox:Get() then
			local username = string.lower(stealNameBox:Get())
			if not username then return end
			if loadstring then
				local mu = getMakeup(username)
				if not mu then
					if notifCont then
						notifCont:Notify("Player Not Found.")
					end
					return
				end
				loadstring(clearMakeup..getMakeup(username))()
				if notifCont then
					local plr
					for i, v in game.Players:GetPlayers() do
						if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
							plr = v
						elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
							plr = v
						end
					end
					if plr then
						notifCont:Notify("Equipped "..plr.Name.."'s Makeup!")
					end
				end
			else
				if not notifCont then return end
				notifCont:Notify("Your executor does not support this feature.")
			end
		end
	end})
	
	presetSection:Button({ Text = "Copy Outfit To Clipboard", Callback = function()
		if stealNameBox:Get() then
			local username = string.lower(stealNameBox:Get())
			if not username then return end
			if setclipboard then
				local fit = getOutfit(username)
				local mu = getMakeup(username)
				if not mu or not fit then
					if notifCont then
						notifCont:Notify("Player Not Found.")
					end
					return
				end
				setclipboard(clearOutfit..getOutfit(username)..clearMakeup..getMakeup(username))
				if notifCont then
					local plr
					for i, v in game.Players:GetPlayers() do
						if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
							plr = v
						elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
							plr = v
						end
					end
					if plr then
						notifCont:Notify("Copied "..plr.Name.."'s Outfit To Clipboard!")
					end
				end
			else
				if not notifCont then return end
				notifCont:Notify("Your executor does not support this feature.")
			end
		end
	end})
	
	presetSection:Button({ Text = "Equip Outfit", Callback = function()
		if stealNameBox:Get() then
			local username = string.lower(stealNameBox:Get())
			if not username then return end
			if loadstring then
				local fit = getOutfit(username)
				local mu = getMakeup(username)
				if not mu or not fit then
					if notifCont then
						notifCont:Notify("Player Not Found.")
					end
					return
				end
				loadstring(clearOutfit..getOutfit(username)..clearMakeup..getMakeup(username))()
				if notifCont then
					local plr
					for i, v in game.Players:GetPlayers() do
						if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
							plr = v
						elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
							plr = v
						end
					end
					if plr then
						notifCont:Notify("Equipped "..plr.Name.."'s Outfit!")
					end
				end
			else
				if not notifCont then return end
				notifCont:Notify("Your executor does not support this feature.")
			end
		end
	end})
end)

task.spawn(function()
	local players = game.Players

	local function showAll()
		for _, plr in players:GetPlayers() do
			local char = plr.Character or plr.CharacterAdded:Wait()
			local head = char:WaitForChild("Head")
			local tag = head:FindFirstChild("NameTag")
			if tag then
				tag.Enabled = true
			end
		end
	end

	presetSection:Button({
		Text = "Show All Nametags",
		Callback = function()
			showAll()
		end,
	})
end)

task.spawn(function()
	local path = "https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/outfits/"
	local presets = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/storage/fitPresets"))()

	local remove = {
		
	}

	local presetButtons = {
		{"BrownFitTed", "Brown Fit (by @Tdr4o)"},
		{"BeigeBitch", "Beige Bitch (by @renlenken)"},
		{"TapeTop", "Tape Top (by @melsmyidolx)"}
	}

	for i, entry in ipairs(presetButtons) do
		local name = entry[1]
		for _, v in remove do
			name = string.gsub(name, v, "")
		end
		local suffix = presets[name]
		if suffix then
			local lsLink = path..suffix
			outfitCommunitySection:Button({
				Text = entry[2],
				Callback = function()
					loadstring(game:HttpGet(lsLink))()
				end,
			})
		end
	end
end)

task.spawn(function()
	local path = "https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/outfits/"
	local presets = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/storage/fitPresets"))()

	local remove = {
		"ICO_"
	}

	local presetButtons = {
		{"CvntyY2K", "Denim Diva/Cvnty Y2K"},
		{"MessyLana", "Messy Lana/Bloody Lana"},
		{"BubblegumCandycane", "Bubblegum Candycane"},
		{"CuteGothic", "Cute Gothic"},
		{"TallBitch", "Tall Bitch"},
		{"NakedLana", "Naked Lana"},
		{"GyaruUniform", "Gyaru Uniform"},
		{"BeachBaddie", "Beach Baddie"},
		{"MrsClause", "Mrs Clause"},
		{"GothicRomance", "Gothic Romance (Funeral)"},
		{"HotPinkY2K", "Hot Pink Y2K"},
		{"ARFameIsAGun", "Fame is a Gun MV"},
		{"KATSEYEMeganGnarly", "KATSEYE Megan - Gnarly"},
		{"KATSEYELaraPinkyUp", "KATSEYE Lara - Pinky Up"},
		{"KATSEYEYoonchaePinkyUp", "KATSEYE Yoonchae - Pinky Up"},
		{"KATSEYESophiaGabriela", "KATSEYE Sophia - Gabriela"},
		{"KATSEYEDanielaBCTour", "KATSEYE Daniela - BC Tour"},
		{"KATSEYEManonGnarly", "KATSEYE Manon - Gnarly"},
		{"KATSEYEManonTouch", "KATSEYE Manon - Touch"},
		{"CutePinkFrilly", "Cute Pink Frilly"},
		{"PinkSpacebuns", "Pink Spacebuns"},
		{"Stripper", "Stripper"},
		{"WhiteQueen", "White Queen"},
		{"Y2KLeopardPrint", "Y2K Leopard Print"},
		{"ZaraLarsson", "Zara Larsson"},
		{"ICO_rainbowicongirl", "Rainbow Icon Girl"},
		{"ICO_summergirl1", "Summer Icon Girl 1"},
		{"ICO_summergirl2", "Summer Icon Girl 2"},
		{"ICO_vintagedressicon", "2024 Jennie Icon Girl"},
		{"ICO_v24icongirl", "Valentines 24 Icon Girl"},
		{"ICO_bluemermaidicon", "Blue Mermaid Icon Girl"},
		{"navydiva", "Navy Blue DIva"},
		{"darkpplry", "Dark Purple Girl"}
	}

	for i, entry in ipairs(presetButtons) do
		local name = entry[1]
		for _, v in remove do
			name = string.gsub(name, v, "")
		end
		local suffix = presets[name]
		if suffix then
			local lsLink = path..suffix
			outfitDevSection:Button({
				Text = entry[2],
				Callback = function()
					loadstring(game:HttpGet(lsLink))()
				end,
			})
		end
	end
end)

-- (Makeup - Developer Presets : aucun bouton dans l original, section laissee vide)

task.spawn(function()
	local path = "https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/makeup/"
	local presets = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/storage/makeupPresets"))()

	local remove = {
		
	}

	local presetButtons = {
		{"panzscales", "Ethereal Scales (by @alchemyarcane)"},
		{"panzgolden", "Golden Makeup (by @alchemyarcane)"},
		{"happyfaceghi", "Happy Face (by @ghi.1i1)"},
		{"colorfulghi", "Colorful Makeup (by @ghi.1i1)"},
		{"cutesoftghi", "Cute Soft (by @ghi.1i1)"},
		{"noeyeren", "No Eyes (by @renlenken)"}
	}

	for i, entry in ipairs(presetButtons) do
		local name = entry[1]
		for _, v in remove do
			name = string.gsub(name, v, "")
		end
		local suffix = presets[name]
		if suffix then
			local lsLink = path..suffix
			makeupCommunitySection:Button({
				Text = entry[2],
				Callback = function()
					loadstring(game:HttpGet(lsLink))()
				end,
			})
		end
	end
end)

task.spawn(function()
	local passNames = {
		["CUSTOMPASS"] = "Custom Makeup",
		["RUNFASTPASS"] = "Run Faster",
		["MATERIALSPASS"] = "Materials +"
	}
	local passes
	local success = pcall(function()
		passes = require(game:GetService("ReplicatedStorage").Content.Marketplace.Gamepass.Registry)
	end)
	local dataC
	local success = pcall(function()
		dataC = require(game:GetService("ReplicatedStorage").Client.Controllers.DataController)
	end)
	local notifCont
	local success = pcall(function()
		notifCont = require(game:GetService("ReplicatedStorage").Client.Controllers.NotificationController)
	end)

	if not passes and dataC and notifCont then return end

	local passButtons = {
		{"MATERIALSPASS", "Materials+"},
		{"RUNFASTPASS", "Run Faster"},
		{"CUSTOMPASS", "Custom Makeup"},
	}
	for i, entry in ipairs(passButtons) do
		local btnName, btnText = entry[1], entry[2]
		local passName = passNames[btnName]
		if passName then
			local passInfo = passes:Get(passName)
			freePassesSection:Button({
				Text = btnText,
				Callback = function()
					local replica = dataC:GetMyReplica()
					table.insert(replica.Data.OwnedPasses, passInfo.GamepassId)

					notifCont:Notify("Successfully Unlocked "..btnText)
				end,
			})
		end
	end
end)

task.spawn(function()
	local items = {
		["2YearDoll"] = {"DTI 2 Year Doll"},
		["2YearDress"] = {"DTI 2 Year Dress"},
		["4BilItems"] = {"Lolita Corset", "Lolita Skirt"},
		["SweetBerry"] = {"Sweet Berry Dress", "Sweet Berry Heels", "Sweet Berry Bag", "Sweet Berry Chocolate Box", "Sweet Berry Sundae"},
		["CupidsCloud"] = {"Cloud"},
		["ElphabaItems"] = {"WICKED PT Elphaba Dress", "WICKED PT Elphaba Sleeves", "WICKED PT Elphaba Hat"},
		["GlindaItems"] = {"WICKED PT Glinda Dress", "WICKED PT Glinda Backpiece", "WICKED PT Glinda Crown"},
		["PetalDress"] = {"Winter: Petal Dress (3 hour code)"},
		["RDC25Items"] = {"RDC Lanyard", "RDC Waist Chains"},
		["EasterHuntDress"] = {"Checkered Easter Dress"},
		["ClassicDress"] = {"^^Iconic Dress"},
		KATSEYECode = {"KATSEYE Charm Necklace", "KATSEYE Charm Nails", "KATSEYE Charm Chain"},
		TrollHead = {"Troll Head"}
	}

	-- Les boutons de cette liste n'existaient pas dans le fichier G2L converti
	-- (aucun bouton avec l'attribut Item sous FreeStuff) : recrees avec les
	-- memes noms que la table, ce qui rebranche le handler d'origine tel quel.
	local itemButtons = {
		{"2YearDoll", "DTI 2 Year Doll"},
		{"2YearDress", "DTI 2 Year Dress"},
		{"4BilItems", "Lolita Set (4Bil)"},
		{"SweetBerry", "Sweet Berry Set"},
		{"CupidsCloud", "Cloud"},
		{"ElphabaItems", "Elphaba Items"},
		{"GlindaItems", "Glinda Items"},
		{"PetalDress", "Winter: Petal Dress"},
		{"RDC25Items", "RDC Items"},
		{"EasterHuntDress", "Checkered Easter Dress"},
		{"ClassicDress", "Iconic Dress"},
		{"KATSEYECode", "KATSEYE Charm Set"},
		{"TrollHead", "Troll Head"},
	}
	for i, entry in ipairs(itemButtons) do
		local btnName, btnText = entry[1], entry[2]
		local toEquip = items[btnName]
		if toEquip then
			freeStuffSection:Button({
				Text = btnText,
				Callback = function()
					for _, itemName in toEquip do
						game.ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("EquipItem"):FireServer(itemName)
					end
				end,
			})
		end
	end
end)

task.spawn(function()
	local codes
	local success = pcall(function()
		codes = require(game.ReplicatedStorage:WaitForChild("Content"):WaitForChild("Code"):WaitForChild("Definitions"))
	end)
	local backupTable = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/storage/codes"))()
	if not success or not codes then
		codes = backupTable
		freeStuffSection:Button({ Text = "Unlock all Codes (Unofficial Method)" })
		return
	end

	local event = game.ReplicatedStorage:WaitForChild("RemoteFunctions"):WaitForChild("ClaimCode")

	local function redeemCode(code)
		event:InvokeServer(code)
	end

	freeStuffSection:Button({
		Text = "Unlock all Codes",
		Callback = function()
			for i, codeInfo in pairs(codes) do
				local code
				if typeof(codeInfo) == "table" then
					code = codeInfo.Name
				else
					code = codeInfo
				end
				if not code then continue end
				event:InvokeServer(code)
			end
		end,
	})
end)

task.spawn(function()
	local btn
	local registry
	local success = pcall(function()
		registry = require(game.ReplicatedStorage.Content.Item.Registry)
	end)
	if not registry then
		btn = freeStuffSection:Button({ Text = "Unlock all Poses (Unsupported)" })
		return
	end
	local dataCont
	local success = pcall(function()
		dataCont = require(game:GetService("ReplicatedStorage").Client.Controllers.DataController)
	end)
	local replica
	if dataCont then
		replica = dataCont:WaitForMyReplica()
	else
		btn = freeStuffSection:Button({ Text = "Unlock all Poses (Unsupported)" })
		return
	end
	local notifCont
	local success = pcall(function()
		notifCont = require(game:GetService("ReplicatedStorage").Client.Controllers.NotificationController)
	end)

	local function addPack(packName)
		if replica then
			table.insert(replica.Data.Inventory, {Name = packName})
		end
	end

	freeStuffSection:Button({
		Text = "Unlock all Poses",
		Callback = function()
			for _, data in pairs(registry:GetAll()) do
				if data.Type == "PosePack" then
					addPack(data.Name)
				end
			end
			if notifCont then
				notifCont:Notify("Unlocked all poses! Switch Pose Tab to load them.")
			end
		end,
	})
end)

task.spawn(function()
	local door = workspace["VIP Door"]

	freeStuffSection:Button({
		Text = "Delete VIP Door (New items might be free)",
		Callback = function()
			for _, child in door:GetChildren() do
				child:Destroy()
			end
		end,
	})
end)

task.spawn(function()
	local places = {
		["Regular"] = 15101393044,
		["Freeplay"] = 17481176031,
		["Pro"] = 15642275269,
		["Master"] = 89606894431558,
		["Casual"] = 110125451314286,
		["H2024"] = 134934496342792,
		["W2024"] = 75162152842511,
		["V2025"] = 102776598174583,
		["S2025"] = 131323064938852,
		["LinaBook1"] = 123319722447199,
		["H26QuestL"] = 137041148301025,
		["H26QuestC1"] = 114053697102355,
		["H26QuestC2"] = 115557972852282,
		["H26QuestC3"] = 85362299150334,
		["Summer26Backup"] = 131051956752171,
		["SSLobby"] = 127076465038391
	}

	teleportSection:Label({ Text = "Servers:" })
	local placeButtons = {
		{"Regular", "Regular Server"},
		{"Freeplay", "Freeplay Server"},
		{"Pro", "Pro Server (Rank)"},
		{"Master", "Master Server (Rank)"},
		{"Casual", "Casual Server"},
		{"H26QuestL", "H26 Quest (Lobby)"},
		{"H26QuestC1", "H26 Quest (Chapter 1)"},
		{"H26QuestC2", "H26 Quest (Chapter 2)"},
		{"H26QuestC3", "H26 Quest (Chapter 3)"},
		{"SSLobby", "Style Showdown Lobby"},
		{"Summer26Backup", "Summer 2026 Backup"},
		{"LinaBook1", "Lina Book 1 Quest"},
		{"H2024", "H24 Quest (The White Dove)"},
	}
	for i, entry in ipairs(placeButtons) do
		local placeId = places[entry[1]]
		if placeId then
			teleportSection:Button({
				Text = entry[2],
				Callback = function()
					game:GetService("TeleportService"):Teleport(placeId, game.Players.LocalPlayer)
				end,
			})
		end
	end
	teleportSection:Label({ Text = "(Note that some servers may be private and won't work.)" })

	local cframes = {
		["Lobby"] = CFrame.new(-518, 17, 1641),
		["DressingRoom"] = CFrame.new(-160, 35, 89),
		["Runway"] = CFrame.new(-63, 295, -508)
	}

	teleportSection:Label({ Text = "Game Locations:" })
	local cfButtons = {
		{"Lobby", "Lobby"},
		{"DressingRoom", "Dressing Room"},
		{"Runway", "Runway"},
	}
	for i, entry in ipairs(cfButtons) do
		local cframe = cframes[entry[1]]
		if cframe then
			teleportSection:Button({
				Text = entry[2],
				Callback = function()
					game.Players.LocalPlayer.Character:WaitForChild("HumanoidRootPart").CFrame = cframe
				end,
			})
		end
	end
end)

task.spawn(function()
	local remote = game.ReplicatedStorage.RemoteEvents.ChangeSkintone
	local toggled = false
	local default = false
	
	local btn
	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText("Rainbow Skin : On")
		else
			btn:SetText("Rainbow Skin : Off")
		end
	end

	btn = trollLoopsSection:Toggle({
		Text = "Rainbow Skin", Default = false,
		Callback = function(value) toggle(value) end,
	})

	onDestroy(function()
		toggle(false)
	end)

	toggle(default)
	while not window.Destroyed do
		if toggled then
			local rand = Color3.fromRGB(math.random(0, 255), math.random(0, 255), math.random(0, 255))
			remote:FireServer(rand)
		end
		task.wait(0.075)
	end
end)

task.spawn(function()
	local remote = game.ReplicatedStorage.RemoteEvents.ChangeSkintone
	local toggled = false
	local default = false
	local classic
	local success = pcall(function()
		classic = require(game.ReplicatedStorage.Content.ClassicMakeup)
	end)
	if not success then
		return
	end

	local btn
	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText("Random Faces : On")
		else
			btn:SetText("Random Faces : Off")
		end
	end

	btn = trollLoopsSection:Toggle({
		Text = "Random Faces", Default = false,
		Callback = function(value) toggle(value) end,
	})

	onDestroy(function()
		toggle(false)
	end)

	toggle(default)
	while not window.Destroyed do
		if toggled then
			local max = #classic - 1
			if max < 1 then
				max = 1
			end
			local rand = math.random(1, max)
			local skins = {
				[1] = "Light",
				[2] = "Dark"
			}
			local skin = skins[math.random(1, #skins)]
			local args = {
				rand,
				skin
			}
			game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("ClassicMakeup"):FireServer(unpack(args))
		end
		task.wait(0.075)
	end
end)

task.spawn(function()
	local remote = game.ReplicatedStorage.RemoteEvents.ChangeSkintone
	local toggled = false
	local default = false
	
	local btn
	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText("Rainbow Items : On")
		else
			btn:SetText("Rainbow Items : Off")
		end
	end

	btn = trollLoopsSection:Toggle({
		Text = "Rainbow Items", Default = false,
		Callback = function(value) toggle(value) end,
	})

	onDestroy(function()
		toggle(false)
	end)

	toggle(default)
	while not window.Destroyed do
		if toggled then
			for _, item in pairs(game.Players.LocalPlayer.Character.EquippedAccessories:GetChildren()) do
				if item:IsA("Accessory") then
					local data = item:FindFirstChild("CustomizationData")
					if data then
						for _, config in pairs(data.Colors:GetChildren()) do
							if config:IsA("Configuration") then
								local rand = Color3.fromRGB(math.random(0, 255), math.random(0, 255), math.random(0, 255))
								local args = {
									item.Name,
									tostring(config.Name),
									rand
								}
								game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("ColorAccessory"):FireServer(unpack(args))
							end
						end
					end
				end
			end
		end
		task.wait(0.075)
	end
end)

task.spawn(function()
	local path = "https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/trolls/"
	local trollButtons = {
		{"Floating Head", "headonly"},
		{"Naked", "nked"},
	}
	for _, entry in ipairs(trollButtons) do
		local suffix = entry[2]
		if suffix then
			local lsLink = path..suffix
			trollOutfitSection:Button({
				Text = entry[1],
				Callback = function()
					loadstring(game:HttpGet(lsLink))()
				end,
			})
		end
	end
end)

task.spawn(function()
	local event = "game.ReplicatedStorage.RemoteEvents.AddVFX:FireServer(\"%s\")"
	local box = trollVfxSection:Input({ Text = "VFX Name", Placeholder = "VFX Name" })
	local notifCont
	local success = pcall(function()
		notifCont = require(game:GetService("ReplicatedStorage").Client.Controllers.NotificationController)
	end)

	trollVfxSection:Button({
		Text = "Add VFX",
		Callback = function()
			if box:Get() ~= "" then
				local toRun = string.format(event, box:Get())
				print(toRun)
				loadstring(toRun)()
				if notifCont then
					notifCont:Notify("Ran VFX Event for "..box:Get()..".")
				end
			else
				if notifCont then
					notifCont:Notify("No VFX Name provided.")
				end
			end
		end,
	})

	trollVfxSection:Button({
		Text = "Remove Poses VFX",
		Callback = function()
			game.ReplicatedStorage.RemoteEvents.RemoveVFX:FireServer()
		end,
	})
	trollVfxSection:Label({ Text = "WARNING! VFX Added can only be removed by resetting character." })
end)

trollMiscSection:Input({
	Text = "Teleport To Player", Placeholder = "Player Name",
	Callback = function(value)
		local username = value
		if not username or username == "" then return end
		local plr
		local char
		for i, v in game.Players:GetPlayers() do
			if string.lower(v.Name) == username or string.lower(v.DisplayName) == username then
				plr = v
			elseif string.lower(v.Name):find(username) or string.lower(v.DisplayName):find(username) then
				plr = v
			end
		end
		if plr then
			char = plr.Character or plr.CharacterAdded:Wait()
		else
			return
		end
		local root = char.HumanoidRootPart
		game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame = root.CFrame

	end,
})

task.spawn(function()
	local image
	local insertService = game:GetService("InsertService")
	local function doIt()
		if image == nil then return end
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('EquipItem'):FireServer("Weird Thing Hat?")
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('DressUpToggle'):FireServer("Weird Thing Hat?", 0, {})
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Position', 'Y', -0.24500842094421382)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Position', 'X', 0.2375895619392394)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Position', 'Z', 0.2502894818782808)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Rotation', 'Y', -32.518651485443115)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Rotation', 'X', -11.253626346588135)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Rotation', 'Z', 41.908936500549316)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('AdjustAccessory'):FireServer('Weird Thing Hat?', 'Scale', _, 1.0463929176330566)
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ColorAccessory'):FireServer("Weird Thing Hat?", '1', Color3.new(0.501960813999176, 0.41960784792900085, 0.3529411852359772))
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ColorAccessory'):FireServer("Weird Thing Hat?", '1', 'rbxassetid://'..tostring(image))
		game:GetService('ReplicatedStorage'):WaitForChild('RemoteEvents'):WaitForChild('ClassicMakeup'):FireServer(269, 'Light')
		game.ReplicatedStorage.RemoteEvents.EquipItem:FireServer("Troll Head")
		game.ReplicatedStorage.RemoteEvents.DressUpToggle:FireServer("Troll Head")
	end
	

	local decalIdBox
	decalIdBox = trollVfxSection:Input({
		Text = "Image ID", Placeholder = "Image ID",
		Callback = function(value)
			if tonumber(value) then
				image = tonumber(value)
			else
				decalIdBox:Set("Invalid ID")
				task.wait(0.5)
				decalIdBox:Set("")
			end
		end,
	})
	trollVfxSection:Button({
		Text = "Equip Head Decal",
		Callback = function()
			doIt()
		end,
	})
end)

task.spawn(function()
	-- Aucun handler dans l'original : branche sur le reset classique.
	trollMiscSection:Button({
		Text = "Reset Character",
		Callback = function()
			local char = game.Players.LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = 0
			end
		end,
	})
end)

task.spawn(function()
	local cashFolder = workspace.CollectibleMoney
	local default = false
	
	local function collectCurrent()
		local char = game.Players.LocalPlayer.Character
		local root = char:FindFirstChild("HumanoidRootPart")
		local orig = root.CFrame
		for _, cashPart in pairs(cashFolder:GetDescendants()) do
			if cashPart:IsA("BasePart") and cashPart.Name == "Money" then
				local decal = cashPart:FindFirstChildOfClass("Decal")
				if decal.Transparency == 1 then continue end
				if root then
					root.CFrame = cashPart.CFrame
					task.wait(0.1)
				end
			end
		end
		root.CFrame = orig
	end
	

	local toggled = false
	local btn
	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText("Toggle Cash Farm : On")
		else
			btn:SetText("Toggle Cash Farm : Off")
		end
	end

	btn = cashSection:Toggle({
		Text = "Toggle Cash Farm", Default = false,
		Callback = function(value) toggle(value) end,
	})

	cashSection:Button({
		Text = "Collect All Cash",
		Callback = function()
			collectCurrent()
		end,
	})

	local foreva = nil

	onDestroy(function()
		toggle(false)
		if foreva then
			task.cancel(foreva)
			foreva = nil
		end
	end)

	toggle(default)
	foreva = task.spawn(function()
		while not window.Destroyed do
			if toggled then
				collectCurrent()
			end
			task.wait(0.1)
		end
	end)
end)

task.spawn(function()
	if not getgenv().ConfigLoaded then
		repeat task.wait() until getgenv().ConfigLoaded
	end
	local nameBox = purchaseNameInput
	local infoTemplate = InfoUIWidgets
	local remote = game.ReplicatedStorage.RemoteFunctions.BuyItem
	local notifCont
	local success = pcall(function()
		notifCont = require(game.ReplicatedStorage.Client.Controllers.NotificationController)
	end)
	local dataCont
	local success = pcall(function()
		dataCont = require(game.ReplicatedStorage.Client.Controllers.DataController)
	end)
	local replica
	if dataCont then
		replica = dataCont:WaitForMyReplica()
	end
	
	-- (ancien bloc UIScale de l enveloppe InfoUI supprime : ZEC gere l echelle)
	
	local function getInfoForThing(name)
		local registry
		local success = pcall(function()
			registry = require(game.ReplicatedStorage.Content.Item.Registry)
		end)
		if not success then return false end
		local thingInfo = registry:Get(name)
		if thingInfo then
			local thingType = thingInfo.Type
			local render = thingInfo.Render
			local price = thingInfo.Metadata.Price
			local currency = thingInfo.Metadata.Currency or "Cash"
			return {thingType, render, price, thingInfo.Name, currency}
		else
			return false
		end
	end
	
	local purchaseConn
	local purchSound
	local closeConn
	local closeSound
	local patternConn
	local patternSound
	local makeupConn
	local makeupSound
	getgenv().adventTransparent = function(name)
		local r = game.ReplicatedStorage.RemoteFunctions.GetAdventItem:InvokeServer(name) or ""
		return r or ""
	end
	getgenv().adventRender = function(name)
		local r = game.ReplicatedStorage.RemoteFunctions.GetAdventData:InvokeServer(name) or ""
		return r or ""
	end
	getgenv().loadInfoUI = function(name)
		local info = getInfoForThing(name)
		if info then
			local thingType = info[1]
			local render = info[2]
			local price = info[3]
			local currency = info[5]
			local clone = InfoUIWidgets
			local renderFrame = InfoUIWidgets.Render
			for _, img in renderFrame:GetChildren() do
				if img:IsA("ImageLabel") then
					img:Destroy()
				end
			end
			if #render == 0 then
				render[1] = adventTransparent(name)
				render[2] = adventRender(name)
			end
			for i, renderImage in pairs(render) do
				local clone = Instance.new("ImageLabel")
				clone.BackgroundTransparency = 1
				clone.Size = UDim2.fromOffset(72, 72)
				clone.ScaleType = Enum.ScaleType.Fit
				clone.Image = renderImage
				clone.Visible = true
				clone.Parent = renderFrame
				clone.LayoutOrder = i
				clone.Name = tostring(i)
			end
			InfoUIWidgets.ItemName:SetText(info[4])
			if price then
				InfoUIWidgets.Price:SetText("$"..price..(currency and " "..currency or ""))
				InfoUIWidgets.Buy:SetVisible(true)
			else
				InfoUIWidgets.Price:SetText("No Price!")
				InfoUIWidgets.Buy:SetVisible(false)
			end
			if thingType == "PatternPack" then
				InfoUIWidgets.ViewPatterns:SetVisible(true)
			else
				InfoUIWidgets.ViewPatterns:SetVisible(false)
			end
			if thingType == "MakeupPack" then
				InfoUIWidgets.ViewMakeups:SetVisible(true)
			else
				InfoUIWidgets.ViewMakeups:SetVisible(false)
			end
			if replica then
				local data = replica.Data.Inventory
				local owned = false
				for _, tbl in pairs(data) do
					if tbl.Name == info[4] then
						owned = true
						break
					end
				end
				if owned then
					InfoUIWidgets.Price:SetText(InfoUIWidgets.Price.Label.Text.." (Owned)")
				end
			end
	
			infoCurrentName = info[4]
			InfoUIWidgets.Window:Open()
	
			-- ZEC : boutons Buy/ViewPatterns/ViewMakeups/Close crees une seule fois dans InfoUIWidgets
			-- (plus de reconnexion a chaque affichage comme avec les MouseButton1Up d origine)
		else
			if not notifCont then
				nameBox:Set("Failed to get info.")
				task.wait(0.5)
				nameBox:Set("")
			else
				notifCont:Notify("Failed to get info.")
				nameBox:Set("")
			end
		end
	end
	getgenv().firePurchase = function(name)
		local req = remote:InvokeServer(name)
		if not notifCont then
			nameBox:Set(req.Response or "Purchase Fired.")
			task.wait(1)
			nameBox:Set("")
		else
			local to = req.Response or "Purchase Fired."
			if typeof(to) == "table" then
				to = to[1]
			end
			notifCont:Notify(to)
		end
	end
	
end)

shoppingSection:Button({
	Text = "Load Info",
	Callback = function()
		if purchaseNameInput:Get() ~= "" then
			loadInfoUI(purchaseNameInput:Get())
		end
	end,
})
shoppingSection:Button({
	Text = "Fire Purchase Remote",
	Callback = function()
		if purchaseNameInput:Get() ~= "" then
			firePurchase(purchaseNameInput:Get())
		end
	end,
})

task.spawn(function()
	local default = false
	local toggled = false
	local btn
	local pre = "Style Showdown Farm"

	local function fireRemote()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/styleshowdown.lua"))()
	end

	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText(pre.." : On")
		else
			btn:SetText(pre.." : Off")
		end
	end

	btn = scriptsSection:Toggle({
		Text = pre, Default = false,
		Callback = function(value) toggle(value) end,
	})

	onDestroy(function()
		toggle(false)
	end)

	toggle(default)

	if isfolder("StarlightDTI-Config") and isfile("StarlightDTI-Config/ssFARM") then
		toggle(true)
	end

	while not window.Destroyed do
		if toggled then
			local roundState = game.ReplicatedStorage:GetAttribute("RoundState")
			if roundState then
				if roundState == "Runway" then
					fireRemote()
				end
			end
		end
		task.wait(0.1)
	end
end)

task.spawn(function()
	local default = false
	local btn
	local pre = "Auto Collect Immunity Idols"

	local toggled = false
	local conn = nil
	local function toggle(force)
		if force ~= nil then
			toggled = force
		else
			toggled = not toggled
		end
		if toggled then
			btn:SetText(pre.." : On")
		else
			btn:SetText(pre.." : Off")
		end
	end

	local function collectIdols()
		for _, child in pairs(workspace:GetChildren()) do
			if child:IsA("Model") and child.Name == "Idol" then
				local part = child:FindFirstChild("ClickPart")
				local click = part:FindFirstChildOfClass("ClickDetector")
				if toggled then
					fireclickdetector(click)
				end
			end
		end
	end
	

	btn = scriptsSection:Toggle({
		Text = pre, Default = false,
		Callback = function(value) toggle(value) end,
	})

	onDestroy(function()
		toggle(false)
	end)

	toggle(default)

	if isfolder("StarlightDTI-Config") and isfile("StarlightDTI-Config/ssFARM") then
		toggle(true)
	end

	while not window.Destroyed do
		if toggled then
			collectIdols()
			game:GetService("ReplicatedStorage").ElimAssets.Remotes.UseIdol:FireServer()
		end
		task.wait(0.5)
	end
end)

task.spawn(function()
	local tbl = {
		["completeh26c3"] = "https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/h26-quest-complete.lua"
	}

	scriptsSection:Button({
		Text = "Complete H26 Quest (C3)",
		Callback = function()
			local url = tbl["completeh26c3"]
			if url then
				local s, src = pcall(function()
					return game:HttpGet(url)
				end)

				if s and src then
					loadstring(src)()
				end
			end
		end,
	})
end)

scriptsSection:Button({
	Text = "Infinite Yield",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
	end,
})

task.spawn(function()
	local florist = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/florist.lua"))()

	scriptsSection:Button({
		Text = "Complete Florist Game (Freeplay Only)",
		Callback = function()
			florist()
		end,
	})
end)

task.spawn(function()
	local function start()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/ssFarm/main.lua"))()
	end

	scriptsSection:Button({
		Text = "Style Showdown AUTOFARM",
		Callback = function()
			local success, notifCont = pcall(function()
				return require(game.ReplicatedStorage.Client.Controllers.NotificationController)
			end)
			if notifCont then
				notifCont:Notify("Starting Style Showdown Auto-Farmer. Leave Game at any point to stop!")
			end
			task.wait(2)
			start()
		end,
	})
end)

scriptsSection:Button({
	Text = "Complete Lana Doll Quest (Freeplay Only)",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/lanadoll.lua"))()
	end,
})
shopUtilsSection:Button({
	Text = "Item Catalog",
	Callback = function()
		if getgenv().StarlightCatalogWindow then
			getgenv().StarlightCatalogWindow:Open()
		end
	end,
})

task.spawn(function()
	local boutiqueModule = loadstring(game:HttpGet("https://raw.githubusercontent.com/starl1ghtscripter/starlight-dti-gui/refs/heads/main/scripts/boutiquemodule.lua"))()
	local items = {}
	local boutiqueBoxes = {}
	for i = 1, 4 do
		boutiqueBoxes[i] = shoppingSection:Input({ Text = "Boutique Slot "..i, Placeholder = "Item Name" })
	end
	local function updateItems()
		for i, box in pairs(boutiqueBoxes) do
			local text = box:Get()
			if text == "" then
				items[i] = nil
			else
				items[i] = text
			end
		end
	end
	local function updateBoxesFromItems(data)
		for i, box in pairs(boutiqueBoxes) do
			local value = data[i]
			if value then
				box:Set(value)
			else
				box:Set("")
			end
		end
	end
	shoppingSection:Button({
		Text = "Weekly Boutique Spoof",
		Callback = function()
			updateItems()
			boutiqueModule.func(items)
		end,
	})
	shoppingSection:Button({
		Text = "Reset Weekly Boutique",
		Callback = function()
			local data = boutiqueModule.getCurrentItems()
			boutiqueModule.func(data)
			updateBoxesFromItems({})
		end,
	})
end)

task.spawn(function()
	local attrName = "RenderRadius"
	local plr = game.Players.LocalPlayer
	local box
	box = shopUtilsSection:Input({
		Text = "Render Radius", Placeholder = "RenderRadius",
		Callback = function(value)
			if tonumber(value) then
				plr:SetAttribute(attrName, tonumber(value))
			else
				box:Set("")
			end
		end,
	})
end)

task.spawn(function()
	assert(hookmetamethod, "hookmetamethod not available")
	assert(getnamecallmethod, "getnamecallmethod not available")
	assert(fireproximityprompt, "fireproximityprompt not available")
	
	local GHOSTPLACE = 112689131371607
	
	local replicatedStorage = game.ReplicatedStorage
	local events = replicatedStorage.RemoteEvents
	
	local stunEvent = game.PlaceId == GHOSTPLACE and events.StunGhost or nil
	local mouseEvent = game.PlaceId == GHOSTPLACE and events.GetMousePosition or nil
	
	local ghosts = game.PlaceId == GHOSTPLACE and workspace.Ghosts.activeGhosts or nil
	if not ghosts then
		return
	end
	
	local currentGhost = ""
	local following = StarlightConfig.GHOSTFARMON or false
	local autoRecharge = StarlightConfig.GHOSTFARMON or false
	local packGotten = false
	local walkspeedSet = false
	local blockedRE = {}
	
	local gui = game.PlaceId == GHOSTPLACE and game.Players.LocalPlayer.PlayerGui.Ghosthunting or nil
	local packStates = gui and gui.PackStates
	
	local grabTrigger = game.PlaceId == GHOSTPLACE and workspace.Map.Desk.Trigger:FindFirstChildWhichIsA("ProximityPrompt", true) or nil
	local rechargeBooth = game.PlaceId == GHOSTPLACE and workspace.RechargeBooth:FindFirstChild("Booth") or nil
	local prompt = game.PlaceId == GHOSTPLACE and rechargeBooth:FindFirstChildWhichIsA("ProximityPrompt", true) or nil
	
	local tpAlr = false
	
	local function blockRE(event, state)
		if state ~= false then
			blockedRE[event.Name] = true
		else
			blockedRE[event.Name] = nil
		end
		
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			local method = getnamecallmethod()
	
			if state ~= false then
				if method == "FireServer" or method == "InvokeServer" and self.Name == event.Name then
					local sourceName = debug.info(3, "s")
					local lineNumber = debug.info(3, "l")
					
					if sourceName and sourceName:match("GhosthuntingControls") then
						return nil
					end
				end
			end
	
			return oldNamecall(self, ...)
		end)
	end
	
	local function stun()
		blockRE(stunEvent)
		stunEvent:FireServer()
	end
	
	local function targetMouse()
		local ghost = ghosts:FindFirstChild(currentGhost)
		if ghost then
			local target = ghost.HumanoidRootPart.CFrame.Position
			mouseEvent:FireServer(target)
		end
	end
	
	local function walk(target, justTp)
		if justTp == true then
			game.Players.LocalPlayer.Character:PivotTo(target)
			return
		end
		
		local hum = game.Players.LocalPlayer.Character.Humanoid
	
		local cn
		cn = hum.MoveToFinished:Connect(function(reached)
			cn:Disconnect()
			cn = nil
			if not reached then
				hum.Parent:PivotTo(target)
			end
		end)
	
		hum:MoveTo(target.Position)
		hum.MoveToFinished:Wait()
		task.wait(0.1)
	end
	
	local function gotoGhost(w)
		if w == true then
			walk(ghosts:FindFirstChild(currentGhost).HumanoidRootPart.CFrame, true)
		else
			walk(ghosts:FindFirstChild(currentGhost).HumanoidRootPart.CFrame)
		end
	end
	
	local function targetGhost(ghostName)
		currentGhost = ghostName
	end
	
	local function getPack()
		packGotten = true
		game.Players.LocalPlayer.Character:PivotTo(grabTrigger.Parent.WorldCFrame)
		task.wait(0.2)
		fireproximityprompt(grabTrigger)
		tpAlr = false
	end
	
	local function rechargePack()
		if prompt.Enabled == false then
			repeat task.wait() until prompt.Enabled == true
		end
		task.wait(0.1)
		walk(prompt.Parent.CFrame + Vector3.new(0, 0, 3), true)
		task.wait(0.5)
		fireproximityprompt(prompt)
		tpAlr = false
	end
	
	local setWalkspeed = 80
	local wsLoop = nil
	local function walkspeed(sp)
		setWalkspeed = sp
	
		if wsLoop then
			task.cancel(wsLoop)
			wsLoop = nil
			walkspeedSet = false
		end
	
		wsLoop = task.spawn(function()
			while true do
				game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = setWalkspeed
				task.wait(0.1)
			end
		end)
		
		walkspeedSet = true
	end
	

	local prefix = "GhostHunt AutoFarm"
	local foreverLoop = nil
	local ghBtn
	if game.PlaceId ~= GHOSTPLACE then
		ghBtn = scriptsSection:Button({
			Text = "GhostFarm (Click To Teleport)",
			Callback = function()
				ghBtn:SetText("Teleporting...")
				StarlightConfig.GHOSTFARMON = true
				task.wait(1)
				game["Teleport Service"]:Teleport(112689131371607, game.Players.LocalPlayer)
			end,
		})
	else
		ghBtn = scriptsSection:Toggle({
			Text = prefix, Default = following == true,
			Callback = function(value)
				following = value
				autoRecharge = value
				StarlightConfig.GHOSTFARMON = nil
			end,
		})

		print("starting farm at "..tostring(following))
		StarlightConfig.GHOSTFARMON = nil
	end

	onDestroy(function()
		following = false
		autoRecharge = false
		if foreverLoop then
			task.cancel(foreverLoop)
			foreverLoop = nil
		end
	end)

	task.wait(2)
	
	foreverLoop = task.spawn(function()
		while true do
			if not ghosts:FindFirstChild(currentGhost) then
				targetGhost(ghosts:FindFirstChildWhichIsA("Model").Name)
				tpAlr = false
			end
	
			if not walkspeedSet then
				walkspeed(80)
			end
	
			if autoRecharge then
				if packStates.FullVacuum.Visible == true or packStates.LowBattery.Visible == true then
					rechargePack()
					repeat
						task.wait()
					until not prompt.Parent.Parent.Parent.Root:FindFirstChildWhichIsA("Sound")
				end
			end
	
			if following then
				if not packGotten then
					getPack()
				end
				
				if not blockedRE[stunEvent.Name] then
					blockRE(stunEvent)
				end
	
				if tpAlr then
					gotoGhost(true)
				else
					gotoGhost()
					tpAlr = true
				end
				task.wait(0.1)
				targetMouse()
				stun()
			else
				blockRE(stunEvent, false)
			end
	
			task.wait(0.1)
		end
	end)
end)

-- Catalogue : declarations forward pour les callbacks ZEC (recherche / dropdowns)
local usingType
local updateVisibleItemsFn = function() end
local refreshCatalogFn = function() end

task.spawn(function()
-- === Fenetre ZEC du catalogue (remplace l ancien Frame Catalog) ===
	local catalogWindow = zec:CreateWindow({
		Title = "Catalog", Subtitle = "Item Catalog", GuiName = "ZecStarlightCatalog", Initial = "C",
		Key = Enum.KeyCode.Unknown, Size = Vector2.new(680, 540), Scale = 0.86, Density = "Compact", Intro = false, Launcher = false,
	})
	catalogWindow:SetLauncher(false)
	catalogWindow.LauncherOn = false
	local catalogTab = catalogWindow:Tab({ Name = "Catalog", Icon = "layout-grid" })
	local catalogSection = catalogTab:Section({ Title = "Item Catalog" })
	local searchInput = catalogSection:Input({
		Text = "Search", Placeholder = "Search item...", Live = true,
		Callback = function() updateVisibleItemsFn() end,
	})
	local typeDropdown = catalogSection:Dropdown({
		Text = "Type", Options = {},
		Callback = function(value) usingType = value; updateVisibleItemsFn() end,
	})
	local priceDropdown = catalogSection:Dropdown({
		Text = "Price",
		Options = {
			{code = "All", label = "All Items"},
			{code = "CashOnly", label = "Pink Cash Only"},
			{code = "OtherOnly", label = "Other Currencies"},
			{code = "NoPriced", label = "Non Priced Only"},
			{code = "AllPriced", label = "All Priced"},
		},
		Default = "All",
		Callback = function(value) pricedOnly = value; updateVisibleItemsFn() end,
	})
	local noResultLabel = catalogSection:Label({ Text = "No Results Found." })
	local itemScroller = catalogSection:Container({ Gap = 4, Pad = 4 })
	for _, child in itemScroller:GetChildren() do
		if child:IsA("UIListLayout") then child:Destroy() end
	end
	local catalogGrid = Instance.new("UIGridLayout", itemScroller)
	catalogGrid.CellSize = UDim2.fromOffset(150, 172)
	catalogGrid.CellPadding = Vector2.new(6, 6)
	catalogGrid.SortOrder = Enum.SortOrder.LayoutOrder
	catalogGrid.FillDirection = Enum.FillDirection.Horizontal
	catalogSection:Button({ Text = "Refresh", Callback = function() refreshCatalogFn() end })
	catalogSection:Button({ Text = "Close", Callback = function() catalogWindow:Close() end })
	getgenv().StarlightCatalogWindow = catalogWindow
	table.insert(popupWindows, catalogWindow)
	pcall(function() catalogWindow:Close() end)

	local itemModule
	local success = pcall(function()
		itemModule = require(game.ReplicatedStorage.Content.Item.Item)
	end)
	if not success then
		print("Catalog Not Available")
		catalogWindow:Destroy()
		return
	end
	local registry = require(game.ReplicatedStorage.Content.Item.Registry)
	local notificationController = require(game.ReplicatedStorage.Client.Controllers.NotificationController)
	local types = itemModule.Type
	-- usingType est declare avant ce segment (les callbacks ZEC ci-dessus y ecrivent)
	local query
	local priceFilter
	
	if not loadInfoUI and firePurchase then
		repeat task.wait() until loadInfoUI and firePurchase
	end
	
	if not playSound then
		repeat task.wait() until playSound
	end
	
	local function clearExcluding(obj, excludes)
		for _, child in obj:GetChildren() do
			if not table.find(excludes, child.ClassName) then
				if not child.Name:find("!") then
					child:Destroy()
				end
			end
		end
	end
	updateVisibleItemsFn = function()
		query = tostring(searchInput:Get() or ""):lower()
		local visible = 0
		for _, item in pairs(itemScroller:GetChildren()) do
			if item:IsA("Frame") and item:GetAttribute("Type") then
				local matchesType = item:GetAttribute("Type") == usingType
				local matchesSearch = true
				if query ~= "" then
					matchesSearch = string.find(item.Name:lower(), query, 1, true) ~= nil
				end
				local matchesPrice = false
				
				if pricedOnly == "All" then
					matchesPrice = true
				elseif pricedOnly == "AllPriced" then
					matchesPrice = item:GetAttribute("Priced")
				elseif pricedOnly == "CashOnly" then
					matchesPrice = item:GetAttribute("Priced") and not item:GetAttribute("OtherCurrency")
				elseif pricedOnly == "OtherOnly" then
					matchesPrice = item:GetAttribute("OtherCurrency")
				elseif pricedOnly == "NoPriced" then
					matchesPrice = not item:GetAttribute("Priced")
				end
				item.Visible = matchesType and matchesSearch and matchesPrice
				if item.Visible == true then
					visible += 1
				end
			end
		end
		if visible == 0 then
			noResultLabel:SetVisible(true)
		else
			noResultLabel:SetVisible(false)
		end
	end
	local function populateItems()
		clearExcluding(itemScroller, {"UIGridLayout", "UICorner", "UIStroke"})
		for _, data in pairs(registry:GetAll()) do
			local item = Instance.new("Frame")
			item.BackgroundTransparency = 1
			local img = Instance.new("ImageLabel")
			img.Name = "ImageLabel"
			img.Size = UDim2.new(1, 0, 0.6, 0)
			img.BackgroundTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Parent = item
			local lbl = Instance.new("TextLabel")
			lbl.Name = "Label"
			lbl.Size = UDim2.new(1, 0, 0, 18)
			lbl.Position = UDim2.new(0, 0, 0.6, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextScaled = true
			lbl.Parent = item
			local copyBtn = Instance.new("TextButton")
			copyBtn.Name = "Button"
			copyBtn.Size = UDim2.new(1, 0, 0.13, 0)
			copyBtn.Position = UDim2.new(0, 0, 0.72, 0)
			copyBtn.Text = "Copy Name"
			copyBtn.TextScaled = true
			copyBtn.Parent = item
			local buyBtn = Instance.new("TextButton")
			buyBtn.Name = "Buy"
			buyBtn.Size = UDim2.new(0.48, 0, 0.13, 0)
			buyBtn.Position = UDim2.new(0, 0, 0.86, 0)
			buyBtn.Text = "Buy"
			buyBtn.TextScaled = true
			buyBtn.Parent = item
			local infoBtn2 = Instance.new("TextButton")
			infoBtn2.Name = "Info"
			infoBtn2.Size = UDim2.new(0.48, 0, 0.13, 0)
			infoBtn2.Position = UDim2.new(0.52, 0, 0.86, 0)
			infoBtn2.Text = "Info"
			infoBtn2.TextScaled = true
			infoBtn2.Parent = item
			item.Name = data.Name
			item.Label.Text = data.Name
			item:SetAttribute("Type", data.Type)
			local renders = data.Render
			if renders then
				local render = renders
				if typeof(render) == "table" then
					if #renders == 0 then
						render = {}
						render[1] = adventTransparent(data.Name)
						render[2] = adventRender(data.Name)
					end
					render = render[2] or render[1]
				end
				item.ImageLabel.Image = render or ""
			else
				item:Destroy()
				continue
			end
			local price = data.Metadata.Price
			if price then
				item:SetAttribute("Priced", true)
			else
				item.Buy.Visible = false
			end
			local currency = data.Metadata.Currency
			if currency then
				item:SetAttribute("OtherCurrency", true)
			end
			item.Parent = itemScroller
			item.Button.MouseButton1Down:Connect(function()
				playSound("Pop")
			end)
			item.Button.MouseButton1Up:Connect(function()
				if setclipboard then
					setclipboard(data.Name)
					notificationController:Notify("Copied Item Name to clipboard!")
				end
			end)
			item.Buy.MouseButton1Down:Connect(function()
				playSound("Click")
			end)
			item.Buy.MouseButton1Up:Connect(function()
				firePurchase(data.Name)
			end)
			item.Info.MouseButton1Down:Connect(function()
				playSound("Click")
			end)
			item.Info.MouseButton1Up:Connect(function()
				loadInfoUI(data.Name)
			end)
		end
	end
local function populateTypes()
		local options = {}
		for _, thingType in pairs(types) do
			table.insert(options, {code = thingType, label = thingType})
		end
		typeDropdown:SetOptions(options)
	end
	
	refreshCatalogFn = function()
		populateItems()
		updateVisibleItemsFn()
	end
	
local function getFirstType()
		local tbl = {}
		for _, thingType in pairs(types) do
			table.insert(tbl, thingType)
		end
		table.sort(tbl)
		return tbl[1]
	end
	
local function init()
		populateTypes()
		populateItems()
		query = tostring(searchInput:Get() or "")
		pricedOnly = "All"
		usingType = getFirstType()
		typeDropdown:SetSilent(usingType)
		priceDropdown:SetSilent(pricedOnly)
		updateVisibleItemsFn()
	end
	init()
end)

task.spawn(function()
	if not getgenv().ConfigLoaded then
		repeat task.wait() until getgenv().ConfigLoaded
	end
	getgenv().sizes = {
		Default = 1,
		Small = 0.75,
		Large = 1.25
	}

	local function setSize(size)
		if getgenv().sizes[size] then
			-- ZEC : l echelle globale de la fenetre remplace les UIScale des anciens Frames
			window:SetScale(getgenv().sizes[size])
			getgenv().StarlightConfig.Size = size
			getgenv().saveConfig()
		end
	end

	for _, name in ipairs({"Small", "Default", "Large"}) do
		settingsSection:Button({
			Text = name,
			Callback = function()
				setSize(name)
			end,
		})
	end
end)

task.spawn(function()
	local themes = {
		Pink = {
			Background = Color3.fromRGB(212, 153, 191),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(255, 134, 205),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(255, 134, 205),
			MainStroke = Color3.fromRGB(255, 255, 255)
		},
		Purple = {
			Background = Color3.fromRGB(168, 137, 229),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(137, 94, 215),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(137, 94, 215),
			MainStroke = Color3.fromRGB(255, 255, 255)
		},
		Blue = {
			Background = Color3.fromRGB(164, 192, 236),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(94, 169, 232),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(94, 169, 232),
			MainStroke = Color3.fromRGB(255, 255, 255)
		},
		Green = {
			Background = Color3.fromRGB(166, 218, 87),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(109, 159, 25),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(109, 159, 25),
			MainStroke = Color3.fromRGB(255, 255, 255)
		},
		Pride = {
			Background = Color3.fromRGB(255, 255, 255),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(255, 0, 0),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(255, 0, 0),
			MainStroke = Color3.fromRGB(255, 255, 255),
			Gradient = "Pride"
		},
		Summer = {
			Background = Color3.fromRGB(255, 255, 255),
			ButtonBackground = Color3.fromRGB(255, 255, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(52, 148, 180),
			BoxBackground = Color3.fromRGB(255, 255, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(52, 148, 180),
			MainStroke = Color3.fromRGB(52, 217, 255),
			Image = "rbxassetid://101694019085741",
			Decals = {
				BL = {"rbxassetid://110951455112699", 0.75},
				BR = {"rbxassetid://80214413984528", 0.55}
			}
		},
		Black = {
			Background = Color3.fromRGB(0, 0, 0),
			ButtonBackground = Color3.fromRGB(60, 60, 60),
			Text = Color3.fromRGB(0, 0, 0),
			TextStroke = Color3.fromRGB(255, 255, 255),
			BoxBackground = Color3.fromRGB(60, 60, 60),
			BoxText = Color3.fromRGB(0, 0, 0),
			BoxTextStroke = Color3.fromRGB(255, 255, 255),
			MainStroke = Color3.fromRGB(255, 255, 255)
		},
		White = {
			Background = Color3.fromRGB(255, 255, 255),
			ButtonBackground = Color3.fromRGB(175, 175, 175),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(0, 0, 0),
			BoxBackground = Color3.fromRGB(175, 175, 175),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(0, 0, 0),
			MainStroke = Color3.fromRGB(0, 0, 0)
		},
		Christmas = {
			Decals = {
				BL = {"rbxassetid://124976049583755", 1.2},
			},
			Background = Color3.fromRGB(209, 44, 83),
			ButtonBackground = Color3.fromRGB(56, 234, 0),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(143, 0, 13),
			BoxBackground = Color3.fromRGB(56, 234, 0),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(143, 0, 13),
			MainStroke = Color3.fromRGB(56, 234, 0)
		},
		Winter = {
			Decals = {
				BL = {"rbxassetid://91083977041647", 1.1},
			},
			Background = Color3.fromRGB(166, 203, 255),
			ButtonBackground = Color3.fromRGB(204, 231, 255),
			Text = Color3.fromRGB(255, 255, 255),
			TextStroke = Color3.fromRGB(91, 179, 255),
			BoxBackground = Color3.fromRGB(204, 231, 255),
			BoxText = Color3.fromRGB(255, 255, 255),
			BoxTextStroke = Color3.fromRGB(91, 179, 255),
			MainStroke = Color3.fromRGB(255, 255, 255)
		}
	}

	local default = "Pink"
	if getgenv().StarlightConfig and getgenv().StarlightConfig.Theme then
		default = getgenv().StarlightConfig.Theme
	end

	-- ZEC : le theme d origine devient la couleur d accent de la fenetre
	-- (TextStroke du theme), conservee dans StarlightConfig.Theme comme avant.
	local function applyTheme(themeName)
		local theme = themes[themeName]
		if not theme then
			warn("Theme not found:", themeName)
			return false
		end
		getgenv().StarlightConfig.Theme = themeName
		window:SetAccent(theme.TextStroke)

		if getgenv().saveConfig then
			getgenv().saveConfig()
		end

		return true
	end

	getgenv().StarlightApplyTheme = applyTheme

	local applied = applyTheme(default)
	if applied ~= true then
		applyTheme("Pink")
	end
	for _, name in ipairs({"Pink", "Purple", "Blue", "Green", "Black", "White", "Pride", "Christmas", "Summer", "Winter"}) do
		settingsSection:Button({
			Text = name,
			Callback = function()
				applyTheme(name)
			end,
		})
	end
end)

task.spawn(function()
	local currentItem = nil
	local currentKey = nil
	local patternImage = nil
	local updateKeys

	local plr = game.Players.LocalPlayer
	local event = game.ReplicatedStorage.RemoteEvents.ColorAccessory

	local patternBox = outfitPatternSection:Input({
		Text = "Pattern ID", Placeholder = "Pattern ID",
		Callback = function(value)
			patternImage = value
		end,
	})

	local itemLabel = outfitPatternSection:Label({ Text = "Item Name" })
	local itemDropdown = outfitPatternSection:Dropdown({
		Text = "Item", Options = {},
		Callback = function(value)
			currentItem = value
			itemLabel:SetText(value)
			updateKeys(value)
		end,
	})
	local keyLabel = outfitPatternSection:Label({ Text = "Color Key" })
	local keyDropdown = outfitPatternSection:Dropdown({
		Text = "Color Key", Options = {},
		Callback = function(value)
			currentKey = value
			keyLabel:SetText(value)
		end,
	})

	local function applyPattern()
		if currentItem and currentKey and patternImage then
			if tonumber(patternImage) or string.find(patternImage, "rbxassetid://") then
				if not string.find(patternImage, "rbxassetid://") then
					patternImage = "rbxassetid://"..patternImage
				end
				event:FireServer(currentItem, currentKey, patternImage)
			else
				patternImage = nil
				patternBox:Set("Invalid ID")
			end
		end
	end

	updateKeys = function(itemName)
		if not itemName then
			itemName = ""
		end
		local char = plr.Character or plr.CharacterAdded:Wait()
		local equipped = char:WaitForChild("EquippedAccessories")
		if currentItem and currentItem ~= itemName then
			currentKey = nil
			keyLabel:SetText("Color Key")
		end
		local options = {}
		local target = equipped:FindFirstChild(itemName)
		if target then
			local data = target:FindFirstChild("CustomizationData")
			if not data then return end
			local colors = data.Colors
			for _, config in pairs(colors:GetChildren()) do
				local key = config.Name
				table.insert(options, {code = key, label = key})
			end
		end
		keyDropdown:SetOptions(options)
	end

	local function updateItems()
		local char = plr.Character or plr.CharacterAdded:Wait()
		local equipped = char:WaitForChild("EquippedAccessories")
		if currentItem and not equipped:FindFirstChild(currentItem) then
			currentItem = nil
			currentKey = nil
			keyDropdown:SetOptions({})
			keyLabel:SetText("Color Key")
			itemLabel:SetText("Item Name")
		end
		local options = {}
		for _, acc in pairs(equipped:GetChildren()) do
			if acc:IsA("Accessory") then
				table.insert(options, {code = acc.Name, label = acc.Name})
			end
		end
		itemDropdown:SetOptions(options)
	end

	local monitorRunning = false

	local function monitor()
		if monitorRunning then return end
		monitorRunning = true

		local char = plr.Character or plr.CharacterAdded:Wait()
		local equipped = char:WaitForChild("EquippedAccessories")

		updateItems()
		updateKeys()

		local addedConn, removedConn

		addedConn = equipped.ChildAdded:Connect(function()
			updateItems()
		end)

		removedConn = equipped.ChildRemoved:Connect(function()
			updateItems()
		end)
	end

	outfitPatternSection:Button({
		Text = "Apply Pattern",
		Callback = function()
			applyPattern()
		end,
	})

	monitor()

	plr.CharacterAdded:Connect(function()
		task.wait(0.1)
		monitorRunning = false
		monitor()
	end)
end)

task.spawn(function()
	local name = ""

	local box = outfitRemoteSection:Input({
		Text = "Item Name", Placeholder = "Item Name",
		Callback = function(value)
			name = value
		end,
	})

	outfitRemoteSection:Button({
		Text = "Fire Equip Remote",
		Callback = function()
			game.ReplicatedStorage.RemoteEvents.EquipItem:FireServer(name)
		end,
	})
end)

task.spawn(function()
	local index = 0
	local box
	box = outfitRemoteSection:Input({
		Text = "Makeup Index", Placeholder = "Makeup Index",
		Callback = function(value)
			if tonumber(value) then
				index = tonumber(value)
			else
				index = 0
				box:Set("")
			end
		end,
	})

	for _, btnName in ipairs({"Light", "Dark", "Neutral"}) do
		outfitRemoteSection:Button({
			Text = "Equip "..btnName,
			Callback = function()
				game.ReplicatedStorage.RemoteEvents.ClassicMakeup:FireServer(
					index,
					btnName
				)
			end,
		})
	end
end)

task.spawn(function()
	local customIdBox = emotesCustomSection:Input({ Text = "Custom Animation ID", Placeholder = "Animation ID" })
	local loadAnimationFn
	local track = nil
	local playing = nil
	
	local function stop()
		if track then
			track:Stop()
			track:Destroy()
			track = nil
			playing = nil
		end
	end
	
	loadAnimationFn = function(id, name)
		if name == nil then
			playing = nil
		end
		local char = game.Players.LocalPlayer.Character
		if char then
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if not humanoid then return end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				local anim = Instance.new("Animation")
				local pureId = string.gsub(id, "rbxassetid://", "")
				if not tonumber(pureId) then
					return
				end
				if playing and name then
					if playing == name then
						stop()
						return
					end
				end
				anim.AnimationId = "rbxassetid://"..pureId
				if track then
					stop()
				end
				track = animator:LoadAnimation(anim)
				track:Play()
				playing = name
			end
		end
	end
	

	emotesCustomSection:Button({
		Text = "Play Animation",
		Callback = function()
			loadAnimationFn(customIdBox:Get())
		end,
	})
	emotesCustomSection:Button({
		Text = "Stop Animation",
		Callback = function()
			stop()
		end,
	})

	onDestroy(function()
		stop()
	end)

	local emotes = {
		{
			Name = "KGB Dance: Adela",
			ID = 108357192166923
		},
		{
			Name = "Stateside Intro",
			ID = 115641050966654
		},
		{
			Name = "Stateside Dance",
			ID = 96551700792274
		},
		{
			Name = "Shakin' Ass In The Parking Lot",
			ID = 136463984955932
		},
		{
			Name = "KATSEYE Pinky Up Dancebreak",
			ID = 111901891427687
		},
		{
			Name = "Obby: Flappy Bird",
			ID = 80194647011378
		},
		{
			Name = "Obby: Classic",
			ID = 93389528619414
		},
		{
			Name = "MM2 Fake Death",
			ID = 125450209491075
		},
		{
			Name = "Yes, And?",
			ID = 136660304006513
		},
		{
			Name = "Midnight Sun",
			ID = 84623814764828
		},
		{
			Name = "Shake, Shake",
			ID = 71814716351685
		},
		{
			Name = "Hip-Tech Dance",
			ID = 125814319012055
		},
		{
			Name = "Bust A Move",
			ID = 113173984412638
		},
		{
			Name = "Bring On The Fight",
			ID = 80291024825993
		},
		{
			Name = "Fashionable",
			ID = 10714091938
		},
		{
			Name = "BP: Shut Down Part 1",
			ID = 14901306096
		},
		{
			Name = "BP: Shut Down Part 2",
			ID = 14901308987
		},
		{
			Name = "BP: Ice Cream",
			ID = 16181797368
		},
		{
			Name = "BP: DDU-DU DDU-DU",
			ID = 16553170471
		},
		{
			Name = "BP: Don't know what to do",
			ID = 18855531354
		},
		{
			Name = "BP: As If It's Your Last",
			ID = 18855536648
		},
		{
			Name = "LISA Money",
			ID = 15679623052
		},
		{
			Name = "BP: How You Like That",
			ID = 16874470507
		},
		{
			Name = "ROSE On The Ground",
			ID = 15679624464
		},
		{
			Name = "BP: Lovesick Girls",
			ID = 16874472321
		},
		{
			Name = "BP: Pink Venom Get Em",
			ID = 14548619594
		},
		{
			Name = "BP: Pink Venom Bring the Pain Like",
			ID = 14548620495
		},
		{
			Name = "BP: Pink Venom Straight to Ya Dome",
			ID = 14548621256
		},
		{
			Name = "JISOO Flower",
			ID = 15439354020
		},
		{
			Name = "JENNIE You and Me",
			ID = 15439356296
		},
		{
			Name = "BP: Kill This Love",
			ID = 16181798319
		},
		{
			Name = "BP: Boombayah",
			ID = 16553164850
		}
	}
	

	print("Starlight Emotes: "..#emotes)

	if not playSound then
		repeat task.wait() until playSound
	end

	for order, data in ipairs(emotes) do
		local name = data.Name
		local id = data.ID
		emotesListSection:Button({
			Text = name,
			Callback = function()
				loadAnimationFn(id, name)
			end,
		})
	end
end)

task.spawn(function()
	local fabrics = require(game.ReplicatedStorage.Content:WaitForChild("Patterns"))
local patternsWindow = zec:CreateWindow({
		Title = "Patterns", Subtitle = "", GuiName = "ZecStarlightPatterns", Initial = "P",
		Key = Enum.KeyCode.Unknown, Size = Vector2.new(560, 460), Scale = 0.86, Density = "Compact", Intro = false, Launcher = false,
	})
	patternsWindow:SetLauncher(false)
	patternsWindow.LauncherOn = false
	local patternsTab = patternsWindow:Tab({ Name = "Patterns", Icon = "layout-grid" })
	local patternsSection = patternsTab:Section({ Title = "Patterns" })
	local patternsHeader = patternsSection:Label({ Text = "PackName" })
	patternsSection:Button({ Text = "Close", Callback = function() patternsWindow:Close() end })
	local scroller = patternsSection:Container({ Gap = 4, Pad = 4 })
	for _, child in scroller:GetChildren() do
		if child:IsA("UIListLayout") then child:Destroy() end
	end
	local patternsGrid = Instance.new("UIGridLayout", scroller)
	patternsGrid.CellSize = UDim2.fromOffset(112, 112)
	patternsGrid.CellPadding = Vector2.new(6, 6)
	patternsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	patternsGrid.FillDirection = Enum.FillDirection.Horizontal
	table.insert(popupWindows, patternsWindow)
	pcall(function() patternsWindow:Close() end)
	local success, notifCont = pcall(function()
		return require(game.ReplicatedStorage.Client.Controllers.NotificationController)
	end)
	
	local function clearExcluding(obj, excludes)
		for _, child in obj:GetChildren() do
			if not table.find(excludes, child.ClassName) then
				if not child.Name:find("!") then
					child:Destroy()
				end
			end
		end
	end
	
	local function populate(targetPack)
		local tbl = {}
		for _, data in ipairs(fabrics) do
			if typeof(data) == "table" then
				local pattern = data[1]
				local pack = data[2]
				if pack == targetPack then
					table.insert(tbl, pattern)
				end
			end
		end
		clearExcluding(scroller, {"UICorner", "UIStroke", "UIGridLayout"})
		for i, texture in ipairs(tbl) do
			local ui = Instance.new("Frame")
		ui.BackgroundTransparency = 1
		local img = Instance.new("ImageLabel")
		img.Name = "ImageLabel"
		img.Size = UDim2.new(1, 0, 0.78, 0)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = ui
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.new(1, 0, 0, 18)
		lbl.Position = UDim2.new(0, 0, 0.8, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextScaled = true
		lbl.Parent = ui
		local btn = Instance.new("TextButton")
		btn.Name = "Button"
		btn.Size = UDim2.new(1, 0, 0.2, 0)
		btn.Position = UDim2.new(0, 0, 0.8, 0)
		btn.Text = "Copy"
		btn.TextScaled = true
		btn.BackgroundTransparency = 1
		btn.Parent = ui
			ui.Name = texture
			ui.Label.Text = "#"..i
			ui.LayoutOrder = i
			ui.ImageLabel.Image = texture
			ui.Parent = scroller
			ui.Button.MouseButton1Down:Connect(function()
				playSound("Pop")
			end)
			ui.Button.MouseButton1Up:Connect(function()
				if setclipboard then
					setclipboard(texture)
					if notifCont then
						notifCont:Notify("Copied Pattern ID To Clipboard!")
					end
				end
			end)
		end
		patternsHeader:SetText(targetPack)
	end
	

	
	if not playSound then
		repeat task.wait() until playSound
	end
	
	getgenv().loadPatternPack = function(pack)
		patternsWindow:Open()
		populate(pack)
	end
	
	-- (fenetre ZEC fermee au depart, voir plus haut)
end)

task.spawn(function()
	local makeups = require(game.ReplicatedStorage.Content:WaitForChild("ClassicMakeup"))
local makeupsWindow = zec:CreateWindow({
		Title = "Makeups", Subtitle = "", GuiName = "ZecStarlightMakeups", Initial = "M",
		Key = Enum.KeyCode.Unknown, Size = Vector2.new(560, 460), Scale = 0.86, Density = "Compact", Intro = false, Launcher = false,
	})
	makeupsWindow:SetLauncher(false)
	makeupsWindow.LauncherOn = false
	local makeupsTab = makeupsWindow:Tab({ Name = "Makeups", Icon = "layout-grid" })
	local makeupsSection = makeupsTab:Section({ Title = "Makeups" })
	local makeupsHeader = makeupsSection:Label({ Text = "PackName" })
	makeupsSection:Button({ Text = "Close", Callback = function() makeupsWindow:Close() end })
	local scroller = makeupsSection:Container({ Gap = 4, Pad = 4 })
	for _, child in scroller:GetChildren() do
		if child:IsA("UIListLayout") then child:Destroy() end
	end
	local makeupsGrid = Instance.new("UIGridLayout", scroller)
	makeupsGrid.CellSize = UDim2.fromOffset(150, 130)
	makeupsGrid.CellPadding = Vector2.new(6, 6)
	makeupsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	makeupsGrid.FillDirection = Enum.FillDirection.Horizontal
	table.insert(popupWindows, makeupsWindow)
	pcall(function() makeupsWindow:Close() end)
	local success, notifCont = pcall(function()
		return require(game.ReplicatedStorage.Client.Controllers.NotificationController)
	end)
	
	local function clearExcluding(obj, excludes)
		for _, child in obj:GetChildren() do
			if not table.find(excludes, child.ClassName) then
				if not child.Name:find("!") then
					child:Destroy()
				end
			end
		end
	end
	
	local function populate(targetPack)
		local tbl = {}
		for i, data in ipairs(makeups) do
			if typeof(data) == "table" then
				local makeup = data[1]
				local pack = data[3]
				if pack == targetPack then
					table.insert(tbl, {makeup, i})
				end
			end
		end
		clearExcluding(scroller, {"UICorner", "UIStroke", "UIGridLayout"})
		for i, makeupData in ipairs(tbl) do
			local makeup = makeupData[1]
			local makeupI = makeupData[2]
			local ui = Instance.new("Frame")
		ui.BackgroundTransparency = 1
		local tone1 = Instance.new("ImageLabel")
		tone1.Name = "Tone1"
		tone1.Size = UDim2.new(0.48, 0, 0.62, 0)
		tone1.BackgroundTransparency = 1
		tone1.ScaleType = Enum.ScaleType.Fit
		tone1.Parent = ui
		local tone2 = Instance.new("ImageLabel")
		tone2.Name = "Tone2"
		tone2.Size = UDim2.new(0.48, 0, 0.62, 0)
		tone2.Position = UDim2.new(0.52, 0, 0, 0)
		tone2.BackgroundTransparency = 1
		tone2.ScaleType = Enum.ScaleType.Fit
		tone2.Parent = ui
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.new(1, 0, 0, 18)
		lbl.Position = UDim2.new(0, 0, 0.64, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextScaled = true
		lbl.Parent = ui
		local btn = Instance.new("TextButton")
		btn.Name = "Button"
		btn.Size = UDim2.new(1, 0, 0.22, 0)
		btn.Position = UDim2.new(0, 0, 0.78, 0)
		btn.Text = "Copy"
		btn.TextScaled = true
		btn.BackgroundTransparency = 1
		btn.Parent = ui
			ui.Name = i
			ui.Label.Text = "#"..i
			ui.LayoutOrder = i
			local tone1 = ui:WaitForChild("Tone1")
			local tone2 = ui:WaitForChild("Tone2")
			if typeof(makeup) == "table" then
				tone1.Image = makeup[1]
				tone2.Image = makeup[2]
			else
				tone1.Image = makeup
				tone2.Image = makeup
			end
			ui.Parent = scroller
			ui.Button.MouseButton1Down:Connect(function()
				playSound("Pop")
			end)
			ui.Button.MouseButton1Up:Connect(function()
				if setclipboard then
					setclipboard(makeupI)
					if notifCont then
						notifCont:Notify("Copied Makeup Index To Clipboard!")
					end
				end
			end)
		end
		makeupsHeader:SetText(targetPack)
	end
	

	
	if not playSound then
		repeat task.wait() until playSound
	end
	
	getgenv().loadMakeupPack = function(pack)
		makeupsWindow:Open()
		populate(pack)
	end
	
	-- (fenetre ZEC fermee au depart, voir plus haut)
end)
