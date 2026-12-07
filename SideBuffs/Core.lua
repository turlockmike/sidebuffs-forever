-- ============================================================================
-- SideBuffs - Core.lua
-- WoW Forever (Interface 16001) safe API wrappers, defaults, and DB management
-- ============================================================================

local addonName, ns = ...

local floor = math.floor
local max   = math.max
local min   = math.min

ns.ADDON_NAME = addonName or "SideBuffs"
ns.VERSION    = "1.0.0"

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

function ns.Clamp(val, lo, hi)
    if val < lo then return lo end
    if val > hi then return hi end
    return val
end

function ns.Round(val)
    return floor(val + 0.5)
end

function ns.FormatShortTime(secs)
    if secs >= 60 then
        return floor(secs / 60) .. "m"
    end
    return tostring(floor(secs + 0.5))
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
    side            = "right",   -- "right" | "left"
    iconSize        = 20,        -- 12..36
    iconSpacing     = 2,         -- 0..16
    offsetX         = 3,
    offsetY         = 0,
    playerOffsetX   = 4,
    playerOffsetY   = 0,
    showOnPlayer    = true,
    clickToCast     = true,
    groupMinMissing = 3,         -- 1..5
    warnSeconds     = 0,         -- 0..1800 (0 = missing only)
    outOfRangeAlpha = 0.45,      -- 0.1..1.0
    thornsMode      = "default", -- "default" | "tanks" | "self" | "everyone" | "off"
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

    if not ns.VALID_SIDES[db.side] then
        db.side = ns.DEFAULTS.side
    end
    if not ns.VALID_THORNS_MODES[db.thornsMode] then
        db.thornsMode = ns.DEFAULTS.thornsMode
    end

    local iconSize = tonumber(db.iconSize)
    db.iconSize = iconSize and ns.Clamp(ns.Round(iconSize), 12, 36) or ns.DEFAULTS.iconSize

    local spacing = tonumber(db.iconSpacing)
    db.iconSpacing = spacing and ns.Clamp(ns.Round(spacing), 0, 16) or ns.DEFAULTS.iconSpacing

    db.offsetX       = tonumber(db.offsetX)       or ns.DEFAULTS.offsetX
    db.offsetY       = tonumber(db.offsetY)       or ns.DEFAULTS.offsetY
    db.playerOffsetX = tonumber(db.playerOffsetX) or ns.DEFAULTS.playerOffsetX
    db.playerOffsetY = tonumber(db.playerOffsetY) or ns.DEFAULTS.playerOffsetY

    local groupMin = tonumber(db.groupMinMissing)
    db.groupMinMissing = groupMin and ns.Clamp(ns.Round(groupMin), 1, 5) or ns.DEFAULTS.groupMinMissing

    local warnSec = tonumber(db.warnSeconds)
    db.warnSeconds = warnSec and ns.Clamp(ns.Round(warnSec), 0, 1800) or ns.DEFAULTS.warnSeconds

    local oorAlpha = tonumber(db.outOfRangeAlpha)
    db.outOfRangeAlpha = oorAlpha and ns.Clamp(oorAlpha, 0.1, 1.0) or ns.DEFAULTS.outOfRangeAlpha

    return db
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

local function tryCheckSpellRange(spellName, unit)
    local res = C_Spell.IsSpellInRange(spellName, unit)
    if res == nil then return nil end
    return (res == true or res == 1)
end

function ns.IsSpellInRangeSafe(spellName, unit)
    if not spellName or not unit or not UnitExists(unit) then return true end
    if UnitIsUnit(unit, "player") then return true end
    if not UnitIsConnected(unit) then return false end
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, inRange = pcall(tryCheckSpellRange, spellName, unit)
        if ok and inRange ~= nil then
            return inRange
        end
    end
    return true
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

local function tryAurasAreSecret()
    local secret = C_Secrets.ShouldAurasBeSecret()
    return secret == true
end

function ns.AurasAreSecret()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(tryAurasAreSecret)
        return ok and secret or false
    end
    return false
end
