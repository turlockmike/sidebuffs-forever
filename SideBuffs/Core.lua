-- ============================================================================
-- SideBuffs - Core.lua
-- WoW Forever (Interface 16001) safe API wrappers, defaults, and DB management
-- ============================================================================

local addonName, ns = ...

local floor = math.floor
local max   = math.max
local huge  = math.huge

ns.ADDON_NAME = addonName or "SideBuffs"

local function ReadTOCVersion()
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, ver = pcall(C_AddOns.GetAddOnMetadata, ns.ADDON_NAME, "Version")
        if ok and type(ver) == "string" and ver ~= "" then
            return ver
        end
    end
    return "1.2.0"
end

ns.VERSION = ReadTOCVersion()

-- ─── Pure Lua 5.1 Helpers ────────────────────────────────────────────────────

function ns.Wipe(tbl)
    if type(tbl) ~= "table" then return tbl end
    if type(wipe) == "function" then
        return wipe(tbl)
    end
    for k in pairs(tbl) do
        tbl[k] = nil
    end
    return tbl
end

function ns.Trim(s)
    if type(s) ~= "string" then return "" end
    if type(strtrim) == "function" then
        return strtrim(s)
    end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function ns.IsFiniteNumber(val)
    return type(val) == "number" and val == val and val ~= huge and val ~= -huge
end

function ns.Clamp(val, lo, hi)
    if not ns.IsFiniteNumber(val) then
        return lo
    end
    if val < lo then return lo end
    if val > hi then return hi end
    return val
end

function ns.Round(val)
    if not ns.IsFiniteNumber(val) then return 0 end
    return floor(val + 0.5)
end

function ns.FormatShortTime(secs)
    if not ns.IsFiniteNumber(secs) then return "0" end
    local rounded = floor(secs + 0.5)
    if rounded >= 60 then
        return floor(rounded / 60) .. "m"
    end
    return tostring(max(0, rounded))
end

function ns.Say(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[SideBuffs]|r " .. tostring(msg))
    end
end

function ns.IsValidUnitToken(unit)
    if type(unit) ~= "string" then return false end
    return unit == "player"
        or unit:match("^party%d+$") ~= nil
        or unit:match("^raid%d+$") ~= nil
end

-- ─── SavedVariables Defaults & Validation ────────────────────────────────────

ns.DEFAULTS = {
    enabled         = true,
    placement       = "auto",        -- "auto" | "inside" | "side"
    insideAnchor    = "BOTTOMRIGHT", -- "BOTTOMRIGHT" | "BOTTOMLEFT" | "TOPRIGHT"
    side            = "right",       -- "right" | "left"
    iconSize        = 20,            -- 12..36 (side / party / solo)
    raidIconSize    = 16,            -- 10..32 (inside raid frames)
    iconSpacing     = 2,             -- 0..16
    offsetX         = 3,             -- -200..200
    offsetY         = 0,             -- -200..200
    insideOffsetX   = 2,             -- -200..200
    insideOffsetY   = 2,             -- -200..200
    playerOffsetX   = 4,             -- -200..200
    playerOffsetY   = 0,             -- -200..200
    showOnPlayer    = true,
    clickToCast     = true,
    groupMinMissing = 3,             -- 1..5
    warnPercent     = 10,            -- 0..50 (0 = off)
    warnSeconds     = 0,             -- 0..1800 (0 = off)
    expiringAlpha   = 0.65,          -- 0.2..1.0
    outOfRangeAlpha = 0.45,          -- 0.1..1.0
    thornsMode      = "default",     -- "default" | "tanks" | "self" | "everyone" | "off"
    mageArmor       = "auto",        -- "auto" | "molten" | "mage" | "ice" | "frost"
}

ns.VALID_PLACEMENTS = {
    auto   = true,
    inside = true,
    side   = true,
}

ns.VALID_INSIDE_ANCHORS = {
    BOTTOMRIGHT = true,
    BOTTOMLEFT  = true,
    TOPRIGHT    = true,
}

ns.VALID_SIDES = {
    right = true,
    left  = true,
}

ns.VALID_THORNS_MODES = {
    default  = true,
    tanks    = true,
    self     = true,
    everyone = true,
    off      = true,
}

ns.VALID_MAGE_ARMORS = {
    auto   = true,
    molten = true,
    mage   = true,
    ice    = true,
    frost  = true,
}

local function SanitizeOffset(raw, fallback)
    local n = tonumber(raw)
    if not ns.IsFiniteNumber(n) then return fallback end
    return ns.Clamp(ns.Round(n), -200, 200)
end

local function SanitizeDB(db)
    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            db[k] = v
        end
    end

    if type(db.buffs) ~= "table" then
        db.buffs = {}
    end

    db.enabled      = (db.enabled == true)
    db.showOnPlayer = (db.showOnPlayer == true)
    db.clickToCast  = (db.clickToCast == true)

    if not ns.VALID_PLACEMENTS[db.placement] then
        db.placement = ns.DEFAULTS.placement
    end
    if not ns.VALID_INSIDE_ANCHORS[db.insideAnchor] then
        db.insideAnchor = ns.DEFAULTS.insideAnchor
    end
    if not ns.VALID_SIDES[db.side] then
        db.side = ns.DEFAULTS.side
    end
    if not ns.VALID_THORNS_MODES[db.thornsMode] then
        db.thornsMode = ns.DEFAULTS.thornsMode
    end
    if not ns.VALID_MAGE_ARMORS[db.mageArmor] then
        db.mageArmor = ns.DEFAULTS.mageArmor
    end

    local iconSize = tonumber(db.iconSize)
    db.iconSize = ns.IsFiniteNumber(iconSize) and ns.Clamp(ns.Round(iconSize), 12, 36) or ns.DEFAULTS.iconSize

    local raidIconSize = tonumber(db.raidIconSize)
    db.raidIconSize = ns.IsFiniteNumber(raidIconSize) and ns.Clamp(ns.Round(raidIconSize), 10, 32) or ns.DEFAULTS.raidIconSize

    local spacing = tonumber(db.iconSpacing)
    db.iconSpacing = ns.IsFiniteNumber(spacing) and ns.Clamp(ns.Round(spacing), 0, 16) or ns.DEFAULTS.iconSpacing

    db.offsetX       = SanitizeOffset(db.offsetX,       ns.DEFAULTS.offsetX)
    db.offsetY       = SanitizeOffset(db.offsetY,       ns.DEFAULTS.offsetY)
    db.insideOffsetX = SanitizeOffset(db.insideOffsetX, ns.DEFAULTS.insideOffsetX)
    db.insideOffsetY = SanitizeOffset(db.insideOffsetY, ns.DEFAULTS.insideOffsetY)
    db.playerOffsetX = SanitizeOffset(db.playerOffsetX, ns.DEFAULTS.playerOffsetX)
    db.playerOffsetY = SanitizeOffset(db.playerOffsetY, ns.DEFAULTS.playerOffsetY)

    local groupMin = tonumber(db.groupMinMissing)
    db.groupMinMissing = ns.IsFiniteNumber(groupMin) and ns.Clamp(ns.Round(groupMin), 1, 5) or ns.DEFAULTS.groupMinMissing

    local warnPct = tonumber(db.warnPercent)
    db.warnPercent = ns.IsFiniteNumber(warnPct) and ns.Clamp(ns.Round(warnPct), 0, 50) or ns.DEFAULTS.warnPercent

    local warnSec = tonumber(db.warnSeconds)
    db.warnSeconds = ns.IsFiniteNumber(warnSec) and ns.Clamp(ns.Round(warnSec), 0, 1800) or ns.DEFAULTS.warnSeconds

    local expAlpha = tonumber(db.expiringAlpha)
    db.expiringAlpha = ns.IsFiniteNumber(expAlpha) and ns.Clamp(expAlpha, 0.2, 1.0) or ns.DEFAULTS.expiringAlpha

    local oorAlpha = tonumber(db.outOfRangeAlpha)
    db.outOfRangeAlpha = ns.IsFiniteNumber(oorAlpha) and ns.Clamp(oorAlpha, 0.1, 1.0) or ns.DEFAULTS.outOfRangeAlpha

    return db
end

function ns.IsBuffExpiring(status, rem, dur)
    if status ~= "HAS" or not ns.IsFiniteNumber(rem) then
        return false
    end
    local db = ns.db or ns.DEFAULTS
    local warnPct = db.warnPercent or 0
    if warnPct > 0 and ns.IsFiniteNumber(dur) and dur > 0 and (rem / dur) <= (warnPct / 100) then
        return true
    end
    local warnSec = db.warnSeconds or 0
    if warnSec > 0 and rem <= warnSec then
        return true
    end
    return false
end

function ns.EnsureDB()
    if type(SideBuffsDB) ~= "table" then
        SideBuffsDB = {}
    end
    ns.db = SanitizeDB(SideBuffsDB)
    return ns.db
end

function ns.ResetDB()
    if type(SideBuffsDB) ~= "table" then
        SideBuffsDB = {}
    end
    for k, v in pairs(ns.DEFAULTS) do
        SideBuffsDB[k] = v
    end
    if type(SideBuffsDB.buffs) ~= "table" then
        SideBuffsDB.buffs = {}
    else
        ns.Wipe(SideBuffsDB.buffs)
    end
    ns.db = SanitizeDB(SideBuffsDB)
    return ns.db
end

-- ─── WoW Forever 1.60.1 Safe API Wrappers ────────────────────────────────────

function ns.SafeRegisterEvents(frame, ...)
    if not frame or not frame.RegisterEvent then return end
    for i = 1, select("#", ...) do
        local ev = select(i, ...)
        pcall(frame.RegisterEvent, frame, ev)
    end
end

local function GetPlayerSpellBank()
    return Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
end

function ns.SafeSpellInfo(spellID)
    if not spellID or not C_Spell or not C_Spell.GetSpellInfo then
        return nil
    end
    local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
    if ok and type(info) == "table" then
        return info
    end
    return nil
end

function ns.KnowsSpell(spellID)
    if not spellID or not C_SpellBook then return false end
    local bank = GetPlayerSpellBank()
    if C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID, bank)
        if ok and known then return true end
    end
    if C_SpellBook.IsSpellInSpellBook then
        local ok, inBook = pcall(C_SpellBook.IsSpellInSpellBook, spellID, bank, false)
        if ok and inBook then return true end
    end
    if C_SpellBook.IsSpellKnownOrInSpellBook then
        local ok, known = pcall(C_SpellBook.IsSpellKnownOrInSpellBook, spellID)
        if ok and known then return true end
    end
    return false
end

local function tryCheckSpellRange(spellRef, unit)
    local res = C_Spell.IsSpellInRange(spellRef, unit)
    if issecretvalue and issecretvalue(res) then return nil end
    if res == nil then return nil end
    return (res == true or res == 1)
end

local function tryUnitIsVisible(unit)
    local vis = UnitIsVisible(unit)
    if issecretvalue and issecretvalue(vis) then return nil end
    if vis == nil then return nil end
    return (vis == true or vis == 1)
end

local function tryUnitInRange(unit)
    local inRange, checkedRange = UnitInRange(unit)
    if issecretvalue and (issecretvalue(inRange) or issecretvalue(checkedRange)) then
        return nil
    end
    if (checkedRange == true or checkedRange == 1) and inRange ~= nil then
        return (inRange == true or inRange == 1)
    end
    return nil
end

local function tryFrameIsDimmed(frame)
    if not frame or not frame.GetAlpha then return nil end
    local alpha = frame:GetAlpha()
    if issecretvalue and issecretvalue(alpha) then return nil end
    if not ns.IsFiniteNumber(alpha) then return nil end
    return alpha < 0.80
end

function ns.CheckUnitInRange(unit, primarySpellRef, fallbackSpellRef, blizzFrame)
    if not unit or not (UnitExists and UnitExists(unit)) then return true end
    if UnitIsUnit and UnitIsUnit(unit, "player") then return true end
    if UnitIsConnected and not UnitIsConnected(unit) then return false end

    if UnitIsVisible then
        local ok, vis = pcall(tryUnitIsVisible, unit)
        if ok and vis == false then
            return false
        end
    end

    if C_Spell and C_Spell.IsSpellInRange then
        if primarySpellRef then
            local ok, inRange = pcall(tryCheckSpellRange, primarySpellRef, unit)
            if ok and inRange ~= nil then
                return inRange
            end
        end
        if fallbackSpellRef and fallbackSpellRef ~= primarySpellRef then
            local ok, inRange = pcall(tryCheckSpellRange, fallbackSpellRef, unit)
            if ok and inRange ~= nil then
                return inRange
            end
        end
    end

    if UnitInRange then
        local ok, inRange = pcall(tryUnitInRange, unit)
        if ok and inRange ~= nil then
            return inRange
        end
    end

    if blizzFrame then
        local ok, dimmed = pcall(tryFrameIsDimmed, blizzFrame)
        if ok and dimmed == true then
            return false
        end
    end

    return true
end

function ns.IsSpellInRangeSafe(spellRef, unit, fallbackSpellRef)
    return ns.CheckUnitInRange(unit, spellRef, fallbackSpellRef, nil)
end

local function tryGetItemCount(itemID)
    local count
    if C_Item and C_Item.GetItemCount then
        count = C_Item.GetItemCount(itemID)
    elseif GetItemCount then
        count = GetItemCount(itemID)
    else
        return nil
    end
    if issecretvalue and issecretvalue(count) then
        return nil
    end
    if ns.IsFiniteNumber(count) then
        return count
    end
    return nil
end

function ns.GetItemCountSafe(itemID)
    if not itemID then return 0 end
    local ok, count = pcall(tryGetItemCount, itemID)
    if ok and type(count) == "number" then
        return count
    end
    return 0
end

local function tryGetItemName(itemID)
    if C_Item and C_Item.GetItemNameByID then
        local nm = C_Item.GetItemNameByID(itemID)
        if type(nm) == "string" and nm ~= "" then return nm end
    end
    if C_Item and C_Item.GetItemInfo then
        local nm = C_Item.GetItemInfo(itemID)
        if type(nm) == "string" and nm ~= "" then return nm end
    end
    return nil
end

function ns.SafeItemName(itemID, fallback)
    if itemID then
        local ok, nm = pcall(tryGetItemName, itemID)
        if ok and type(nm) == "string" and nm ~= "" then
            return nm
        end
    end
    return fallback or "reagent"
end

local function tryGetUnitGUID(unit)
    local guid = UnitGUID(unit)
    if issecretvalue and issecretvalue(guid) then
        return nil
    end
    if type(guid) == "string" and guid ~= "" then
        return guid
    end
    return nil
end

function ns.SafeUnitGUID(unit)
    if not unit then return nil end
    local ok, guid = pcall(tryGetUnitGUID, unit)
    if ok and type(guid) == "string" then
        return guid
    end
    return nil
end

local function tryGetUnitLevel(unit)
    local lvl = UnitLevel(unit)
    if issecretvalue and issecretvalue(lvl) then
        return nil
    end
    if ns.IsFiniteNumber(lvl) and lvl > 0 then
        return lvl
    end
    return nil
end

function ns.SafeUnitLevel(unit)
    if not unit or not UnitLevel then return nil end
    local ok, lvl = pcall(tryGetUnitLevel, unit)
    if ok and type(lvl) == "number" and lvl > 0 then
        return lvl
    end
    return nil
end

local function tryAurasAreSecret()
    local secret = C_Secrets.ShouldAurasBeSecret()
    if issecretvalue and issecretvalue(secret) then return false end
    return secret == true
end

function ns.AurasAreSecret()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(tryAurasAreSecret)
        return ok and secret or false
    end
    return false
end
