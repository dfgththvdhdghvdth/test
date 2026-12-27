--[[
	Exemple d'utilisation de la library ZEC (extraite de Pulse Hub)
	Charge la library depuis ce repo puis construit une fenetre de demo
	avec tous les widgets principaux.
]]

local Zec = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()

-- cree la foundation (environnement auto depuis les globales de l'executor)
local zec = Zec.create()
print("[Zec Demo] library v" .. tostring(zec.Version) .. " chargee")

-- fenetre claire par defaut (base Light), accent Ocean, sidebar 208, LeftControl
local window = zec:CreateWindow({
	Title = "Zec Demo", Subtitle = "Library Pulse Hub", Footer = "v1.0", Initial = "SOL",
	GuiName = "ZecDemo", 
	LogoGlow = Color3.fromRGB(61, 155, 255), Accent = Color3.fromRGB(61, 155, 255),
	Base = "Light", -- base claire par defaut (bases sombres dispo dans l'onglet Theme)
	-- Logo = "rbxassetid://TON_ID", -- ton image perso (ex. library/zec-logo.png uploadee sur Roblox)
	Size = Vector2.new(812, 584), Key = Enum.KeyCode.LeftControl,
	SidebarWidth = 208, Scale = 0.86, Density = "Compact", SearchText = "Search", Blur = false,
	-- ecran de chargement au demarrage (textes libres, clic pour passer)
	Intro = { Title = "Zec Demo", Subtitle = "Chargement de la library...", Duration = 1.8 },
	-- panneau profil joueur (avatar + pseudo) dans la sidebar
	UserPanel = true, -- bouton Discord obligatoire integre automatiquement a toutes les fenetres (lien immuable, aucune option)
})

-- les onglets "Theme" et "Config" sont toujours presents (groupe "Systeme", bas de la sidebar) :
-- Theme = apparence complete (base, accent, police, echelle, fond, sidebar...)
-- Config = profils de config nommes + reinitialiser l'apparence + detruire l'UI

-- groupe d'onglets + onglets
window:TabGroup("Demo")
local tab = window:Tab({ Name = "Combat", Icon = "swords" })
local farmTab = window:Tab({ Name = "Auto Farm", Icon = "shopping-cart" })

-- section + widgets
local section = tab:Section({ Title = "General" })

section:Toggle({
	Text = "Kill Aura", Default = false,
	Callback = function(value) print("[Zec Demo] Kill Aura:", value) end,
})

section:Slider({
	Text = "Aura Radius", Min = 1, Max = 20, Default = 8, Decimals = 1, Suffix = "m",
	Callback = function(value) print("[Zec Demo] Radius:", value) end,
})

section:Dropdown({
	Text = "Gun", Options = {{code = "alpha", label = "Alpha"}, {code = "beta", label = "Beta"}},
	Default = "alpha", Callback = function(value) print("[Zec Demo] Gun:", value) end,
})

local progress = section:ProgressBar({
	Text = "Progression", Default = 0, Suffix = "%",
	Callback = function(value) print("[Zec Demo] Progression:", value) end,
})

section:Button({
	Text = "Lancer la progression",
	Callback = function()
		task.spawn(function()
			for i = 1, 100 do
				progress:Set(i)
				task.wait(0.03)
			end
		end)
	end,
})

section:Button({
	Text = "Kill All", Callback = function() print("[Zec Demo] Kill All!") end,
})

section:Keybind({
	Text = "Fly Key", Default = Enum.KeyCode.F,
	Callback = function(key) print("[Zec Demo] Fly:", key and key.Name or "none") end,
})

section:Colorpicker({
	Text = "ESP Color", Default = Color3.fromRGB(61, 155, 255),
	Callback = function(color) print("[Zec Demo] ESP:", color) end,
})

section:Button({
	Text = "Dialog de confirmation",
	Callback = function()
		window:Confirm({
			Title = "Reinitialiser ?", Text = "Toutes les valeurs de la demo seront remises par defaut.",
			ConfirmText = "Reinitialiser", CancelText = "Annuler",
			Callback = function() print("[Zec Demo] dialog confirme") end,
		})
	end,
})

section:Button({
	Text = "Profils de config",
	Callback = function() window:OpenProfiles() end,
})

-- 2e onglet avec dropdown multi + note
local farmSection = farmTab:Section({ Title = "Farm" })
farmSection:Dropdown({
	Text = "Targets", Multi = true,
	Options = {{code = "coins", label = "Coins"}, {code = "gems", label = "Gems"}},
	Default = {}, Callback = function(values) print("[Zec Demo] Targets:", #values) end,
})
farmSection:Label({ Text = "Farm automatique - demo de la library Zec" })

-- notification + watermark
window:Notify({ Title = "Zec Demo", Text = "Library Pulse Hub chargée", Kind = "success", Duration = 5 })
window:SetWatermark(true)
window:SetWatermarkTitle("Zec Demo")

print("[Zec Demo] fenetre creee - intro en cours puis LeftControl pour afficher/masquer")
