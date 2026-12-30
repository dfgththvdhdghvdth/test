-- obscura_layer1_decoder.lua
-- Removes the outer rolling-key string layer used by this Obscura build:
--   state = (state * MULT + ADD) % 256      (seed parsed from the file)
--   plain[i] = (cipher[i] - state) % 256
-- Output is the INNER code passed to loadstring (usually Obscura VM code,
-- not the original source). Nothing is executed from the payload itself.

local INPUT_FILE = "obscura_code.lua"      -- save your pasted obfuscated code here
local OUTPUT_FILE = "obscura_decoded_layer1.lua"

-- OPTION: paste the obfuscated code between the markers below instead of
-- using a file (replace the placeholder text, keep the [==[ ]==] brackets).
local PASTED_CODE = [==[
PASTE_OBFUSCATED_CODE_HERE
]==]

local function fromClipboard()
    local fn = readclipboard or getclipboard
    if type(fn) ~= "function" then return nil end
    local ok, res = pcall(fn)
    if ok and type(res) == "string" and #res > 200 and res:find("loadstring", 1, true) then
        return res
    end
    return nil
end

local function readInput()
    if type(readfile) == "function" then
        local ok, res = pcall(readfile, INPUT_FILE)
        if ok and type(res) == "string" and res ~= "" then
            return res, "file " .. INPUT_FILE
        end
    end
    local clip = fromClipboard()
    if clip then
        return clip, "clipboard"
    end
    if PASTED_CODE and PASTED_CODE ~= "" and not PASTED_CODE:find("PASTE_OBFUSCATED_CODE_HERE", 1, true) then
        return PASTED_CODE, "pasted block"
    end
    return nil, nil
end

local src, origin = readInput()
if not src then
    warn("[ObscuraDecode] No input found. Easiest fix: copy the whole obfuscated code to your clipboard, then run this script again (it reads the clipboard). Alternatives: save it to file '" .. INPUT_FILE .. "' or paste it into PASTED_CODE in this script.")
    return
end
print("[ObscuraDecode] Input from", origin, "-", #src, "chars")

-- payload = the escaped string given to the decoder function, e.g. fn("\167\202...")
local payloadEscaped = src:match('%("(.-)")')
if not payloadEscaped then
    warn("[ObscuraDecode] Could not find the encoded string in the input.")
    return
end
print("[ObscuraDecode] Encoded payload:", #payloadEscaped, "chars (escaped form)")

-- rebuild the raw cipher bytes by evaluating the string literal safely
local ls = loadstring or load
if not ls then
    local g = nil
    pcall(function() g = getgenv() end)
    if type(g) == "table" then ls = g.loadstring end
end
if not ls then
    warn("[ObscuraDecode] loadstring/load unavailable in this executor.")
    return
end
local cipherFn = ls('return "' .. payloadEscaped .. '"')
if not cipherFn then
    warn("[ObscuraDecode] Failed to compile the encoded string literal.")
    return
end
local okCipher, cipher = pcall(cipherFn)
if not okCipher or type(cipher) ~= "string" then
    warn("[ObscuraDecode] Failed to evaluate the encoded string literal.")
    return
end
print("[ObscuraDecode] Cipher bytes:", #cipher)

-- rolling key parameters, parsed from the decoder with sample defaults
local seed = tonumber(src:match("local [%w_]+=(%d+) local function")) or 91
local mult, add = src:match("[%w_]+%*(%d+)%+(%d+)")
mult = tonumber(mult) or 135
add = tonumber(add) or 62
print("[ObscuraDecode] seed =", seed, " mult =", mult, " add =", add)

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
print("[ObscuraDecode] Decoded length:", #decoded, " non-printable bytes:", nonPrintable)
if nonPrintable > #decoded * 0.05 then
    warn("[ObscuraDecode] WARNING: many non-printable bytes - parameters may not match this build. Showing preview anyway.")
end

local saved = false
if type(writefile) == "function" then
    local ok = pcall(writefile, OUTPUT_FILE, decoded)
    if ok then
        saved = true
        print("[ObscuraDecode] Saved to file:", OUTPUT_FILE)
    end
end
if not saved then
    print("[ObscuraDecode] writefile unavailable/failed - use the clipboard copy or the preview below")
end

if type(setclipboard) == "function" then
    local ok = pcall(setclipboard, decoded)
    if ok then
        print("[ObscuraDecode] Copied decoded code to clipboard")
    end
end

print("---- DECODED PREVIEW (first 800 chars) ----")
print(decoded:sub(1, 800))
print("---- END PREVIEW ----")
print("[ObscuraDecode] Done. Paste the decoded output back to continue analysis (VM layer is next).")
