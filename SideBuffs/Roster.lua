-- ============================================================================
-- SideBuffs - Roster.lua
-- Cached tank detection, raid subgroup mapping, eligibility, level downranking,
-- reagent checks, and single/group cast selection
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

local function tryUnitHasManaClass(unit)
    local _, cls = UnitClass(unit)
    if issecretvalue and issecretvalue(cls) then
        return false
    end
    if type(cls) ~= "string" then
        return false
    end
    return ns.MANA_CLASSES[cls] == true
end

function ns.UnitHasManaClass(unit)
    if not unit or not UnitClass then return false end
    local ok, isMana = pcall(tryUnitHasManaClass, unit)
    return ok and (isMana == true) or false
end

function ns.UnitIsAliveFriendly(unit)
    if not unit then return false end
    if not (UnitExists and UnitExists(unit)) then return false end
    if UnitIsConnected and not UnitIsConnected(unit) then return false end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return false end
    if UnitIsFriend and not UnitIsFriend("player", unit) then return false end
    return true
end

local function MinKnownTargetLevel(def)
    local minLvl = def.minSingleTargetLevel
    if def.minGroupTargetLevel and (not minLvl or def.minGroupTargetLevel < minLvl) then
        minLvl = def.minGroupTargetLevel
    end
    return minLvl
end

function ns.UnitIsEligibleForBuff(unit, def)
    if not def or not ns.UnitIsAliveFriendly(unit) then
        return false
    end
    if not ns.IsBuffEnabled(def) or not ns.HasKnowableBuff(def) then
        return false
    end

    local targetLevel = ns.SafeUnitLevel(unit)
    local minLvl = MinKnownTargetLevel(def)
    if targetLevel and minLvl and targetLevel < minLvl then
        return false
    end

    local filter = def.targetFilter or "all"
    if filter == "all" then
        return true
    elseif filter == "mana" then
        return ns.UnitHasManaClass(unit)
    elseif filter == "self" then
        return UnitIsUnit and UnitIsUnit(unit, "player") or false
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
    if not def or not subgroup then return 0, 0 end

    local byBuff = subgroupMissingCache[def.id]
    if ns.inRefreshPass and byBuff and byBuff[subgroup] ~= nil then
        local cached = byBuff[subgroup]
        return cached.total, cached.inRange
    end

    BuildRosterCache()
    local members = subgroupMembersCache and subgroupMembersCache[subgroup]
    local totalMissing = 0
    local inRangeMissing = 0
    local rangeRef = (def.maxSingleRank and def.maxSingleRank.id) or def.singleID or def.singleName

    if members then
        for i = 1, #members do
            local u = members[i]
            if ns.UnitIsEligibleForBuff(u, def) then
                local st, rem, dur = ns.GetUnitBuffState(u, def.id)
                if st == "NONE" or ns.IsBuffExpiring(st, rem, dur) then
                    totalMissing = totalMissing + 1
                    if ns.CheckUnitInRange(u, rangeRef, def.singleName, nil) then
                        inRangeMissing = inRangeMissing + 1
                    end
                end
            end
        end
    end

    if ns.inRefreshPass then
        if not byBuff then
            byBuff = {}
            subgroupMissingCache[def.id] = byBuff
        end
        byBuff[subgroup] = { total = totalMissing, inRange = inRangeMissing }
    end
    return totalMissing, inRangeMissing
end

-- ─── Rank Selection (Target-Level Downranking & Reagent Checking) ────────────

local function PickSingleRank(def, targetLevel)
    local ranks = def.knownSingleRanks
    if not ranks or #ranks == 0 then return nil end
    for i = #ranks, 1, -1 do
        local r = ranks[i]
        if not targetLevel or r.minLevel <= targetLevel then
            return r
        end
    end
    return nil
end

local function PickGroupRank(def, targetLevel)
    local ranks = def.knownGroupRanks
    if not ranks or #ranks == 0 then return nil, nil end

    local bestLevelRank = nil
    for i = #ranks, 1, -1 do
        local r = ranks[i]
        if not targetLevel or r.minLevel <= targetLevel then
            if not bestLevelRank then
                bestLevelRank = r
            end
            if not r.reagentID or ns.GetItemCountSafe(r.reagentID) > 0 then
                return r, nil
            end
        end
    end

    if bestLevelRank and bestLevelRank.reagentID then
        local rName = ns.SafeItemName(bestLevelRank.reagentID, bestLevelRank.reagentName)
        return nil, ("Group buff skipped: 0 " .. rName)
    end
    return nil, nil
end

-- Max known rank binds localized spell name; downranks bind numeric spellID
-- so WoW Forever casts the exact rank cleanly regardless of client locale.
local function FormatRankBinding(spellName, rankObj, maxRankObj)
    if not rankObj then return nil, nil end
    if maxRankObj and rankObj.id == maxRankObj.id then
        return spellName, spellName
    end
    return rankObj.id, string.format("%s (Rank %d)", spellName, rankObj.rank)
end

-- Returns: primarySpell, iconTex, secondarySpell, primaryLabel, secondaryLabel, tipNote, meta
function ns.GetActiveCastSpell(def, unit)
    if not def then return nil, nil, nil, nil, nil, nil, nil end

    if def.variants then
        local primary, secondary = ns.ResolveBuffVariants(def)
        if not primary then return nil, nil, nil, nil, nil, nil, nil end
        local pSpell, pLabel = FormatRankBinding(primary.name, primary.maxRank, primary.maxRank)
        local sSpell, sLabel = nil, nil
        if secondary then
            sSpell, sLabel = FormatRankBinding(secondary.name, secondary.maxRank, secondary.maxRank)
        end
        local primaryID = (primary.maxRank and primary.maxRank.id) or primary.spellID
        return pSpell, primary.icon, sSpell, pLabel, sLabel, nil, {
            isGroup        = false,
            missingCount   = 0,
            inRangeMissing = 0,
            missingReagent = false,
            primarySpellID = primaryID,
            rangeSpellID   = primaryID,
        }
    end

    local targetLevel = unit and ns.SafeUnitLevel(unit) or nil
    local sRank = def.knowsSingle and PickSingleRank(def, targetLevel) or nil
    local sSpell, sLabel = FormatRankBinding(def.singleName, sRank, def.maxSingleRank)
    local singleRangeID = (sRank and sRank.id) or (def.maxSingleRank and def.maxSingleRank.id) or def.singleID

    if def.knowsGroup and IsInRaid and IsInRaid() then
        local gRank, reagentNote = PickGroupRank(def, targetLevel)
        local gSpell, gLabel = FormatRankBinding(def.groupName, gRank, def.maxGroupRank)

        local minMissing = (ns.db and ns.db.groupMinMissing) or 3
        local sg = unit and ns.GetUnitSubgroup(unit) or nil
        local totalMissing, inRangeMissing = 0, 0
        if sg ~= nil then
            totalMissing, inRangeMissing = ns.CountSubgroupMissing(def, sg)
        end

        local unitInRange = true
        if unit then
            unitInRange = ns.CheckUnitInRange(unit, singleRangeID, def.singleName, nil)
        end
        local effectiveMissing = unitInRange and inRangeMissing or totalMissing
        local wantGroup = (sg ~= nil) and (effectiveMissing >= minMissing)
        local missingReagent = (wantGroup and not gRank and reagentNote ~= nil)

        local meta = {
            isGroup        = false,
            missingCount   = totalMissing,
            inRangeMissing = inRangeMissing,
            missingReagent = missingReagent,
            primarySpellID = nil,
            rangeSpellID   = singleRangeID,
        }

        if gRank then
            if wantGroup then
                meta.isGroup = true
                meta.primarySpellID = gRank.id
                return gSpell, def.groupIcon, sSpell, gLabel, sLabel, nil, meta
            elseif sRank then
                meta.primarySpellID = sRank.id
                return sSpell, def.singleIcon, gSpell, sLabel, gLabel, nil, meta
            else
                meta.isGroup = true
                meta.primarySpellID = gRank.id
                meta.rangeSpellID = gRank.id
                return gSpell, def.groupIcon, nil, gLabel, nil, nil, meta
            end
        else
            if sRank then
                meta.primarySpellID = sRank.id
                return sSpell, def.singleIcon, nil, sLabel, nil, (wantGroup and reagentNote or nil), meta
            end
            meta.missingReagent = (reagentNote ~= nil)
            return nil, nil, nil, nil, nil, reagentNote, meta
        end
    end

    if sRank then
        return sSpell, def.singleIcon, nil, sLabel, nil, nil, {
            isGroup        = false,
            missingCount   = 0,
            inRangeMissing = 0,
            missingReagent = false,
            primarySpellID = sRank.id,
            rangeSpellID   = singleRangeID,
        }
    end

    if def.knowsGroup then
        local gRank, reagentNote = PickGroupRank(def, targetLevel)
        if gRank then
            local gSpell, gLabel = FormatRankBinding(def.groupName, gRank, def.maxGroupRank)
            return gSpell, def.groupIcon, nil, gLabel, nil, nil, {
                isGroup        = true,
                missingCount   = 0,
                inRangeMissing = 0,
                missingReagent = false,
                primarySpellID = gRank.id,
                rangeSpellID   = gRank.id,
            }
        end
        return nil, nil, nil, nil, nil, reagentNote, {
            isGroup        = false,
            missingCount   = 0,
            inRangeMissing = 0,
            missingReagent = (reagentNote ~= nil),
            primarySpellID = nil,
            rangeSpellID   = singleRangeID,
        }
    end

    return nil, nil, nil, nil, nil, nil, nil
end
