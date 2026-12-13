-- ============================================================================
-- tools/test_sidebuffs.lua
-- Pure Lua 5.1 comprehensive unit & regression test suite for SideBuffs
-- (WoW Forever Interface 16001)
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
local secretRegistry = setmetatable({}, { __mode = "k" })

local function MakeSecretValue(tag)
    local obj = setmetatable({}, {
        __index    = function() error("secret value field access (" .. tostring(tag) .. ")") end,
        __eq       = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __sub      = function() error("secret value arithmetic (" .. tostring(tag) .. ")") end,
        __lt       = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __le       = function() error("secret value comparison (" .. tostring(tag) .. ")") end,
        __tostring = function() error("secret value tostring (" .. tostring(tag) .. ")") end,
    })
    secretRegistry[obj] = true
    return obj
end

local function CreateMockTexture(owner)
    return {
        _shown = true,
        _desaturated = false,
        SetAllPoints = function() end,
        SetPoint = function() end,
        SetSize = function() end,
        SetWidth = function() end,
        SetHeight = function() end,
        SetTexCoord = function() end,
        SetColorTexture = function(self, r, g, b, a)
            self._color = { r, g, b, a }
            if owner then owner._setColorCalls = (owner._setColorCalls or 0) + 1 end
        end,
        SetTexture = function(self, tex)
            self._texture = tex
            if owner then owner._setTexCalls = (owner._setTexCalls or 0) + 1 end
        end,
        SetDesaturated = function(self, d)
            self._desaturated = (d == true)
        end,
        Show = function(self) self._shown = true end,
        Hide = function(self) self._shown = false end,
        IsShown = function(self) return self._shown end,
    }
end

local function CreateMockFontString()
    return {
        _shown = true,
        _text = "",
        _justifyH = "LEFT",
        _color = { 1, 1, 1 },
        SetPoint = function() end,
        SetFont = function() end,
        SetWidth = function() end,
        SetJustifyH = function(self, j) self._justifyH = j end,
        SetText = function(self, t) self._text = tostring(t or "") end,
        GetText = function(self) return self._text end,
        SetTextColor = function(self, r, g, b) self._color = { r, g, b } end,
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
        _setPointCalls = 0,
        _setTexCalls = 0,
        _setAlphaCalls = 0,
        _setColorCalls = 0,
    }

    function f:GetName() return self._name end
    function f:GetParent() return self._parent end
    function f:IsForbidden() return false end
    function f:SetFrameStrata(s)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button SetFrameStrata() during combat!")
        end
        self._strata = s
    end
    function f:GetFrameStrata() return self._strata end
    function f:SetFrameLevel(l)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button SetFrameLevel() during combat!")
        end
        self._level = l
    end
    function f:GetFrameLevel() return self._level end
    function f:EnableMouse(v) self._mouse = v end
    function f:RegisterEvent(ev) self._events[ev] = true end
    function f:UnregisterAllEvents() self._events = {} end
    function f:RegisterForClicks(...)
        if self._isSecure and envState.inCombat then
            error("COMBAT LOCKDOWN VIOLATION: Secure button RegisterForClicks() during combat!")
        end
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
    function f:SetAlpha(a)
        self._alpha = a
        self._setAlphaCalls = self._setAlphaCalls + 1
    end
    function f:GetAlpha() return self._alpha end
    function f:GetWidth() return self._width end
    function f:GetHeight() return self._height end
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
        self._setPointCalls = self._setPointCalls + 1
        self._points[#self._points + 1] = {
            point = point, relTo = relTo, relPoint = relPoint, x = x or 0, y = y or 0
        }
    end
    function f:CreateTexture() return CreateMockTexture(self) end
    function f:CreateFontString() return CreateMockFontString() end

    envState.createdFrames[#envState.createdFrames + 1] = f
    return f
end

local function CreateBlizzardUnitFrame(name, unit, parent, opts)
    opts = opts or {}
    local f = {
        _name = name,
        _parent = parent,
        _shown = true,
        _strata = opts.strata or "LOW",
        _level = opts.level or 2,
        _left = opts.left or 0,
        _alpha = opts.alpha or 1.0,
        _hooks = {},
        unit = unit,
        displayedUnit = unit,
    }
    if opts.pbHeight then
        f.powerBar = {
            _shown = true,
            _height = opts.pbHeight,
            IsShown = function(self) return self._shown end,
            GetHeight = function(self) return self._height end,
        }
    end
    function f:GetName() return self._name end
    function f:GetParent() return self._parent end
    function f:IsForbidden() return false end
    function f:IsVisible() return self._shown end
    function f:GetFrameStrata() return self._strata end
    function f:GetFrameLevel() return self._level end
    function f:GetLeft() return self._left end
    function f:GetAlpha() return self._alpha end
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
    local initialKeys = { unit = true, displayedUnit = true, powerBar = true }
    for k in pairs(f) do initialKeys[k] = true end
    envState.blizzFrameSnapshots[f] = initialKeys
    return f
end

local function CreateForbiddenNamePlate()
    local f = {}
    function f:IsForbidden() return true end
    function f:GetName() error("FORBIDDEN FRAME ACCESS: GetName() called on forbidden NamePlate!") end
    function f:GetParent() error("FORBIDDEN FRAME ACCESS: GetParent() called on forbidden NamePlate!") end
    function f:IsVisible() error("FORBIDDEN FRAME ACCESS: IsVisible() called on forbidden NamePlate!") end
    function f:HookScript() error("FORBIDDEN FRAME ACCESS: HookScript() called on forbidden NamePlate!") end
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
    -- Druid Mark of the Wild (R1..R7)
    [1126]  = { name = "Mark of the Wild", iconID = 136078 },
    [5232]  = { name = "Mark of the Wild", iconID = 136078 },
    [6756]  = { name = "Mark of the Wild", iconID = 136078 },
    [5234]  = { name = "Mark of the Wild", iconID = 136078 },
    [8907]  = { name = "Mark of the Wild", iconID = 136078 },
    [9884]  = { name = "Mark of the Wild", iconID = 136078 },
    [9885]  = { name = "Mark of the Wild", iconID = 136078 },
    -- Druid Gift of the Wild (R1..R2)
    [21849] = { name = "Gift of the Wild", iconID = 136038 },
    [21850] = { name = "Gift of the Wild", iconID = 136038 },
    -- Druid Thorns (R1..R6)
    [467]   = { name = "Thorns", iconID = 136104 },
    [782]   = { name = "Thorns", iconID = 136104 },
    [1075]  = { name = "Thorns", iconID = 136104 },
    [8914]  = { name = "Thorns", iconID = 136104 },
    [9756]  = { name = "Thorns", iconID = 136104 },
    [9910]  = { name = "Thorns", iconID = 136104 },
    -- Mage Arcane Intellect (R1..R5) & Brilliance (R1)
    [1459]  = { name = "Arcane Intellect",  iconID = 135932 },
    [1460]  = { name = "Arcane Intellect",  iconID = 135932 },
    [1461]  = { name = "Arcane Intellect",  iconID = 135932 },
    [10156] = { name = "Arcane Intellect",  iconID = 135932 },
    [10157] = { name = "Arcane Intellect",  iconID = 135932 },
    [23028] = { name = "Arcane Brilliance", iconID = 135869 },
    -- Mage Armors (Frost / Ice / Mage / Molten, mutually exclusive self-only)
    [168]    = { name = "Frost Armor",  iconID = 135843 },
    [7300]   = { name = "Frost Armor",  iconID = 135843 },
    [7301]   = { name = "Frost Armor",  iconID = 135843 },
    [7302]   = { name = "Ice Armor",    iconID = 135843 },
    [7320]   = { name = "Ice Armor",    iconID = 135843 },
    [10219]  = { name = "Ice Armor",    iconID = 135843 },
    [10220]  = { name = "Ice Armor",    iconID = 135843 },
    [6117]   = { name = "Mage Armor",   iconID = 135991 },
    [22782]  = { name = "Mage Armor",   iconID = 135991 },
    [22783]  = { name = "Mage Armor",   iconID = 135991 },
    [30482]  = { name = "Molten Armor", iconID = 132221 },
    [428741] = { name = "Molten Armor", iconID = 132221 },
    -- Priest Power Word: Fortitude (R1..R6) & Prayer (R1..R2)
    [1243]  = { name = "Power Word: Fortitude", iconID = 135987 },
    [1244]  = { name = "Power Word: Fortitude", iconID = 135987 },
    [1245]  = { name = "Power Word: Fortitude", iconID = 135987 },
    [2791]  = { name = "Power Word: Fortitude", iconID = 135987 },
    [10937] = { name = "Power Word: Fortitude", iconID = 135987 },
    [10938] = { name = "Power Word: Fortitude", iconID = 135987 },
    [21562] = { name = "Prayer of Fortitude",   iconID = 135941 },
    [21564] = { name = "Prayer of Fortitude",   iconID = 135941 },
    -- Priest Divine Spirit (R1..R4) & Prayer (R1)
    [14752] = { name = "Divine Spirit",    iconID = 135898 },
    [14818] = { name = "Divine Spirit",    iconID = 135898 },
    [14819] = { name = "Divine Spirit",    iconID = 135898 },
    [27841] = { name = "Divine Spirit",    iconID = 135898 },
    [27681] = { name = "Prayer of Spirit", iconID = 135946 },
    -- Priest Shadow Protection (R1..R3) & Prayer (R1)
    [976]   = { name = "Shadow Protection",           iconID = 136121 },
    [10957] = { name = "Shadow Protection",           iconID = 136121 },
    [10958] = { name = "Shadow Protection",           iconID = 136121 },
    [27683] = { name = "Prayer of Shadow Protection", iconID = 135945 },
    -- Priest Inner Fire (R1..R6, self-only) & Shadowform (self-only)
    [588]   = { name = "Inner Fire",                  iconID = 135926 },
    [7128]  = { name = "Inner Fire",                  iconID = 135926 },
    [602]   = { name = "Inner Fire",                  iconID = 135926 },
    [1006]  = { name = "Inner Fire",                  iconID = 135926 },
    [10951] = { name = "Inner Fire",                  iconID = 135926 },
    [10952] = { name = "Inner Fire",                  iconID = 135926 },
    [15473] = { name = "Shadowform",                  iconID = 136200 },
}

local ITEM_NAMES = {
    [17020] = "Arcane Powder",
    [17021] = "Wild Berries",
    [17026] = "Wild Thornroot",
    [17028] = "Holy Candle",
    [17029] = "Sacred Candle",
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
        reagents = {
            [17020] = 20,
            [17021] = 20,
            [17026] = 20,
            [17028] = 20,
            [17029] = 20,
        },
        rangeMap = {},
        unitInRangeMap = {},
        unitVisibleMap = {},
        useKeyDown = (opts.useKeyDown ~= false),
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

    if opts.reagents then
        for k, v in pairs(opts.reagents) do
            envState.reagents[k] = v
        end
    end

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

    _G.issecretvalue = function(v) return secretRegistry[v] == true end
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
    _G.C_AddOns = {
        GetAddOnMetadata = function(_, key)
            if key == "Version" then return opts.tocVersion or "1.0.0" end
            return nil
        end,
    }
    _G.C_Item = {
        GetItemCount = function(itemID) return envState.reagents[itemID] or 0 end,
        GetItemNameByID = function(itemID) return ITEM_NAMES[itemID] end,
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
        return u.name or ("Raid" .. idx), 0, u.subgroup or 1, u.level or 60, u.class, u.class, "Zone", u.connected ~= false, u.dead == true, u.raidRole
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
    _G.UnitLevel = function(u)
        local d = envState.units[u]
        if not d then return 0 end
        if d.level ~= nil then return d.level end
        return 60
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

    _G.C_CVar = {
        GetCVarBool = function(name)
            if name == "ActionButtonUseKeyDown" then return envState.useKeyDown end
            return false
        end,
    }
    _G.UnitIsVisible = function(u)
        if envState.unitVisibleMap[u] ~= nil then
            return envState.unitVisibleMap[u]
        end
        return envState.units[u] ~= nil
    end
    _G.UnitInRange = function(u)
        local r = envState.unitInRangeMap[u]
        if type(r) == "table" then
            return r[1], r[2]
        end
        if r ~= nil then
            return r, true
        end
        return true, true
    end
    _G.Enum = { SpellBookSpellBank = { Player = 0 } }
    _G.C_Spell = {
        GetSpellInfo = function(id) return SPELL_CATALOG[id] end,
        IsSpellInRange = function(spellRef, unit)
            local entry = envState.rangeMap[unit]
            if type(entry) == "table" then
                return entry[spellRef]
            elseif entry ~= nil then
                return entry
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
        if not (frame.IsForbidden and frame:IsForbidden()) then
            frame.unit = unit
            frame.displayedUnit = unit
        end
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

    local playerClass = opts.playerClass or "DRUID"
    envState.units.player = {
        guid = "Player-0001",
        class = playerClass,
        level = opts.playerLevel or 60,
        auras = {},
        role = opts.playerRole or "NONE",
    }
    _G.PlayerFrame = CreateBlizzardUnitFrame("PlayerFrame", "player", _G.UIParent)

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

    local function flushTimers()
        local batch = envState.timers
        envState.timers = {}
        for i = 1, #batch do
            batch[i]()
        end
    end

    if not opts.skipLogin then
        fireEvent("PLAYER_LOGIN")
        if opts.deferredTimers then flushTimers() end
    end

    return ns, fireEvent, flushTimers
end

print("=== SideBuffs Unit & Regression Test Suite ===")

-- ─── 1. DRUID TESTS ──────────────────────────────────────────────────────────

runTest("Druid solo: PlayerFrame shows Mark + Thorns (effective self)", function()
    local ns, fire = SetupWorld({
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
        and not ov.buttons.mark._clicks.LeftButtonUp and not ov.buttons.mark._clicks.RightButtonUp,
        "ActionButtonUseKeyDown=true registers Down clicks only")
    envState.useKeyDown = false
    fire("CVAR_UPDATE", "ActionButtonUseKeyDown")
    assertTrue(ov.buttons.mark._clicks.LeftButtonUp and ov.buttons.mark._clicks.RightButtonUp
        and not ov.buttons.mark._clicks.LeftButtonDown and not ov.buttons.mark._clicks.RightButtonDown,
        "CVAR_UPDATE switches to Up clicks only when ActionButtonUseKeyDown=false")
    envState.useKeyDown = true
    fire("CVAR_UPDATE", "ActionButtonUseKeyDown")
    assertEq(ov.buttons.thorns:GetAttribute("spell1"), "Thorns", "Thorns spell1")
    AssertZeroTaint()
end)

runTest("Druid 5-man party: always Mark (never Gift), Thorns on tank only, PlayerFrame auto-hides & OnHide restores", function()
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

    local pOv = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(not (pOv.buttons.mark and pOv.buttons.mark:IsShown()), "PlayerFrame Mark auto-hidden")

    for i = 1, 5 do
        local f = _G["CompactPartyFrameMember" .. i]
        local ov = ns.GetOverlayForFrame(f)
        assertTrue(ov.buttons.mark and ov.buttons.mark:IsShown(), "Member " .. i .. " shows Mark")
        assertEq(ov.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "5-man uses single Mark")
    end

    assertTrue(ns.GetOverlayForFrame(_G.CompactPartyFrameMember2).buttons.thorns:IsShown(), "Tank gets Thorns")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactPartyFrameMember1).buttons.thorns, "Non-tank player skips Thorns")

    -- M6: Hiding CompactPartyFrameMember1 (e.g. toggling Raid-Style Party Frames off) restores PlayerFrame immediately!
    _G.CompactPartyFrameMember1:Hide()
    assertTrue(pOv.buttons.mark and pOv.buttons.mark:IsShown(), "M6: PlayerFrame restored immediately on CompactParty OnHide")

    _G.CompactPartyFrameMember1:Show()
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

    envState.units.raid1 = { guid = "Player-0001", class = "DRUID",   subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "WARRIOR", subgroup = 1, raidRole = "MAINTANK", auras = {} }
    envState.units.raid3 = { guid = "Player-0003", class = "MAGE",    subgroup = 1, auras = {} }
    envState.units.raid4 = { guid = "Player-0004", class = "ROGUE",   subgroup = 1, auras = { { name = "Mark of the Wild", expirationTime = 2000 } } }
    envState.units.raid5 = { guid = "Player-0005", class = "PRIEST",  subgroup = 1, dead = true, auras = {} }

    envState.units.raid6 = { guid = "Player-0006", class = "WARLOCK", subgroup = 2, auras = {} }
    envState.units.raid7 = { guid = "Player-0007", class = "HUNTER",  subgroup = 2, auras = {} }
    envState.units.raid8 = { guid = "Player-0008", class = "SHAMAN",  subgroup = 2, dead = true, auras = {} }

    for i = 1, 8 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "SG1 (>=3) left-click Gift")
    assertEq(ov1.buttons.mark:GetAttribute("spell2"), "Mark of the Wild", "SG1 (>=3) right-click Mark")

    local ov6 = ns.GetOverlayForFrame(_G.CompactRaidFrame6)
    assertEq(ov6.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "SG2 (<3) left-click Mark")
    assertEq(ov6.buttons.mark:GetAttribute("spell2"), "Gift of the Wild", "SG2 (<3) right-click Gift")

    local ov2 = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertTrue(ov2.buttons.thorns and ov2.buttons.thorns:IsShown(), "MAINTANK gets Thorns")
    assertTrue(not (ov6.buttons.thorns and ov6.buttons.thorns:IsShown()), "SG2 DPS no Thorns")

    envState.units.raid3.auras = { { name = "Mark of the Wild", expirationTime = 2000 } }
    fire("UNIT_AURA", "raid3")
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "SG1 flipped back to Mark")
    assertEq(ov1.buttons.mark:GetAttribute("spell2"), "Gift of the Wild", "SG1 secondary Gift")

    ns.HandleSlashCommand("thorns everyone")
    assertTrue(ov6.buttons.thorns and ov6.buttons.thorns:IsShown(), "thorns=everyone shows on DPS")
    ns.HandleSlashCommand("thorns off")
    assertTrue(not ov2.buttons.thorns:IsShown(), "thorns=off hides on MAINTANK")
    AssertZeroTaint()
end)

-- ─── 2. MAGE TESTS ───────────────────────────────────────────────────────────

runTest("Mage: AI/AB & mana-class filter (Bear/Cat Druid eligible, Warrior/Rogue skipped & excluded from threshold)", function()
    local ns, fire = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459, 23028 },
    })
    envState.inRaid = true

    envState.units.raid1 = { guid = "Player-0001", class = "MAGE",    subgroup = 1, powerType = 0, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "DRUID",   subgroup = 1, powerType = 1, auras = {} }
    envState.units.raid3 = { guid = "Player-0003", class = "WARRIOR", subgroup = 1, powerType = 1, auras = {} }
    envState.units.raid4 = { guid = "Player-0004", class = "ROGUE",   subgroup = 1, powerType = 3, auras = {} }
    envState.units.raid5 = { guid = "Player-0005", class = "PALADIN", subgroup = 1, powerType = 0, auras = {} }

    envState.units.raid6  = { guid = "Player-0006", class = "WARRIOR", subgroup = 2, powerType = 1, auras = {} }
    envState.units.raid7  = { guid = "Player-0007", class = "WARRIOR", subgroup = 2, powerType = 1, auras = {} }
    envState.units.raid8  = { guid = "Player-0008", class = "ROGUE",   subgroup = 2, powerType = 3, auras = {} }
    envState.units.raid9  = { guid = "Player-0009", class = "PRIEST",  subgroup = 2, powerType = 0, auras = {} }
    envState.units.raid10 = { guid = "Player-0010", class = "DRUID",   subgroup = 2, powerType = 3, auras = {} }

    for i = 1, 10 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ovBear = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertTrue(ovBear.buttons.intellect and ovBear.buttons.intellect:IsShown(), "Bear Druid gets AI/AB icon")
    assertEq(ovBear.buttons.intellect:GetAttribute("spell1"), "Arcane Brilliance", "SG1 (3 mana) uses AB")
    assertEq(ovBear.buttons.intellect:GetAttribute("spell2"), "Arcane Intellect", "SG1 right-click AI")

    assertTrue(not ns.GetOverlayForFrame(_G.CompactRaidFrame3).buttons.intellect, "Warrior skipped for AI")
    assertTrue(not ns.GetOverlayForFrame(_G.CompactRaidFrame4).buttons.intellect, "Rogue skipped for AI")

    local ovCat = ns.GetOverlayForFrame(_G.CompactRaidFrame10)
    assertTrue(ovCat.buttons.intellect and ovCat.buttons.intellect:IsShown(), "Cat Druid gets AI icon")
    assertEq(ovCat.buttons.intellect:GetAttribute("spell1"), "Arcane Intellect", "SG2 (2 mana) uses single AI")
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

    ns.HandleSlashCommand("buff shadow on")
    envState.indexWalkCalls = {}
    ns.RefreshAll()

    assertTrue(ov1.buttons.shadow and ov1.buttons.shadow:IsShown(), "Shadow shown after /sb buff shadow on")
    assertEq(ov1.buttons.shadow:GetAttribute("spell1"), "Prayer of Shadow Protection", "Shadow >= 3 -> Prayer")
    for i = 1, 4 do
        local u = "raid" .. i
        assertEq(envState.indexWalkCalls[u], 1, "Single-pass aura walk for " .. u)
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

-- ─── 5. RED TEAM CRITICAL & HIGH REGRESSION TESTS ────────────────────────────

runTest("C1: Forbidden NamePlates never throw in hooks, discovery, or overlay checks", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
    })
    local forb = CreateForbiddenNamePlate()
    assertEq(ns.IsSupportedRaidOrPartyFrame(forb), false, "IsSupported rejects forbidden frame")
    assertEq(ns.GetOrCreateOverlay(forb, false), nil, "GetOrCreateOverlay rejects forbidden frame")
    CompactUnitFrame_SetUnit(forb, "nameplate1")
    CompactUnitFrame_UpdateAll(forb)
    ns.UpdateFrameOverlay(forb)
    assertEq(ns.GetOverlayForFrame(forb), nil, "No overlay created for forbidden frame")
end)

runTest("H1: Rank-2-only tomes (Gift R2 21850 / Prayer R2 21564 / Mark R7 9885) detected cleanly", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 9885, 21850 }, -- ONLY Mark R7 & Gift R2 (NO rank 1!)
    })
    envState.inRaid = true
    for i = 1, 3 do
        envState.units["raid" .. i] = { guid = "Player-R" .. i, class = "DRUID", subgroup = 1, level = 60, auras = {} }
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")
    local markDef = ns.activeBuffById.mark
    assertTrue(markDef.knowsSingle, "Mark R7-only detected as knowsSingle")
    assertTrue(markDef.knowsGroup, "Gift R2-only detected as knowsGroup")
    assertEq(markDef.maxGroupRank.id, 21850, "maxGroupRank is Gift R2")
    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "casts Gift R2 by max-rank name")

    -- Priest Prayer of Fortitude R2-only (21564) + Fort R6-only (10938)
    local nsP, fireP = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 10938, 21564 },
    })
    envState.inRaid = true
    for i = 1, 3 do
        envState.units["raid" .. i] = { guid = "Player-P" .. i, class = "PRIEST", subgroup = 1, level = 60, auras = {} }
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fireP("RAID_ROSTER_UPDATE")
    local ovP1 = nsP.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertEq(ovP1.buttons.fortitude:GetAttribute("spell1"), "Prayer of Fortitude", "Prayer R2-only detected")
end)

runTest("H2: Reagent checking (0 reagents -> single + tipNote; R1 reagent fallback -> numeric ID; BAG_UPDATE_DELAYED upgrades)", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 9885, 21849, 21850 },
        reagents = { [17021] = 0, [17026] = 0 }, -- 0 Wild Berries, 0 Wild Thornroot
    })
    envState.inRaid = true
    for i = 1, 3 do
        envState.units["raid" .. i] = { guid = "Player-RG" .. i, class = "DRUID", subgroup = 1, level = 60, auras = {} }
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Mark of the Wild", "0 reagents falls back to single Mark")
    assertEq(ov1.buttons.mark:GetAttribute("spell2"), nil, "0 reagents omits uncastable Gift secondary")
    assertEq(ov1.buttons.mark._tipNote, "Group buff skipped: 0 Wild Thornroot", "tooltip explains missing reagent")

    -- Acquire Wild Berries (17021) ONLY -> falls back to Gift R1 numeric spellID 21849!
    envState.reagents[17021] = 5
    fire("BAG_UPDATE_DELAYED")
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), 21849, "R1 Wild Berries binds numeric Gift R1 spellID")
    assertEq(ov1.buttons.mark._tipPrimary, "Gift of the Wild (Rank 1)", "tooltip shows Rank 1")
    assertEq(ov1.buttons.mark._tipNote, nil, "no missing reagent note when R1 castable")

    -- Acquire Wild Thornroot (17026) -> upgrades to max-rank localized name!
    envState.reagents[17026] = 10
    fire("BAG_UPDATE_DELAYED")
    assertEq(ov1.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "R2 Thornroot restores max-rank Gift")
    assertEq(ov1.buttons.mark._tipPrimary, "Gift of the Wild", "tooltip shows max-rank Gift")
end)

runTest("H3: Target-level downranking, below-min-level skip, UNIT_LEVEL refresh & secret level handling", function()
    local ns, fire = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 1243, 1244, 1245, 2791, 10937, 10938, 14752, 14818, 14819, 27841 },
    })
    -- Level 10 Mage party member: Spirit (minLevel 20) skipped; Fortitude downranks to R2 (1244, minLevel 2; R3 needs 14)
    envState.units.party1 = { guid = "Player-LV10", class = "MAGE", level = 10, auras = {} }
    -- Level 60 Mage party member: max rank localized names
    envState.units.party2 = { guid = "Player-LV60", class = "MAGE", level = 60, auras = {} }
    -- Secret/unknown level Mage: treated as unknown (no downrank)
    envState.units.party3 = { guid = "Player-LVSEC", class = "MAGE", level = MakeSecretValue("lvl"), auras = {} }

    _G.CompactPartyFrameMember1 = CreateBlizzardUnitFrame("CompactPartyFrameMember1", "player")
    _G.CompactPartyFrameMember2 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    _G.CompactPartyFrameMember3 = CreateBlizzardUnitFrame("CompactPartyFrameMember3", "party2")
    _G.CompactPartyFrameMember4 = CreateBlizzardUnitFrame("CompactPartyFrameMember4", "party3")
    fire("GROUP_ROSTER_UPDATE")

    local ov10 = ns.GetOverlayForFrame(_G.CompactPartyFrameMember2)
    assertTrue(ov10.buttons.fortitude and ov10.buttons.fortitude:IsShown(), "lv10 gets downranked Fortitude")
    assertEq(ov10.buttons.fortitude:GetAttribute("spell1"), 1244, "lv10 binds Fortitude R2 numeric spellID")
    assertEq(ov10.buttons.fortitude._tipPrimary, "Power Word: Fortitude (Rank 2)", "lv10 tooltip shows Rank 2")
    assertTrue(not ov10.buttons.spirit, "lv10 skips Divine Spirit (minLevel 20)")

    local ov60 = ns.GetOverlayForFrame(_G.CompactPartyFrameMember3)
    assertEq(ov60.buttons.fortitude:GetAttribute("spell1"), "Power Word: Fortitude", "lv60 binds max-rank name")
    assertEq(ov60.buttons.spirit:GetAttribute("spell1"), "Divine Spirit", "lv60 binds max-rank Spirit name")

    local ovSec = ns.GetOverlayForFrame(_G.CompactPartyFrameMember4)
    assertEq(ovSec.buttons.fortitude:GetAttribute("spell1"), "Power Word: Fortitude", "secret level -> no downrank")

    -- Target levels up to 20 -> UNIT_LEVEL upgrades Fort to R3 (1245) and unlocks Spirit R1 (14752)!
    envState.units.party1.level = 20
    fire("UNIT_LEVEL", "party1")
    assertEq(ov10.buttons.fortitude:GetAttribute("spell1"), 1245, "lv20 upgrades Fortitude to R3 (1245)")
    assertTrue(ov10.buttons.spirit and ov10.buttons.spirit:IsShown(), "lv20 unlocks Divine Spirit")
    assertEq(ov10.buttons.spirit:GetAttribute("spell1"), 14752, "lv20 downranks Spirit to R1 (14752)")
end)

runTest("H4: Battle-Rez stale auraCache invalidation surfaces missing buffs mid-combat under secrecy", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })
    envState.units.party1 = {
        guid = "Player-BREZ",
        class = "WARRIOR",
        role = "TANK",
        auras = {
            { name = "Mark of the Wild", expirationTime = 2000 },
            { name = "Thorns",           expirationTime = 2000 },
        },
    }
    _G.CompactPartyFrameMember1 = CreateBlizzardUnitFrame("CompactPartyFrameMember1", "player")
    _G.CompactPartyFrameMember2 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    fire("GROUP_ROSTER_UPDATE")

    local ovTank = ns.GetOverlayForFrame(_G.CompactPartyFrameMember2)
    assertTrue(not (ovTank.buttons.mark and ovTank.buttons.mark:IsShown()), "Tank pre-combat fully buffed")

    -- Enter combat with secret auras
    envState.inCombat = true
    envState.aurasSecret = true
    envState.throwOnAuraRead = true

    -- Tank dies mid-combat -> UNIT_FLAGS invalidates cache
    envState.units.party1.dead = true
    envState.units.party1.auras = {}
    fire("UNIT_FLAGS", "party1")

    -- Tank accepts Battle-Rez mid-combat while auras are STILL secret!
    envState.units.party1.dead = false
    fire("UNIT_FLAGS", "party1")

    assertTrue(ovTank.fallbacks.mark and ovTank.fallbacks.mark:IsShown(),
        "Battle-rezzed tank immediately shows missing Mark fallback under secret auras")
    assertTrue(ovTank.fallbacks.thorns and ovTank.fallbacks.thorns:IsShown(),
        "Battle-rezzed tank immediately shows missing Thorns fallback under secret auras")
end)

runTest("C3 + H5 + H6: Combat slot collision avoidance, alpha=0 tooltip clear, icon/spell consistency & UIParent fallback", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 21849, 467 },
    })
    envState.inRaid = true

    -- SG1: 3 missing Mark -> Gift at slot 0; raid2 has Thorns initially
    envState.units.raid1 = { guid = "Player-0001", class = "DRUID",   subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "WARRIOR", subgroup = 1, raidRole = "MAINTANK",
        auras = { { name = "Thorns", expirationTime = 2000 } } }
    envState.units.raid3 = { guid = "Player-0003", class = "MAGE",    subgroup = 1, auras = {} }
    envState.units.raid9 = { guid = "Player-0009", class = "HUNTER",  subgroup = 2, auras = {} }

    for _, i in ipairs({ 1, 2, 3 }) do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ov2 = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertEq(ov2.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "Pre-combat raid2 bound to Gift")
    assertEq(ov2.buttons.mark._slotIndex, 0, "Mark button at slot 0")
    assertEq(ov2.buttons.mark.tex._texture, 136038, "Mark button shows Gift icon")

    -- Enter combat!
    envState.inCombat = true

    -- H5: raid3 gets Mark -> SG1 drops to 2 missing, but raid2's locked button MUST keep Gift icon & tooltip (no lie!)
    envState.units.raid3.auras = { { name = "Mark of the Wild", expirationTime = 2000 } }
    ns.RefreshAll()
    assertEq(ov2.buttons.mark:GetAttribute("spell1"), "Gift of the Wild", "Locked button still casts Gift")
    assertEq(ov2.buttons.mark.tex._texture, 136038, "H5: Kept Gift icon matching locked Gift spell1")
    assertEq(ov2.buttons.mark._tipPrimary, "Gift of the Wild", "H5: Kept Gift tooltip matching locked spell1")

    -- C3: raid2 gets Mark (button goes alpha=0 + tooltip cleared) AND Thorns drops mid-combat!
    envState.units.raid2.auras = { { name = "Mark of the Wild", expirationTime = 2000 } }
    ns.RefreshAll()
    assertEq(ov2.buttons.mark:GetAlpha(), 0, "Mark button set to alpha=0 in combat")
    assertEq(ov2.buttons.mark._tipPrimary, nil, "C3: alpha=0 button tooltip cleared")
    assertTrue(ov2.fallbacks.thorns and ov2.fallbacks.thorns:IsShown(), "Thorns fallback shown")
    assertEq(ov2.fallbacks.thorns:GetParent(), UIParent, "H6: Fallback parented to UIParent")
    assertEq(ov2.fallbacks.thorns._lSlot, 1, "C3: Thorns fallback skips occupied slot 0 (alpha=0 btn) -> slot 1")

    -- C3: Mid-combat roster swap changes CompactRaidFrame2.unit from raid2 -> raid9 (missing Mark)
    _G.CompactRaidFrame2.unit = "raid9"
    _G.CompactRaidFrame2.displayedUnit = "raid9"
    ns.RefreshAll()
    assertEq(ov2.buttons.mark:GetAlpha(), 0, "Old raid2 button hidden via alpha=0 after swap")
    assertTrue(ov2.fallbacks.mark and ov2.fallbacks.mark:IsShown(), "raid9 Mark fallback shown")
    assertEq(ov2.fallbacks.mark._lSlot, 1, "C3: Fallback skips occupied slot 0 after wrong-unit swap")
    AssertZeroTaint()
end)

runTest("H7: CompactUnitFrame_UpdateAll coalesces 40 raid calls into 1 single refresh pass (no walk storm)", function()
    local ns, fire, flushTimers = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 1243, 21562, 14752, 27681 },
        deferredTimers = true,
    })
    envState.inRaid = true
    for i = 1, 10 do
        envState.units["raid" .. i] = { guid = "Player-C" .. i, class = "PRIEST", subgroup = 1, auras = {} }
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")
    flushTimers()

    -- Reset walk counter and spam CompactUnitFrame_UpdateAll 40 times!
    envState.indexWalkCalls = {}
    for round = 1, 4 do
        for i = 1, 10 do
            CompactUnitFrame_UpdateAll(_G["CompactRaidFrame" .. i])
        end
    end
    -- Zero synchronous aura walks!
    for i = 1, 10 do
        assertEq(envState.indexWalkCalls["raid" .. i], nil, "H7: zero synchronous walk on UpdateAll")
    end
    -- Single coalesced timer flush -> exactly 1 walk per unit!
    flushTimers()
    for i = 1, 10 do
        assertEq(envState.indexWalkCalls["raid" .. i], 1, "H7: exactly 1 walk after coalesced flush")
    end
end)

runTest("H8: PartyFrame.PartyMemberFramePool:EnumerateActive() discovers modern party frames", function()
    local ns, fire = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459 },
    })
    envState.units.party1 = { guid = "Player-POOL1", class = "PRIEST", auras = {} }
    local pfParent = CreateMockFrame("Frame", "PartyFrame", UIParent)
    local pooledChild = CreateBlizzardUnitFrame(nil, "party1", pfParent) -- anonymous pooled child!
    pfParent.PartyMemberFramePool = {
        EnumerateActive = function()
            local list = { pooledChild }
            local idx = 0
            return function()
                idx = idx + 1
                return list[idx]
            end
        end,
    }
    _G.PartyFrame = pfParent

    fire("GROUP_ROSTER_UPDATE")
    local ov = ns.GetOverlayForFrame(pooledChild)
    assertTrue(ov ~= nil and ov.buttons.intellect and ov.buttons.intellect:IsShown(),
        "H8: Pooled modern PartyFrame child discovered and rendered")
    AssertZeroTaint()
end)

runTest("H9: Secret UnitClass and secret aura fields never throw or leak", function()
    local ns, fire = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459 },
    })
    envState.units.party1 = { guid = "Player-SECCLS", class = MakeSecretValue("cls"), auras = {} }
    _G.CompactPartyFrameMember2 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    fire("GROUP_ROSTER_UPDATE")
    assertEq(ns.UnitHasManaClass("party1"), false, "H9: Secret UnitClass safely returns false")

    -- Secret expirationTime on otherwise plain aura name
    envState.units.player.auras = { { name = "Arcane Intellect", expirationTime = MakeSecretValue("exp") } }
    local st = ns.GetUnitBuffState("player", "intellect")
    assertTrue(st == "UNKNOWN" or st == "NONE" or st == "HAS", "H9: Secret expirationTime handled safely")
end)

runTest("Combat secrecy: secret proxies never throw, GUID cache serves pre-combat state & expires mid-combat", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 1060 },
    }
    ns.RefreshAll()
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(not (ov.buttons.mark and ov.buttons.mark:IsShown()), "Pre-combat Mark present -> hidden")
    assertTrue(ov.buttons.thorns and ov.buttons.thorns:IsShown(), "Pre-combat Thorns missing -> shown")

    envState.inCombat = true
    envState.aurasSecret = true
    envState.throwOnAuraRead = true
    envState.now = 1030
    ns.RefreshAll()

    assertTrue(not (ov.buttons.mark and ov.buttons.mark:IsShown()), "Mid-combat t=1030 Mark still valid from cache")
    assertTrue(ov.buttons.thorns:IsShown() and ov.buttons.thorns:GetAlpha() == 1.0, "Mid-combat Thorns still shown")

    envState.now = 1065
    ns.RefreshAll()
    assertTrue(ov.fallbacks.mark and ov.fallbacks.mark:IsShown(), "Mid-combat expired Mark triggers fallback icon")

    ns.PruneAuraCache(10, 50)
    assertEq(ns.GetAuraCacheSize(), 1, "Recent player entry kept")
    envState.now = 5000
    ns.PruneAuraCache(100, 50)
    assertEq(ns.GetAuraCacheSize(), 0, "Stale cache entry pruned")
end)

runTest("Combat lockdown safety: mid-combat drop & dynamic frame use fallback, seamless handoff on PLAYER_REGEN_ENABLED", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 2000 },
        { name = "Thorns",           expirationTime = 2000 },
    }
    ns.RefreshAll()
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(ov.buttons.mark and not ov.buttons.mark:IsShown(), "Mark button hidden while buffed")

    envState.inCombat = true
    fire("PLAYER_REGEN_DISABLED")
    assertTrue(ns.IsTickerActive(), "Ticker activates in combat")

    envState.units.player.auras = {
        { name = "Thorns", expirationTime = 2000 },
    }
    ns.RefreshAll()
    assertTrue(ov.fallbacks.mark and ov.fallbacks.mark:IsShown(), "Mid-combat buff drop shows fallback")
    assertTrue(not ov.buttons.mark:IsShown(), "Did NOT Show() hidden SecureActionButton in combat")

    envState.units.party1 = { guid = "Player-0099", class = "MAGE", auras = {} }
    local dynFrame = CreateBlizzardUnitFrame("CompactPartyFrameMember2", nil)
    _G.CompactPartyFrameMember2 = dynFrame
    CompactUnitFrame_SetUnit(dynFrame, "party1")
    CompactUnitFrame_UpdateAll(dynFrame)

    local dynOv = ns.GetOverlayForFrame(dynFrame)
    assertTrue(dynOv ~= nil and dynOv.fallbacks.mark and dynOv.fallbacks.mark:IsShown(),
        "Dynamic frame mid-combat renders fallback without lockdown error")
    assertTrue(not dynOv.buttons.mark, "No SecureActionButton created on dynamic frame mid-combat")

    local np = CreateBlizzardUnitFrame("NamePlate1UnitFrame", "player")
    CompactUnitFrame_SetUnit(np, "player")
    CompactUnitFrame_UpdateAll(np)
    assertEq(ns.GetOverlayForFrame(np), nil, "Nameplate strictly ignored")

    local prd = CreateBlizzardUnitFrame("ClassNameplateBarDruidFrame", "player")
    CompactUnitFrame_SetUnit(prd, "player")
    CompactUnitFrame_UpdateAll(prd)
    assertEq(ns.GetOverlayForFrame(prd), nil, "Personal Resource Display strictly ignored")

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

-- ─── 6. MEDIUM & LOW REGRESSION TESTS (M1..M5, L1..L2) & SLASH/OPTIONS ───────

runTest("M1..M5 & L1: TOC version, playeroffset, NaN/inf clamp, combat config guard, zero redundant widget calls, FormatShortTime", function()
    local ns = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        tocVersion = "1.2.3",
        now = 1000,
    })

    -- M1: Version read from C_AddOns.GetAddOnMetadata
    assertEq(ns.VERSION, "1.2.3", "M1: VERSION read from C_AddOns metadata")

    -- L1: FormatShortTime rounding edge case
    assertEq(ns.FormatShortTime(59.6), "1m", "L1: FormatShortTime(59.6) -> 1m")
    assertEq(ns.FormatShortTime(59.4), "59", "L1: FormatShortTime(59.4) -> 59")

    -- M3: NaN / inf clamp safety & offset clamping
    assertEq(ns.Clamp(0 / 0, 12, 36), 12, "M3: NaN clamped to lo")
    assertEq(ns.Clamp(math.huge, -200, 200), -200, "M3: +inf rejected safely")
    assertEq(ns.Clamp(-math.huge, -200, 200), -200, "M3: -inf rejected safely")
    ns.HandleSlashCommand("offset 999 -999")
    assertEq(ns.db.offsetX, 200, "M3: offsetX clamped to 200")
    assertEq(ns.db.offsetY, -200, "M3: offsetY clamped to -200")

    -- M2: /sb playeroffset updates PlayerFrame offset independently
    ns.HandleSlashCommand("playeroffset 12 -5")
    assertEq(ns.db.playerOffsetX, 12, "M2: playerOffsetX set")
    assertEq(ns.db.playerOffsetY, -5, "M2: playerOffsetY set")
    local ov = ns.GetOverlayForFrame(PlayerFrame)
    assertEq(ov.buttons.mark._points[1].x, 12, "M2: PlayerFrame positioned with playerOffsetX=12")
    assertEq(ov.buttons.mark._points[1].y, -5, "M2: PlayerFrame positioned with playerOffsetY=-5")

    -- M5: Unchanged RefreshAll makes ZERO redundant C-widget calls!
    local btn = ov.buttons.mark
    local ptBefore  = btn._setPointCalls
    local texBefore = btn._setTexCalls
    local alpBefore = btn._setAlphaCalls
    local colBefore = btn._setColorCalls
    ns.RefreshAll()
    assertEq(btn._setPointCalls, ptBefore,  "M5: zero redundant SetPoint calls")
    assertEq(btn._setTexCalls,   texBefore, "M5: zero redundant SetTexture calls")
    assertEq(btn._setAlphaCalls, alpBefore, "M5: zero redundant SetAlpha calls")
    assertEq(btn._setColorCalls, colBefore, "M5: zero redundant SetColorTexture calls")

    -- M4: OpenOptionsPanel blocked during combat
    envState.inCombat = true
    assertEq(ns.OpenOptionsPanel(), false, "M4: OpenOptionsPanel blocked in combat")
    ns.HandleSlashCommand("side left")
    assertTrue(envState.chatLog[#envState.chatLog]:find("after combat") ~= nil, "M4: combat deferral noted")
    envState.inCombat = false
    assertEq(ns.OpenOptionsPanel(), true, "M4: OpenOptionsPanel succeeds out of combat")
end)

runTest("Side left/right placement, range alpha, warn countdown, options panel, slash commands & dynamic ticker", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 1126, 467 },
        now = 1000,
    })

    assertEq(#envState.settingsCategories, 1, "Settings category registered")
    ns.HandleSlashCommand("config")
    assertEq(envState.openedCategory, "cat_SideBuffs", "/sb config opens Settings panel")

    local ov = ns.GetOverlayForFrame(PlayerFrame)
    local pt0 = ov.buttons.mark._points[1]
    local pt1 = ov.buttons.thorns._points[1]
    assertEq(pt0.point, "LEFT", "right side anchors LEFT")
    assertEq(pt0.relPoint, "RIGHT", "right side anchors to RIGHT")
    assertEq(pt0.x, 4, "playerOffsetX = 4 for slot 0")
    assertEq(pt1.x, 4 + (20 + 2), "slot 1 stacked outward right")

    ns.HandleSlashCommand("side left")
    ns.HandleSlashCommand("size 24")
    ns.HandleSlashCommand("offset 6 -2")
    assertEq(ns.db.side, "left", "side updated to left")
    assertEq(ns.db.iconSize, 24, "size updated to 24")

    local ptL0 = ov.buttons.mark._points[1]
    local ptL1 = ov.buttons.thorns._points[1]
    assertEq(ptL0.point, "RIGHT", "left side anchors RIGHT")
    assertEq(ptL0.relPoint, "LEFT", "left side anchors to LEFT")
    assertEq(ptL0.x, -4, "left side negative X for slot 0")
    assertEq(ptL1.x, -(4 + (24 + 2)), "left side slot 1 stacks outward left")

    envState.units.party1 = { guid = "Player-0010", class = "MAGE", auras = {} }
    envState.rangeMap.party1 = false
    local pf1 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1")
    _G.CompactPartyFrameMember2 = pf1
    fire("GROUP_ROSTER_UPDATE")
    assertEq(ns.GetOverlayForFrame(pf1).buttons.mark:GetAlpha(), 0.45, "OOR alpha applied")

    ns.HandleSlashCommand("warn 120")
    envState.units.player.auras = {
        { name = "Mark of the Wild", expirationTime = 1090 },
        { name = "Thorns",           expirationTime = 2000 },
    }
    ns.RefreshAll()
    assertTrue(ov.buttons.mark:IsShown(), "Expiring Mark shown when rem <= warnSeconds")
    assertEq(ov.buttons.mark.text:GetText(), "1m", "Countdown text formatted")

    ns.HandleSlashCommand("click off")
    assertTrue(ov.fallbacks.mark:IsShown() and not ov.buttons.mark:IsShown(), "/sb click off uses fallback")
    ns.HandleSlashCommand("off")
    assertTrue(not ov.fallbacks.mark:IsShown(), "/sb off hides icons")
    assertEq(ns.IsTickerActive(), false, "Ticker stops when addon disabled")
    ns.HandleSlashCommand("on")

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
    assertEq(ns.IsTickerActive(), true, "Idle ticker stays at 2.0s while warnPercent=10")
    assertEq(ns.GetTickerInterval(), 2.0, "Idle ticker interval is 2.0s")
    ns.HandleSlashCommand("warnpct 0")
    assertEq(ns.IsTickerActive(), false, "Ticker cancels itself when idle and warnings off")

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

-- ─── 7. v1.1.0 REGRESSION TESTS ─────────────────────────────────────────────

runTest("v1.1.0: Multi-column raid inside BOTTOMRIGHT layout, powerBar clearance, corners & party side auto", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 9885, 21850, 9910 },
        tocVersion = "1.1.0",
    })
    envState.inRaid = true

    -- 2-column 10-man raid: Group 1 at left=100, Group 2 at left=190
    envState.units.raid1 = { guid = "R1", class = "WARRIOR", subgroup = 1, role = "TANK",   auras = {} }
    envState.units.raid2 = { guid = "R2", class = "PRIEST",  subgroup = 1, role = "HEALER", auras = { { name = "Mark of the Wild", expirationTime = 2800, duration = 1800 } } }
    envState.units.raid6 = { guid = "R6", class = "DRUID",   subgroup = 2, role = "DAMAGER",auras = { { name = "Mark of the Wild", expirationTime = 2800, duration = 1800 }, { name = "Thorns", expirationTime = 1600, duration = 600 } } }
    envState.units.raid7 = { guid = "R7", class = "PRIEST",  subgroup = 2, role = "HEALER", auras = {} }
    envState.units.player = envState.units.raid6

    _G.CompactRaidGroup1Member1 = CreateBlizzardUnitFrame("CompactRaidGroup1Member1", "raid1", _G.UIParent, { left = 100, strata = "LOW", level = 2 })
    _G.CompactRaidGroup1Member2 = CreateBlizzardUnitFrame("CompactRaidGroup1Member2", "raid2", _G.UIParent, { left = 100, strata = "LOW", level = 2, pbHeight = 8 })
    _G.CompactRaidGroup2Member1 = CreateBlizzardUnitFrame("CompactRaidGroup2Member1", "raid6", _G.UIParent, { left = 190, strata = "LOW", level = 2, pbHeight = 8 })
    _G.CompactRaidGroup2Member2 = CreateBlizzardUnitFrame("CompactRaidGroup2Member2", "raid7", _G.UIParent, { left = 190, strata = "LOW", level = 2, pbHeight = 8 })
    fire("RAID_ROSTER_UPDATE")

    local ov1 = ns.GetOverlayForFrame(_G.CompactRaidGroup1Member1)
    local ptMark = ov1.buttons.mark._points[1]
    local ptThorns = ov1.buttons.thorns._points[1]
    assertEq(ptMark.relTo, _G.CompactRaidGroup1Member1, "Anchored to own frame")
    assertEq(ptMark.point, "BOTTOMRIGHT", "Auto raid anchors inside BOTTOMRIGHT")
    assertEq(ptMark.x, -2, "Slot 0 inside x")
    assertEq(ptMark.y, 2, "Warrior no powerBar inside y=2")
    assertEq(ptThorns.x, -(2 + 16 + 2), "Slot 1 shifts left by raidIconSize+spacing")
    assertEq(ov1.buttons.mark:GetWidth(), 16, "Raid inside size 16")
    assertEq(ov1.buttons.mark:GetFrameStrata(), "LOW", "Strata synced to LOW")
    assertEq(ov1.buttons.mark:GetFrameLevel(), 12, "Level synced to 2+10=12")

    local ov7 = ns.GetOverlayForFrame(_G.CompactRaidGroup2Member2)
    assertEq(ov7.buttons.mark._points[1].y, 10, "Healer visible powerBar clearance = 8+2 = 10")

    ns.HandleSlashCommand("corner bl")
    assertEq(ov1.buttons.mark._points[1].point, "BOTTOMLEFT", "BOTTOMLEFT corner")
    assertEq(ov1.buttons.mark._points[1].x, 2, "BOTTOMLEFT slot 0 x")
    ns.HandleSlashCommand("corner tr")
    assertEq(ov1.buttons.mark._points[1].point, "TOPRIGHT", "TOPRIGHT corner")
    assertEq(ov7.buttons.mark._points[1].y, -2, "TOPRIGHT ignores bottom powerBar")
    ns.HandleSlashCommand("placement side")
    assertEq(ov1.buttons.mark._points[1].point, "LEFT", "placement=side restores outside anchoring")
    AssertZeroTaint()

    -- 5-man single column keeps side in auto mode
    local nsP, fireP = SetupWorld({ playerClass = "DRUID", knownSpells = { 9885, 9910 } })
    envState.units.party1 = { guid = "P2", class = "WARRIOR", auras = {} }
    _G.CompactPartyFrameMember1 = CreateBlizzardUnitFrame("CompactPartyFrameMember1", "player", _G.UIParent, { left = 20 })
    _G.CompactPartyFrameMember2 = CreateBlizzardUnitFrame("CompactPartyFrameMember2", "party1", _G.UIParent, { left = 20 })
    fireP("GROUP_ROSTER_UPDATE")
    assertEq(nsP.GetOverlayForFrame(_G.CompactPartyFrameMember2).buttons.mark._points[1].point, "LEFT", "Party auto uses side")
    nsP.HandleSlashCommand("placement inside")
    assertEq(nsP.GetOverlayForFrame(_G.CompactPartyFrameMember2).buttons.mark._points[1].point, "BOTTOMRIGHT", "placement=inside forces inside")
    AssertZeroTaint()
end)

runTest("v1.1.0: OOR fallbacks (numeric ID, UnitInRange, frame alpha), desaturation & badges", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 9885, 21850 },
        reagents = { [17026] = 20 },
    })
    envState.inRaid = true
    for i = 1, 4 do
        envState.units["raid" .. i] = { guid = "G-" .. i, class = "PRIEST", subgroup = 1, auras = {} }
    end
    local f1 = CreateBlizzardUnitFrame("CompactRaidFrame1", "raid1", _G.UIParent, { left = 100 })
    local f2 = CreateBlizzardUnitFrame("CompactRaidFrame2", "raid2", _G.UIParent, { left = 100 })
    local f3 = CreateBlizzardUnitFrame("CompactRaidFrame3", "raid3", _G.UIParent, { left = 100 })
    local f4 = CreateBlizzardUnitFrame("CompactRaidFrame4", "raid4", _G.UIParent, { left = 100, alpha = 0.55 })
    _G.CompactRaidFrame1, _G.CompactRaidFrame2, _G.CompactRaidFrame3, _G.CompactRaidFrame4 = f1, f2, f3, f4

    -- raid1 in range; raid2 OOR via numeric spellID; raid3 OOR via UnitInRange; raid4 OOR via frame alpha
    envState.rangeMap.raid2 = { [9885] = false }
    envState.rangeMap.raid3 = { [9885] = nil, ["Mark of the Wild"] = nil }
    envState.unitInRangeMap.raid3 = { false, true }
    envState.rangeMap.raid4 = { [9885] = MakeSecretValue("r4"), ["Mark of the Wild"] = MakeSecretValue("r4s") }
    envState.unitInRangeMap.raid4 = { MakeSecretValue("ur4"), MakeSecretValue("ur4c") }

    fire("RAID_ROSTER_UPDATE")

    local b1 = ns.GetOverlayForFrame(f1).buttons.mark
    local b2 = ns.GetOverlayForFrame(f2).buttons.mark
    local b3 = ns.GetOverlayForFrame(f3).buttons.mark
    local b4 = ns.GetOverlayForFrame(f4).buttons.mark

    -- Only 1 in-range missing -> raid1 casts single Mark (no reagent waste); OOR units still indicate group need ('4')
    assertEq(b1:GetAttribute("spell1"), "Mark of the Wild", "1 in-range missing casts single Mark")
    assertEq(b1:GetAttribute("spell2"), "Gift of the Wild", "Right-click offers Gift")
    assertEq(b1.badge:IsShown(), false, "Single Mark hides group badge")

    assertEq(b2:GetAlpha(), 0.45, "OOR numeric ID alpha=0.45")
    assertTrue(b2.tex._desaturated, "OOR numeric ID desaturated")
    assertEq(b2:GetAttribute("spell1"), "Gift of the Wild", "OOR unit shows group need")
    assertEq(b2.badge:GetText(), "4", "Group badge shows '4'")
    assertEq(b3:GetAlpha(), 0.45, "OOR UnitInRange alpha=0.45")
    assertTrue(b3.tex._desaturated, "OOR UnitInRange desaturated")
    assertEq(b4:GetAlpha(), 0.45, "OOR frame alpha=0.45")
    assertTrue(b4.tex._desaturated, "OOR frame alpha desaturated")

    -- Bring all 4 in range -> Gift primary, cyan border, '4' badge; then 0 Wild Thornroot -> red '!' badge
    envState.rangeMap = {}
    envState.unitInRangeMap = {}
    f4._alpha = 1.0
    ns.RefreshAll()
    assertEq(b1:GetAttribute("spell1"), "Gift of the Wild", "4 in-range -> Gift of the Wild")
    assertEq(b1.badge:GetText(), "4", "Group badge shows '4'")

    envState.reagents[17026] = 0
    fire("BAG_UPDATE_DELAYED")
    assertEq(b1:GetAttribute("spell1"), "Mark of the Wild", "0 Thornroot falls back to Mark")
    assertEq(b1.badge:GetText(), "!", "Missing reagent shows '!' badge")
    assertEq(b1.badge._color[1], 1.00, "Missing reagent badge is red")
    AssertZeroTaint()
end)

runTest("v1.1.0: Under-10% expiry warning, faded alpha, secrecy duration cache & dual-rate ticker", function()
    local ns, fire = SetupWorld({
        playerClass = "DRUID",
        knownSpells = { 9885, 21850, 9910 },
        now = 1000,
    })
    envState.inRaid = true
    local fullMark   = { name = "Mark of the Wild", expirationTime = 2800, duration = 1800 }
    local fullThorns = { name = "Thorns", expirationTime = 1600, duration = 600 }
    envState.units.raid1 = { guid = "E1", class = "WARRIOR", subgroup = 1, role = "TANK", auras = { fullMark, fullThorns } }
    envState.units.raid2 = { guid = "E2", class = "PRIEST",  subgroup = 1, auras = { fullMark } }
    envState.units.raid3 = { guid = "E3", class = "MAGE",    subgroup = 1, auras = { fullMark } }
    envState.units.player = envState.units.raid2

    local f1 = CreateBlizzardUnitFrame("CompactRaidFrame1", "raid1")
    local f2 = CreateBlizzardUnitFrame("CompactRaidFrame2", "raid2")
    local f3 = CreateBlizzardUnitFrame("CompactRaidFrame3", "raid3")
    _G.CompactRaidFrame1, _G.CompactRaidFrame2, _G.CompactRaidFrame3 = f1, f2, f3
    fire("RAID_ROSTER_UPDATE")

    assertEq(ns.IsAnyIconVisible(), false, "Fully buffed -> no icons")
    assertEq(ns.GetTickerInterval(), 2.0, "Idle expiry ticker runs at 2.0s")

    -- 30m Mark at 190s (10.5%) hidden -> 175s (9.7%) shown at 0.65 alpha + "2m" + Expiring tooltip
    envState.units.raid2.auras = { { name = "Mark of the Wild", expirationTime = 1190, duration = 1800 } }
    ns.RefreshAll()
    assertTrue(not (ns.GetOverlayForFrame(f2).buttons.mark and ns.GetOverlayForFrame(f2).buttons.mark:IsShown()), "10.5% Mark hidden")

    envState.units.raid2.auras = { { name = "Mark of the Wild", expirationTime = 1175, duration = 1800 } }
    ns.RefreshAll()
    local b2 = ns.GetOverlayForFrame(f2).buttons.mark
    assertTrue(b2 and b2:IsShown(), "9.7% Mark shown")
    assertEq(b2:GetAlpha(), 0.65, "Expiring Mark faded alpha 0.65")
    assertEq(b2.text:GetText(), "2m", "Expiring Mark countdown text")
    assertTrue(b2._tipTitle:find("^Expiring") ~= nil, "Expiring tooltip label")
    assertEq(ns.GetTickerInterval(), 0.75, "Visible icon promotes ticker to 0.75s")

    -- 10m Thorns at 55s (9.1%) shown at 0.65 alpha + "55"
    envState.units.raid1.auras = { fullMark, { name = "Thorns", expirationTime = 1055, duration = 600 } }
    ns.RefreshAll()
    local b1t = ns.GetOverlayForFrame(f1).buttons.thorns
    assertTrue(b1t and b1t:IsShown(), "9.1% Thorns shown")
    assertEq(b1t:GetAlpha(), 0.65, "Expiring Thorns faded alpha 0.65")
    assertEq(b1t.text:GetText(), "55", "Expiring Thorns countdown '55'")

    -- Combat secrecy preserves duration so crossing <10% mid-combat triggers expiring fallback
    envState.units.raid3.auras = { { name = "Mark of the Wild", expirationTime = 1190, duration = 1800 } }
    ns.RefreshAll()
    envState.inCombat = true
    envState.aurasSecret = true
    envState.throwOnAuraRead = true
    envState.now = 1020
    ns.RefreshAll()
    local fb3 = ns.GetOverlayForFrame(f3).fallbacks.mark
    assertTrue(fb3 and fb3:IsShown(), "Secrecy cache preserves duration and triggers expiring fallback")
    assertEq(fb3:GetAlpha(), 0.65, "Secrecy expiring fallback alpha 0.65")
    assertEq(fb3.text:GetText(), "2m", "Secrecy expiring countdown '2m'")

    envState.inCombat = false
    ns.HandleSlashCommand("warnpct 15")
    assertEq(ns.db.warnPercent, 15, "/sb warnpct 15")
    ns.HandleSlashCommand("warn 10%")
    assertEq(ns.db.warnPercent, 10, "/sb warn 10%")
    AssertZeroTaint()
end)

runTest("Priest Inner Fire: self-only on PlayerFrame/Party/Raid, highest rank, expiry & toggle", function()
    local ns, fire = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 10938, 21564, 27841, 27681, 10952 }, -- Inner Fire R6 only
        now = 1000,
    })

    -- Solo PlayerFrame shows Inner Fire alongside Fort + Spirit
    local pOv = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(pOv.buttons.innerfire and pOv.buttons.innerfire:IsShown(), "Solo PlayerFrame shows Inner Fire")
    assertEq(pOv.buttons.innerfire:GetAttribute("spell1"), "Inner Fire", "Inner Fire casts by localized name")
    assertEq(pOv.buttons.innerfire:GetAttribute("spell2"), nil, "Inner Fire has no group secondary spell")
    assertEq(pOv.buttons.innerfire:GetAttribute("unit"), "player", "Inner Fire binds unit=player")
    assertEq(pOv.buttons.innerfire:GetAttribute("unit1"), "player", "Inner Fire binds unit1=player")

    -- In raid, Inner Fire appears ONLY on the Priest's own raid frame (never allies) and still binds unit="player"
    envState.inRaid = true
    envState.units.raid1 = { guid = "Player-0002", class = "WARRIOR", subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0001", class = "PRIEST",  subgroup = 1, auras = {} } -- player
    envState.units.raid3 = { guid = "Player-0003", class = "PRIEST",  subgroup = 1, auras = {} } -- another priest
    for i = 1, 3 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    assertTrue(not (pOv.buttons.innerfire and pOv.buttons.innerfire:IsShown()), "Solo PlayerFrame hidden in raid")
    local ovAllyWar = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    local ovSelf    = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    local ovAllyPri = ns.GetOverlayForFrame(_G.CompactRaidFrame3)

    assertTrue(not ovAllyWar.buttons.innerfire, "Warrior never gets Inner Fire")
    assertTrue(not ovAllyPri.buttons.innerfire, "Other Priest never gets Inner Fire")
    assertTrue(ovSelf.buttons.innerfire and ovSelf.buttons.innerfire:IsShown(), "Own raid frame shows Inner Fire")
    assertEq(ovSelf.buttons.innerfire:GetAttribute("unit"), "player", "Raid Inner Fire binds unit=player")
    assertEq(ovSelf.buttons.innerfire:GetAttribute("spell1"), "Inner Fire", "Raid Inner Fire casts Inner Fire")

    -- Active Inner Fire hides icon; <= 10% remaining (55s / 600s) surfaces amber expiring countdown
    envState.units.raid2.auras = { { name = "Inner Fire", expirationTime = 1600, duration = 600 } }
    envState.units.player.auras = envState.units.raid2.auras
    fire("UNIT_AURA", "raid2")
    assertTrue(not ovSelf.buttons.innerfire:IsShown(), "Active Inner Fire hides icon")

    envState.units.raid2.auras = { { name = "Inner Fire", expirationTime = 1055, duration = 600 } }
    envState.units.player.auras = envState.units.raid2.auras
    fire("UNIT_AURA", "raid2")
    assertTrue(ovSelf.buttons.innerfire:IsShown(), "Expiring Inner Fire (<10%) surfaces icon")
    assertEq(ovSelf.buttons.innerfire:GetAlpha(), 0.65, "Expiring Inner Fire alpha 0.65")
    assertEq(ovSelf.buttons.innerfire.text:GetText(), "55", "Expiring Inner Fire countdown '55'")

    -- Toggle off and back on via /sb buff innerfire
    ns.HandleSlashCommand("buff innerfire off")
    assertTrue(not ovSelf.buttons.innerfire:IsShown(), "/sb buff innerfire off hides icon")
    ns.HandleSlashCommand("buff innerfire on")
    assertTrue(ovSelf.buttons.innerfire:IsShown(), "/sb buff innerfire on restores icon")

    -- Single-pass aura walk still holds with 4 tracked Priest buffs
    envState.units.raid2.auras = {}
    envState.units.player.auras = {}
    ns.HandleSlashCommand("buff shadow on")
    envState.indexWalkCalls = {}
    ns.RefreshAll()
    assertEq(envState.indexWalkCalls.raid2, 1, "Single-pass aura walk with all 4 Priest buffs active")
    AssertZeroTaint()
end)

runTest("Priest Shadowform: hidden for healers, self-only for Shadow Priests, permanent aura hides cleanly", function()
    -- Healer Priest (does not know Shadowform) -> never tracks or displays Shadowform
    local nsHeal = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 10938, 10952 },
    })
    assertEq(nsHeal.activeBuffById.shadowform.knowsSingle, false, "Healer does not know Shadowform")
    local hOv = nsHeal.GetOverlayForFrame(PlayerFrame)
    assertTrue(not (hOv.buttons.shadowform and hOv.buttons.shadowform:IsShown()), "Healer never sees Shadowform icon")

    -- Shadow Priest (knows Shadowform 15473)
    local ns, fire = SetupWorld({
        playerClass = "PRIEST",
        knownSpells = { 10938, 10952, 15473 },
        now = 1000,
    })
    local pOv = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(pOv.buttons.shadowform and pOv.buttons.shadowform:IsShown(), "Shadow Priest sees Shadowform on PlayerFrame")
    assertEq(pOv.buttons.shadowform:GetAttribute("spell1"), "Shadowform", "Shadowform spell1")
    assertEq(pOv.buttons.shadowform:GetAttribute("unit"), "player", "Shadowform unit=player")

    -- In raid: only on self, never on another Priest
    envState.inRaid = true
    envState.units.raid1 = { guid = "Player-0001", class = "PRIEST", subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0002", class = "PRIEST", subgroup = 1, auras = {} }
    _G.CompactRaidFrame1 = CreateBlizzardUnitFrame("CompactRaidFrame1", "raid1")
    _G.CompactRaidFrame2 = CreateBlizzardUnitFrame("CompactRaidFrame2", "raid2")
    fire("RAID_ROSTER_UPDATE")

    local ovSelf = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    local ovAlly = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    assertTrue(ovSelf.buttons.shadowform and ovSelf.buttons.shadowform:IsShown(), "Own raid frame shows Shadowform")
    assertTrue(not ovAlly.buttons.shadowform, "Ally Priest never sees Shadowform")

    -- Permanent Shadowform aura (expirationTime = 0, duration = 0) hides icon and never triggers expiry
    envState.units.raid1.auras = { { name = "Shadowform", expirationTime = 0, duration = 0 } }
    envState.units.player.auras = envState.units.raid1.auras
    fire("UNIT_AURA", "raid1")
    assertTrue(not ovSelf.buttons.shadowform:IsShown(), "Active permanent Shadowform hides icon")

    -- Dropping Shadowform immediately re-surfaces icon
    envState.units.raid1.auras = {}
    envState.units.player.auras = {}
    fire("UNIT_AURA", "raid1")
    assertTrue(ovSelf.buttons.shadowform:IsShown(), "Dropped Shadowform re-surfaces icon")

    ns.HandleSlashCommand("buff shadowform off")
    assertTrue(not ovSelf.buttons.shadowform:IsShown(), "/sb buff shadowform off hides icon")
    ns.HandleSlashCommand("buff shadowform on")
    assertTrue(ovSelf.buttons.shadowform:IsShown(), "/sb buff shadowform on restores icon")
    AssertZeroTaint()
end)

runTest("Mage Armor: mutually exclusive Molten/Mage/Ice/Frost, priority, right-click alt, /sb armor & self-only", function()
    -- Leveling Mage with only Frost Armor R1
    local nsLow = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 1459, 168 },
    })
    local lowOv = nsLow.GetOverlayForFrame(PlayerFrame)
    assertTrue(lowOv.buttons.armor and lowOv.buttons.armor:IsShown(), "Low-level Mage shows Frost Armor")
    assertEq(lowOv.buttons.armor:GetAttribute("spell1"), "Frost Armor", "Frost Armor spell1")
    assertEq(lowOv.buttons.armor:GetAttribute("spell2"), nil, "Only 1 armor known -> no spell2")

    -- Learning Ice Armor supersedes Frost Armor (no obsolete Frost right-click)
    envState.knownSpells[7302] = true
    local handler = nsLow.evtFrame:GetScript("OnEvent")
    handler(nsLow.evtFrame, "SPELLS_CHANGED")
    assertEq(lowOv.buttons.armor:GetAttribute("spell1"), "Ice Armor", "Ice Armor supersedes Frost Armor")
    assertEq(lowOv.buttons.armor:GetAttribute("spell2"), nil, "Frost Armor not offered as right-click once Ice Armor is known")

    -- Level 60 Mage with Molten + Mage + Ice + Frost
    local ns, fire = SetupWorld({
        playerClass = "MAGE",
        knownSpells = { 10157, 23028, 168, 10220, 22783, 428741 },
        now = 1000,
    })
    local pOv = ns.GetOverlayForFrame(PlayerFrame)
    assertTrue(pOv.buttons.armor and pOv.buttons.armor:IsShown(), "Mage sees Armor on PlayerFrame")
    assertEq(pOv.buttons.armor:GetAttribute("spell1"), "Molten Armor", "auto prefers Molten Armor left-click")
    assertEq(pOv.buttons.armor:GetAttribute("spell2"), "Mage Armor", "auto binds Mage Armor right-click")
    assertEq(pOv.buttons.armor:GetAttribute("unit"), "player", "Armor binds unit=player")

    -- ANY active armor satisfies the mutually exclusive check (Ice Armor hides Molten prompt!)
    envState.units.player.auras = { { name = "Ice Armor", expirationTime = 2800, duration = 1800 } }
    fire("UNIT_AURA", "player")
    assertTrue(not pOv.buttons.armor:IsShown(), "Active Ice Armor satisfies Mage Armor check")

    -- Expiring Ice Armor (<10% remaining = 150s / 1800s) surfaces expiring countdown
    envState.units.player.auras = { { name = "Ice Armor", expirationTime = 1150, duration = 1800 } }
    fire("UNIT_AURA", "player")
    assertTrue(pOv.buttons.armor:IsShown(), "Expiring Ice Armor surfaces warning")
    assertEq(pOv.buttons.armor:GetAlpha(), 0.65, "Expiring armor alpha 0.65")
    assertEq(pOv.buttons.armor.text:GetText(), "2m", "Expiring armor countdown '2m'")

    -- /sb armor preference switches primary/secondary spells cleanly
    envState.units.player.auras = {}
    ns.HandleSlashCommand("armor mage")
    assertEq(pOv.buttons.armor:GetAttribute("spell1"), "Mage Armor", "/sb armor mage sets left-click to Mage Armor")
    assertEq(pOv.buttons.armor:GetAttribute("spell2"), "Molten Armor", "/sb armor mage sets right-click to Molten Armor")

    ns.HandleSlashCommand("armor ice")
    assertEq(pOv.buttons.armor:GetAttribute("spell1"), "Ice Armor", "/sb armor ice sets left-click to Ice Armor")
    assertEq(pOv.buttons.armor:GetAttribute("spell2"), "Molten Armor", "/sb armor ice sets right-click to Molten Armor")

    -- In raid: armor appears ONLY on Mage's own raid frame, never on ally Mage or Warrior
    envState.inRaid = true
    envState.units.raid1 = { guid = "Player-0002", class = "MAGE",    subgroup = 1, auras = {} }
    envState.units.raid2 = { guid = "Player-0001", class = "MAGE",    subgroup = 1, auras = {} } -- player
    envState.units.raid3 = { guid = "Player-0003", class = "WARRIOR", subgroup = 1, auras = {} }
    for i = 1, 3 do
        _G["CompactRaidFrame" .. i] = CreateBlizzardUnitFrame("CompactRaidFrame" .. i, "raid" .. i)
    end
    fire("RAID_ROSTER_UPDATE")

    local ovAllyMage = ns.GetOverlayForFrame(_G.CompactRaidFrame1)
    local ovSelfMage = ns.GetOverlayForFrame(_G.CompactRaidFrame2)
    local ovWar      = ns.GetOverlayForFrame(_G.CompactRaidFrame3)
    assertTrue(not ovAllyMage.buttons.armor, "Ally Mage never gets Armor icon")
    assertTrue(not ovWar.buttons.armor, "Warrior never gets Armor icon")
    assertTrue(ovSelfMage.buttons.armor and ovSelfMage.buttons.armor:IsShown(), "Own raid frame shows Armor")
    assertEq(ovSelfMage.buttons.armor:GetAttribute("unit"), "player", "Raid Armor binds unit=player")

    ns.HandleSlashCommand("buff armor off")
    assertTrue(not ovSelfMage.buttons.armor:IsShown(), "/sb buff armor off hides icon")
    AssertZeroTaint()
end)

print(string.format("\nSummary: %d passed, %d failed.", passed, failed))
if failed > 0 then
    os.exit(1)
end
