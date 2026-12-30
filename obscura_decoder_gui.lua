-- obscura_decoder_gui.lua
-- GUI version of the Obscura layer-1 decoder.
-- Paste / type the obfuscated code into the box, click Decode.
-- Output: saved to file obscura_decoded_layer1.lua in the executor
-- workspace, copied to clipboard if supported, preview shown in the window.
-- The payload itself is never executed.

local INPUT_FILE = "obscura_code.lua"
local OUTPUT_FILE = "obscura_decoded_layer1.lua"

local function decodeSource(src)
    local payloadEscaped = src:match('%("(.-)")')
    if not payloadEscaped then
        return nil, "encoded string not found (did you paste the whole obfuscated code?)"
    end

    local ls = loadstring or load
    if not ls then
        local g = nil
        pcall(function() g = getgenv() end)
        if type(g) == "table" then ls = g.loadstring end
    end
    if not ls then
        return nil, "loadstring/load unavailable in this executor"
    end

    local cipherFn = ls('return "' .. payloadEscaped .. '"')
    if not cipherFn then
        return nil, "could not compile the encoded string literal"
    end
    local okCipher, cipher = pcall(cipherFn)
    if not okCipher or type(cipher) ~= "string" then
        return nil, "could not evaluate the encoded string literal"
    end

    local seed = tonumber(src:match("local [%w_]+=(%d+) local function")) or 91
    local mult, add = src:match("[%w_]+%*(%d+)%+(%d+)")
    mult = tonumber(mult) or 135
    add = tonumber(add) or 62

    local out = {}
    local state = seed
    local nonPrintable = 0
    for i = 1, #cipher do
        state = (state * mult + add) % 256
        local b = (cipher:byte(i) - state) % 256
        if b < 9 or (b > 13 and b < 32) or b == 127 then
            nonPrintable = nonPrintable + 1
        end
        out[i] = string.char(b)
    end
    return table.concat(out), nonPrintable, #cipher
end

-- ---------- GUI ----------
local guiParent = nil
pcall(function()
    if gethui then guiParent = gethui() end
end)
if not guiParent then
    guiParent = game:GetService("CoreGui")
end

local old = guiParent:FindFirstChild("ObscuraDecodeGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ObscuraDecodeGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local frame = Instance.new("Frame")
frame.Name = "Main"
frame.Size = UDim2.new(0, 560, 0, 460)
frame.Position = UDim2.new(0.5, -280, 0.5, -230)
frame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local function corner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = obj
end
corner(frame, 10)

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -40, 0, 34)
title.Position = UDim2.new(0, 12, 0, 6)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Obscura Layer-1 Decoder"
title.Parent = frame

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "Close"
closeBtn.Size = UDim2.new(0, 30, 0, 30)
closeBtn.Position = UDim2.new(1, -38, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(160, 50, 50)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Text = "X"
closeBtn.Parent = frame
corner(closeBtn, 6)
closeBtn.MouseButton1Click:Connect(function()
    gui:Destroy()
end)

local inputBox = Instance.new("TextBox")
inputBox.Name = "Input"
inputBox.Size = UDim2.new(1, -24, 0, 190)
inputBox.Position = UDim2.new(0, 12, 0, 48)
inputBox.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
inputBox.Font = Enum.Font.Code
inputBox.TextSize = 13
inputBox.TextColor3 = Color3.fromRGB(230, 230, 230)
inputBox.PlaceholderText = "Paste the whole obfuscated code here (Ctrl+V), then click Decode"
inputBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 140)
inputBox.Text = ""
inputBox.ClearTextOnFocus = false
inputBox.TextXAlignment = Enum.TextXAlignment.Left
inputBox.TextYAlignment = Enum.TextYAlignment.Top
pcall(function() inputBox.MultiLine = true end)
inputBox.Parent = frame
corner(inputBox, 6)

local decodeBtn = Instance.new("TextButton")
decodeBtn.Name = "Decode"
decodeBtn.Size = UDim2.new(0, 170, 0, 36)
decodeBtn.Position = UDim2.new(0, 12, 0, 248)
decodeBtn.BackgroundColor3 = Color3.fromRGB(214, 68, 88)
decodeBtn.Font = Enum.Font.GothamBold
decodeBtn.TextSize = 16
decodeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
decodeBtn.Text = "Decode"
decodeBtn.Parent = frame
corner(decodeBtn, 6)

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -200, 0, 36)
status.Position = UDim2.new(0, 192, 0, 248)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 13
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextWrapped = true
status.Text = "Waiting for code..."
status.Parent = frame

local outputBox = Instance.new("TextLabel")
outputBox.Name = "Output"
outputBox.Size = UDim2.new(1, -24, 0, 150)
outputBox.Position = UDim2.new(0, 12, 0, 296)
outputBox.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
outputBox.Font = Enum.Font.Code
outputBox.TextSize = 12
outputBox.TextColor3 = Color3.fromRGB(180, 255, 180)
outputBox.TextXAlignment = Enum.TextXAlignment.Left
outputBox.TextYAlignment = Enum.TextYAlignment.Top
outputBox.TextWrapped = true
outputBox.Text = "Decoded preview will appear here.\nFull output is saved to file: " .. OUTPUT_FILE
outputBox.Parent = frame
corner(outputBox, 6)

-- preload from file if it exists (optional)
if type(readfile) == "function" then
    local ok, res = pcall(readfile, INPUT_FILE)
    if ok and type(res) == "string" and res ~= "" then
        inputBox.Text = res
        status.Text = "Loaded from file " .. INPUT_FILE
    end
end

decodeBtn.MouseButton1Click:Connect(function()
    local src = inputBox.Text
    if type(src) ~= "string" or #src < 100 then
        status.Text = "Nothing to decode yet: paste the obfuscated code in the box first."
        return
    end

    local decoded, infoA, infoB = decodeSource(src)
    if not decoded then
        status.Text = "Error: " .. tostring(infoA)
        return
    end

    local nonPrintable = infoA
    local cipherLen = infoB

    local savedMsg = "not saved (no writefile)"
    if type(writefile) == "function" then
        local ok = pcall(writefile, OUTPUT_FILE, decoded)
        if ok then savedMsg = "saved to " .. OUTPUT_FILE end
    end

    local clipMsg = ""
    if type(setclipboard) == "function" then
        local ok = pcall(setclipboard, decoded)
        if ok then clipMsg = " + clipboard copied" end
    end

    status.Text = string.format("OK: %d chars decoded from %d cipher bytes, %d non-printable (%s)%s",
        #decoded, cipherLen or -1, nonPrintable or -1, savedMsg, clipMsg)
    outputBox.Text = decoded:sub(1, 2500)
    print("[ObscuraDecode] Done:", #decoded, "chars")
end)

gui.Parent = guiParent
print("[ObscuraDecode] GUI opened. Paste the obfuscated code in the box, then click Decode.")
