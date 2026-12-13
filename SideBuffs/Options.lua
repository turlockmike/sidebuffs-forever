-- ============================================================================
-- SideBuffs - Options.lua
-- Guarded Retail/Forever Settings panel (self-drawn controls) & slash commands
-- ============================================================================

local _, ns = ...

local floor = math.floor

local optionsPanel = nil
local optionsCategoryID = nil
local syncControls = {}

-- ─── Self-Drawn Controls (No Legacy Classic Templates) ───────────────────────

local function CreateSelfDrawnCheckbox(parent, labelText, x, y, getValue, setValue)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(240, 22)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn:EnableMouse(true)

    local box = btn:CreateTexture(nil, "BACKGROUND")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.12, 0.12, 0.16, 0.95)

    local check = btn:CreateTexture(nil, "ARTWORK")
    check:SetSize(10, 10)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    check:SetColorTexture(1.0, 0.55, 0.10, 1.0)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetText(labelText)

    local function Sync()
        if getValue() then
            check:Show()
        else
            check:Hide()
        end
    end

    btn:SetScript("OnClick", function()
        setValue(not getValue())
        Sync()
        if ns.RefreshAll then ns.RefreshAll() end
    end)

    Sync()
    syncControls[#syncControls + 1] = Sync
    return btn
end

local function CreateSmallActionButton(parent, text, width, x, y, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, 22)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn:EnableMouse(true)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(btn)
    bg:SetColorTexture(0.18, 0.18, 0.24, 0.95)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn)
    hl:SetColorTexture(1.0, 0.65, 0.2, 0.25)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
    fs:SetText(text)
    btn.label = fs

    btn:SetScript("OnClick", onClick)
    return btn
end

local function CreateStepperRow(parent, titleText, x, y, getValueText, onMinus, onPlus)
    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 3)
    title:SetText(titleText)

    local minusBtn = CreateSmallActionButton(parent, "-", 24, x + 170, y, function()
        onMinus()
        if ns.SyncOptionsPanel then ns.SyncOptionsPanel() end
        if ns.RefreshAll then ns.RefreshAll() end
    end)

    local valText = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valText:SetPoint("LEFT", minusBtn, "RIGHT", 8, 0)
    valText:SetWidth(60)
    if valText.SetJustifyH then
        valText:SetJustifyH("CENTER")
    end
    valText:SetText(getValueText())

    CreateSmallActionButton(parent, "+", 24, x + 266, y, function()
        onPlus()
        if ns.SyncOptionsPanel then ns.SyncOptionsPanel() end
        if ns.RefreshAll then ns.RefreshAll() end
    end)

    local function Sync()
        valText:SetText(getValueText())
    end
    syncControls[#syncControls + 1] = Sync
end

function ns.SyncOptionsPanel()
    for i = 1, #syncControls do
        syncControls[i]()
    end
end

local PLACEMENT_CYCLE = { "auto", "inside", "side" }
local CORNER_CYCLE    = { "BOTTOMRIGHT", "BOTTOMLEFT", "TOPRIGHT" }

local function NextInCycle(cycle, cur, fallback)
    for i = 1, #cycle do
        if cycle[i] == cur then
            return cycle[(i % #cycle) + 1]
        end
    end
    return fallback
end

local CORNER_ALIASES = {
    br          = "BOTTOMRIGHT",
    bottomright = "BOTTOMRIGHT",
    bl          = "BOTTOMLEFT",
    bottomleft  = "BOTTOMLEFT",
    tr          = "TOPRIGHT",
    topright    = "TOPRIGHT",
}

local THORNS_CYCLE     = { "default", "tanks", "self", "everyone", "off" }
local MAGE_ARMOR_CYCLE = { "auto", "molten", "mage", "ice", "frost" }

local function NextThornsMode(cur)
    return NextInCycle(THORNS_CYCLE, cur, "default")
end

local function NextMageArmor(cur)
    return NextInCycle(MAGE_ARMOR_CYCLE, cur, "auto")
end

function ns.RegisterOptionsPanel()
    if optionsPanel then return end
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end
    if not CreateFrame then return end

    local ok = pcall(function()
        local panel = CreateFrame("Frame", "SideBuffsOptionsPanel", UIParent)
        panel.name = "SideBuffs"
        ns.Wipe(syncControls)

        local header = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        header:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
        header:SetText("|cffff7c0aSideBuffs|r  |cffaaaaaa" .. ns.VERSION .. "|r")

        local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
        sub:SetText("Clickable missing-buff icons beside raid, party, and player frames. Slash: /sb or /sidebuffs")

        local y = -60

        CreateSelfDrawnCheckbox(panel, "Enable SideBuffs", 16, y,
            function() return ns.db and ns.db.enabled end,
            function(v) ns.EnsureDB().enabled = v end
        )
        y = y - 28

        CreateSelfDrawnCheckbox(panel, "Click-to-Cast Secure Buttons", 16, y,
            function() return ns.db and ns.db.clickToCast end,
            function(v) ns.EnsureDB().clickToCast = v end
        )
        y = y - 28

        CreateSelfDrawnCheckbox(panel, "Show Beside Solo PlayerFrame", 16, y,
            function() return ns.db and ns.db.showOnPlayer end,
            function(v) ns.EnsureDB().showOnPlayer = v end
        )
        y = y - 34

        -- Placement, Inside Corner, and Side toggle buttons
        local placementBtn = CreateSmallActionButton(panel, "Placement: auto", 140, 16, y, function()
            local db = ns.EnsureDB()
            db.placement = NextInCycle(PLACEMENT_CYCLE, db.placement, "auto")
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
        end)
        syncControls[#syncControls + 1] = function()
            local db = ns.db or ns.DEFAULTS
            placementBtn.label:SetText("Placement: " .. tostring(db.placement))
        end
        syncControls[#syncControls]()

        local cornerBtn = CreateSmallActionButton(panel, "Corner: BOTTOMRIGHT", 175, 166, y, function()
            local db = ns.EnsureDB()
            db.insideAnchor = NextInCycle(CORNER_CYCLE, db.insideAnchor, "BOTTOMRIGHT")
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
        end)
        syncControls[#syncControls + 1] = function()
            local db = ns.db or ns.DEFAULTS
            cornerBtn.label:SetText("Corner: " .. tostring(db.insideAnchor))
        end
        syncControls[#syncControls]()

        local sideBtn = CreateSmallActionButton(panel, "Side: right", 110, 351, y, function()
            local db = ns.EnsureDB()
            db.side = (db.side == "right") and "left" or "right"
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
        end)
        syncControls[#syncControls + 1] = function()
            local db = ns.db or ns.DEFAULTS
            sideBtn.label:SetText("Side: " .. tostring(db.side))
        end
        syncControls[#syncControls]()
        y = y - 34

        -- Steppers
        CreateStepperRow(panel, "Side Icon Size (px)", 16, y,
            function() return tostring((ns.db or ns.DEFAULTS).iconSize) end,
            function()
                local db = ns.EnsureDB()
                db.iconSize = ns.Clamp(db.iconSize - 2, 12, 36)
            end,
            function()
                local db = ns.EnsureDB()
                db.iconSize = ns.Clamp(db.iconSize + 2, 12, 36)
            end
        )
        y = y - 30

        CreateStepperRow(panel, "Raid Inside Size (px)", 16, y,
            function() return tostring((ns.db or ns.DEFAULTS).raidIconSize) end,
            function()
                local db = ns.EnsureDB()
                db.raidIconSize = ns.Clamp(db.raidIconSize - 2, 10, 32)
            end,
            function()
                local db = ns.EnsureDB()
                db.raidIconSize = ns.Clamp(db.raidIconSize + 2, 10, 32)
            end
        )
        y = y - 30

        CreateStepperRow(panel, "Raid Group Min Missing", 16, y,
            function() return tostring((ns.db or ns.DEFAULTS).groupMinMissing) end,
            function()
                local db = ns.EnsureDB()
                db.groupMinMissing = ns.Clamp(db.groupMinMissing - 1, 1, 5)
            end,
            function()
                local db = ns.EnsureDB()
                db.groupMinMissing = ns.Clamp(db.groupMinMissing + 1, 1, 5)
            end
        )
        y = y - 30

        CreateStepperRow(panel, "Expiry Warning (%)", 16, y,
            function() return tostring((ns.db or ns.DEFAULTS).warnPercent) .. "%" end,
            function()
                local db = ns.EnsureDB()
                db.warnPercent = ns.Clamp(db.warnPercent - 5, 0, 50)
            end,
            function()
                local db = ns.EnsureDB()
                db.warnPercent = ns.Clamp(db.warnPercent + 5, 0, 50)
            end
        )
        y = y - 30

        CreateStepperRow(panel, "Expiry Warning (sec)", 16, y,
            function() return tostring((ns.db or ns.DEFAULTS).warnSeconds) .. "s" end,
            function()
                local db = ns.EnsureDB()
                db.warnSeconds = ns.Clamp(db.warnSeconds - 30, 0, 1800)
            end,
            function()
                local db = ns.EnsureDB()
                db.warnSeconds = ns.Clamp(db.warnSeconds + 30, 0, 1800)
            end
        )
        y = y - 38

        -- Per-class buffs
        local buffHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        buffHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
        buffHeader:SetText("Tracked Buffs (" .. tostring(ns.playerClass or "None") .. ")")
        y = y - 24

        for i = 1, #ns.activeBuffs do
            local def = ns.activeBuffs[i]
            CreateSelfDrawnCheckbox(panel, def.label, 24, y,
                function() return ns.IsBuffEnabled(def) end,
                function(v)
                    local db = ns.EnsureDB()
                    db.buffs[def.id] = v
                end
            )
            y = y - 24
        end

        if ns.playerClass == "DRUID" then
            y = y - 8
            local thornsBtn = CreateSmallActionButton(panel, "Thorns: default", 190, 24, y, function()
                local db = ns.EnsureDB()
                db.thornsMode = NextThornsMode(db.thornsMode)
                if ns.ForgetRoster then ns.ForgetRoster() end
                ns.SyncOptionsPanel()
                if ns.RefreshAll then ns.RefreshAll() end
            end)
            syncControls[#syncControls + 1] = function()
                local db = ns.db or ns.DEFAULTS
                thornsBtn.label:SetText("Thorns: " .. tostring(db.thornsMode))
            end
            syncControls[#syncControls]()
            y = y - 34
        elseif ns.playerClass == "MAGE" then
            y = y - 8
            local armorBtn = CreateSmallActionButton(panel, "Armor: auto", 190, 24, y, function()
                local db = ns.EnsureDB()
                db.mageArmor = NextMageArmor(db.mageArmor)
                ns.SyncOptionsPanel()
                if ns.RefreshAll then ns.RefreshAll() end
            end)
            syncControls[#syncControls + 1] = function()
                local db = ns.db or ns.DEFAULTS
                armorBtn.label:SetText("Armor: " .. tostring(db.mageArmor))
            end
            syncControls[#syncControls]()
            y = y - 34
        end

        y = y - 10
        CreateSmallActionButton(panel, "Reset Defaults", 130, 16, y, function()
            ns.ResetDB()
            if ns.ForgetRoster then ns.ForgetRoster() end
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Settings reset to defaults.")
        end)

        panel:SetScript("OnShow", function()
            ns.SyncOptionsPanel()
        end)

        local category = Settings.RegisterCanvasLayoutCategory(panel, "SideBuffs")
        Settings.RegisterAddOnCategory(category)
        optionsPanel = panel
        optionsCategoryID = category and category.GetID and category:GetID() or category
    end)

    if not ok then
        optionsPanel = nil
        optionsCategoryID = nil
    end
end

function ns.OpenOptionsPanel()
    if InCombatLockdown and InCombatLockdown() then
        ns.Say("Cannot open Settings panel during combat; try again after combat.")
        return false
    end
    if optionsCategoryID and Settings and Settings.OpenToCategory then
        local ok = pcall(Settings.OpenToCategory, optionsCategoryID)
        if ok then return true end
    end
    ns.Say("Options panel unavailable; use |cffffffff/sb help|r for slash commands.")
    return false
end

-- ─── Slash Commands (/sb and /sidebuffs) ─────────────────────────────────────

local function CombatNote()
    if InCombatLockdown and InCombatLockdown() then
        return " (secure button layout updates apply after combat)"
    end
    return ""
end

local function PrintStatus()
    local db = ns.EnsureDB()
    local buffParts = {}
    for i = 1, #ns.activeBuffs do
        local def = ns.activeBuffs[i]
        local enabled = ns.IsBuffEnabled(def)
        buffParts[#buffParts + 1] = def.id .. "=" .. (enabled and "ON" or "OFF")
    end

    local extra = ""
    if ns.playerClass == "DRUID" then
        extra = " | Thorns: " .. tostring(db.thornsMode) .. " (eff: " .. tostring(ns.EffectiveThornsMode()) .. ")"
    elseif ns.playerClass == "MAGE" then
        local armorDef = ns.activeBuffById.armor
        local primary = armorDef and ns.ResolveBuffVariants(armorDef) or nil
        local eff = primary and primary.name or "none"
        extra = " | Armor: " .. tostring(db.mageArmor) .. " (eff: " .. tostring(eff) .. ")"
    end

    ns.Say(string.format(
        "Status: %s | Buffs: %s%s | Placement: %s (%s, size %d, inset %d,%d) | Side: %s (size %d, raid %d,%d / player %d,%d) | GroupMin: %d | Click: %s | Warn: %d%% / %ds",
        db.enabled and "|cff55ff55ON|r" or "|cffff5555OFF|r",
        table.concat(buffParts, ", "),
        extra,
        tostring(db.placement),
        tostring(db.insideAnchor),
        db.raidIconSize,
        db.insideOffsetX,
        db.insideOffsetY,
        db.side,
        db.iconSize,
        db.offsetX,
        db.offsetY,
        db.playerOffsetX,
        db.playerOffsetY,
        db.groupMinMissing,
        db.clickToCast and "ON" or "OFF",
        db.warnPercent,
        db.warnSeconds
    ))
end

local function PrintHelp()
    ns.Say("Commands (|cffffffff/sb|r or |cffffffff/sidebuffs|r):")
    if not (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage) then return end
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb|r                          show current status")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb config | options|r          open Blizzard Settings panel")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb on | off|r                  enable/disable icons")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb placement auto|inside|side|r auto=inside raid, outside party/solo")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb corner br|bl|tr|r           inside-frame corner (BOTTOMRIGHT/BOTTOMLEFT/TOPRIGHT)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb raidsize <10-32>|r          inside-raid icon size in pixels (default 16)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb insideoffset <x> <y>|r      inside-frame corner inset (-200..200)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb side left | right|r         place outside icons on left or right side")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb offset <x> <y>|r            outside raid/party gap (x) and vertical nudge (y)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb playeroffset <x> <y>|r      solo PlayerFrame gap (x) and vertical nudge (y)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb size <12-36>|r              outside icon size in pixels (default 20)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb groupmin <1-5>|r            raid: min missing in subgroup for group buff")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb buff <id> on | off|r        toggle a tracked buff for your class")
    if ns.playerClass == "DRUID" then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb thorns <mode>|r             default | tanks | self | everyone | off")
    elseif ns.playerClass == "MAGE" then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb armor <type>|r              auto | molten | mage | ice | frost")
    end
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb click on | off|r            toggle click-to-cast")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb player on | off|r           toggle solo PlayerFrame icon")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb warnpct <0-50>|r           warn when <= N% duration left (default 10, 0 = off)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb warn <0-1800>|r             also warn when <= N sec left (or N%)")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb debug|r                     print live button state")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/sb reset|r                     reset all settings to defaults")
end

local function ValidBuffIdList()
    local ids = {}
    for i = 1, #ns.activeBuffs do
        ids[#ids + 1] = ns.activeBuffs[i].id
    end
    return table.concat(ids, ", ")
end

function ns.HandleSlashCommand(msg)
    if not ns.isSupportedClass then
        ns.Say("SideBuffs supports Druids, Mages, and Priests. Currently inactive on this class.")
        return
    end

    local db = ns.EnsureDB()
    local input = ns.Trim(msg or "")
    if input == "" then
        PrintStatus()
        return
    end

    local cmd, a1, a2 = input:match("^(%S+)%s*(%S*)%s*(%S*)$")
    cmd = (cmd or ""):lower()
    a1  = (a1  or ""):lower()
    a2  = (a2  or ""):lower()

    if cmd == "help" then
        PrintHelp()
    elseif cmd == "config" or cmd == "options" then
        ns.OpenOptionsPanel()
    elseif cmd == "debug" then
        ns.PrintDebug()
    elseif cmd == "on" then
        db.enabled = true
        ns.SyncOptionsPanel()
        if ns.RefreshAll then ns.RefreshAll() end
        ns.Say("Enabled.")
    elseif cmd == "off" then
        db.enabled = false
        ns.SyncOptionsPanel()
        if ns.RefreshAll then ns.RefreshAll() end
        ns.Say("Disabled.")
    elseif cmd == "placement" or cmd == "mode" then
        if ns.VALID_PLACEMENTS[a1] then
            db.placement = a1
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Placement set to |cffffffff" .. a1 .. "|r." .. CombatNote())
        else
            ns.Say("Usage: /sb placement auto|inside|side")
        end
    elseif cmd == "corner" then
        local anchor = CORNER_ALIASES[a1]
        if anchor and ns.VALID_INSIDE_ANCHORS[anchor] then
            db.insideAnchor = anchor
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Inside corner set to |cffffffff" .. anchor .. "|r." .. CombatNote())
        else
            ns.Say("Usage: /sb corner br|bl|tr (or bottomright|bottomleft|topright)")
        end
    elseif cmd == "raidsize" then
        local n = tonumber(a1)
        if ns.IsFiniteNumber(n) and n >= 10 and n <= 32 then
            db.raidIconSize = floor(n + 0.5)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Raid inside icon size set to " .. db.raidIconSize .. "px." .. CombatNote())
        else
            ns.Say("Usage: /sb raidsize <10-32>")
        end
    elseif cmd == "insideoffset" then
        local x, y = tonumber(a1), tonumber(a2)
        if ns.IsFiniteNumber(x) and ns.IsFiniteNumber(y) then
            db.insideOffsetX = ns.Clamp(ns.Round(x), -200, 200)
            db.insideOffsetY = ns.Clamp(ns.Round(y), -200, 200)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say(string.format("Inside offset set to (%d, %d).%s", db.insideOffsetX, db.insideOffsetY, CombatNote()))
        else
            ns.Say("Usage: /sb insideoffset <x> <y> (-200..200)")
        end
    elseif cmd == "side" then
        if ns.VALID_SIDES[a1] then
            db.side = a1
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Icon side set to |cffffffff" .. a1 .. "|r." .. CombatNote())
        else
            ns.Say("Usage: /sb side left|right")
        end
    elseif cmd == "offset" then
        local x, y = tonumber(a1), tonumber(a2)
        if ns.IsFiniteNumber(x) and ns.IsFiniteNumber(y) then
            db.offsetX = ns.Clamp(ns.Round(x), -200, 200)
            db.offsetY = ns.Clamp(ns.Round(y), -200, 200)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say(string.format("Raid/party offset set to (%d, %d).%s", db.offsetX, db.offsetY, CombatNote()))
        else
            ns.Say("Usage: /sb offset <x> <y> (-200..200)")
        end
    elseif cmd == "playeroffset" then
        local x, y = tonumber(a1), tonumber(a2)
        if ns.IsFiniteNumber(x) and ns.IsFiniteNumber(y) then
            db.playerOffsetX = ns.Clamp(ns.Round(x), -200, 200)
            db.playerOffsetY = ns.Clamp(ns.Round(y), -200, 200)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say(string.format("Solo PlayerFrame offset set to (%d, %d).%s", db.playerOffsetX, db.playerOffsetY, CombatNote()))
        else
            ns.Say("Usage: /sb playeroffset <x> <y> (-200..200)")
        end
    elseif cmd == "size" then
        local n = tonumber(a1)
        if ns.IsFiniteNumber(n) and n >= 12 and n <= 36 then
            db.iconSize = floor(n + 0.5)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Icon size set to " .. db.iconSize .. "px." .. CombatNote())
        else
            ns.Say("Usage: /sb size <12-36>")
        end
    elseif cmd == "groupmin" then
        local n = tonumber(a1)
        if ns.IsFiniteNumber(n) and n >= 1 and n <= 5 then
            db.groupMinMissing = floor(n + 0.5)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Raid group-buff threshold set to " .. db.groupMinMissing .. " missing in subgroup.")
        else
            ns.Say("Usage: /sb groupmin <1-5>")
        end
    elseif cmd == "buff" then
        local def = ns.activeBuffById[a1]
        if def and (a2 == "on" or a2 == "off") then
            db.buffs[def.id] = (a2 == "on")
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say(def.label .. ": " .. (db.buffs[def.id] and "ON" or "OFF"))
        else
            ns.Say("Usage: /sb buff <" .. ValidBuffIdList() .. "> on|off")
        end
    elseif cmd == "thorns" then
        if ns.playerClass ~= "DRUID" then
            ns.Say("Thorns mode is only used by Druids.")
            return
        end
        if ns.VALID_THORNS_MODES[a1] then
            db.thornsMode = a1
            if ns.ForgetRoster then ns.ForgetRoster() end
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Thorns mode set to |cffffffff" .. a1 .. "|r (effective now: " .. ns.EffectiveThornsMode() .. ").")
        else
            ns.Say("Usage: /sb thorns default|tanks|self|everyone|off")
        end
    elseif cmd == "armor" then
        if ns.playerClass ~= "MAGE" then
            ns.Say("Armor selection is only used by Mages.")
            return
        end
        if ns.VALID_MAGE_ARMORS[a1] then
            db.mageArmor = a1
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            local armorDef = ns.activeBuffById.armor
            local primary = armorDef and ns.ResolveBuffVariants(armorDef) or nil
            ns.Say("Mage armor set to |cffffffff" .. a1 .. "|r (effective now: " .. tostring(primary and primary.name or "none") .. ").")
        else
            ns.Say("Usage: /sb armor auto|molten|mage|ice|frost")
        end
    elseif cmd == "click" then
        if a1 == "on" or a1 == "off" then
            db.clickToCast = (a1 == "on")
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Click-to-cast: " .. (db.clickToCast and "ON" or "OFF") .. CombatNote())
        else
            ns.Say("Usage: /sb click on|off")
        end
    elseif cmd == "player" then
        if a1 == "on" or a1 == "off" then
            db.showOnPlayer = (a1 == "on")
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Solo PlayerFrame icon: " .. (db.showOnPlayer and "ON" or "OFF"))
        else
            ns.Say("Usage: /sb player on|off")
        end
    elseif cmd == "warnpct" then
        local n = tonumber((a1:gsub("%%$", "")))
        if ns.IsFiniteNumber(n) and n >= 0 and n <= 50 then
            db.warnPercent = floor(n + 0.5)
            ns.SyncOptionsPanel()
            if ns.RefreshAll then ns.RefreshAll() end
            ns.Say("Expiry warning percentage set to " .. db.warnPercent .. "% (0 = off).")
        else
            ns.Say("Usage: /sb warnpct <0-50>")
        end
    elseif cmd == "warn" then
        local pctStr = a1:match("^(.+)%%$")
        if pctStr then
            local n = tonumber(pctStr)
            if ns.IsFiniteNumber(n) and n >= 0 and n <= 50 then
                db.warnPercent = floor(n + 0.5)
                ns.SyncOptionsPanel()
                if ns.RefreshAll then ns.RefreshAll() end
                ns.Say("Expiry warning percentage set to " .. db.warnPercent .. "% (0 = off).")
            else
                ns.Say("Usage: /sb warn <0-50>% or /sb warn <0-1800>")
            end
        else
            local n = tonumber(a1)
            if ns.IsFiniteNumber(n) and n >= 0 and n <= 1800 then
                db.warnSeconds = floor(n + 0.5)
                ns.SyncOptionsPanel()
                if ns.RefreshAll then ns.RefreshAll() end
                ns.Say("Expiry warning threshold set to " .. db.warnSeconds .. "s (0 = off).")
            else
                ns.Say("Usage: /sb warn <0-1800> or /sb warn <0-50>%")
            end
        end
    elseif cmd == "reset" then
        ns.ResetDB()
        if ns.ForgetRoster then ns.ForgetRoster() end
        ns.SyncOptionsPanel()
        if ns.RefreshAll then ns.RefreshAll() end
        ns.Say("Settings reset to defaults." .. CombatNote())
    else
        PrintHelp()
    end
end

SLASH_SIDEBUFFS1 = "/sb"
SLASH_SIDEBUFFS2 = "/sidebuffs"
if type(SlashCmdList) == "table" then
    SlashCmdList["SIDEBUFFS"] = ns.HandleSlashCommand
end
