-- obscura_decoder_gui.lua (v3)
-- GUI Obscura layer-1 decoder with two input methods:
--   1) "Fetch + Decode": downloads the payload from the ObscuraVM link
--      itself (no paste needed), then decodes it.
--   2) "Decode": decodes whatever is pasted in the box.
-- The rolling-key unwrap only removes the outer string layer; the result
-- is the inner VM code, not the original source. Payload is never executed.

local SCRIPT_ID = "5759933126925657945"
local SOURCE_URL = "https://api.obscuravm.com/scripts/" .. SCRIPT_ID
local OUTPUT_FILE = "obscura_decoded_layer1.lua"

local function decodeSource(src)
    local diag = string.format("input %d chars", #src)
    local payloadEscaped = src:match('%("(.-)")')
    local truncated = false
    if not payloadEscaped then
        local tail = src:match('%("(.*)')
        if tail then
            truncated = true
            local lastEnd = nil
            for _, e in tail:gmatch("()\\%d+()") do
                lastEnd = e - 1
            end
            if lastEnd then
                payloadEscaped = tail:sub(1, lastEnd)
            end
        end
    end
    if not payloadEscaped then
        return nil, diag .. " -> ERROR: encoded string not found (paste may be incomplete)"
    end
    diag = diag .. string.format(", payload %d chars%s", #payloadEscaped, truncated and " (TRUNCATED paste recovered)" or "")

    local ls = loadstring or load
    if not ls then
        local g = nil
        pcall(function() g = getgenv() end)
        if type(g) == "table" then ls = g.loadstring end
    end
    if not ls then
        return nil, diag .. " -> ERROR: loadstring/load unavailable in this executor"
    end

    local cipherFn = ls('return "' .. payloadEscaped .. '"')
    if not cipherFn then
        return nil, diag .. " -> ERROR: could not compile the encoded string (paste corrupted?)"
    end
    local okCipher, cipher = pcall(cipherFn)
    if not okCipher or type(cipher) ~= "string" then
        return nil, diag .. " -> ERROR: could not evaluate the encoded string"
    end
    diag = diag .. string.format(", cipher %d bytes", #cipher)

    local seed = tonumber(src:match("local [%w_]+=(%d+) local function")) or 91
    local mult, add = src:match("[%w_]+%*(%d+)%+(%d+)")
    mult = tonumber(mult) or 135
    add = tonumber(add) or 62
    diag = diag .. string.format(", seed %d x%d +%d", seed, mult, add)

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
    local decoded = table.concat(out)
    diag = diag .. string.format(" -> DECODED %d chars, %d non-printable", #decoded, nonPrintable)
    return decoded, diag, nonPrintable, #cipher
end

local function looksLikeHtml(s)
    if type(s) ~= "string" then return false end
    local head = s:sub(1, 300):lower()
    return head:find("<!doctype", 1, true) ~= nil or head:find("<html", 1, true) ~= nil
end

local function withTimeout(seconds, fn)
    local result = nil
    local done = false
    task.spawn(function()
        local ok, res = pcall(fn)
        if ok then result = res end
        done = true
    end)
    local ticks = 0
    local maxTicks = seconds * 10
    while not done and ticks < maxTicks do
        task.wait(0.1)
        ticks = ticks + 1
    end
    if done then return result end
    return nil
end

local function fetchCode(onStatus)
    local function step(msg)
        if onStatus then onStatus(msg) end
    end

    step("Step 1/3: executor request() (max 8s)...")
    local req = nil
    local g = nil
    pcall(function() g = getgenv() end)
    if type(g) == "table" then req = g.request or g.http_request end
    if not req then req = http_request or (syn and syn.request) or nil end
    if type(req) == "function" then
        local body = withTimeout(8, function()
            local ok, r = pcall(req, {
                Url = SOURCE_URL,
                Method = "GET",
                Headers = { ["User-Agent"] = "Roblox/WinInet", ["Accept"] = "*/*" },
            })
            if ok and type(r) == "table" and r.Success ~= false then
                local b = r.Body or r.body
                if type(b) == "string" and b ~= "" and not looksLikeHtml(b) then
                    return b
                end
            end
            return nil
        end)
        if body then return body end
        step("Step 1 failed/timed out. Step 2/3: game:HttpGet (max 8s)...")
    else
        step("No request() in this executor. Step 2/3: game:HttpGet (max 8s)...")
    end

    local got = withTimeout(8, function()
        local ok, res = pcall(function() return game:HttpGet(SOURCE_URL, true) end)
        if ok and type(res) == "string" and res ~= "" and not looksLikeHtml(res) then
            return res
        end
        return nil
    end)
    if got then return got end

    step("Step 2 failed/timed out. Step 3/3: HttpGetAsync (max 8s)...")
    local got2 = withTimeout(8, function()
        local ok, res = pcall(function() return game:HttpGetAsync(SOURCE_URL) end)
        if ok and type(res) == "string" and res ~= "" and not looksLikeHtml(res) then
            return res
        end
        return nil
    end)
    if got2 then return got2 end

    return nil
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
frame.Size = UDim2.new(0, 560, 0, 500)
frame.Position = UDim2.new(0.5, -280, 0.5, -250)
frame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
frame.BorderSizePixel = 0
frame.Active = true
pcall(function() frame.Draggable = true end)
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
inputBox.PlaceholderText = "Paste the obfuscated code here (optional if you use Fetch + Decode)"
inputBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 140)
inputBox.Text = ""
inputBox.ClearTextOnFocus = false
inputBox.TextXAlignment = Enum.TextXAlignment.Left
inputBox.TextYAlignment = Enum.TextYAlignment.Top
inputBox.TextWrapped = true
pcall(function() inputBox.MultiLine = true end)
inputBox.Parent = frame
corner(inputBox, 6)

local function makeButton(name, x, w, color, text)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(0, w, 0, 36)
    b.Position = UDim2.new(0, x, 0, 248)
    b.BackgroundColor3 = color
    b.Font = Enum.Font.GothamBold
    b.TextSize = 15
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Text = text
    b.Parent = frame
    corner(b, 6)
    return b
end

local decodeBtn = makeButton("Decode", 12, 130, Color3.fromRGB(214, 68, 88), "Decode")
local fetchBtn = makeButton("FetchDecode", 150, 190, Color3.fromRGB(50, 110, 200), "Fetch + Decode")

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -24, 0, 44)
status.Position = UDim2.new(0, 12, 0, 292)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 13
status.TextColor3 = Color3.fromRGB(210, 210, 210)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.TextWrapped = true
status.Text = "Ready. Click Fetch + Decode (no paste needed) or paste code then Decode."
status.Parent = frame

local outputBox = Instance.new("TextLabel")
outputBox.Name = "Output"
outputBox.Size = UDim2.new(1, -24, 0, 140)
outputBox.Position = UDim2.new(0, 12, 0, 342)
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

local function finishDecode(decoded, diag)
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
    status.Text = diag .. " | " .. savedMsg .. clipMsg
    outputBox.Text = decoded:sub(1, 2500)
    print("[ObscuraDecode]", diag)
end

local function runDecode(src, sourceLabel)
    if type(src) ~= "string" or #src < 100 then
        status.Text = sourceLabel .. ": nothing to decode (" .. tostring(src and #src or 0) .. " chars). Paste the full code or use Fetch + Decode."
        return
    end
    local decoded, diag = decodeSource(src)
    if not decoded then
        status.Text = diag
        return
    end
    finishDecode(decoded, diag)
end

decodeBtn.MouseButton1Click:Connect(function()
    runDecode(inputBox.Text, "Paste box")
end)

local fetching = false
fetchBtn.MouseButton1Click:Connect(function()
    if fetching then
        status.Text = "Fetch already in progress, wait for it to finish or fail..."
        return
    end
    fetching = true
    status.Text = "Fetching " .. SOURCE_URL .. " ..."
    task.spawn(function()
        local fetched = fetchCode(function(msg)
            status.Text = msg
        end)
        fetching = false
        if not fetched then
            status.Text = "Fetch failed after all 3 methods (request + HttpGet + HttpGetAsync): network blocked, HTML challenge, or server requires key/HWID. Tell me this exact message."
            return
        end
        print("[ObscuraDecode] Fetched", #fetched, "chars")
        runDecode(fetched, "Fetched code")
    end)
end)

gui.Parent = guiParent
print("[ObscuraDecode] GUI v3 opened. Click Fetch + Decode, or paste code and click Decode.")
