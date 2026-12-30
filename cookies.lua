-- Eat 1 Million Cookies // All-in-One Script — UI portée sur Rayfield Gen2 (titre : SOL)
-- Logique d'origine inchangée : seul le glue UI custom (Instance) a été remplacé
-- par Rayfield Gen2. Sponsored by https://tinyscript.xyz

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer

local SITE_URL = "https://tinyscript.xyz"

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

-- Ré-exécution propre : l'instance précédente s'arrête (token + flag alive).
local SOL_TOKEN = {}
_G.SOLToken = SOL_TOKEN
local alive = true
local farmOn = false

local window = Rayfield:CreateWindow({
	name = "SOL",
	subtitle = "Eat 1 Million Cookies",
	sidebarLayout = true,
})

local MainTab = window:CreateTab({ name = "main", icon = 93364949241311 })

local function fireAct(btn)
	if not btn then return end
	if type(firesignal) == "function" then
		pcall(firesignal, btn.Activated)
	elseif type(getconnections) == "function" then
		for _, c in ipairs(getconnections(btn.Activated)) do
			pcall(function() c:Fire() end)
		end
	end
end

local isLobby = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("Bays") ~= nil
local isMatch = workspace:FindFirstChild("PileCookies") ~= nil

local statusText
local function setStatus(t)
	if statusText then
		pcall(function() statusText:Set(t) end)
	end
end

local function notify(title, content)
	pcall(function() window:Notify({ title = title, content = content }) end)
end

local function unload()
	alive = false
	farmOn = false
	if _G.SOLToken == SOL_TOKEN then _G.SOLToken = nil end
	pcall(function() if window.Destroy then window:Destroy() end end)
end

-- ============================================================================
-- LOBBY MODE
-- ============================================================================
if isLobby and not isMatch then
	local selectedMode = "Normal"
	local selectedDiff = "Easy"

	MainTab:CreateSection({ name = "party" })
	statusText = MainTab:CreateText({ name = "status", text = "Ready. Pick a mode and difficulty." })

	local function refreshLobbyUI()
		setStatus("mode: " .. selectedMode .. " | difficulty: " .. selectedDiff .. "\npick a mode and difficulty, then join bay & start.")
	end

	MainTab:CreateButton({ name = "normal", callback = function() selectedMode = "Normal"; refreshLobbyUI() end })
	MainTab:CreateButton({ name = "christmas", callback = function() selectedMode = "Christmas"; refreshLobbyUI() end })

	local diffs = { "Easy", "Normal", "Hard", "Impossible" }
	for _, d in ipairs(diffs) do
		MainTab:CreateButton({ name = d:lower(), callback = function() selectedDiff = d; refreshLobbyUI() end })
	end
	refreshLobbyUI()

	local busy = false
	MainTab:CreateButton({ name = "join bay & start", callback = function()
		if busy then return end
		busy = true

		local wantXmas = (selectedMode == "Christmas")
		local bays = workspace.Lobby.Bays
		local targetBay = nil
		for _, bay in ipairs(bays:GetChildren()) do
			if (bay:GetAttribute("Xmas") == true) == wantXmas and bay:GetAttribute("State") == "empty" then
				targetBay = bay
				break
			end
		end

		if not targetBay then
			setStatus("No empty " .. selectedMode .. " bay found!")
			busy = false
			return
		end

		local pad = targetBay:FindFirstChild("PadFill", true) or targetBay:FindFirstChildWhichIsA("BasePart")
		local char = lp.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not pad or not hrp then
			setStatus("Character or Pad not found.")
			busy = false
			return
		end

		setStatus("Entering " .. targetBay.Name .. " (" .. selectedMode .. ")...")
		char:PivotTo(pad.CFrame + Vector3.new(0, 3, 0))

		local pc = lp.PlayerGui:WaitForChild("PartyCard", 5)
		local t0 = os.clock()
		while pc and not pc.Enabled and (os.clock() - t0) < 4 do
			task.wait(0.1)
		end
		if not pc or not pc.Enabled then
			setStatus("PartyCard did not open. Try again.")
			busy = false
			return
		end

		local body = pc.Holder.Panel.Body
		local diffVal = body.Difficulty.Value
		local moreBtn = body.Difficulty.More
		local target = selectedDiff:upper()

		for _ = 1, 10 do
			if diffVal.Text:upper() == target then break end
			fireAct(moreBtn)
			task.wait(0.18)
		end

		if diffVal.Text:upper() ~= target then
			setStatus("Difficulty not found: " .. diffVal.Text)
			busy = false
			return
		end

		if target == "IMPOSSIBLE" then
			local face = body.Start.Bounce.Look.Face
			local locked = (face:FindFirstChild("LockPicture") and face.LockPicture.Visible)
				or (face:FindFirstChild("LockIconShadow") and face.LockIconShadow.Visible)
			if locked then
				setStatus("IMPOSSIBLE LOCKED! Beat Hard difficulty first.")
				busy = false
				return
			end
		end

		fireAct(body.Start)
		setStatus("Started: " .. selectedMode .. " - " .. selectedDiff)
		busy = false
	end })

	MainTab:CreateButton({ name = "unload", callback = unload })
	return
end

-- ============================================================================
-- IN-GAME AUTOFARM MODE
-- ============================================================================
local EatRemotes = ReplicatedStorage:WaitForChild("EatRemotes")
local EatRemote = EatRemotes:WaitForChild("Eat")
local BuyUpgradeRemote = EatRemotes:WaitForChild("BuyUpgrade")
local QuestRemote = EatRemotes:FindFirstChild("Quest")
local PileCookies = workspace:WaitForChild("PileCookies")

local colorPriority = true
local autoSell = true
local tpToCookie = true
local autoUpgrade = true
local autoBuyTools = true
local autoQuest = true

MainTab:CreateSection({ name = "autofarm" })
statusText = MainTab:CreateText({ name = "status", text = "Ready." })

MainTab:CreateToggle({ name = "autofarm", value = false, callback = function(v) farmOn = v end })
MainTab:CreateToggle({ name = "colored priority", value = true, callback = function(v) colorPriority = v end })
MainTab:CreateToggle({ name = "auto-sell (max)", value = true, callback = function(v) autoSell = v end })
MainTab:CreateToggle({ name = "tp to cookie", value = true, callback = function(v) tpToCookie = v end })
MainTab:CreateToggle({ name = "auto-upgrade (all)", value = true, callback = function(v) autoUpgrade = v end })
MainTab:CreateToggle({ name = "auto-buy tools", value = true, callback = function(v) autoBuyTools = v end })
MainTab:CreateToggle({ name = "auto quest", value = true, callback = function(v) autoQuest = v end })

local CODES = { "MERRYXMAS", "SANTA", "NORTHPOLE", "HAPPYHOLIDAYS", "100K" }
local redeeming = false
MainTab:CreateButton({ name = "redeem all codes", callback = function()
	if redeeming then return end
	redeeming = true
	task.spawn(function()
		local shop = lp.PlayerGui:FindFirstChild("Shop")
		local codesFrame = shop and shop:FindFirstChild("Codes", true)
		local entry = codesFrame and codesFrame:FindFirstChild("Entry") and codesFrame.Entry:FindFirstChild("Code")
		local redeemBtn = codesFrame and codesFrame:FindFirstChild("Redeem")

		if entry and redeemBtn then
			for _, code in ipairs(CODES) do
				entry.Text = code
				fireAct(redeemBtn)
				task.wait(0.6)
			end
			notify("SOL", "codes redeemed!")
			setStatus("codes redeemed!")
		else
			notify("SOL", "codes ui not found")
			setStatus("codes ui not found")
		end
		task.wait(2)
		redeeming = false
	end)
end })

MainTab:CreateButton({ name = "unload", callback = unload })

local PRIORITY_SCORE = {
	Rainbow = 100, RainbowFar = 95,
	Shimmer = 80, ShimmerFar = 75,
	Purple = 60, PurpleFar = 55,
	Normal = 10, NormalFar = 5,
}

local function getCookiePriority(name)
	if PRIORITY_SCORE[name] then return PRIORITY_SCORE[name] end
	local lower = name:lower()
	if lower:find("rainbow") then return 95 end
	if lower:find("shimmer") or lower:find("gold") then return 75 end
	if lower:find("purple") then return 55 end
	if not lower:find("normal") then return 40 end
	return 5
end

local function pickBestCookie()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position or Vector3.zero

	local bestPart, bestScore, bestDist = nil, -1, math.huge
	for _, c in ipairs(PileCookies:GetChildren()) do
		if c:IsA("BasePart") and c.Position.Y < 1000 then
			local score = colorPriority and getCookiePriority(c.Name) or 10
			local dist = (c.Position - myPos).Magnitude
			if score > bestScore or (score == bestScore and dist < bestDist) then
				bestScore = score
				bestDist = dist
				bestPart = c
			end
		end
	end
	return bestPart
end

local function findDepositPrompt()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position or Vector3.zero

	local bestEnabled, bestEnabledDist = nil, math.huge
	local bestAny, bestAnyDist = nil, math.huge
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.ActionText == "Deposit" then
			local part = d.Parent
			if part and part:IsA("BasePart") then
				local dist = (part.Position - myPos).Magnitude
				if d.Enabled and dist < bestEnabledDist then
					bestEnabled = d
					bestEnabledDist = dist
				end
				if dist < bestAnyDist then
					bestAny = d
					bestAnyDist = dist
				end
			end
		end
	end
	return bestEnabled or bestAny
end

local ALL_TOOLS = { "Magnet", "Vacuum", "Drill", "Flamethrower" }
local ALL_UPGRADES = {
	"Belly", "Cash", "Hold", "Size", "Speed",
	"MagnetRange", "MagnetPull", "MagnetSpeed",
	"VacuumWidth", "VacuumPower", "VacuumReach",
	"DrillPower", "DrillSpeed", "DrillLength",
	"FlameHeat", "FlameSpread", "FlameRange"
}
local QUEST_IDS = { "eat", "deposit", "upgrade", "purple", "rainbow" }

local lastUpg = 0
local function tryAutoUpgrades()
	if (os.clock() - lastUpg) < 1.2 then return end
	lastUpg = os.clock()
	if autoBuyTools then
		for _, t in ipairs(ALL_TOOLS) do
			pcall(function() BuyUpgradeRemote:FireServer("unlock:" .. t) end)
		end
	end
	if autoUpgrade then
		for _, name in ipairs(ALL_UPGRADES) do
			pcall(function() BuyUpgradeRemote:FireServer(name) end)
		end
	end
end

local lastQuest = 0
local function tryAutoQuests()
	if not autoQuest then return end
	if (os.clock() - lastQuest) < 2.0 then return end
	lastQuest = os.clock()

	if QuestRemote then
		for _, qid in ipairs(QUEST_IDS) do
			pcall(function() QuestRemote:FireServer("claim", qid) end)
		end
	end

	local qGui = lp.PlayerGui:FindFirstChild("Quests")
	local rows = qGui and qGui:FindFirstChild("Holder") and qGui.Holder:FindFirstChild("Panel")
		and qGui.Holder.Panel:FindFirstChild("Body") and qGui.Holder.Panel.Body:FindFirstChild("Rows")
	if rows then
		for _, r in ipairs(rows:GetChildren()) do
			local count = r:FindFirstChild("Count", true)
			local claim = r:FindFirstChild("Claim", true)
			if count and count:IsA("TextLabel") and count.Text == "Done!" and claim and claim:IsA("GuiButton") then
				fireAct(claim)
			end
		end
	end
end

local function doSell()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local pp = findDepositPrompt()
	if not pp then
		setStatus("No Deposit prompt found!")
		return
	end

	local savedCF = char:GetPivot()
	local depPart = pp.Parent
	setStatus("Backpack full! Selling...")

	-- Se placer DEVANT la pièce de dépôt selon SON orientation (pas un offset
	-- fixe du monde), à portée du prompt, et regarder le bouton :
	-- sinon le prompt E ne s'active pas.
	local range = math.min(pp.MaxActivationDistance or 10, 8)
	local standPos = (depPart.CFrame * CFrame.new(0, depPart.Size.Y * 0.5 + 1.5, -(depPart.Size.Z * 0.5 + range * 0.5))).Position
	local toPart = depPart.Position - standPos
	local dist = toPart.Magnitude
	if dist > range * 0.7 then
		standPos = standPos + toPart.Unit * (dist - range * 0.7)
	end
	-- Verrouiller caméra + AutoRotate pendant la vente : bouger la souris ne
	-- doit ni tourner le personnage ni détourner le regard du bouton.
	-- Tout est restauré après, même si une erreur survient entre-temps
	-- (sinon l'orientation reste bloquée pour toujours).
	local hum = char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	local savedCamType, savedSubject, savedCamCF
	if hum then pcall(function() hum.AutoRotate = false end) end
	if cam then
		savedCamType = cam.CameraType
		savedSubject = cam.CameraSubject
		savedCamCF = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
	end

	pcall(function()
		hrp.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(CFrame.lookAt(standPos, depPart.Position))
		task.wait(0.25)

		-- Re-cherche le prompt le plus proche depuis la nouvelle position.
		local pp2 = findDepositPrompt()
		if pp2 then pp = pp2 end

		-- Tir répété tant que l'estomac n'est pas vide (le prompt peut mettre
		-- quelques frames à s'enregistrer après le téléport). Avant chaque
		-- tir : personnage ET caméra re-face vers le bouton.
		local t0 = os.clock()
		while (lp:GetAttribute("Stomach") or 0) > 0 and (os.clock() - t0) < 3 do
			if hrp.Parent and depPart.Parent then
				local myPos = hrp.Position
				char:PivotTo(CFrame.lookAt(myPos, Vector3.new(depPart.Position.X, myPos.Y, depPart.Position.Z)))
				if cam then
					cam.CFrame = CFrame.lookAt(cam.CFrame.Position, depPart.Position)
				end
			end
			if type(fireproximityprompt) == "function" then
				pcall(fireproximityprompt, pp, pp.HoldDuration or 0)
			end
			task.wait(0.15)
		end
	end)

	if hum then pcall(function() hum.AutoRotate = true end) end
	if cam then
		pcall(function()
			cam.CFrame = savedCamCF
			cam.CameraType = savedCamType
			cam.CameraSubject = savedSubject
		end)
	end

	tryAutoUpgrades()
	tryAutoQuests()

	if char and char.Parent and hrp and hrp.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(savedCF)
	end
end

task.spawn(function()
	while alive and _G.SOLToken == SOL_TOKEN do
		local stomach = lp:GetAttribute("Stomach") or 0
		local stomachMax = lp:GetAttribute("StomachMax") or 300
		local cash = lp:GetAttribute("Cash") or 0
		local canes = lp:GetAttribute("Canes") or 0
		local diamonds = lp:GetAttribute("Diamonds") or 0

		tryAutoUpgrades()
		tryAutoQuests()

		if not farmOn then
			setStatus(string.format(
				"Stomach: %d / %d\nCash: $%d | Gems: %d | Canes: %d\nSOL",
				stomach, stomachMax, cash, diamonds, canes
			))
			task.wait(0.25)
		else
			if autoSell and stomach >= stomachMax then
				doSell()
				task.wait(0.2)
			else
				local target = pickBestCookie()
				if target and target.Parent then
					local char = lp.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					if tpToCookie and char and hrp and (target.Position - hrp.Position).Magnitude > 6 then
						hrp.AssemblyLinearVelocity = Vector3.zero
						-- garder le regard du joueur : le TP ne doit pas remettre
						-- le personnage face au nord (CFrame.new = identité) à
						-- chaque cookie, sinon bouger la caméra ne sert plus.
						local eyePos = target.Position + Vector3.new(0, 3.5, 0)
						local faceDir = Vector3.new(0, 0, -1)
						local cam = workspace.CurrentCamera
						if cam then
							local lv = cam.CFrame.LookVector
							if lv.X ~= 0 or lv.Z ~= 0 then
								faceDir = Vector3.new(lv.X, 0, lv.Z)
							end
						end
						char:PivotTo(CFrame.lookAt(eyePos, eyePos + faceDir))
					end
					setStatus(string.format(
						"Target: %s | %d / %d\nCash: $%d | Gems: %d | Canes: %d\nSOL",
						target.Name, stomach, stomachMax, cash, diamonds, canes
					))
					EatRemote:FireServer(target.Position)
				else
					setStatus(string.format(
						"Scanning cookies... | %d / %d\nCash: $%d | Gems: %d | Canes: %d",
						stomach, stomachMax, cash, diamonds, canes
					))
				end
				local gap = lp:GetAttribute("BiteGap") or 0.45
				task.wait(math.max(0.12, gap * 0.85))
			end
		end
	end
end)
