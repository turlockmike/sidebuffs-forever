-- ============================================================================
-- SideBuffs - Roster.lua
-- Cached tank detection, raid subgroup mapping, eligibility, and cast rules
-- ============================================================================

local _, ns = ...

local PARTY_UNITS = { "player", "party1", "party2", "party3", "party4" }

local tanksCache = nil
local subgroupCache = nil
local subgroupMembersCache = nil
local playerSubgroup = nil

local subgroupMissingCache = {}

function ns.ForgetRoster()
    tanksCache = nil
    subgroupCache = nil
    subgroupMembersCache = nil
    playerSubgroup = nil
    ns.Wipe(subgroupMissingCache)
end

function ns.ResetSubgroupCounts()
    ns.Wipe(subgroupMissingCache)
end

local function BuildRosterCache()
    if tanksCache then return end

    local tanks = {}
    local subByUnit = {}
    local subMembers = {}
    local mySub = nil

    if IsInRaid and IsInRaid() then
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        for i = 1, count do
            local unit = "raid" .. i
            local _, _, subgroup, _, _, _, _, _, _, role
            if GetRaidRosterInfo then
                _, _, subgroup, _, _, _, _, _, _, role = GetRaidRosterInfo(i)
            end
            if subgroup then
                subByUnit[unit] = subgroup
                local list = subMembers[subgroup]
                if not list then
                    list = {}
                    subMembers[subgroup] = list
                end
                list[#list + 1] = unit
                if UnitIsUnit and UnitIsUnit(unit, "player") then
                    mySub = subgroup
                end
            end
            local assigned = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or nil
            if assigned == "TANK" or role == "MAINTANK" then
                tanks[unit] = true
            end
        end
    else
        for i = 1, #PARTY_UNITS do
            local unit = PARTY_UNITS[i]
            if UnitExists and UnitExists(unit) then
                local assigned = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or nil
                if assigned == "TANK" then
                    tanks[unit] = true
                end
            end
        end
    end

    tanksCache = tanks
    subgroupCache = subByUnit
    subgroupMembersCache = subMembers
    playerSubgroup = mySub
end

function ns.GetTanks()
    BuildRosterCache()
    return tanksCache
end

function ns.GetUnitSubgroup(unit)
    if not (IsInRaid and IsInRaid()) then return nil end
    BuildRosterCache()
    local sg = subgroupCache[unit]
    if sg then return sg end
    if UnitIsUnit and UnitIsUnit(unit, "player") then
        return playerSubgroup
    end
    return nil
end

function ns.UnitIsTank(unit)
    if not unit then return false end
    local tanks = ns.GetTanks()
    if tanks[unit] then return true end
    if UnitIsUnit and UnitIsUnit(unit, "player") then
        for tUnit in pairs(tanks) do
            if UnitIsUnit(tUnit, "player") then
                return true
            end
        end
    end
    return false
end

function ns.EffectiveThornsMode()
    local mode = (ns.db and ns.db.thornsMode) or "default"
    if mode ~= "default" then
        return mode
    end
    local count = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    if count > 0 and next(ns.GetTanks()) ~= nil then
        return "tanks"
    end
    return "self"
end

function ns.UnitHasManaClass(unit)
    if not unit or not UnitClass then return false end
    local ok, _, cls = pcall(UnitClass, unit)
    if not ok or type(cls) ~= "string" then return false end
    return ns.MANA_CLASSES[cls] == true
end

function ns.UnitIsAliveFriendly(unit)
    if not unit then return false end
    if not (UnitExists and UnitExists(unit)) then return false end
    if UnitIsConnected and not UnitIsConnected(unit) then return false end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return false end
    if UnitIsFriend and not UnitIsFriend("player", unit) then return false end
    return true
end

function ns.UnitIsEligibleForBuff(unit, def)
    if not def or not ns.UnitIsAliveFriendly(unit) then
        return false
    end
    if not ns.IsBuffEnabled(def) or not ns.HasKnowableBuff(def) then
        return false
    end

    local filter = def.targetFilter or "all"
    if filter == "all" then
        return true
    elseif filter == "mana" then
        return ns.UnitHasManaClass(unit)
    elseif filter == "thorns" then
        local mode = ns.EffectiveThornsMode()
        if mode == "off" then
            return false
        elseif mode == "everyone" then
            return true
        elseif mode == "self" then
            return UnitIsUnit and UnitIsUnit(unit, "player") or false
        elseif mode == "tanks" then
            return ns.UnitIsTank(unit)
        end
    end
    return false
end

function ns.CountSubgroupMissing(def, subgroup)
    if not def or not subgroup then return 0 end

    local byBuff = subgroupMissingCache[def.id]
    if ns.inRefreshPass and byBuff and byBuff[subgroup] ~= nil then
        return byBuff[subgroup]
    end

    BuildRosterCache()
    local members = subgroupMembersCache and subgroupMembersCache[subgroup]
    local missing = 0

    if members then
        local warnSec = (ns.db and ns.db.warnSeconds) or 0
        for i = 1, #members do
            local u = members[i]
            if ns.UnitIsEligibleForBuff(u, def) then
                local st, rem = ns.GetUnitBuffState(u, def.id)
                if st == "NONE" or (st == "HAS" and warnSec > 0 and rem <= warnSec) then
                    missing = missing + 1
                end
            end
        end
    end

    if ns.inRefreshPass then
        if not byBuff then
            byBuff = {}
            subgroupMissingCache[def.id] = byBuff
        end
        byBuff[subgroup] = missing
    end
    return missing
end

-- Returns primarySpell, iconTexture, secondarySpell (nil if no secondary)
function ns.GetActiveCastSpell(def, unit)
    if not def then return nil, nil, nil end

    if def.groupID and def.knowsGroup and IsInRaid and IsInRaid() then
        local minMissing = (ns.db and ns.db.groupMinMissing) or 3
        local sg = unit and ns.GetUnitSubgroup(unit) or nil
        if sg and ns.CountSubgroupMissing(def, sg) >= minMissing then
            local sec = def.knowsSingle and def.singleName or nil
            return def.groupName, def.groupIcon, sec
        end
        if def.knowsSingle then
            return def.singleName, def.singleIcon, def.groupName
        end
        return def.groupName, def.groupIcon, nil
    end

    if def.knowsSingle then
        return def.singleName, def.singleIcon, nil
    end
    if def.groupID and def.knowsGroup then
        return def.groupName, def.groupIcon, nil
    end
    return def.singleName, def.singleIcon, nil
end
