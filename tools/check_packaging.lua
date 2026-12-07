-- ============================================================================
-- tools/check_packaging.lua
-- Pure Lua 5.1 packaging, syntax, asset, changelog, and workflow validator
-- ============================================================================

local failures = 0
local checks = 0

local function check(cond, msg)
    checks = checks + 1
    if cond then
        io.write("  [PASS] " .. msg .. "\n")
    else
        failures = failures + 1
        io.write("  [FAIL] " .. msg .. "\n")
    end
end

local function readAll(path)
    local f, err = io.open(path, "rb")
    if not f then return nil, err end
    local data = f:read("*a")
    f:close()
    return data
end

local function isPowerOfTwo(n)
    if n < 1 then return false end
    while n > 1 do
        if n % 2 ~= 0 then return false end
        n = n / 2
    end
    return true
end

local function parseSemver(v)
    local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then return nil end
    return tonumber(a), tonumber(b), tonumber(c)
end

local function semverGreater(a, b)
    if a[1] ~= b[1] then return a[1] > b[1] end
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[3] > b[3]
end

print("=== SideBuffs Packaging Check ===")

-- 1. Validate SideBuffs/SideBuffs.toc
local tocPath = "SideBuffs/SideBuffs.toc"
local tocData = readAll(tocPath)
check(tocData ~= nil, "SideBuffs.toc exists and is readable")

local tocVersion = nil
local luaFiles = {}

if tocData then
    local iface = tocData:match("##%s*Interface:%s*(%S+)")
    check(iface == "16001", "TOC Interface is 16001 (got: " .. tostring(iface) .. ")")

    tocVersion = tocData:match("##%s*Version:%s*(%S+)")
    check(tocVersion ~= nil and parseSemver(tocVersion) ~= nil,
        "TOC Version is valid semver (got: " .. tostring(tocVersion) .. ")")
    local expectedVersion = arg and arg[1] or nil
    if expectedVersion then
        check(tocVersion == expectedVersion,
            "TOC Version matches expected " .. expectedVersion .. " (got: " .. tostring(tocVersion) .. ")")
    end

    local sv = tocData:match("##%s*SavedVariablesPerCharacter:%s*(%S+)")
    check(sv == "SideBuffsDB", "TOC SavedVariablesPerCharacter is SideBuffsDB (got: " .. tostring(sv) .. ")")

    local iconTex = tocData:match("##%s*IconTexture:%s*([^\r\n]+)")
    if iconTex then iconTex = iconTex:gsub("%s+$", "") end
    check(iconTex == "Interface\\AddOns\\SideBuffs\\Icon.tga",
        "TOC IconTexture points to SideBuffs\\Icon.tga")

    for line in tocData:gmatch("[^\r\n]+") do
        local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
            if trimmed:match("%.lua$") then
                luaFiles[#luaFiles + 1] = trimmed
            end
        end
    end

    local expectedOrder = {
        "Core.lua",
        "BuffDefs.lua",
        "AuraEngine.lua",
        "Roster.lua",
        "UI.lua",
        "Options.lua",
        "SideBuffs.lua",
    }
    local orderOk = (#luaFiles == #expectedOrder)
    if orderOk then
        for i = 1, #expectedOrder do
            if luaFiles[i] ~= expectedOrder[i] then
                orderOk = false
                break
            end
        end
    end
    check(orderOk, "TOC Lua load order matches expected 7-file architecture")

    for i = 1, #luaFiles do
        local fullPath = "SideBuffs/" .. luaFiles[i]
        local fn, err = loadfile(fullPath)
        check(fn ~= nil, "Lua 5.1 syntax valid: " .. fullPath .. (err and (" (" .. err .. ")") or ""))

        local src = readAll(fullPath) or ""
        local hasLegacyUnitBuff = src:match("[^%w_]UnitBuff%s*%(") ~= nil
        local hasLegacyGetSpellInfo = src:match("[^%w_%.]GetSpellInfo%s*%(") ~= nil
        check(not hasLegacyUnitBuff, fullPath .. " has no legacy UnitBuff() calls")
        check(not hasLegacyGetSpellInfo, fullPath .. " has no bare legacy GetSpellInfo() calls")
    end
end

-- 2. Validate SideBuffs/Icon.tga
local tgaPath = "SideBuffs/Icon.tga"
local tgaData = readAll(tgaPath)
check(tgaData ~= nil and #tgaData >= 18, "SideBuffs/Icon.tga exists and has TGA header")

if tgaData and #tgaData >= 18 then
    local idLen = string.byte(tgaData, 1)
    local cmapType = string.byte(tgaData, 2)
    local imgType = string.byte(tgaData, 3)
    local width = string.byte(tgaData, 13) + string.byte(tgaData, 14) * 256
    local height = string.byte(tgaData, 15) + string.byte(tgaData, 16) * 256
    local bpp = string.byte(tgaData, 17)

    check(cmapType == 0, "Icon.tga has no color map (type 0)")
    check(imgType == 2, "Icon.tga is uncompressed true-color TGA (image type 2)")
    check(bpp == 32, "Icon.tga is 32-bit RGBA (got " .. tostring(bpp) .. " bpp)")
    check(width == height and isPowerOfTwo(width),
        "Icon.tga has square power-of-two dimensions (" .. width .. "x" .. height .. ")")
    local minBytes = 18 + idLen + width * height * 4
    check(#tgaData >= minBytes,
        "Icon.tga byte size valid (" .. #tgaData .. " >= " .. minBytes .. ")")
end

-- 3. Validate CHANGELOG.md
local clData = readAll("CHANGELOG.md")
check(clData ~= nil, "CHANGELOG.md exists")

if clData then
    local versions = {}
    for ver in clData:gmatch("\n##%s+(%d+%.%d+%.%d+)") do
        versions[#versions + 1] = ver
    end
    -- Also check if file starts with ## x.y.z on line 1
    local firstLineVer = clData:match("^##%s+(%d+%.%d+%.%d+)")
    if firstLineVer then
        table.insert(versions, 1, firstLineVer)
    end

    check(#versions >= 1, "CHANGELOG.md contains at least one semver heading")
    if #versions >= 1 and tocVersion then
        check(versions[1] == tocVersion,
            "CHANGELOG.md top version (" .. tostring(versions[1]) .. ") matches TOC (" .. tostring(tocVersion) .. ")")
    end

    local descending = true
    for i = 2, #versions do
        local prev = { parseSemver(versions[i - 1]) }
        local cur  = { parseSemver(versions[i]) }
        if not semverGreater(prev, cur) then
            descending = false
            break
        end
    end
    check(descending, "CHANGELOG.md versions are strictly newest-first")

    -- Strip fenced code blocks and inline backticks before checking for unescaped <tag>
    local stripped = clData:gsub("```.-```", "")
    stripped = stripped:gsub("`[^`\r\n]*`", "")
    local unescapedTag = stripped:match("<[A-Za-z][^>\r\n]*>")
    check(unescapedTag == nil,
        "CHANGELOG.md has no unescaped <tag> outside backticks"
        .. (unescapedTag and (" (found: " .. unescapedTag .. ")") or ""))
end

-- 4. Validate .github/workflows/release.yml and ci.yml
local relData = readAll(".github/workflows/release.yml")
check(relData ~= nil, ".github/workflows/release.yml exists")
if relData then
    check(relData:find("%-%-form%-string") ~= nil,
        "release.yml uses --form-string for CurseForge metadata upload")
    check(relData:find('"relations"') == nil and relData:find("relations:") == nil,
        "release.yml omits CurseForge relations (standalone addon)")
    check(relData:find("check_packaging%.lua") ~= nil and relData:find("test_sidebuffs%.lua") ~= nil,
        "release.yml runs both check_packaging.lua and test_sidebuffs.lua")

    local hasSecretInIf = false
    for line in relData:gmatch("[^\r\n]+") do
        if line:match("^%s*if:%s*.*secrets%.") then
            hasSecretInIf = true
            break
        end
    end
    check(not hasSecretInIf,
        "release.yml never references secrets.* inside a step if: condition")
end

local ciData = readAll(".github/workflows/ci.yml")
check(ciData ~= nil, ".github/workflows/ci.yml exists")
if ciData then
    check(ciData:find("lua5%.1%s+tools/check_packaging%.lua") ~= nil,
        "ci.yml runs lua5.1 tools/check_packaging.lua")
    check(ciData:find("lua5%.1%s+tools/test_sidebuffs%.lua") ~= nil,
        "ci.yml runs lua5.1 tools/test_sidebuffs.lua")
end

check(readAll("LICENSE") ~= nil, "LICENSE exists")
check(readAll("README.md") ~= nil, "README.md exists")

print(string.format("\nSummary: %d checks, %d failed.", checks, failures))
if failures > 0 then
    os.exit(1)
end
