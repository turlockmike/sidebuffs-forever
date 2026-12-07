-- ============================================================================
-- tools/test_sidebuffs.lua
-- Pure Lua 5.1 comprehensive unit test suite for SideBuffs (WoW Forever 16001)
-- ============================================================================

local passed = 0
local failed = 0

local function assertTrue(cond, msg)
    if not cond then
        error("Assertion failed: " .. tostring(msg), 2)
    end
end

local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("Assertion failed (%s): expected %s, got %s",
            tostring(msg), tostring(expected), tostring(actual)), 2)
    end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("  [PASS] " .. name .. "\n")
    else
        failed = failed + 1
        io.write("  [FAIL] " .. name .. "\n         " .. tostring(err) .. "\n")
    end
end

-- ─── Mock WoW Forever 1.60.1 Environment ─────────────────────────────────────

local envState

local function MakeSecretValue(tag)
    return setmetatable({}, {
        __index = function() error("secret value field access (" .. tostring(tag) .. ")") end,
        __eq    = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __sub   = function() error("secret value arithmetic (" .. tostring(tag) .. ")") end,
        __lt    = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __le    = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __tostring = function() error("secret value tostring (" .. tostring(tag) .. ")") end,
    })
end

local function CreateMockTexture()
    return {
        _shown = true,
        SetAllPoints = function() end,
        SetPoint = function() end,
        SetSize = function() end,
        SetWidth = function() end,
        SetHeight = function() end,
        SetTexCoord = function() end,
        SetColorTexture = function(self, r, g, b, a) self._color = { r, g, b, a } end,
        SetTexture = function(self, tex) self._texture = tex end,
        Show = function(self) self._shown = true end,
        Hide = function(self) self._shown = false end,
        IsShown = function(self) return self._shown end,
    }
end

local function CreateMockFontString()
    return {
        _shown = true,
        _text = "",
        SetPoint = function() end,
        SetFont = function() end,
        SetWidth = function() end,
        SetText = function(self, t) self._text = tostring(t or "") end,
        GetText = function(self) return self._text end,
        Show = function(self) self._shown = true end,
        Hide = function(self) self._shown = false end,
        IsShown = function(self) return self._shown end,
    }
end

local function CreateMockFrame(frameType, name, parent, template)
    local isSecure = (template == "SecureActionButtonTemplate")
    if isSecure and envState.inCombat then
        error("COMBAT LOCKDOWN VIOLATION: CreateFrame SecureActionButtonTemplate during combat!")
    end

    local f = {
        _frameType = frameType,
        _name = name,
        _parent = parent,
        _template = template,
        _isSecure = isSecure,
        _shown = true,
        _visible = true,
        _alpha = 1.0,
        _strata = "MEDIUM",
        _level = 1,
        _events = {},
        _scripts = {},
        _hooks = {},
        _attrs = {},
        _clicks = {},
        _points = {},
        _width = 0,
        _height = 0,
    }

    function f:GetName() return self._name end
    function f:GetParent() return self._parent end
    function f:SetFrameStrata(s) self._strata = s end
    function f:SetFrameLevel(l) self._level = l end
    function f:EnableMouse(v) self._mouse = v end
    function f:RegisterEvent(ev) self._events[ev] = true end
    function f:UnregisterAllEvents() self._events = {} end
    function f:RegisterForClicks(...)
        self._clicks = {}
        for i = 1, select("#", ...) do
            self._clicks[select(i, ...)] = true
        end
    end
    function f:SetScript(ev, fn) self._scripts[ev] = fn end
    function f:GetScript(ev) return self._scripts[ev] end
    function f:HookScript(ev, fn)
        self._hooks[ev] = self._hooks[ev] or {}
        table.insert(self._hooks[ev], fn)
    end
    function f:FireScript(ev, ...)
        if self._scripts[ev] then self._scripts[ev](self, ...) end
        if self._hooks[ev] then
            for i = 1, #self._hooks[ev] do
                self._hooks[ev][i](self, ...)
            end
        end
    end
    function f:SetAttribute(k, v)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: SetAttribute(" .. tostring(k) .. ") during combat!")
        end
        self._attrs[k] = v
    end
    function f:GetAttribute(k) return self._attrs[k] end
    function f:Show()
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button Show() during combat!")
        end
        self._shown = true
        self._visible = true
    end
    function f:Hide()
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button Hide() during combat!")
        end
        self._shown = false
        self._visible = false
        self:FireScript("OnHide")
    end
    function f:IsShown() return self._shown end
    function f:IsVisible() return self._shown and self._visible end
    function f:SetAlpha(a) self._alpha = a end
    function f:GetAlpha() return self._alpha end
    function f:SetSize(w, h)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button SetSize() during combat!")
        end
        self._width = w
        self._height = h
    end
    function f:ClearAllPoints()
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button ClearAllPoints() during combat!")
        end
        self._points = {}
    end
    function f:SetPoint(point, relTo, relPoint, x, y)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button SetPoint() during combat!")
        end
        self._points[#self._points + 1] = {
            point = point, relTo = relTo, relPoint = relPoint, x = x or 0, y = y or 0
        }
    end
    function f:CreateTexture() return CreateMockTexture() end
    function f:CreateFontString() return CreateMockFontString() end

    envState.createdFrames[#envState.createdFrames + 1] = f
    return f
end

local function CreateBlizzardUnitFrame(name, unit, parent)
    local f = {
        _name = name,
        _parent = parent,
        _shown = true,
        _hooks = {},
        unit = unit,
        displayedUnit = unit,
    }
    function f:GetName() return self._name end
    function f:GetParent() return self._parent end
    function f:IsVisible() return self._shown end
    function f:Hide()
        self._shown = false
        if self._hooks.OnHide then
            for i = 1, #self._hooks.OnHide do self._hooks.OnHide[i](self) end
        end
    end
    function f:Show() self._shown = true end
    function f:HookScript(ev, fn)
        self._hooks[ev] = self._hooks[ev] or {}
        table.insert(self._hooks[ev], fn)
    end
    -- Snapshot initial keys (plus Blizzard's own unit/displayedUnit) to prove zero taint later
    local initialKeys = { unit = true, displayedUnit = true }
    for k in pairs(f) do initialKeys[k] = true end
    envState.blizzFrameSnapshots[f] = initialKeys
    return f
end

local function AssertZeroTaint()
    for frame, initialKeys in pairs(envState.blizzFrameSnapshots) do
        for k in pairs(frame) do
            if not initialKeys[k] then
                error("TAINT DETECTED on Blizzard frame " .. tostring(frame._name) .. ": wrote key '" .. tostring(k) .. "'")
            end
        end
    end
end

local SPELL_CATALOG = {
    [1126]  = { name = "Mark of the Wild",            iconID = 136078 },
    [21849] = { name = "Gift of the Wild",            iconID = 136038 },
    [467]   = { name = "Thorns",                      iconID = 136104 },
    [1459]  = { name = "Arcane Intellect",            iconID = 135932 },
    [23028] = { name = "Arcane Brilliance",           iconID = 135869 },
    [1243]  = { name = "Power Word: Fortitude",       iconID = 135987 },
    [21562] = { name = "Prayer of Fortitude",         iconID = 135941 },
    [14752] = { name = "Divine Spirit",               iconID = 135898 },
    [27681] = { name = "Prayer of Spirit",            iconID = 135946 },
    [976]   = { name = "Shadow Protection",           iconID = 136121 },
    [27683] = { name = "Prayer of Shadow Protection", iconID = 135945 },
}

local ADDON_FILES = {
    "SideBuffs/Core.lua",
    "SideBuffs/BuffDefs.lua",
    "SideBuffs/AuraEngine.lua",
    "SideBuffs/Roster.lua",
    "SideBuffs/UI.lua",
    "SideBuffs/Options.lua",
    "SideBuffs/SideBuffs.lua",
}

local function SetupWorld(opts)
    opts = opts or {}
    envState = {
        now = opts.now or 1000,
        inCombat = false,
        inRaid = false,
        aurasSecret = false,
        throwOnAuraRead = false,
        units = {},
        knownSpells = {},
        rangeMap = {},
        chatLog = {},
        timers = {},
        tickers = {},
        createdFrames = {},
        blizzFrameSnapshots = {},
        hooks = {},
        settingsCategories = {},
        openedCategory = nil,
        indexWalkCalls = {},
        byNameCalls = {},
    }

    -- Clean up previous global mock raid/party frames
    for i = 1, 40 do _G["CompactRaidFrame" .. i] = nil end
    for g = 1, 8 do
        for m = 1, 5 do _G["CompactRaidGroup" .. g .. "Member" .. m] = nil end
    end
    for i = 1, 5 do _G["CompactPartyFrameMember" .. i] = nil end
    for i = 1, 4 do _G["PartyMemberFrame" .. i] = nil end
    _G.PartyFrame = nil
    _G.PlayerFrame = nil
    _G.SideBuffsDB = nil
    _G.SlashCmdList = {}

    if opts.knownSpells then
        for _, id in ipairs(opts.knownSpells) do
            envState.knownSpells[id] = true
        end
    end

    _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    _G.UIParent = CreateMockFrame("Frame", "UIParent", nil, nil)
    _G.GameTooltip = {
        lines = {},
        SetOwner = function(self) self.lines = {} end,
        AddLine = function(self, t) self.lines[#self.lines + 1] = t end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
    }
    _G.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, msg)
            envState.chatLog[#envState.chatLog + 1] = msg
        end,
    }
    _G.CreateFrame = CreateMockFrame
    _G.GetTime = function() return envState.now end
    _G.InCombatLockdown = function() return envState.inCombat end
    _G.IsInRaid = function() return envState.inRaid end
    _G.GetNumGroupMembers = function()
        if envState.inRaid then
            local n = 0
            for k in pairs(envState.units) do
                if k:match("^raid%d+$") then n = n + 1 end
            end
            return n
        else
            local n = 0
            for k in pairs(envState.units) do
                if k:match("^party%d+$") then n = n + 1 end
            end
            return n > 0 and (n + 1) or 0
        end
    end
    _G.GetRaidRosterInfo = function(idx)
        local u = envState.units["raid" .. idx]
        if not u then return nil end
        return u.name or ("Raid" .. idx), 0, u.subgroup or 1, 60, u.class, u.class, "Zone", u.connected ~= false, u.dead == true, u.raidRole
    end
    _G.UnitExists = function(u) return envState.units[u] ~= nil end
    _G.UnitGUID = function(u)
        local d = envState.units[u]
        return d and d.guid or nil
    end
    _G.UnitClass = function(u)
        local d = envState.units[u]
        if not d then return nil, nil end
        return d.class, d.class
    end
    _G.UnitPowerType = function(u)
        local d = envState.units[u]
        return d and d.powerType or 0
    end
    _G.UnitGroupRolesAssigned = function(u)
        local d = envState.units[u]
        return d and d.role or "NONE"
    end
    _G.UnitIsConnected = function(u)
        local d = envState.units[u]
        return d ~= nil and d.connected ~= false
    end
    _G.UnitIsDeadOrGhost = function(u)
        local d = envState.units[u]
        return d ~= nil and d.dead == true
    end
    _G.UnitIsFriend = function(_, u)
        local d = envState.units[u]
        return d ~= nil and d.hostile ~= true
    end
    _G.UnitIsUnit = function(a, b)
        local da, db = envState.units[a], envState.units[b]
        if not da or not db then return false end
        return da.guid == db.guid
    end

    _G.Enum = { SpellBookSpellBank = { Player = 0 } }
    _G.C_Spell = {
        GetSpellInfo = function(id) return SPELL_CATALOG[id] end,
        IsSpellInRange = function(spellName, unit)
            if envState.rangeMap[unit] ~= nil then
                return envState.rangeMap[unit]
            end
            return true
        end,
    }
    _G.C_SpellBook = {
        IsSpellKnown = function(id) return envState.knownSpells[id] == true end,
    }
    _G.C_Secrets = {
        ShouldAurasBeSecret = function() return envState.aurasSecret end,
    }
    _G.C_UnitAuras = {
        GetAuraDataBySpellName = function(unit, name)
            envState.byNameCalls[unit] = (envState.byNameCalls[unit] or 0) + 1
            if envState.throwOnAuraRead then
                return { name = MakeSecretValue("name"), expirationTime = MakeSecretValue("exp") }
            end
            if envState.aurasSecret then
                return nil
            end
            local d = envState.units[unit]
            if not d or not d.auras then return nil end
            for i = 1, #d.auras do
                if d.auras[i].name == name then
                    return d.auras[i]
                end
            end
            return nil
        end,
        GetAuraDataByIndex = function(unit, idx)
            if idx == 1 then
                envState.indexWalkCalls[unit] = (envState.indexWalkCalls[unit] or 0) + 1
            end
            if envState.throwOnAuraRead then
                return { name = MakeSecretValue("name"), expirationTime = MakeSecretValue("exp") }
            end
            if envState.aurasSecret then
                return nil
            end
            local d = envState.units[unit]
            if not d or not d.auras then return nil end
            return d.auras[idx]
        end,
    }

    _G.C_Timer = {
        After = function(_, fn)
            -- Execute synchronously when flushTimers() is called, or immediate if instantTimers
            if opts.deferredTimers then
                envState.timers[#envState.timers + 1] = fn
            else
                fn()
            end
        end,
        NewTicker = function(interval, fn)
            local t = {
                interval = interval,
                fn = fn,
                cancelled = false,
                Cancel = function(self) self.cancelled = true end,
            }
            envState.tickers[#envState.tickers + 1] = t
            return t
        end,
    }

    _G.CompactUnitFrame_SetUnit = function(frame, unit)
        frame.unit = unit
        frame.displayedUnit = unit
    end
    _G.CompactUnitFrame_UpdateAll = function() end
    _G.hooksecurefunc = function(fnName, hookFn)
        local orig = _G[fnName]
        envState.hooks[fnName] = (envState.hooks[fnName] or 0) + 1
        _G[fnName] = function(...)
            orig(...)
            hookFn(...)
        end
    end

    if opts.noSettings then
        _G.Settings = nil
    else
        _G.Settings = {
            RegisterCanvasLayoutCategory = function(panel, title)
                local cat = { panel = panel, title = title, id = "cat_" .. title }
                function cat:GetID() return self.id end
                return cat
            end,
            RegisterAddOnCategory = function(cat)
                envState.settingsCategories[#envState.settingsCategories + 1] = cat
            end,
            OpenToCategory = function(id)
                envState.openedCategory = id
            end,
        }
    end

    -- Default player unit
    local playerClass = opts.playerClass or "DRUID"
    envState.units.player = {
        guid = "Player-0001",
        class = playerClass,
        auras = {},
        role = opts.playerRole or "NONE",
    }
    _G.PlayerFrame = CreateBlizzardUnitFrame("PlayerFrame", "player", _G.UIParent)

    -- Load all addon files with fresh shared namespace `ns`
    local ns = {}
    for i = 1, #ADDON_FILES do
        local chunk, err = loadfile(ADDON_FILES[i])
        assertTrue(chunk ~= nil, "Failed to load " .. ADDON_FILES[i] .. ": " .. tostring(err))
        chunk("SideBuffs", ns)
    end

    local function fireEvent(ev, arg1)
        local handler = ns.evtFrame:GetScript("OnEvent")
        if handler and ns.evtFrame._events[ev] then
            handler(ns.evtFrame, ev, arg1)
        end
    end

    if not opts.skipLogin then
        fireEvent("PLAYER_LOGIN")
    end

    return ns, fireEvent
end

print("=== SideBuffs Unit Test Suite ===")

-- ─── 1. DRUID TESTS ──────────────────────────────────────────────────────────

runTest("Druid solo: PlayerFrame shows Mark + Thorns (effective self)", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 21849, 467 },
    })
    assertEq(ns.EffectiveThornsMode(), "self", "solo thorns effective mode")
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(ov ~= nil, "PlayerFrame overlay exists")
    assertTrue(ov.buttons.mark and ov.buttons.mark:IsShown(), "Mark secure button shown")
    assertTrue(ov.buttons.thorns and ov.buttons.thorns:IsShown(), "Thorns secure button shown")
    assertEq(ov.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "solo Mark casts single")
    assertEq(ov.buttons.mark:GetAttribute("spell2"), nil, "solo Mark has no secondary")
    assertEq(ov.buttons.mark:GetAttribute("unit"), "player", "unit attr set")
    assertEq(ov.buttons.mark:GetAttribute("unit1"), "player", "unit1 attr set")
    assertEq(ov.buttons.mark:GetAttribute("unit2"), "player", "unit2 attr set")
    assertEq(ov.buttons.mark:GetAttribute("type1"), "spell", "type1 attr set")
    assertTrue(ov.buttons.mark._clicks.LeftButtonDown and ov.buttons.mark._clicks.RightButtonDown
        and ov.buttons.mark._clicks.LeftButtonUp and ov.buttons.mark._clicks.RightButtonUp,
        "all 4 click edges registered")
    assertEq(ov.buttons.thorns:GetAttribute("spell1"), "Thorns", "Thorns spell1")
    AssertZeroTaint()
end)

runTest("Druid 5-man party: always Mark (never Gift), Thorns on tank only, PlayerFrame auto-hides", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 21849, 467 },
    })
    envState.units.party1 = { guid = "Player-0002", class = "WARRIOR", role = "TANK", auras = {} }
    envState.units.party2 = { guid = "Player-0003", class = "MAGE",    role = "DAMAGER", auras = {} }
    envState.units.party3 = { guid = "Player-0004", class = "ROGUE",   role = "DAMAGER", auras = {} }
    envState.units.party4 = { guid = "Player-0005", class = "PRIEST",  role = "HEALER", auras = {} }

    _G.CompactPartyFrameMember1 = CreateBlizzardUnitFrame("CompactPartyFrameMember1", "player")
    _G.CompactPartyFrameMember2 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    _G.CompactPartyFrameMember3 = CreateBlizzardUnitFrame("CompactPartyFrameMember3", "party2")
    _G.CompactPartyFrameMember4 = CreateBlizzardUnitFrame("CompactPartyFrameMember4", "party3")
    _G.CompactPartyFrameMember5 = CreateBlizzardUnitFrame("CompactPartyFrameMember5", "party4")

    fire("GROUP_ROSTER_UPDATE")

    assertEq(ns.EffectiveThornsMode(), "tanks", "party with tank -> thorns tanks")

    -- PlayerFrame must auto-hide because CompactPartyFrameMember1 shows player
    local pOv = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(not (pOv.buttons.mark and pOv.buttons.mark:IsShown()), "PlayerFrame Mark auto-hidden")

    -- All 5 party frames show single Mark of the Wild (never Gift in 5-man!)
    for i = 1, 5 do
        local f = _G["CompactPartyFrameMember" .. i]
        local ov = ns.GetOverlayForFrame(f)
        assertTrue(ov.buttons.mark and ov.buttons.mark:IsShown(), "Member " .. i .. " shows Mark")
        assertEq(ov.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "5-man uses single Mark")
    end

    -- Thorns ONLY on party1 (CompactPartyFrameMember2)
    assertTrue(ns.GetOverlayForFrame(_G.CompactPartyFrameMember2).buttons.thorns:IsShown(), "Tank gets Thorns")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactPartyFrameMember1).buttons.thorns, "Non-tank player skips Thorns")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactPartyFrameMember3).buttons.thorns, "DPS skips Thorns")

    -- Without tank role -> Thorns falls back to self
    envState.units.party1.role = "DAMAGER"
    fire("PLAYER_ROLES_ASSIGNED")
    assertEq(ns.EffectiveThornsMode(), "self", "no tank -> thorns self")
    assertTrue(ns.GetOverlayForFrame(_G.CompactPartyFrameMember1).buttons.thorns:IsShown(), "Self gets Thorns")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactPartyFrameMember2).buttons.thorns:IsShown(), "Ex-tank hides Thorns")
    AssertZeroTaint()
end)

runTest("Druid raid: subgroup threshold (>=3 Gift, <3 Mark), flip-back, dead excluded, Thorns modes", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 21849, 467 },
    })
    envState.inRaid = true

    -- Subgroup 1: raid1 (player), raid2 (MAINTANK), raid3 missing Mark; raid4 has Mark; raid5 dead
    envState.units.raid1 = { guid = "Player-0001", class = "DRUID",   subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "WARRIOR", subgroup = 1, raidRole = "MAINTANK", auras = {} }
    envState.units.raid3 = { guid = "Player-0003", class = "MAGE",    subgroup = 1, auras = {} }
    envState.units.raid4 = { guid = "Player-0004", class = "ROGUE",   subgroup = 1, auras = { { name = "Mark of the Wild", expirationTime = 2000 } } }
    envState.units.raid5 = { guid = "Player-0005", class = "PRIEST",  subgroup = 1, dead = true, auras = {} }

    -- Subgroup 2: raid6, raid7 missing Mark (2 missing < 3), raid8 dead (must not count!)
    envState.units.raid6 = { guid = "Player-0006", class = "WARLOCK", subgroup = 2, auras = {} }
    envState.units.raid7 = { guid = "Player-0007", class = "HUNTER",  subgroup = 2, auras = {} }
    envState.units.raid8 = { guid = "Player-0008", class = "SHAMAN",  subgroup = 2, dead = true, auras = {} }

    for i = 1, 8 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    -- Subgroup 1 has 3 living missing -> left-click Gift, right-click Mark
    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "SG1 (>=3) left-click Gift")
    assertEq(ov1.buttons.mark:GetAttribute("spell2"), "Mark of the Wild", "SG1 (>=3) right-click Mark")

    -- Subgroup 2 has 2 living missing (raid8 dead excluded) -> left-click Mark, right-click Gift
    local ov6 = ns.GetOverlayForFrame(_G.CompactRaidFrame6)
    assertEq(ov6.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "SG2 (<3) left-click Mark")
    assertEq(ov6.buttons.mark:GetAttribute("spell2"), "Gift of the Wild", "SG2 (<3) right-click Gift")

    -- MAINTANK raid2 gets Thorns
    local ov2 = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertTrue(ov2.buttons.thorns and ov2.buttons.thorns:IsShown(), "MAINTANK gets Thorns")
    assertTrue(not (ov6.buttons.thorns and ov6.buttons.thorns:IsShown()), "SG2 DPS no Thorns")

    -- Flip-back: buff raid3 with Mark -> SG1 now has only 2 missing -> flips back to single Mark!
    envState.units.raid3.auras = { { name = "Mark of the Wild", expirationTime = 2000 } }
    fire("UNIT_AURA", "raid3")
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "SG1 flipped back to Mark")
    assertEq(ov1.buttons.mark:GetAttribute("spell2"), "Gift of the Wild", "SG1 secondary Gift")

    -- Thorns modes: everyone & off
    ns.HandleSlashCommand("thorns everyone")
    assertTrue(ov6.buttons.thorns and ov6.buttons.thorns:IsShown(), "thorns=everyone shows on DPS")
    ns.HandleSlashCommand("thorns off")
    assertTrue(not ov2.buttons.thorns:IsShown(), "thorns=off hides on MAINTANK")
    assertTrue(not ov6.buttons.thorns:IsShown(), "thorns=off hides on DPS")
    AssertZeroTaint()
end)

-- ─── 2. MAGE TESTS ───────────────────────────────────────────────────────────

runTest("Mage: AI/AB & mana-class filter (Bear/Cat Druid eligible, Warrior/Rogue skipped & excluded from threshold)", function()
    local ns, fire = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459, 23028 },
    })
    envState.inRaid = true

    -- Subgroup 1: Mage + Bear Druid (powerType=1 Rage!) + Warrior + Rogue + Paladin
    -- Eligible mana classes missing AI: Mage, Druid, Paladin = 3 -> Arcane Brilliance!
    envState.units.raid1 = { guid = "Player-0001", class = "MAGE",    subgroup = 1, powerType = 0, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "DRUID",   subgroup = 1, powerType = 1, auras = {} } -- Bear form!
    envState.units.raid3 = { guid = "Player-0003", class = "WARRIOR", subgroup = 1, powerType = 1, auras = {} }
    envState.units.raid4 = { guid = "Player-0004", class = "ROGUE",   subgroup = 1, powerType = 3, auras = {} }
    envState.units.raid5 = { guid = "Player-0005", class = "PALADIN", subgroup = 1, powerType = 0, auras = {} }

    -- Subgroup 2: 2 Warriors + 1 Rogue + 2 Priests -> ONLY 2 eligible mana classes! Must use single AI!
    envState.units.raid6  = { guid = "Player-0006", class = "WARRIOR", subgroup = 2, powerType = 1, auras = {} }
    envState.units.raid7  = { guid = "Player-0007", class = "WARRIOR", subgroup = 2, powerType = 1, auras = {} }
    envState.units.raid8  = { guid = "Player-0008", class = "ROGUE",   subgroup = 2, powerType = 3, auras = {} }
    envState.units.raid9  = { guid = "Player-0009", class = "PRIEST",  subgroup = 2, powerType = 0, auras = {} }
    envState.units.raid10 = { guid = "Player-0010", class = "DRUID",   subgroup = 2, powerType = 3, auras = {} } -- Cat form!

    for i = 1, 10 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    -- Bear Druid & Cat Druid MUST be eligible!
    local ovBear = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertTrue(ovBear.buttons.intellect and ovBear.buttons.intellect:IsShown(), "Bear Druid gets AI/AB icon")
    assertEq(ovBear.buttons.intellect:GetAttribute("spell1"), "Arcane Brilliance", "SG1 (3 mana classes) uses AB")
    assertEq(ovBear.buttons.intellect:GetAttribute("spell2"), "Arcane Intellect", "SG1 right-click AI")

    -- Warriors & Rogues MUST be skipped!
    assertTrue(not ns.GetOverlayForFrame(_G.CompactRaidFrame3).buttons.intellect, "Warrior skipped for AI")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactRaidFrame4).buttons.intellect, "Rogue skipped for AI")

    -- Subgroup 2 only has 2 mana classes (Priest + Cat Druid), Warriors/Rogues excluded -> single AI!
    local ovCat = ns.GetOverlayForFrame(_G.CompactRaidFrame10)
    assertTrue(ovCat.buttons.intellect and ovCat.buttons.intellect:IsShown(), "Cat Druid gets AI icon")
    assertEq(ovCat.buttons.intellect:GetAttribute("spell1"), "Arcane Intellect", "SG2 (2 mana classes) uses single AI")
    assertEq(ovCat.buttons.intellect:GetAttribute("spell2"), "Arcane Brilliance", "SG2 right-click AB")
    AssertZeroTaint()
end)

-- ─── 3. PRIEST TESTS & SINGLE-PASS WALK VERIFICATION ─────────────────────────

runTest("Priest: Fort/Spirit ON, Shadow default OFF, independent thresholds, single-pass aura walk", function()
    local ns, fire = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 1243, 21562, 14752, 27681, 976, 27683 },
    })
    envState.inRaid = true

    -- Subgroup 1: 2 Warriors + 2 Mana classes (Priest + Mage) missing everything
    -- Fortitude: 4 eligible missing -> Prayer of Fortitude
    -- Spirit: 2 eligible missing (Warriors excluded) -> Divine Spirit
    -- Shadow: default OFF -> not shown!
    envState.units.raid1 = { guid = "Player-0001", class = "PRIEST",  subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "MAGE",    subgroup = 1, auras = {} }
    envState.units.raid3 = { guid = "Player-0003", class = "WARRIOR", subgroup = 1, auras = {} }
    envState.units.raid4 = { guid = "Player-0004", class = "WARRIOR", subgroup = 1, auras = {} }

    for i = 1, 4 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertTrue(ov1.buttons.fortitude and ov1.buttons.fortitude:IsShown(), "Fort shown on Priest")
    assertEq(ov1.buttons.fortitude:GetAttribute("spell1"), "Prayer of Fortitude", "Fort >= 3 -> Prayer")
    assertTrue(ov1.buttons.spirit and ov1.buttons.spirit:IsShown(), "Spirit shown on Priest")
    assertEq(ov1.buttons.spirit:GetAttribute("spell1"), "Divine Spirit", "Spirit < 3 -> single")
    assertTrue(not (ov1.buttons.shadow and ov1.buttons.shadow:IsShown()), "Shadow default OFF")

    local ov3 = ns.GetOverlayForFrame(_G.CompactRaidFrame3)
    assertTrue(ov3.buttons.fortitude and ov3.buttons.fortitude:IsShown(), "Fort shown on Warrior")
    assertTrue(not ov3.buttons.spirit, "Spirit skipped on Warrior")

    -- Enable Shadow Protection and verify single-pass aura walk (AT MOST 1 index walk per unit per RefreshAll!)
    ns.HandleSlashCommand("buff shadow on")
    envState.indexWalkCalls = {}
    ns.RefreshAll()

    assertTrue(ov1.buttons.shadow and ov1.buttons.shadow:IsShown(), "Shadow shown after /sb buff shadow on")
    assertEq(ov1.buttons.shadow:GetAttribute("spell1"), "Prayer of Shadow Protection", "Shadow >= 3 -> Prayer")
    for i = 1, 4 do
        local u = "raid" .. i
        assertEq(envState.indexWalkCalls[u], 1,
            "Single-pass aura walk: " .. u .. " walked exactly once across all 3 Priest buffs + subgroup counts")
    end
    AssertZeroTaint()
end)

-- ─── 4. NON-BUFFING CLASS NO-OP TESTS ────────────────────────────────────────

runTest("Non-buffing classes (Warrior/Rogue/Hunter/Warlock/Paladin/Shaman) are complete no-op", function()
    local unsupported = { "WARRIOR", "ROGUE", "HUNTER", "WARLOCK", "PALADIN", "SHAMAN" }
    for _, cls in ipairs(unsupported) do
        local ns = SetupWorld({ playerClass = cls })
        assertEq(ns.isSupportedClass, false, cls .. " unsupported")
        assertEq(#envState.chatLog, 0, cls .. " prints nothing on PLAYER_LOGIN")
        assertEq(ns.GetOverlayForFrame(PlayerFrame), nil, cls .. " creates no overlay")
        assertEq(#envState.tickers, 0, cls .. " starts no ticker")
        assertEq(#envState.settingsCategories, 0, cls .. " registers no options panel")
        assertEq(envState.hooks.CompactUnitFrame_SetUnit, nil, cls .. " installs no hooks")
    end
end)

-- ─── 5. COMBAT SECRECY CACHE & PRUNING TESTS ─────────────────────────────────

runTest("Combat secrecy: secret proxies never throw, GUID cache serves pre-combat state & expires mid-combat", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    -- Out of combat: player has Mark expiring at t=1060, missing Thorns
    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 1060 },
    }
    ns.RefreshAll()
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(not (ov.buttons.mark and ov.buttons.mark:IsShown()), "Pre-combat Mark present -> hidden")
    assertTrue(ov.buttons.thorns and ov.buttons.thorns:IsShown(), "Pre-combat Thorns missing -> shown")

    -- Enter combat with secret-value proxies throwing on EVERY read/comparison
    envState.inCombat = true
    envState.aurasSecret = true
    envState.throwOnAuraRead = true
    envState.now = 1030
    ns.RefreshAll()

    -- Cache knows Mark still has 30s remaining -> still hidden; Thorns cached missing -> still shown
    assertTrue(not (ov.buttons.mark and ov.buttons.mark:IsShown()), "Mid-combat t=1030 Mark still valid from cache")
    assertTrue(ov.buttons.thorns:IsShown() and ov.buttons.thorns:GetAlpha() == 1.0, "Mid-combat Thorns still shown")

    -- Advance time past Mark expiration (t=1065 > 1060): cache detects expiry mid-combat!
    envState.now = 1065
    ns.RefreshAll()
    assertTrue(ov.fallbacks.mark and ov.fallbacks.mark:IsShown(), "Mid-combat expired Mark triggers fallback icon")

    -- Cache pruning bounds stale entries
    ns.PruneAuraCache(10, 50)
    assertEq(ns.GetAuraCacheSize(), 1, "Recent player entry kept")
    envState.now = 5000
    ns.PruneAuraCache(100, 50)
    assertEq(ns.GetAuraCacheSize(), 0, "Stale cache entry pruned")
end)

-- ─── 6. COMBAT FALLBACK & POST-COMBAT HANDOFF TESTS ──────────────────────────

runTest("Combat lockdown safety: mid-combat drop & dynamic frame use fallback, seamless handoff on PLAYER_REGEN_ENABLED", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    -- Start fully buffed out of combat so secure buttons are hidden before combat begins
    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 2000 },
        { name = "Thorns",           expirationTime = 2000 },
    }
    ns.RefreshAll()
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(ov.buttons.mark and not ov.buttons.mark:IsShown(), "Mark button hidden while buffed")

    -- Enter combat: drop Mark on player (existing hidden secure button) AND add a new frame mid-combat (no button yet)!
    envState.inCombat = true
    fire("PLAYER_REGEN_DISABLED")
    assertTrue(ns.IsTickerActive(), "Ticker activates in combat")

    envState.units.player.auras = {
        { name = "Thorns", expirationTime = 2000 },
    }
    ns.RefreshAll()
    assertTrue(ov.fallbacks.mark and ov.fallbacks.mark:IsShown(), "Mid-combat buff drop shows fallback")
    assertTrue(not ov.buttons.mark:IsShown(), "Did NOT Show() hidden SecureActionButton in combat")

    -- Dynamic new party frame appears mid-combat via hooked CompactUnitFrame_SetUnit
    envState.units.party1 = { guid = "Player-0099", class = "MAGE", auras = {} }
    local dynFrame = CreateBlizzardUnitFrame("CompactPartyFrameMember2", nil)
    _G.CompactPartyFrameMember2 = dynFrame
    CompactUnitFrame_SetUnit(dynFrame, "party1")
    CompactUnitFrame_UpdateAll(dynFrame)

    local dynOv = ns.GetOverlayForFrame(dynFrame)
    assertTrue(dynOv ~= nil and dynOv.fallbacks.mark and dynOv.fallbacks.mark:IsShown(),
        "Dynamic frame mid-combat renders fallback without lockdown error")
    assertTrue(not dynOv.buttons.mark, "No SecureActionButton created on dynamic frame mid-combat")

    -- Nameplate & Personal Resource Display MUST be ignored
    local np = CreateBlizzardUnitFrame("NamePlate1UnitFrame", "player")
    CompactUnitFrame_SetUnit(np, "player")
    CompactUnitFrame_UpdateAll(np)
    assertEq(ns.GetOverlayForFrame(np), nil, "Nameplate strictly ignored")

    local prd = CreateBlizzardUnitFrame("ClassNameplateBarDruidFrame", "player")
    CompactUnitFrame_SetUnit(prd, "player")
    CompactUnitFrame_UpdateAll(prd)
    assertEq(ns.GetOverlayForFrame(prd), nil, "Personal Resource Display strictly ignored")

    -- Leave combat: PLAYER_REGEN_ENABLED seamlessly swaps fallbacks -> clickable SecureActionButtons!
    envState.inCombat = false
    fire("PLAYER_REGEN_ENABLED")
    assertTrue(not ov.fallbacks.mark:IsShown(), "Player fallback hidden after combat")
    assertTrue(ov.buttons.mark and ov.buttons.mark:IsShown(), "Player secure button active after combat")
    assertEq(ov.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "Player button bound to Mark")

    assertTrue(not dynOv.fallbacks.mark:IsShown(), "Dynamic frame fallback hidden after combat")
    assertTrue(dynOv.buttons.mark and dynOv.buttons.mark:IsShown(), "Dynamic frame secure button active after combat")
    assertEq(dynOv.buttons.mark:GetAttribute("unit"), "party1", "Dynamic frame unit bound")
    AssertZeroTaint()
end)

-- ─── 7. PLACEMENT, RANGE ALPHA, WARN COUNTDOWN & OPTIONS/SLASH TESTS ─────────

runTest("Side left/right placement, range alpha, warn countdown, options panel, slash commands & dynamic ticker", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    -- Options panel registered cleanly
    assertEq(#envState.settingsCategories, 1, "Settings category registered")
    ns.HandleSlashCommand("config")
    assertEq(envState.openedCategory, "cat_SideBuffs", "/sb config opens Settings panel")

    -- Default right-side placement on PlayerFrame (slot 0 = Mark, slot 1 = Thorns)
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    local pt0 = ov.buttons.mark._points[1]
    local pt1 = ov.buttons.thorns._points[1]
    assertEq(pt0.point, "LEFT", "right side anchors LEFT")
    assertEq(pt0.relPoint, "RIGHT", "right side anchors to RIGHT")
    assertEq(pt0.x, 4, "playerOffsetX = 4 for slot 0")
    assertEq(pt1.x, 4 + (20 + 2), "slot 1 stacked outward right")

    -- Switch to left side & custom size/offset
    ns.HandleSlashCommand("side left")
    ns.HandleSlashCommand("size 24")
    ns.HandleSlashCommand("offset 6 -2")
    assertEq(ns.db.side, "left", "side updated to left")
    assertEq(ns.db.iconSize, 24, "size updated to 24")
    assertEq(ns.db.offsetX, 6, "offsetX updated")
    assertEq(ns.db.offsetY, -2, "offsetY updated")

    local ptL0 = ov.buttons.mark._points[1]
    local ptL1 = ov.buttons.thorns._points[1]
    assertEq(ptL0.point, "RIGHT", "left side anchors RIGHT")
    assertEq(ptL0.relPoint, "LEFT", "left side anchors to LEFT")
    assertEq(ptL0.x, -4, "left side negative X for slot 0")
    assertEq(ptL1.x, -(4 + (24 + 2)), "left side slot 1 stacks outward left")

    -- Out-of-range alpha on party member
    envState.units.party1 = { guid = "Player-0010", class = "MAGE", auras = {} }
    envState.rangeMap.party1 = false
    local pf1 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    _G.CompactPartyFrameMember2 = pf1
    ns.RefreshAll()
    assertEq(ns.GetOverlayForFrame(pf1).buttons.mark:GetAlpha(), 0.45, "OOR alpha applied")

    -- Expiry warning threshold & countdown text
    ns.HandleSlashCommand("warn 120")
    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 1090 }, -- 90s remaining (<= 120s)
        { name = "Thorns",           expirationTime = 2000 },
    }
    ns.RefreshAll()
    assertTrue(ov.buttons.mark:IsShown(), "Expiring Mark shown when rem <= warnSeconds")
    assertEq(ov.buttons.mark.text:GetText(), "1m", "Countdown text formatted")

    -- Click off -> switches to fallback; off -> hides all; on -> restores
    ns.HandleSlashCommand("click off")
    assertTrue(ov.fallbacks.mark:IsShown() and not ov.buttons.mark:IsShown(), "/sb click off uses fallback")
    ns.HandleSlashCommand("off")
    assertTrue(not ov.fallbacks.mark:IsShown(), "/sb off hides icons")
    assertEq(ns.IsTickerActive(), false, "Ticker stops when addon disabled")
    ns.HandleSlashCommand("on")

    -- Reset restores defaults & ticker stops when everyone is buffed out of combat with warn=0
    ns.HandleSlashCommand("reset")
    assertEq(ns.db.side, "right", "reset restores side=right")
    assertEq(ns.db.iconSize, 20, "reset restores iconSize=20")
    assertEq(ns.db.warnSeconds, 0, "reset restores warnSeconds=0")

    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 2000 },
        { name = "Thorns",           expirationTime = 2000 },
    }
    envState.units.party1.auras = {
        { name = "Mark of the Wild", expirationTime = 2000 },
    }
    ns.RefreshAll()
    assertEq(ns.IsAnyIconVisible(), false, "No icons visible when all buffed")
    assertEq(ns.IsTickerActive(), false, "Ticker cancels itself when idle")

    -- Smoke-test remaining slash commands (status, help, debug, player, groupmin)
    ns.HandleSlashCommand("")
    ns.HandleSlashCommand("help")
    ns.HandleSlashCommand("debug")
    ns.HandleSlashCommand("player off")
    assertEq(ns.db.showOnPlayer, false, "/sb player off")
    ns.HandleSlashCommand("groupmin 2")
    assertEq(ns.db.groupMinMissing, 2, "/sb groupmin 2")
    AssertZeroTaint()
end)

runTest("Options panel degrades gracefully when Settings API is absent", function()
    local ns = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459 },
        noSettings = true,
    })
    assertEq(ns.OpenOptionsPanel(), false, "OpenOptionsPanel returns false cleanly when Settings missing")
end)

runTest("Zero unexpected global leaks across all addon files", function()
    -- Capture globals after initial SetupWorld, reset allowed globals, reload all files
    SetupWorld({ playerClass = "PRIEST", knownSpells = { 1243, 14752 }, skipLogin = true })
    _G.SLASH_SIDEBUFFS1 = nil
    _G.SLASH_SIDEBUFFS2 = nil
    _G.SideBuffsDB = nil

    local before = {}
    for k in pairs(_G) do before[k] = true end

    local ns = {}
    for i = 1, #ADDON_FILES do
        local chunk = assert(loadfile(ADDON_FILES[i]))
        chunk("SideBuffs", ns)
    end
    ns.evtFrame:GetScript("OnEvent")(ns.evtFrame, "PLAYER_LOGIN")

    local allowed = {
        SideBuffsDB = true,
        SLASH_SIDEBUFFS1 = true,
        SLASH_SIDEBUFFS2 = true,
    }
    for k in pairs(_G) do
        if not before[k] and not allowed[k] then
            error("Unexpected global variable leaked: " .. tostring(k))
        end
    end
end)

print(string.format("\nSummary: %d passed, %d failed.", passed, failed))
if failed > 0 then
    os.exit(1)
end
