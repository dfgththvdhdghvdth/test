-- SOL Hub
-- Base: animal hospital hub (original by kryx), modified:
-- - WindUI loaded via loadstring (official release below)
-- - Auto section removed completely (UI and backend code)
-- - Single SOL tab: ESP / Player / Items / Teleport / Misc as sections
-- - No emojis anywhere

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/download/1.4.1/main.lua"))()

-- INSTANCE GUARD: kill older copies of this script
local genv = (getgenv and getgenv()) or _G
if genv.__AHOSP_CLEANUP then
    pcall(genv.__AHOSP_CLEANUP)
    task.wait(0.1)
end

-- Services
local players = game:GetService("Players")
local userInputService = game:GetService("UserInputService")
local runService = game:GetService("RunService")
local workspace = game:GetService("Workspace")
local replicatedStorage = game:GetService("ReplicatedStorage")
local marketplaceService = game:GetService("MarketplaceService")
local guiService = game:GetService("GuiService")
local virtualInputManager = game:GetService("VirtualInputManager")
local virtualUser = game:GetService("VirtualUser")

local localPlayer = players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui", 15)
if not playerGui then return end
local camera = workspace.CurrentCamera

-- lobby check: this script only makes sense inside the real game
local TARGET_PLACE_ID = 111304265646194
local isInLobby = false
local okInfo, productInfo = pcall(function()
    return marketplaceService:GetProductInfo(game.PlaceId)
end)
if okInfo and productInfo and productInfo.Name then
    local n = string.lower(productInfo.Name)
    if string.find(n, "lobby") or string.find(n, "start") or string.find(n, "menu") then
        isInLobby = true
    end
end
if game.PlaceId == TARGET_PLACE_ID then
    isInLobby = false
end

-- kill switch: cleanup flips this, every loop bails out
local dead = false

-- State Variables
local state = {
    anomaliesESP = false,
    patientsESP = false,
    itemsESP = false,
    playerESP = false,
    drawLines = false,
    infSanity = false,
    thirdPerson = false,
    fasterActions = false,
    mouseFree = false,
    antiAfk = true,
    speed = 16,
}

local highlightCache = {}
local lineCache = {}
local sanityConns = {}
local helperParts = {}

local connections = {}
local function track(conn) table.insert(connections, conn) return conn end

local function notify(t, c, d)
    pcall(function()
        WindUI:Notify({ Title = t, Content = c, Duration = d or 3 })
    end)
end

-- character helpers
local function getChar() return localPlayer.Character end
local function getRoot()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHumanoid()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

-- ==========================================
-- ANOMALY DETECTOR
-- skinwalkers can't hide: attribute flags, camera effects,
-- and the classic face-swap tell
-- ==========================================
local function isAnomaly(model)
    if model:GetAttribute("Always Patient") == true then return false end
    if model:GetAttribute("Skinwalker") == true
        or model:GetAttribute("SkinwalkerEasy") == true
        or model:GetAttribute("PenaltyWhenLettingIn") == true
        or model:GetAttribute("HasCameraEffect") == true then
        return true
    end
    local camFx = model:GetAttribute("Camera Effect")
    local photoFx = model:GetAttribute("Photo Effect")
    if (camFx and camFx ~= "" and camFx ~= "None")
        or (photoFx and photoFx ~= "" and photoFx ~= "None") then
        return true
    end
    local originalFace = model:GetAttribute("OriginalFace")
    local head = model:FindFirstChild("Head")
    local decal = head and head:FindFirstChildOfClass("Decal")
    if originalFace and decal then
        if tostring(decal.Texture) ~= tostring(originalFace) then
            return true
        end
    end
    return false
end

-- ==========================================
-- ESP HIGHLIGHTS (cached: create once, recolor cheap)
-- ==========================================
local function applyHighlight(target, fillColor, espType)
    if not target or not target.Parent then return end
    if highlightCache[target] then
        highlightCache[target].FillColor = fillColor
        highlightCache[target]:SetAttribute("ESPType", espType)
        return
    end
    local hl = Instance.new("Highlight")
    hl.FillColor = fillColor
    hl.FillTransparency = 0.4
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.Adornee = target
    hl:SetAttribute("ESPType", espType)
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- glow through walls
    hl.Parent = target
    highlightCache[target] = hl
end

local function clearESPByType(espType)
    for target, hl in pairs(highlightCache) do
        if hl and hl.Parent and hl:GetAttribute("ESPType") == espType then
            hl:Destroy()
            highlightCache[target] = nil
        end
    end
end

local function applyObjectHighlight(part, fillColor)
    if not part or not part.Parent then return end
    local target = (part:IsA("Model") and part) or part.Parent
    applyHighlight(target, fillColor, "ObjectItem")
end

-- ==========================================
-- ESP DRAW LINES (screen-bottom beams to targets)
-- ==========================================
local espLineGui = Instance.new("ScreenGui")
espLineGui.Name = "KryxAH_Lines"
espLineGui.ResetOnSpawn = false
espLineGui.IgnoreGuiInset = true
espLineGui.DisplayOrder = 9999
espLineGui.Parent = playerGui

local function addLineFor(target, color)
    if not target or not target.Parent then return end
    if lineCache[target] then
        lineCache[target].Frame.BackgroundColor3 = color
        return
    end
    local frame = Instance.new("Frame")
    frame.BorderSizePixel = 0
    frame.BackgroundColor3 = color
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.Visible = false
    frame.Parent = espLineGui
    lineCache[target] = { Frame = frame }
end

local function clearAllLines()
    for _, entry in pairs(lineCache) do
        if entry.Frame then entry.Frame:Destroy() end
    end
    lineCache = {}
end

local function clearLineFor(target)
    if lineCache[target] then
        if lineCache[target].Frame then
            lineCache[target].Frame:Destroy()
        end
        lineCache[target] = nil
    end
end

-- line projector (every frame but EARLY-OUT when lines are off)
track(runService.RenderStepped:Connect(function()
    if dead then return end
    if not state.drawLines then
        if next(lineCache) then clearAllLines() end
        return
    end
    local vpSize = camera.ViewportSize
    local screenBottom = Vector2.new(vpSize.X / 2, vpSize.Y)
    for target, entry in pairs(lineCache) do
        if not target or not target.Parent then
            clearLineFor(target)
        else
            local part = nil
            if target:IsA("Model") then
                part = target:FindFirstChild("HumanoidRootPart")
                    or target:FindFirstChildWhichIsA("BasePart")
            elseif target:IsA("BasePart") then
                part = target
            end
            if part and part.Parent and part:IsDescendantOf(workspace) then
                local screenPos, onScreen = camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local target2D = Vector2.new(screenPos.X, screenPos.Y)
                    local delta = target2D - screenBottom
                    local dist = delta.Magnitude
                    local angle = math.atan2(delta.Y, delta.X)
                    entry.Frame.Size = UDim2.new(0, dist, 0, 1.5)
                    entry.Frame.Position = UDim2.new(0, (screenBottom.X + target2D.X) / 2,
                        0, (screenBottom.Y + target2D.Y) / 2)
                    entry.Frame.Rotation = math.deg(angle)
                    entry.Frame.Visible = true
                else
                    entry.Frame.Visible = false
                end
            else
                entry.Frame.Visible = false
            end
        end
    end
end))

-- ==========================================
-- ESP SCAN LOOP (0.5s heartbeat, prunes dead targets first)
-- ==========================================
task.spawn(function()
    while not dead do
        task.wait(0.5)
        -- prune gone targets from the cache
        for target, hl in pairs(highlightCache) do
            if not target or not target.Parent then
                if hl and hl.Parent then hl:Destroy() end
                highlightCache[target] = nil
            end
        end

        if not state.anomaliesESP then clearESPByType("Anomaly") end
        if not state.patientsESP then clearESPByType("Patient") end
        if not state.itemsESP then clearESPByType("ObjectItem") end

        -- patients and anomalies live as top-level models AND inside
        -- any folder named npc / patient / item / tool (dive in!)
        local candidates = {}
        for _, child in ipairs(workspace:GetChildren()) do
            if child:IsA("Model") and child ~= localPlayer.Character then
                table.insert(candidates, child)
            else
                local name = string.lower(child.Name)
                if string.find(name, "item") or string.find(name, "tool")
                    or string.find(name, "npc") or string.find(name, "patient") then
                    for _, desc in ipairs(child:GetDescendants()) do
                        if desc:IsA("Model") then
                            table.insert(candidates, desc)
                        end
                    end
                end
            end
        end

        for _, model in ipairs(candidates) do
            if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
                if not players:GetPlayerFromCharacter(model) then
                    if isAnomaly(model) then
                        if state.anomaliesESP then
                            if highlightCache[model]
                                and highlightCache[model]:GetAttribute("ESPType") == "Patient" then
                                highlightCache[model]:Destroy()
                                highlightCache[model] = nil
                            end
                            applyHighlight(model, Color3.fromRGB(255, 0, 0), "Anomaly")
                            if state.drawLines then
                                addLineFor(model, Color3.fromRGB(255, 0, 0))
                            end
                        end
                    else
                        if state.patientsESP then
                            if highlightCache[model]
                                and highlightCache[model]:GetAttribute("ESPType") == "Anomaly" then
                                highlightCache[model]:Destroy()
                                highlightCache[model] = nil
                            end
                            applyHighlight(model, Color3.fromRGB(0, 255, 0), "Patient")
                            if state.drawLines then
                                addLineFor(model, Color3.fromRGB(0, 255, 0))
                            end
                        end
                    end
                end
            end
        end

        -- items = loose prompts that don't belong to a breathing creature
        if state.itemsESP then
            pcall(function()
                for _, desc in ipairs(workspace:GetDescendants()) do
                    if desc:IsA("ProximityPrompt") then
                        local parent = desc.Parent
                        if parent then
                            local hasHumanoid =
                                (parent:IsA("Model") and parent:FindFirstChildOfClass("Humanoid"))
                                or (parent:FindFirstChild("Humanoid"))
                                or (parent.Name == "Head" and parent.Parent
                                    and parent.Parent:FindFirstChild("Humanoid"))
                                or (parent.Parent and parent.Parent:IsA("Model")
                                    and parent.Parent:FindFirstChildOfClass("Humanoid"))
                            if not hasHumanoid then
                                local target = (parent:IsA("Model") or parent:IsA("BasePart"))
                                    and parent or nil
                                if target then
                                    applyObjectHighlight(target, Color3.fromRGB(255, 255, 0))
                                    if state.drawLines then
                                        addLineFor(target, Color3.fromRGB(255, 255, 0))
                                    end
                                end
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- ==========================================
-- PLAYER ESP (cyan, applies when someone respawns too)
-- ==========================================
local function applyPlayerESP(player)
    local char = player.Character
    if not char or char == localPlayer.Character then return end
    if not char:FindFirstChild("KryxHighlight") then
        local hl = Instance.new("Highlight")
        hl.Name = "KryxHighlight"
        hl.Adornee = char
        hl.FillColor = Color3.fromRGB(0, 255, 255)
        hl.FillTransparency = 0.6
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = char
    end
    if state.drawLines then
        addLineFor(char, Color3.fromRGB(0, 255, 255))
    end
end

local function removePlayerESP(player)
    local char = player.Character
    if char then
        local hl = char:FindFirstChild("KryxHighlight")
        if hl then hl:Destroy() end
        clearLineFor(char)
    end
end

track(runService.RenderStepped:Connect(function()
    if dead or not state.playerESP then return end
    for _, p in ipairs(players:GetPlayers()) do
        if p ~= localPlayer then applyPlayerESP(p) end
    end
end))

-- ==========================================
-- WALKSPEED (change-only writes, never spam)
-- cola boost window overrides your target speed while active
-- ==========================================
local colaBoostUntil = 0
local COLA_SPEED = 32

task.spawn(function()
    while not dead do
        task.wait(0.4)
        local hum = getHumanoid()
        if hum and hum.WalkSpeed ~= 0 then
            local target = (os.clock() < colaBoostUntil) and COLA_SPEED or state.speed
            if hum.WalkSpeed ~= target then
                hum.WalkSpeed = target
            end
        end
    end
end)

-- ==========================================
-- INF SANITY (attributes + stray value objects, locked at 100)
-- ==========================================
local function hookSanityValue(valueObj)
    if valueObj:IsA("ValueBase") then
        local name = string.lower(valueObj.Name)
        if string.find(name, "sanity") or string.find(name, "sanidad")
            or string.find(name, "cordura") then
            valueObj.Value = 100
            if not sanityConns[valueObj] then
                sanityConns[valueObj] = valueObj.Changed:Connect(function(newVal)
                    if state.infSanity and newVal ~= 100 then
                        valueObj.Value = 100
                    end
                end)
            end
        end
    end
end

task.spawn(function()
    while not dead do
        task.wait(0.25)
        if state.infSanity then
            pcall(function()
                if localPlayer:GetAttribute("Sanity") ~= 100 then
                    localPlayer:SetAttribute("Sanity", 100)
                end
                if localPlayer:GetAttribute("Sanidad") ~= 100 then
                    localPlayer:SetAttribute("Sanidad", 100)
                end
                local char = getChar()
                if char then
                    if char:GetAttribute("Sanity") ~= 100 then
                        char:SetAttribute("Sanity", 100)
                    end
                    if char:GetAttribute("Sanidad") ~= 100 then
                        char:SetAttribute("Sanidad", 100)
                    end
                    for _, child in ipairs(char:GetChildren()) do
                        hookSanityValue(child)
                    end
                end
                local stats = localPlayer:FindFirstChild("leaderstats")
                    or localPlayer:FindFirstChild("Data")
                    or localPlayer:FindFirstChild("Stats")
                if stats then
                    for _, child in ipairs(stats:GetChildren()) do
                        hookSanityValue(child)
                    end
                end
            end)
        end
    end
end)

-- ==========================================
-- 3RD PERSON CAMERA
-- ==========================================
local function applyThirdPerson()
    local hum = getHumanoid()
    if hum then
        hum.CameraOffset = state.thirdPerson
            and Vector3.new(0, 3, 12)
            or Vector3.new(0, 0, 0)
    end
end

-- ==========================================
-- FASTER ACTIONS (every prompt fires instantly)
-- ==========================================
local function applyFasterActions()
    pcall(function()
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("ProximityPrompt") then
                desc.HoldDuration = state.fasterActions and 0 or 1
            end
        end
    end)
end

track(workspace.DescendantAdded:Connect(function(inst)
    if dead then return end
    if state.fasterActions and inst:IsA("ProximityPrompt") then
        task.wait(0.1)
        pcall(function() inst.HoldDuration = 0 end)
    end
end))

-- ==========================================
-- ANTI AFK
-- ==========================================
track(localPlayer.Idled:Connect(function()
    if dead or not state.antiAfk then return end
    pcall(function()
        virtualUser:CaptureController()
        virtualUser:ClickButton2(Vector2.new())
    end)
end))

-- ==========================================
-- RUN FAST COLA
-- first hunt for the REAL cola tool and clone it; if the game
-- hides it, craft our own: drink = zoom + purple sparkles, 30s
-- ==========================================
local function findRealCola()
    local lowered = function(s) return string.lower(s) end
    for _, spot in ipairs({ replicatedStorage, workspace, game:GetService("Lighting") }) do
        for _, d in ipairs(spot:GetDescendants()) do
            if d:IsA("Tool") then
                local n = lowered(d.Name)
                if string.find(n, "cola") or string.find(n, "run fast")
                    or string.find(n, "speed boost") then
                    return d
                end
            end
        end
    end
    return nil
end

local function craftCola()
    local backpack = localPlayer:FindFirstChildOfClass("Backpack")
    if not backpack then return false end

    local tool = Instance.new("Tool")
    tool.Name = "Run Fast Cola"
    tool.ToolTip = "zoom juice - 30s of purple speed"
    tool.RequiresHandle = true

    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.8, 1.4, 0.8)
    handle.Color = Color3.fromRGB(160, 60, 255)
    handle.Parent = tool

    local drinking = false
    tool.Activated:Connect(function()
        if drinking or dead then return end
        drinking = true
        local char = localPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            -- open the 30 second zoom window (the speed loop holds it)
            colaBoostUntil = os.clock() + 30
            local sparkles = Instance.new("Sparkles")
            sparkles.SparkleColor = Color3.fromRGB(170, 0, 255)
            local torso = char:FindFirstChild("UpperTorso")
                or char:FindFirstChild("Torso")
                or char:FindFirstChild("HumanoidRootPart")
            if torso then sparkles.Parent = torso end
            task.delay(30, function()
                if sparkles and sparkles.Parent then
                    pcall(function() sparkles:Destroy() end)
                end
            end)
        end
        task.wait(2) -- sip break, no chugging the whole six pack
        drinking = false
    end)

    tool.Parent = backpack
    return true
end

local function getRunFastCola()
    -- real one first: if the game offers the tool, take the legit copy
    local real = findRealCola()
    if real then
        local backpack = localPlayer:FindFirstChildOfClass("Backpack")
        if backpack then
            local okClone = pcall(function()
                real:Clone().Parent = backpack
            end)
            if okClone then return true end
        end
    end
    -- no cola lying around? we brew our own
    return craftCola()
end

-- ==========================================
-- GET OBJECT (the snatch-and-return trick:
-- hop in, fire the prompt, hop back like nothing happened)
-- ==========================================
local busy = false
local function fetchObject(itemName)
    if busy then return false end
    busy = true

    local char = getChar()
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local head = char and char:FindFirstChild("Head")
    if not root or not hum or not head then
        busy = false
        return false
    end

    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc:IsA("ProximityPrompt") then
            if desc.ActionText == itemName or desc.ObjectText == itemName then
                local parent = desc.Parent
                local basePart = (parent:IsA("BasePart") and parent)
                    or parent:FindFirstChildWhichIsA("BasePart")
                if basePart then
                    local savedCFrame = root.CFrame
                    local savedLOS = desc.RequiresLineOfSight
                    local savedCollide = basePart.CanCollide

                    desc.RequiresLineOfSight = false
                    basePart.CanCollide = false
                    pcall(function() desc.HoldDuration = 0 end)

                    local targetPos = basePart.Position
                    local attachment = parent:FindFirstChildOfClass("Attachment")
                    if attachment then targetPos = attachment.WorldPosition end

                    -- invisible platform so we don't bonk the shelf
                    local platform = Instance.new("Part")
                    platform.Size = Vector3.new(5, 1, 5)
                    platform.Anchored = true
                    platform.Transparency = 1
                    platform.CanCollide = true
                    platform.CFrame = CFrame.new(targetPos + Vector3.new(0, -2, 0))
                    platform.Parent = workspace

                    root.CFrame = CFrame.new(targetPos + Vector3.new(0, 0, 2))
                    task.wait(0.05)
                    root.Velocity = Vector3.new(0, 0, 0)

                    task.wait(0.2)
                    camera.CFrame = CFrame.lookAt(head.Position, targetPos)
                    task.wait(0.05)
                    pcall(function()
                        if fireproximityprompt then fireproximityprompt(desc) end
                    end)

                    task.wait(0.3)
                    desc.RequiresLineOfSight = savedLOS
                    basePart.CanCollide = savedCollide
                    platform:Destroy()

                    root.CFrame = savedCFrame
                    root.Velocity = Vector3.new(0, 0, 0)

                    task.wait(0.05)
                    camera.CameraSubject = hum

                    busy = false
                    return true
                end
            end
        end
    end

    busy = false
    return false
end

-- ==========================================
-- DELETE ALL DOORS (hospital with no doors = speedrun)
-- ==========================================
local function deleteAllDoors()
    pcall(function()
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("BasePart") or desc:IsA("Model") then
                local name = string.lower(desc.Name)
                if string.find(name, "door") or string.find(name, "puerta")
                    or string.find(name, "porton") then
                    pcall(function() desc:Destroy() end)
                end
            end
        end
    end)
    notify("Doors", "Doors wiped!", 2)
end

-- ==========================================
-- ROOM TELEPORTS (every wall of the hospital mapped)
-- ==========================================
local roomCFrames = {
    ["checkzone"]            = CFrame.new(-107.333389, 3.412531, 8.237826, -0.954479, 0, -0.298277, 0, 1, 0, 0.298277, 0, -0.954479),
    ["entrance"]             = CFrame.new(-78.983574, 3.407531, -12.504811, -0.021113, 0, -0.999777, 0, 1, 0, 0.999777, 0, -0.021113),
    ["room halfway A (1-5)"] = CFrame.new(-145.037628, 3.457531, -65.147362, -0.996587, 0, 0.08254, 0, 1, 0, -0.082549, 0, -0.996587),
    ["room 1"]               = CFrame.new(-169.766663, 3.457531, -50.727806, 0.025003, 0, -0.999687, 0, 1, 0, 0.999687, 0, 0.025003),
    ["room 2"]               = CFrame.new(-123.374763, 3.457531, -51.833504, -0.611116, 0, 0.79154, 0, 1, 0, -0.791541, 0, -0.611116),
    ["room 3"]               = CFrame.new(-173.209396, 3.457531, -90.922246, 0.008945, 0, -0.99996, 0, 1, 0, -0.99996, 0, 0.008945),
    ["room 4"]               = CFrame.new(-117.447639, 3.457531, -89.03093, 0.020848, 0, 0.999783, 0, 1, 0, -0.999783, 0, 0.020848),
    ["room 5"]               = CFrame.new(-145.94075, 3.457531, -113.268204, 0.999244, 0, 0.03886, 0, 1, 0, -0.038867, 0, 0.999244),
    ["shop"]                 = CFrame.new(-166.514618, 3.45753, -12.773237, 0.012568, 0, 0.999921, 0, 1, 0, -0.999921, 0, 0.012568),
    ["halfway B (6-8)"]      = CFrame.new(-144.837326, 3.45753, 36.86932, 0.99922, 0, 0.039477, 0, 1, 0, -0.039477, 0, -0.99922),
    ["room 6"]               = CFrame.new(-171.039078, 3.45753, 52.27216, 0.399193, 0, -0.916867, 0, 1, 0, -0.916867, 0, 0.399193),
    ["room 7"]               = CFrame.new(-124.463058, 3.45753, 45.395046, -0.985264, 0, -0.171038, 0, 1, 0, -0.171038, 0, -0.985264),
    ["room 8"]               = CFrame.new(-145.123749, 3.45753, 77.844215, -0.999892, 0, 0.014681, 0, 1, 0, -0.999892, 0, 0.014681),
}

local tpCooldown = false
local function teleportTo(roomName)
    if tpCooldown then
        notify("Teleport", "Chill, cooldown!", 2)
        return
    end
    local cf = roomCFrames[roomName]
    local root = getRoot()
    if cf and root then
        pcall(function()
            root.CFrame = cf
        end)
        tpCooldown = true
        notify("Teleport", "You're there!", 2)
        task.wait(0.5)
        tpCooldown = false
    else
        notify("Teleport", "Couldn't hop there!", 2)
    end
end

-- free mouse (Z): keep the cursor usable while the menu is up
track(runService.RenderStepped:Connect(function()
    if dead or not state.mouseFree then return end
    if userInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
        userInputService.MouseBehavior = Enum.MouseBehavior.Default
    end
end))

-- ==========================================
-- KEYBINDS (for the keyboard warriors)
-- H anomalies - J patients - K items - Z free mouse
-- ==========================================
track(userInputService.InputBegan:Connect(function(input, processed)
    if dead or processed then return end
    if input.KeyCode == Enum.KeyCode.H then
        state.anomaliesESP = not state.anomaliesESP
        if not state.anomaliesESP then clearESPByType("Anomaly") end
    elseif input.KeyCode == Enum.KeyCode.J then
        state.patientsESP = not state.patientsESP
        if not state.patientsESP then clearESPByType("Patient") end
    elseif input.KeyCode == Enum.KeyCode.K then
        state.itemsESP = not state.itemsESP
        if not state.itemsESP then clearESPByType("ObjectItem") end
    elseif input.KeyCode == Enum.KeyCode.Z then
        state.mouseFree = not state.mouseFree
        userInputService.MouseIconEnabled = true
    end
end))

-- ==========================================
-- UI (WindUI via loadstring above)
-- Single SOL tab, everything else as sections
-- ==========================================
local window = WindUI:CreateWindow({
    Title = "SOL",
    Author = "made by kryx",
    Theme = "Dark",
    Size = UDim2.new(0, 500, 0, 500),
    Acrylic = false, -- IMPORTANT: Acrylic blur = GPU drain on mobile
    Icon = "lucide:cross",
})

local solTab = window:Tab({ Title = "SOL", Icon = "lucide:cross" })

-- ==========================================
-- SECTION: ESP
-- ==========================================
solTab:Section({ Title = "ESP" })

solTab:Toggle({
    Title = "Anomalies ESP",
    Desc = "Skinwalkers and camera-effect patients glow RED",
    Default = false,
    Callback = function(s)
        state.anomaliesESP = s
        if not s then clearESPByType("Anomaly") end
    end,
})

solTab:Toggle({
    Title = "Normal Patients ESP",
    Desc = "Regular patients glow green",
    Default = false,
    Callback = function(s)
        state.patientsESP = s
        if not s then clearESPByType("Patient") end
    end,
})

solTab:Toggle({
    Title = "Tools / Item ESP",
    Desc = "Grab-able tools and items glow yellow",
    Default = false,
    Callback = function(s)
        state.itemsESP = s
        if not s then clearESPByType("ObjectItem") end
    end,
})

solTab:Toggle({
    Title = "Player ESP",
    Desc = "Other players glow cyan",
    Default = false,
    Callback = function(s)
        state.playerESP = s
        if not s then
            for _, p in ipairs(players:GetPlayers()) do
                removePlayerESP(p)
            end
        end
    end,
})

solTab:Toggle({
    Title = "Draw Lines",
    Desc = "Beams from your screen to every ESP target",
    Default = false,
    Callback = function(s)
        state.drawLines = s
        if not s then clearAllLines() end
    end,
})

-- ==========================================
-- SECTION: PLAYER
-- ==========================================
solTab:Section({ Title = "Player" })

solTab:Input({
    Title = "WalkSpeed",
    Desc = "Type a number, it loops so the game can't reset it",
    Placeholder = "e.g. 16 or 40",
    Type = "Input",
    Callback = function(text)
        local n = tonumber(text)
        if n then
            state.speed = n
            notify("WalkSpeed", "Speed set to " .. n, 2)
        end
    end,
})

solTab:Button({
    Title = "Reset Speed",
    Desc = "Back to a normal 16",
    Icon = "lucide:rotate-ccw",
    Callback = function()
        state.speed = 16
        notify("WalkSpeed", "Speed reset!", 2)
    end,
})

solTab:Toggle({
    Title = "Faster Actions",
    Desc = "Everything you hold to interact goes instant",
    Default = false,
    Callback = function(s)
        state.fasterActions = s
        applyFasterActions()
    end,
})

solTab:Toggle({
    Title = "Inf Sanity",
    Desc = "Your sanity never drops again",
    Default = false,
    Callback = function(s) state.infSanity = s end,
})

solTab:Toggle({
    Title = "3rd Person Camera",
    Desc = "Camera chills behind you",
    Default = false,
    Callback = function(s)
        state.thirdPerson = s
        applyThirdPerson()
    end,
})

solTab:Toggle({
    Title = "Anti-AFK",
    Desc = "Roblox can't kick you for being idle",
    Default = true,
    Callback = function(s) state.antiAfk = s end,
})

solTab:Toggle({
    Title = "Free Mouse  [Z]",
    Desc = "Unlocks the cursor while the menu is up",
    Default = false,
    Callback = function(s)
        state.mouseFree = s
        userInputService.MouseIconEnabled = true
    end,
})

-- ==========================================
-- SECTION: ITEMS
-- ==========================================
solTab:Section({ Title = "Items" })

solTab:Button({
    Title = "Get Run Fast Cola",
    Desc = "A cola lands in your backpack - drink it for 30s of zoom + purple sparkles",
    Icon = "lucide:cup-soda",
    Callback = function()
        local got = getRunFastCola()
        if got then
            notify("Run Fast Cola", "Cola secured! Check your backpack", 2)
        else
            notify("Run Fast Cola", "Couldn't grab one!", 3)
        end
    end,
})

solTab:Section({
    Title = "Get Object",
    Text = "Tap any item - you blink over, grab it, blink back.",
})

local itemNames = {
    { name = "Herbs",        icon = "lucide:leaf" },
    { name = "Eye Drops",    icon = "lucide:eye" },
    { name = "IV Drops",     icon = "lucide:droplets" },
    { name = "Medkit",       icon = "lucide:briefcase-medical" },
    { name = "Thermo",       icon = "lucide:thermometer" },
    { name = "Ointment",     icon = "lucide:pill" },
    { name = "Bandages",     icon = "lucide:bandage" },
    { name = "Maple Syrup",  icon = "lucide:flask-conical" },
    { name = "Cough Syrup",  icon = "lucide:flask-round" },
    { name = "Medicine",     icon = "lucide:pills" },
}

for _, item in ipairs(itemNames) do
    solTab:Button({
        Title = item.name,
        Icon = item.icon,
        Callback = function()
            notify("Get Object", "Grabbing " .. item.name .. "...", 2)
            local got = fetchObject(item.name)
            if got then
                notify("Get Object", item.name .. " secured!", 2)
            else
                notify("Get Object", "Couldn't find it!", 3)
            end
        end,
    })
end

-- ==========================================
-- SECTION: TELEPORT
-- ==========================================
solTab:Section({ Title = "Teleport" })

solTab:Section({ Title = "General", Text = "" })
for _, name in ipairs({ "checkzone", "entrance", "shop" }) do
    solTab:Button({
        Title = name,
        Icon = "lucide:door-open",
        Callback = function() teleportTo(name) end,
    })
end

solTab:Section({ Title = "Patient Rooms", Text = "" })
for _, name in ipairs({ "room 1", "room 2", "room 3", "room 4",
    "room 5", "room 6", "room 7", "room 8" }) do
    solTab:Button({
        Title = name,
        Icon = "lucide:door-open",
        Callback = function() teleportTo(name) end,
    })
end

solTab:Section({ Title = "Hallways", Text = "" })
for _, name in ipairs({ "room halfway A (1-5)", "halfway B (6-8)" }) do
    solTab:Button({
        Title = name,
        Icon = "lucide:door-open",
        Callback = function() teleportTo(name) end,
    })
end

-- ==========================================
-- SECTION: MISC
-- ==========================================
solTab:Section({ Title = "Misc" })

solTab:Button({
    Title = "Delete all doors",
    Desc = "Every door in the hospital, gone. Speedrun route unlocked",
    Icon = "lucide:door-closed",
    Callback = function() deleteAllDoors() end,
})

solTab:Button({
    Title = "Unload Script",
    Desc = "Cleanly shuts everything off and closes the menu",
    Icon = "lucide:power",
    Callback = function()
        notify("SOL", "Unloaded! Re-execute anytime", 3)
        if genv.__AHOSP_CLEANUP then
            pcall(genv.__AHOSP_CLEANUP)
        end
    end,
})

-- ==========================================
-- CLEANUP (re-execution safe - never stacks copies,
-- every loop bails, every glow and line disappears)
-- ==========================================
genv.__AHOSP_CLEANUP = function()
    dead = true
    for k in pairs(state) do
        if type(state[k]) == "boolean" then state[k] = false end
    end
    for _, p in ipairs(helperParts) do
        if p and p.Parent then pcall(function() p:Destroy() end) end
    end
    helperParts = {}
    for _, conn in pairs(sanityConns) do
        pcall(function() conn:Disconnect() end)
    end
    sanityConns = {}
    clearAllLines()
    for target, hl in pairs(highlightCache) do
        if hl and hl.Parent then pcall(function() hl:Destroy() end) end
    end
    highlightCache = {}
    for _, p in ipairs(players:GetPlayers()) do
        removePlayerESP(p)
    end
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    connections = {}
    pcall(function()
        if espLineGui and espLineGui.Parent then espLineGui:Destroy() end
    end)
    pcall(function()
        if window then window:Destroy() end
    end)
end

-- Boot it up
pcall(function() window:SelectTab(1) end)
if isInLobby then
    notify("animal hospital", "Join the actual game first - lobby detected!", 6)
else
    notify("SOL", "Loaded!", 4)
end

