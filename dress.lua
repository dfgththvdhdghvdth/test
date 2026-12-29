--[=[
	Starlight -- Auto Farm Cash uniquement (version réduite)
	=========================================================
	Seule fonctionnalité conservée de l'original : le Cash Farming
	(ancien handler C_19c, repris mot pour mot ci-dessous).
	Tout le reste de l'ancien script a été retiré : Faces, Anims,
	Boutique/Presets, Free Stuff, Teleport, Troll, Shopping,
	Style Showdown, Idol, GhostFarm, Emotes, Catalog, Patterns,
	Makeups, thèmes/tailles custom, pubs Discord, etc.

	Note : les onglets "Theme" et "Config" que l'on voit dans la
	sidebar sont intégrés à la librairie ZEC (toujours présents,
	non supprimables) — ce ne sont pas des fonctionnalités du script.
]=]

local Zec = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()
local zec = Zec.create()

local window = zec:CreateWindow({
	Title = "Starlight", Subtitle = "Cash Farm", Footer = "v1.1.0", Initial = "S",
	GuiName = "ZecStarlight",
	LogoGlow = Color3.fromRGB(255, 134, 205), Accent = Color3.fromRGB(255, 134, 205),
	Size = Vector2.new(560, 400), Key = Enum.KeyCode.LeftBracket,
	SidebarWidth = 208, Scale = 0.86, Density = "Compact", SearchText = "Search", Blur = false,
	Intro = { Title = "Starlight", Subtitle = "Cash Farm", Duration = 1.2 },
	UserPanel = true,
	Launcher = false,
})
window:SetLauncher(false)

window:TabGroup("Starlight")
local mainTab = window:Tab({ Name = "Main", Icon = "house" })
local cashSection = mainTab:Section({ Title = "Farming:" })

-- =====================================================================
-- Cash Farming (logique d'origine C_19c, inchangée)
-- Déclenché avec [ pour afficher/masquer la fenêtre (touche ZEC).
-- =====================================================================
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

	toggle(default)
	task.spawn(function()
		-- (anciennement "while true" + annulation via l'événement Destroying
		-- de l'ancienne GUI : en ZEC, la boucle s'arrête si la fenêtre
		-- est détruite)
		while not window.Destroyed do
			if toggled then
				collectCurrent()
			end
			task.wait(0.1)
		end
	end)
end)
