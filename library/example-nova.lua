--[[
	Exemple d'utilisation de la library NOVA (extraite de Pulse Hub)
	Charge la library depuis ce repo puis construit une fenetre de demo
	avec tous les widgets principaux.
]]

local Nova = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Nova.lua"))()

-- cree la foundation (environnement auto depuis les globales de l'executor)
local nova = Nova.create()
print("[Nova Demo] library v" .. tostring(nova.Version) .. " chargee")

-- fenetre style Pulse Hub : noire, accent Crimson, sidebar 208, LeftControl
local window = nova:CreateWindow({
	Title = "Nova Demo", Subtitle = "Library Pulse Hub", Footer = "v1.0", Initial = "N",
	GuiName = "NovaDemo", Logo = "rbxassetid://102076719808486",
	LogoGlow = Color3.fromRGB(255, 122, 26), Accent = Color3.fromRGB(214, 68, 88),
	Size = Vector2.new(812, 584), Key = Enum.KeyCode.LeftControl,
	SidebarWidth = 208, Scale = 0.86, Density = "Compact", SearchText = "Search", Blur = false,
})

-- groupe d'onglets + onglets
window:TabGroup("Demo")
local tab = window:Tab({ Name = "Combat", Icon = "swords" })
local farmTab = window:Tab({ Name = "Auto Farm", Icon = "shopping-cart" })

-- section + widgets
local section = tab:Section({ Title = "General" })

section:Toggle({
	Text = "Kill Aura", Default = false,
	Callback = function(value) print("[Nova Demo] Kill Aura:", value) end,
})

section:Slider({
	Text = "Aura Radius", Min = 1, Max = 20, Default = 8, Decimals = 1, Suffix = "m",
	Callback = function(value) print("[Nova Demo] Radius:", value) end,
})

section:Dropdown({
	Text = "Gun", Options = {{code = "alpha", label = "Alpha"}, {code = "beta", label = "Beta"}},
	Default = "alpha", Callback = function(value) print("[Nova Demo] Gun:", value) end,
})

section:Button({
	Text = "Kill All", Callback = function() print("[Nova Demo] Kill All!") end,
})

section:Keybind({
	Text = "Fly Key", Default = Enum.KeyCode.F,
	Callback = function(key) print("[Nova Demo] Fly:", key and key.Name or "none") end,
})

section:Colorpicker({
	Text = "ESP Color", Default = Color3.fromRGB(214, 68, 88),
	Callback = function(color) print("[Nova Demo] ESP:", color) end,
})

-- 2e onglet avec dropdown multi + note
local farmSection = farmTab:Section({ Title = "Farm" })
farmSection:Dropdown({
	Text = "Targets", Multi = true,
	Options = {{code = "coins", label = "Coins"}, {code = "gems", label = "Gems"}},
	Default = {}, Callback = function(values) print("[Nova Demo] Targets:", #values) end,
})
farmSection:Label({ Text = "Farm automatique - demo de la library Nova" })

-- notification + watermark
window:Notify({ Title = "Nova Demo", Text = "Library Pulse Hub chargée", Kind = "success", Duration = 5 })
window:SetWatermark(true)
window:SetWatermarkTitle("Nova Demo")

print("[Nova Demo] fenetre creee - appuie sur LeftControl pour ouvrir")
