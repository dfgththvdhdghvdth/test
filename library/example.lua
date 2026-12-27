-- =============================================================================
-- ZecUI v2 — exemple complet (style Pulse Hub, compatible Rayfield/WindUI)
-- Charge la library depuis GitHub (URL valable une fois pushée sur main),
-- puis construit une fenêtre utilisant chaque widget et chaque feature.
-- =============================================================================

local ZecUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/ZecUI.lua"))()

-- -----------------------------------------------------------------------------
-- 1. Fenêtre (options : loading screen, watermark, sons, panneau keybinds...)
-- -----------------------------------------------------------------------------
local Window = ZecUI:CreateWindow({
	Title = "ZEC Hub",               -- titre topbar + initiale logo + bouton flottant
	Subtitle = "Murder Mystery 2",   -- sous-titre
	Footer = "v1.0",                 -- version en bas à gauche
	GuiName = "ZecHub",              -- nom du ScreenGui
	Theme = "Dark",                  -- "Dark" ou "Light" (palette Pulse Hub)
	-- Accent = Color3.fromRGB(255, 150, 60) -- orange Pulse par défaut,
	ToggleKey = Enum.KeyCode.RightControl, -- ignorée pendant la frappe
	Size = UDim2.fromOffset(676, 585),
	SidebarWidth = 196,
	OpenButton = true,               -- bouton flottant à gauche de l'écran
	Sounds = true,                   -- sons d'interface (clics, switchs, whoosh)
	LoadingEnabled = true,           -- écran de chargement style Pulse Hub
	LoadingDuration = 1.4,
	Watermark = false,               -- true = HUD FPS/ping/version déplaçable
	KeybindList = true,              -- panneau KEYBINDS en bas à gauche
})

-- -----------------------------------------------------------------------------
-- 2. Onglets — icônes lucide intégrées (124) + recherche dans la sidebar
-- -----------------------------------------------------------------------------
Window:TabGroup("Jeu")

local Combat = Window:Tab({ Name = "Combat", Icon = "swords" })
local Visuals = Window:Tab({ Name = "Visuals", Icon = "eye" })
local Player = Window:Tab({ Name = "Player", Icon = "user", Badge = true }) -- pastille accent
local Farm = Window:Tab({ Name = "Farm", Icon = "coins" })
local Settings = Window:Tab({ Name = "Settings", Icon = "gear" })

-- -----------------------------------------------------------------------------
-- 3. Colonnes (2 colonnes dans un onglet) + widgets natifs
-- -----------------------------------------------------------------------------
Combat:Columns()

local Silent = Combat:Section({ Name = "Silent Aim", Side = "Left" })
Silent:Toggle({
	Text = "Enabled",
	Default = false,
	Flag = "aimEnabled",             -- Flag = sauvegardé dans la config
	Tooltip = "Active le silent aim", -- infobulle au survol
	Callback = function(value)
		print("[ZecUI] Silent Aim:", value)
	end,
})
Silent:Slider({
	Text = "FOV Size",
	Min = 30, Max = 360, Default = 120,
	Suffix = "deg",                  -- affichage "120 deg" (style Rayfield)
	InputBox = true,                 -- champ éditable à la place du label
	Live = true,                     -- callback à chaque mouvement
	Flag = "aimFov",
	Callback = function(value) print("[ZecUI] FOV:", value) end,
})
Silent:Dropdown({
	Text = "Target Part",
	Options = {
		{ code = "Head", label = "Head" },
		{ code = "Torso", label = "Torso" },
		{ code = "Random", label = "Random" },
	},
	Default = "Head",
	Flag = "aimPart",
	Callback = function(code) print("[ZecUI] Part:", code) end,
})

local VisSection = Combat:Section({ Name = "ESP", Side = "Right" })
VisSection:Toggle({ Text = "Highlight Murderer", Default = false })
VisSection:Colorpicker({
	Text = "Murderer Color",
	Default = Color3.fromRGB(240, 80, 110),
	Alpha = true,                    -- barre de transparence + couleurs récentes
	Flag = "murColor",
	Callback = function(color, alpha) print("[ZecUI] color", color, alpha) end,
})

-- -----------------------------------------------------------------------------
-- 4. Tous les widgets disponibles
-- -----------------------------------------------------------------------------
local All = Player:Section({ Name = "Everything" })

All:Toggle({ Text = "Toggle", Desc = "Description sous le titre", Default = false })
All:Slider({ Text = "Slider", Min = 0, Max = 100, Default = 50 })
All:Dropdown({
	Text = "Dropdown simple",
	Options = { "Option A", "Option B", "Option C" },
	Default = "Option A",
})
All:Dropdown({
	Text = "Dropdown multi",
	Multi = true,                    -- boutons Tout / Aucun inclus
	Options = { "Speed", "Jump", "Gravity" },
	Default = { Speed = true },
})
All:Keybind({
	Text = "Keybind + Mode",         -- chip Always/Toggle/Hold cliquable (Rayfield)
	Mode = "Toggle",
	Default = Enum.KeyCode.F,
	OnPressed = function(pressed) print("[ZecUI] pressed:", pressed) end,
})
All:ToggleKey({                   -- toggle + bind : la touche inverse le toggle
	Text = "Fly",
	Default = false,
	Bind = Enum.KeyCode.B,
})
All:Button({
	Text = "Button with icon",
	Icon = "zap",
	Callback = function()
		ZecUI:Notify({
			Title = "Clicked",
			Content = "The button works! Sounds included.",
			Kind = "success",
			Buttons = { { Text = "Cool", Callback = function() end } },
		})
	end,
})
All:MultiButton({                 -- plusieurs boutons côte à côte
	Buttons = {
		{ Text = "Save",   Callback = function() ZecUI:SaveConfig("default") end },
		{ Text = "Load",   Callback = function() ZecUI:LoadConfig("default") end },
		{ Text = "Delete", Callback = function() ZecUI:DeleteConfig("default") end },
	},
})
All:Input({
	Text = "Input",
	Placeholder = "Type here...",
	Callback = function(text) print("[ZecUI] input:", text) end,
})
All:Label("Un simple label d'information")     -- style Rayfield Label
All:Paragraph({ Title = "Paragraph", Text = "Bloc de texte <b>RichText</b> supporté." })
All:Divider()

-- -----------------------------------------------------------------------------
-- 5. Conteneur custom (hébergez vos propres GUIs)
-- -----------------------------------------------------------------------------
local Custom = Visuals:Section({ Name = "Custom" })
local container = Custom:Container({ Height = 140 })
-- ajoutez vos Instances dans `container` (Frame libre)

-- -----------------------------------------------------------------------------
-- 6. Alias style Rayfield / WindUI (copiez-collez vos scripts en ligne)
-- -----------------------------------------------------------------------------
local AliasTab = Window:CreateTab("Compatibilité", "wand")
local AliasSection = AliasTab:CreateSection("Style Rayfield")
AliasSection:CreateToggle({ Name = "Toggle Rayfield", CurrentValue = true })
AliasSection:CreateSlider({ Name = "Slider Rayfield", Range = { 0, 100 }, Increment = 1, CurrentValue = 50 })
AliasSection:CreateDropdown({ Name = "Dropdown Rayfield", Options = { "A", "B" }, CurrentOption = { "A" } })
AliasSection:CreateDropdown({ Name = "Multi Rayfield", Options = { "X", "Y" }, CurrentOption = { "X" }, MultipleOptions = true })
AliasSection:CreateButton({ Name = "Button Rayfield" })
AliasSection:CreateInput({ Name = "Input Rayfield", PlaceholderText = "..." })
AliasSection:CreateKeybind({ Name = "Keybind Rayfield", CurrentKeybind = "Q" })
AliasSection:CreateParagraph({ Title = "Paragraph", Content = "Mêmes noms d'options que Rayfield." })
AliasSection:CreateLabel("Label Rayfield")
AliasSection:CreateDivider()
AliasSection:CreateColorpicker({ Name = "Couleur", Default = Color3.new(1, 0, 0), Transparency = 0.3 })
-- widgets posés directement sur l'onglet (section implicite "Options") :
AliasTab:CreateToggle({ Name = "Toggle direct sur l'onglet" })
-- style WindUI : Title = au lieu de Text = partout
AliasSection:Toggle({ Title = "Toggle WindUI" })

-- -----------------------------------------------------------------------------
-- 7. Notifications (icône + barre de progression + boutons d'action)
-- -----------------------------------------------------------------------------
ZecUI:Notify({ Title = "Welcome", Content = "ZecUI loaded — Pulse Hub style.", Kind = "success", Duration = 4 })
ZecUI:Notify({ Title = "Warning", Content = "Exemple d'avertissement.", Kind = "warning", Duration = 3 })
ZecUI:Notify({ Title = "Error", Content = "Exemple d'erreur.", Kind = "error", Duration = 3 })

-- -----------------------------------------------------------------------------
-- 8. Sélection d'onglet + titre à chaud
-- -----------------------------------------------------------------------------
Window:SelectTab(Combat)               -- objet tab
Window:SelectTab("Settings")           -- ou par nom
-- Window:SetTitle("Nouveau titre", "Nouveau sous-titre")

-- -----------------------------------------------------------------------------
-- 9. Config (flags) + API top-level
-- -----------------------------------------------------------------------------
Settings:Section({ Name = "Config" }):MultiButton({
	Buttons = {
		{ Text = "Save", Callback = function()
			ZecUI:SaveConfig("default")
			ZecUI:Notify({ Title = "Config", Content = "Saved.", Kind = "info" })
		end },
		{ Text = "Load", Callback = function()
			ZecUI:LoadConfig("default")
			ZecUI:Notify({ Title = "Config", Content = "Loaded.", Kind = "info" })
		end },
		{ Text = "List", Callback = function()
			print("[ZecUI] configs:", table.concat(ZecUI:ListConfigs(), ", "))
		end },
	},
})

-- accents / thème / sons sans handle :
-- ZecUI.SetAccent(Color3.fromRGB(255, 122, 26))
-- ZecUI.SetTheme("Light")
-- ZecUI.Sounds.Enabled = false  (ou ZecUI.Sounds.Toggle())
-- ZecUI:GetFlag("aimEnabled") / ZecUI:SetFlag("aimEnabled", true)

-- -----------------------------------------------------------------------------
-- 10. Cycle de vie
-- -----------------------------------------------------------------------------
Window.OnDestroy = function()
	print("[ZecUI] window destroyed — cleanup ici")
end
-- ZecUI:Unload() -- décharge tout (fenêtre + notifications)
