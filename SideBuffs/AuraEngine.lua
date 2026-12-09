-- ============================================================================
-- SideBuffs - AuraEngine.lua
-- Single-pass secret-safe aura scanner with GUID-keyed combat secrecy cache,
-- death invalidation, and per-refresh-pass unit memoization.
-- ============================================================================

local _, ns = ...

local max  = math.max
local huge = math.huge

-- All C_UnitAuras reads AND field accesses / comparisons run inside pcall so
-- WoW Forever 1.60.1 secret values never throw unhandled Lua errors or escape.
local function tryMatchAura(getter, names, ...)
    local aura = getter(...)
    if issecretvalue and issecretvalue(aura) then
        error("secret aura")
    end
    if not aura then return "EMPTY" end

    local nm = aura.name
    if issecretvalue and issecretvalue(nm) then
        error("secret aura.name")
    end
    local matched = nil
    for i = 1, #names do
        local candidate = names[i]
        if candidate and nm == candidate then
            matched = candidate
            break
        end
    end
    if not matched then return "MISS" end

    local exp = aura.expirationTime
    if issecretvalue and issecretvalue(exp) then
        error("secret aura.expirationTime")
    end
    if exp == nil then exp = 0 end
    if type(exp) ~= "number" or exp ~= exp then
        error("invalid expirationTime")
    end

    local dur = aura.duration
    if issecretvalue and issecretvalue(dur) then
        error("secret aura.duration")
    end
    if type(dur) ~= "number" or dur ~= dur or dur < 0 then
        dur = 0
    end

    local rem
    if exp == 0 then
        rem = huge
    else
        rem = max(0, exp - GetTime())
        if type(rem) ~= "number" or rem ~= rem then
            error("invalid remaining time")
        end
    end
    return "HIT", rem, exp, matched, dur
end

local function matchAura(getter, names, ...)
    local ok, st, rem, exp, matched, dur = pcall(tryMatchAura, getter, names, ...)
    if not ok then return "BLOCKED" end
    return st, rem, exp, matched, dur
end

-- GUID-keyed combat secrecy cache: auraCache[guid] = { _seen = t, [buffId] = exp|false }
local auraCache = {}
local auraCacheCount = 0
local lastPruneTime = 0

local DEFAULT_CACHE_MAX_AGE     = 1800 -- 30 minutes
local DEFAULT_CACHE_MAX_ENTRIES = 200

-- Per-pass memoization tables wiped at BeginAuraPass / EndAuraPass
local inPass = false
local passMemoByUnit = {}
local passMemoByGuid = {}

function ns.PruneAuraCache(maxAge, maxEntries)
    maxAge     = maxAge     or DEFAULT_CACHE_MAX_AGE
    maxEntries = maxEntries or DEFAULT_CACHE_MAX_ENTRIES
    local now  = GetTime()
    lastPruneTime = now

    local cutoff = now - maxAge
    local remaining = 0
    for guid, entry in pairs(auraCache) do
        local seen = entry._seen or 0
        if seen < cutoff then
            auraCache[guid] = nil
        else
            remaining = remaining + 1
        end
    end
    auraCacheCount = remaining

    if auraCacheCount > maxEntries then
        local keys = {}
        for guid, entry in pairs(auraCache) do
            keys[#keys + 1] = { guid = guid, seen = entry._seen or 0 }
        end
        table.sort(keys, function(a, b) return a.seen < b.seen end)
        local toDrop = auraCacheCount - maxEntries
        for i = 1, toDrop do
            auraCache[keys[i].guid] = nil
            auraCacheCount = auraCacheCount - 1
        end
    end
end

function ns.ClearAuraCache()
    ns.Wipe(auraCache)
    auraCacheCount = 0
    lastPruneTime = 0
end

function ns.GetAuraCacheSize()
    return auraCacheCount
end

-- Marks all tracked buffs as absent for a dead unit so a mid-combat Battle-Rez
-- immediately surfaces missing buffs even while C_UnitAuras is secret.
function ns.MarkUnitDeadInCache(unit)
    if not unit then return end
    local guid = ns.SafeUnitGUID(unit)
    if not guid then return end

    local now = GetTime()
    local cache = auraCache[guid]
    if not cache then
        cache = { _seen = now }
        auraCache[guid] = cache
        auraCacheCount = auraCacheCount + 1
    else
        cache._seen = now
    end

    local activeBuffs = ns.activeBuffs
    for i = 1, #activeBuffs do
        cache[activeBuffs[i].id] = false
    end

    if inPass then
        passMemoByUnit[unit] = nil
        passMemoByGuid[guid] = nil
    end
end

function ns.BeginAuraPass()
    inPass = true
    ns.Wipe(passMemoByUnit)
    ns.Wipe(passMemoByGuid)

    local now = GetTime()
    if auraCacheCount > 100 and (now - lastPruneTime) >= 60 then
        ns.PruneAuraCache()
    end
end

function ns.EndAuraPass()
    inPass = false
    ns.Wipe(passMemoByUnit)
    ns.Wipe(passMemoByGuid)
end

-- Scans all active enabled/known class buffs on `unit` in at most ONE index walk.
-- Returns a table keyed by buffId: result[buffId] = { status = "HAS"|"NONE"|"UNKNOWN", rem = number }.
function ns.ScanUnit(unit)
    if not unit or not UnitExists(unit) then
        return nil
    end

    if inPass and passMemoByUnit[unit] then
        return passMemoByUnit[unit]
    end

    local guid = ns.SafeUnitGUID(unit)
    if inPass and guid and passMemoByGuid[guid] then
        passMemoByUnit[unit] = passMemoByGuid[guid]
        return passMemoByGuid[guid]
    end

    local wanted = {}
    local wantedById = {}
    local activeBuffs = ns.activeBuffs
    for i = 1, #activeBuffs do
        local def = activeBuffs[i]
        if ns.IsBuffEnabled(def) and ns.HasKnowableBuff(def) then
            wanted[#wanted + 1] = def
            wantedById[def.id] = true
        end
    end

    local result = {}
    if #wanted == 0 then
        if inPass then
            passMemoByUnit[unit] = result
            if guid then passMemoByGuid[guid] = result end
        end
        return result
    end

    local hits = {}
    local hitCount = 0
    local blocked = false
    local sawAny = false

    -- 1) Fast path: GetAuraDataBySpellName per wanted buff
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        for i = 1, #wanted do
            local def = wanted[i]
            local names = def.matchNames
            for j = 1, #names do
                local nm = names[j]
                if nm then
                    local st, rem, exp, _, dur = matchAura(
                        C_UnitAuras.GetAuraDataBySpellName, names, unit, nm, "HELPFUL"
                    )
                    if st == "HIT" then
                        hits[def.id] = { rem = rem, exp = exp, dur = dur }
                        hitCount = hitCount + 1
                        break
                    elseif st == "BLOCKED" then
                        blocked = true
                    end
                end
            end
        end
    end

    -- 2) Single-pass index walk confirmation across ALL active class match names
    if hitCount < #wanted then
        local byIndex = C_UnitAuras and (C_UnitAuras.GetAuraDataByIndex or C_UnitAuras.GetBuffDataByIndex)
        if not byIndex then
            blocked = true
        else
            local walkBlocked = false
            local allNames = ns.allMatchNames
            local nameToId = ns.nameToBuffId
            for i = 1, 40 do
                local st, rem, exp, matched, dur = matchAura(byIndex, allNames, unit, i, "HELPFUL")
                if st == "BLOCKED" then
                    walkBlocked = true
                    break
                elseif st == "EMPTY" then
                    break
                end
                sawAny = true
                if st == "HIT" and matched then
                    local bid = nameToId[matched]
                    if bid and wantedById[bid] and not hits[bid] then
                        hits[bid] = { rem = rem, exp = exp, dur = dur }
                        hitCount = hitCount + 1
                    end
                end
            end
            blocked = walkBlocked or (blocked and not sawAny) or (not sawAny and ns.AurasAreSecret())
        end
    end

    -- 3) Resolve final status per wanted buff, updating or falling back to GUID secrecy cache
    local now = GetTime()
    local cache = guid and auraCache[guid] or nil
    if guid then
        if not cache then
            cache = { _seen = now }
            auraCache[guid] = cache
            auraCacheCount = auraCacheCount + 1
        else
            cache._seen = now
        end
    end

    for i = 1, #wanted do
        local def = wanted[i]
        local bid = def.id
        local hit = hits[bid]

        if hit then
            result[bid] = { status = "HAS", rem = hit.rem, dur = hit.dur or 0 }
            if cache then cache[bid] = { exp = hit.exp, dur = hit.dur or 0 } end
        elseif not blocked then
            result[bid] = { status = "NONE", rem = 0, dur = 0 }
            if cache then cache[bid] = false end
        else
            local cachedEntry = cache and cache[bid]
            local cachedExp, cachedDur
            if type(cachedEntry) == "table" then
                cachedExp = cachedEntry.exp
                cachedDur = cachedEntry.dur or 0
            else
                cachedExp = cachedEntry
                cachedDur = 0
            end

            if cachedExp == false then
                result[bid] = { status = "NONE", rem = 0, dur = 0 }
            elseif type(cachedExp) == "number" then
                if cachedExp == 0 then
                    result[bid] = { status = "HAS", rem = huge, dur = cachedDur }
                elseif cachedExp > now then
                    result[bid] = { status = "HAS", rem = cachedExp - now, dur = cachedDur }
                else
                    result[bid] = { status = "NONE", rem = 0, dur = 0 }
                end
            else
                result[bid] = { status = "UNKNOWN", rem = 0, dur = 0 }
            end
        end
    end

    if inPass then
        passMemoByUnit[unit] = result
        if guid then passMemoByGuid[guid] = result end
    end
    return result
end

function ns.GetUnitBuffState(unit, buffId)
    local scanned = ns.ScanUnit(unit)
    local entry = scanned and scanned[buffId]
    if not entry then
        return "UNKNOWN", 0, 0
    end
    return entry.status, entry.rem, entry.dur or 0
end
