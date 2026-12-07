-- ============================================================================
-- SideBuffs - BuffDefs.lua
-- Declarative class buff definitions with full Classic/Forever rank tables
-- for DRUID, MAGE, and PRIEST
-- ============================================================================

local _, ns = ...

-- Mana-using classes checked via UnitClass (not UnitPowerType) so Bear/Cat
-- Druids remain eligible for Arcane Intellect and Divine Spirit.
ns.MANA_CLASSES = {
    DRUID   = true,
    HUNTER  = true,
    MAGE    = true,
    PALADIN = true,
    PRIEST  = true,
    SHAMAN  = true,
    WARLOCK = true,
}

ns.CLASS_BUFFS = {
    DRUID = {
        {
            id                 = "mark",
            label              = "Mark / Gift of the Wild",
            singleID           = 1126,
            singleFallbackName = "Mark of the Wild",
            singleFallbackIcon = "Interface\\Icons\\Spell_Nature_Regeneration",
            singleRanks        = {
                { id = 1126, rank = 1, minLevel = 1  },
                { id = 5232, rank = 2, minLevel = 1  },
                { id = 6756, rank = 3, minLevel = 10 },
                { id = 5234, rank = 4, minLevel = 20 },
                { id = 8907, rank = 5, minLevel = 30 },
                { id = 9884, rank = 6, minLevel = 40 },
                { id = 9885, rank = 7, minLevel = 50 },
            },
            groupID            = 21849,
            groupFallbackName  = "Gift of the Wild",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Nature_GiftoftheWild",
            groupRanks         = {
                { id = 21849, rank = 1, minLevel = 40, reagentID = 17021, reagentName = "Wild Berries"   },
                { id = 21850, rank = 2, minLevel = 50, reagentID = 17026, reagentName = "Wild Thornroot" },
            },
            border             = { 0.25, 0.90, 0.40 },
            targetFilter       = "all",
            defaultEnabled     = true,
            tipTitle           = "Missing Buff",
        },
        {
            id                 = "thorns",
            label              = "Thorns",
            singleID           = 467,
            singleFallbackName = "Thorns",
            singleFallbackIcon = "Interface\\Icons\\Spell_Nature_Thorns",
            singleRanks        = {
                { id = 467,  rank = 1, minLevel = 1  },
                { id = 782,  rank = 2, minLevel = 4  },
                { id = 1075, rank = 3, minLevel = 14 },
                { id = 8914, rank = 4, minLevel = 24 },
                { id = 9756, rank = 5, minLevel = 34 },
                { id = 9910, rank = 6, minLevel = 44 },
            },
            groupID            = nil,
            groupFallbackName  = nil,
            groupFallbackIcon  = nil,
            groupRanks         = nil,
            border             = { 1.00, 0.55, 0.10 },
            targetFilter       = "thorns",
            defaultEnabled     = true,
            tipTitle           = "Missing Thorns",
        },
    },
    MAGE = {
        {
            id                 = "intellect",
            label              = "Arcane Intellect / Brilliance",
            singleID           = 1459,
            singleFallbackName = "Arcane Intellect",
            singleFallbackIcon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
            singleRanks        = {
                { id = 1459,  rank = 1, minLevel = 1  },
                { id = 1460,  rank = 2, minLevel = 4  },
                { id = 1461,  rank = 3, minLevel = 18 },
                { id = 10156, rank = 4, minLevel = 32 },
                { id = 10157, rank = 5, minLevel = 46 },
            },
            groupID            = 23028,
            groupFallbackName  = "Arcane Brilliance",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_ArcaneIntellect",
            groupRanks         = {
                { id = 23028, rank = 1, minLevel = 46, reagentID = 17020, reagentName = "Arcane Powder" },
            },
            border             = { 0.25, 0.72, 1.00 },
            targetFilter       = "mana",
            defaultEnabled     = true,
            tipTitle           = "Missing Intellect",
        },
    },
    PRIEST = {
        {
            id                 = "fortitude",
            label              = "Power Word: Fortitude / Prayer",
            singleID           = 1243,
            singleFallbackName = "Power Word: Fortitude",
            singleFallbackIcon = "Interface\\Icons\\Spell_Holy_WordFortitude",
            singleRanks        = {
                { id = 1243,  rank = 1, minLevel = 1  },
                { id = 1244,  rank = 2, minLevel = 2  },
                { id = 1245,  rank = 3, minLevel = 14 },
                { id = 2791,  rank = 4, minLevel = 26 },
                { id = 10937, rank = 5, minLevel = 38 },
                { id = 10938, rank = 6, minLevel = 50 },
            },
            groupID            = 21562,
            groupFallbackName  = "Prayer of Fortitude",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude",
            groupRanks         = {
                { id = 21562, rank = 1, minLevel = 38, reagentID = 17028, reagentName = "Holy Candle"   },
                { id = 21564, rank = 2, minLevel = 50, reagentID = 17029, reagentName = "Sacred Candle" },
            },
            border             = { 0.92, 0.92, 0.98 },
            targetFilter       = "all",
            defaultEnabled     = true,
            tipTitle           = "Missing Fortitude",
        },
        {
            id                 = "spirit",
            label              = "Divine Spirit / Prayer",
            singleID           = 14752,
            singleFallbackName = "Divine Spirit",
            singleFallbackIcon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
            singleRanks        = {
                { id = 14752, rank = 1, minLevel = 20 },
                { id = 14818, rank = 2, minLevel = 30 },
                { id = 14819, rank = 3, minLevel = 40 },
                { id = 27841, rank = 4, minLevel = 50 },
            },
            groupID            = 27681,
            groupFallbackName  = "Prayer of Spirit",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerofSpirit",
            groupRanks         = {
                { id = 27681, rank = 1, minLevel = 50, reagentID = 17029, reagentName = "Sacred Candle" },
            },
            border             = { 0.70, 0.85, 1.00 },
            targetFilter       = "mana",
            defaultEnabled     = true,
            tipTitle           = "Missing Spirit",
        },
        {
            id                 = "shadow",
            label              = "Shadow Protection / Prayer",
            singleID           = 976,
            singleFallbackName = "Shadow Protection",
            singleFallbackIcon = "Interface\\Icons\\Spell_Shadow_AntiShadow",
            singleRanks        = {
                { id = 976,   rank = 1, minLevel = 20 },
                { id = 10957, rank = 2, minLevel = 32 },
                { id = 10958, rank = 3, minLevel = 46 },
            },
            groupID            = 27683,
            groupFallbackName  = "Prayer of Shadow Protection",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerofShadowProtection",
            groupRanks         = {
                { id = 27683, rank = 1, minLevel = 46, reagentID = 17029, reagentName = "Sacred Candle" },
            },
            border             = { 0.70, 0.35, 0.95 },
            targetFilter       = "all",
            defaultEnabled     = false,
            tipTitle           = "Missing Shadow Protection",
        },
    },
}

ns.playerClass    = nil
ns.activeBuffs    = {}
ns.activeBuffById = {}
ns.allMatchNames  = {}
ns.nameToBuffId   = {}

local function CloneRanks(ranks)
    if not ranks then return nil end
    local copy = {}
    for i = 1, #ranks do
        local r = ranks[i]
        copy[i] = {
            id          = r.id,
            rank        = r.rank,
            minLevel    = r.minLevel,
            reagentID   = r.reagentID,
            reagentName = r.reagentName,
        }
    end
    return copy
end

local function CloneDef(src)
    return {
        id                   = src.id,
        label                = src.label,
        singleID             = src.singleID,
        singleFallbackName   = src.singleFallbackName,
        singleFallbackIcon   = src.singleFallbackIcon,
        singleRanks          = CloneRanks(src.singleRanks),
        groupID              = src.groupID,
        groupFallbackName    = src.groupFallbackName,
        groupFallbackIcon    = src.groupFallbackIcon,
        groupRanks           = CloneRanks(src.groupRanks),
        border               = { src.border[1], src.border[2], src.border[3] },
        targetFilter         = src.targetFilter,
        defaultEnabled       = src.defaultEnabled,
        tipTitle             = src.tipTitle,
        singleName           = src.singleFallbackName,
        singleIcon           = src.singleFallbackIcon,
        groupName            = src.groupFallbackName,
        groupIcon            = src.groupFallbackIcon,
        knownSingleRanks     = {},
        knownGroupRanks      = {},
        maxSingleRank        = nil,
        maxGroupRank         = nil,
        minSingleTargetLevel = nil,
        minGroupTargetLevel  = nil,
        knowsSingle          = false,
        knowsGroup           = false,
        matchNames           = {},
    }
end

local function ScanKnownRanks(rankTable, outList)
    ns.Wipe(outList)
    if not rankTable then return nil, nil end
    for i = 1, #rankTable do
        local r = rankTable[i]
        if ns.KnowsSpell(r.id) then
            outList[#outList + 1] = r
        end
    end
    local count = #outList
    if count == 0 then return nil, nil end
    return outList[count], outList[1].minLevel
end

function ns.RefreshSpells()
    ns.Wipe(ns.allMatchNames)
    ns.Wipe(ns.nameToBuffId)

    for i = 1, #ns.activeBuffs do
        local def = ns.activeBuffs[i]

        local maxSingle, minSingleLvl = ScanKnownRanks(def.singleRanks, def.knownSingleRanks)
        def.maxSingleRank        = maxSingle
        def.minSingleTargetLevel = minSingleLvl
        def.knowsSingle          = (maxSingle ~= nil)

        local sInfo = (maxSingle and ns.SafeSpellInfo(maxSingle.id)) or ns.SafeSpellInfo(def.singleID)
        def.singleName = (sInfo and sInfo.name)   or def.singleFallbackName
        def.singleIcon = (sInfo and sInfo.iconID) or def.singleFallbackIcon

        ns.Wipe(def.matchNames)
        if def.singleName then
            def.matchNames[#def.matchNames + 1] = def.singleName
            ns.allMatchNames[#ns.allMatchNames + 1] = def.singleName
            ns.nameToBuffId[def.singleName] = def.id
        end

        if def.groupRanks then
            local maxGroup, minGroupLvl = ScanKnownRanks(def.groupRanks, def.knownGroupRanks)
            def.maxGroupRank        = maxGroup
            def.minGroupTargetLevel = minGroupLvl
            def.knowsGroup          = (maxGroup ~= nil)

            local gInfo = (maxGroup and ns.SafeSpellInfo(maxGroup.id)) or ns.SafeSpellInfo(def.groupID)
            def.groupName = (gInfo and gInfo.name)   or def.groupFallbackName
            def.groupIcon = (gInfo and gInfo.iconID) or def.groupFallbackIcon

            if def.groupName then
                def.matchNames[#def.matchNames + 1] = def.groupName
                ns.allMatchNames[#ns.allMatchNames + 1] = def.groupName
                ns.nameToBuffId[def.groupName] = def.id
            end
        else
            ns.Wipe(def.knownGroupRanks)
            def.maxGroupRank        = nil
            def.minGroupTargetLevel = nil
            def.knowsGroup          = false
            def.groupName           = nil
            def.groupIcon           = nil
        end
    end
end

function ns.InitClassBuffs(classToken)
    ns.playerClass = classToken
    ns.Wipe(ns.activeBuffs)
    ns.Wipe(ns.activeBuffById)
    ns.Wipe(ns.allMatchNames)
    ns.Wipe(ns.nameToBuffId)

    local defs = classToken and ns.CLASS_BUFFS[classToken]
    if not defs then
        return false
    end

    for i = 1, #defs do
        local inst = CloneDef(defs[i])
        ns.activeBuffs[i] = inst
        ns.activeBuffById[inst.id] = inst
    end

    ns.RefreshSpells()
    return true
end

function ns.IsBuffEnabled(def)
    if not def then return false end
    local db = ns.db
    if db and db.buffs and db.buffs[def.id] ~= nil then
        return db.buffs[def.id] == true
    end
    return def.defaultEnabled == true
end

function ns.HasKnowableBuff(def)
    if not def then return false end
    return (def.knowsSingle == true) or (def.knowsGroup == true)
end

function ns.ClassHasGroupBuff()
    for i = 1, #ns.activeBuffs do
        if ns.activeBuffs[i].knowsGroup then
            return true
        end
    end
    return false
end
