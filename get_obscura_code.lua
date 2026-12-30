-- get_obscura_code.lua
-- Fetches the obfuscated source behind an ObscuraVM loadstring link
-- WITHOUT executing it, then saves it to a file (+ clipboard if available).

local SCRIPT_ID = "5759933126925657945"
local URL = "https://api.obscuravm.com/scripts/" .. SCRIPT_ID
local OUT_FILE = "obscura_" .. SCRIPT_ID .. ".lua"

local function log(...)
    print("[ObscuraDump]", ...)
end

local function tryRequest()
    local req = nil
    local g = nil
    pcall(function() g = getgenv() end)
    if type(g) == "table" then
        req = g.request or g.http_request
    end
    if not req then
        req = http_request or (syn and syn.request) or nil
    end
    if type(req) ~= "function" then return nil end

    local ok, r = pcall(req, {
        Url = URL,
        Method = "GET",
        Headers = {
            ["User-Agent"] = "Roblox/WinInet",
            ["Accept"] = "*/*",
        },
    })
    if not ok or type(r) ~= "table" then return nil end
    if r.Success == false then return nil end
    local body = r.Body or r.body
    if type(body) == "string" and body ~= "" then
        return body
    end
    return nil
end

local function tryHttpGet()
    local ok, res = pcall(function() return game:HttpGet(URL, true) end)
    if ok and type(res) == "string" and res ~= "" then return res end
    local ok2, res2 = pcall(function() return game:HttpGetAsync(URL) end)
    if ok2 and type(res2) == "string" and res2 ~= "" then return res2 end
    return nil
end

local function looksLikeHtml(s)
    if type(s) ~= "string" then return false end
    local head = s:sub(1, 200):lower()
    return head:find("<!doctype", 1, true) ~= nil
        or head:find("<html", 1, true) ~= nil
end

log("Fetching", URL)
local src = nil
for attempt = 1, 3 do
    src = tryRequest() or tryHttpGet()
    if src and not looksLikeHtml(src) then break end
    if src and looksLikeHtml(src) then
        log("Attempt", attempt, "-> got an HTML page (blocked/challenge), retrying...")
        src = nil
    else
        log("Attempt", attempt, "-> empty response, retrying...")
    end
    if task and task.wait then task.wait(1) end
end

if not src then
    warn("[ObscuraDump] FAILED to download the code. The endpoint may require a key/HWID check, or your executor network is blocked. Open this in a browser to see what it returns:", URL)
    return
end

log("Downloaded", #src, "characters")

-- show any URLs embedded in the payload (in case it is only a loader stub)
local shown = 0
for u in src:gmatch("https?://[%w%p]+") do
    if shown < 5 then
        log("Embedded URL:", u)
        shown = shown + 1
    end
end

-- save to file in the executor workspace
local saved = false
if type(writefile) == "function" then
    local ok = pcall(writefile, OUT_FILE, src)
    if ok then
        saved = true
        log("Saved to file:", OUT_FILE)
    end
end
if not saved then
    log("writefile unavailable/failed - output is printed below, copy it manually")
end

-- copy to clipboard when the executor supports it
if type(setclipboard) == "function" then
    local ok = pcall(setclipboard, src)
    if ok then
        log("Copied to clipboard")
    else
        log("Clipboard copy failed (code may be too large)")
    end
end

log("---- BEGIN CODE (first 500 chars) ----")
print(src:sub(1, 500))
log("---- END PREVIEW ----")
log("Done. The code was NOT executed.")
