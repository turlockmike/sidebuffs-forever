-- ============================================================================
-- SideBuffs - BuffDefs.lua
-- Declarative class buff definitions for DRUID, MAGE, and PRIEST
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
            groupID            = 21849,
            groupFallbackName  = "Gift of the Wild",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Nature_GiftoftheWild",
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
            groupID            = nil,
            groupFallbackName  = nil,
            groupFallbackIcon  = nil,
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
            groupID            = 23028,
            groupFallbackName  = "Arcane Brilliance",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_ArcaneIntellect",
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
            groupID            = 21562,
            groupFallbackName  = "Prayer of Fortitude",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude",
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
            groupID            = 27681,
            groupFallbackName  = "Prayer of Spirit",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerofSpirit",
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
            groupID            = 27683,
            groupFallbackName  = "Prayer of Shadow Protection",
            groupFallbackIcon  = "Interface\\Icons\\Spell_Holy_PrayerofShadowProtection",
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

local function CloneDef(src)
    return {
        id                 = src.id,
        label              = src.label,
        singleID           = src.singleID,
        singleFallbackName = src.singleFallbackName,
        singleFallbackIcon = src.singleFallbackIcon,
        groupID            = src.groupID,
        groupFallbackName  = src.groupFallbackName,
        groupFallbackIcon  = src.groupFallbackIcon,
        border             = { src.border[1], src.border[2], src.border[3] },
        targetFilter       = src.targetFilter,
        defaultEnabled     = src.defaultEnabled,
        tipTitle           = src.tipTitle,
        singleName         = src.singleFallbackName,
        singleIcon         = src.singleFallbackIcon,
        groupName          = src.groupFallbackName,
        groupIcon          = src.groupFallbackIcon,
        knowsSingle        = false,
        knowsGroup         = false,
        matchNames         = {},
    }
end

function ns.RefreshSpells()
    ns.Wipe(ns.allMatchNames)
    ns.Wipe(ns.nameToBuffId)

    for i = 1, #ns.activeBuffs do
        local def = ns.activeBuffs[i]

        local sInfo = ns.SafeSpellInfo(def.singleID)
        def.singleName  = (sInfo and sInfo.name)   or def.singleFallbackName
        def.singleIcon  = (sInfo and sInfo.iconID) or def.singleFallbackIcon
        def.knowsSingle = ns.KnowsSpell(def.singleID)

        ns.Wipe(def.matchNames)
        if def.singleName then
            def.matchNames[#def.matchNames + 1] = def.singleName
            ns.allMatchNames[#ns.allMatchNames + 1] = def.singleName
            ns.nameToBuffId[def.singleName] = def.id
        end

        if def.groupID then
            local gInfo = ns.SafeSpellInfo(def.groupID)
            def.groupName  = (gInfo and gInfo.name)   or def.groupFallbackName
            def.groupIcon  = (gInfo and gInfo.iconID) or def.groupFallbackIcon
            def.knowsGroup = ns.KnowsSpell(def.groupID)
            if def.groupName then
                def.matchNames[#def.matchNames + 1] = def.groupName
                ns.allMatchNames[#ns.allMatchNames + 1] = def.groupName
                ns.nameToBuffId[def.groupName] = def.id
            end
        else
            def.groupName  = nil
            def.groupIcon  = nil
            def.knowsGroup = false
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
