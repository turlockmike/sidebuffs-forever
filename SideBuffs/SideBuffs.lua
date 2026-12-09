-- ============================================================================
-- SideBuffs - SideBuffs.lua
-- Event orchestration, coalesced refresh scheduler, and on-demand ticker
-- ============================================================================

local _, ns = ...

ns.isSupportedClass = false
ns.inRefreshPass = false

local refreshQueued = false
local unitFlushQueued = false
local dirtyUnits = {}
local ticker = nil
local tickerInterval = nil

-- ─── Dynamic Dual-Rate Ticker (Active Only When Needed) ─────────────────────

local function DesiredTickerInterval()
    if not ns.isSupportedClass or not ns.db or not ns.db.enabled then
        return nil
    end
    local inCombat = (InCombatLockdown and InCombatLockdown()) and true or false
    if ns.IsAnyIconVisible() or inCombat then
        return 0.75
    end
    local warnOn = ((ns.db.warnPercent and ns.db.warnPercent > 0)
        or (ns.db.warnSeconds and ns.db.warnSeconds > 0)) and true or false
    if warnOn then
        return 2.0
    end
    return nil
end

function ns.IsTickerActive()
    return ticker ~= nil
end

function ns.GetTickerInterval()
    return tickerInterval
end

function ns.UpdateTickerState()
    local desired = DesiredTickerInterval()
    if desired == tickerInterval then
        return
    end

    if ticker then
        if ticker.Cancel then
            ticker:Cancel()
        end
        ticker = nil
        tickerInterval = nil
    end

    if desired and C_Timer and C_Timer.NewTicker then
        tickerInterval = desired
        ticker = C_Timer.NewTicker(desired, function()
            if DesiredTickerInterval() == nil then
                if ticker and ticker.Cancel then
                    ticker:Cancel()
                end
                ticker = nil
                tickerInterval = nil
                return
            end
            ns.RefreshAll()
        end)
    end
end

-- ─── Refresh & Coalesced Scheduling ──────────────────────────────────────────

function ns.RefreshAll()
    refreshQueued = false
    unitFlushQueued = false
    ns.Wipe(dirtyUnits)
    ns.ResetSubgroupCounts()

    if not ns.isSupportedClass then return end

    ns.inRefreshPass = true
    ns.BeginAuraPass()
    if ns.UpdateLayoutModeCache then
        ns.UpdateLayoutModeCache()
    end
    ns.SetAnyIconVisible(false)

    local tracked = ns.GetTrackedFrames()
    for frame in pairs(tracked) do
        local ov = ns.GetOverlayForFrame(frame)
        if ov and not ov.isPlayerFrame then
            ns.UpdateFrameOverlay(frame)
        end
    end
    if PlayerFrame and ns.GetOverlayForFrame(PlayerFrame) then
        ns.UpdateFrameOverlay(PlayerFrame)
    end

    ns.EndAuraPass()
    ns.inRefreshPass = false
    ns.UpdateTickerState()
end

function ns.ScheduleRefresh()
    if not ns.isSupportedClass or refreshQueued then return end
    refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, ns.RefreshAll)
    else
        ns.RefreshAll()
    end
end

local function FlushDirtyUnits()
    unitFlushQueued = false
    if refreshQueued or not ns.isSupportedClass then
        ns.Wipe(dirtyUnits)
        return
    end

    ns.BeginAuraPass()
    local needFull = false
    local tracked = ns.GetTrackedFrames()

    for unit in pairs(dirtyUnits) do
        dirtyUnits[unit] = nil
        local touched = false
        for frame in pairs(tracked) do
            local ov = ns.GetOverlayForFrame(frame)
            if ov then
                local fUnit = ns.GetFrameUnit(frame, ov.isPlayerFrame)
                if fUnit and (fUnit == unit or (UnitExists and UnitExists(fUnit) and UnitIsUnit and UnitIsUnit(fUnit, unit))) then
                    ns.UpdateFrameOverlay(frame)
                    touched = true
                end
            end
        end
        if not touched then
            needFull = true
        end
    end

    ns.EndAuraPass()

    if needFull then
        ns.ScheduleRefresh()
    else
        ns.RecomputeAnyIconVisible()
        ns.UpdateTickerState()
    end
end

function ns.ScheduleUnitRefresh(unit)
    if not ns.isSupportedClass or not ns.IsValidUnitToken(unit) or refreshQueued then
        return
    end
    if IsInRaid and IsInRaid() then
        -- Subgroup missing counts can flip the entire subgroup between single and group buff
        ns.ScheduleRefresh()
        return
    end

    dirtyUnits[unit] = true
    if unitFlushQueued then return end
    unitFlushQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, FlushDirtyUnits)
    else
        FlushDirtyUnits()
    end
end

-- ─── Event Wiring ────────────────────────────────────────────────────────────

local evtFrame = CreateFrame("Frame", "SideBuffsEventFrame")
ns.evtFrame = evtFrame

ns.SafeRegisterEvents(evtFrame,
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "UNIT_AURA",
    "UNIT_LEVEL",
    "GROUP_ROSTER_UPDATE",
    "RAID_ROSTER_UPDATE",
    "PLAYER_ROLES_ASSIGNED",
    "ROLE_CHANGED_INFORM",
    "SPELLS_CHANGED",
    "PLAYER_TALENT_UPDATE",
    "ACTIVE_TALENT_GROUP_CHANGED",
    "BAG_UPDATE_DELAYED",
    "BAG_UPDATE",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED",
    "UNIT_CONNECTION",
    "UNIT_FLAGS",
    "PLAYER_DEAD",
    "PLAYER_ALIVE",
    "PLAYER_UNGHOST",
    "CVAR_UPDATE"
)

evtFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        local _, cls = UnitClass("player")
        if not ns.InitClassBuffs(cls) then
            ns.isSupportedClass = false
            if evtFrame.UnregisterAllEvents then
                pcall(evtFrame.UnregisterAllEvents, evtFrame)
            end
            return
        end

        ns.isSupportedClass = true
        ns.EnsureDB()
        ns.RefreshSpells()
        ns.ForgetRoster()
        ns.InstallCompactFrameHooks()
        ns.RegisterOptionsPanel()
        ns.DiscoverFrames()
        ns.ScheduleRefresh()

        ns.Say("Loaded for " .. tostring(cls) .. ". Type |cffffffff/sb help|r for options.")
        return
    end

    if not ns.isSupportedClass then return end

    if event == "UNIT_AURA" or event == "UNIT_CONNECTION" or event == "UNIT_LEVEL" then
        if ns.IsValidUnitToken(arg1) then
            ns.ScheduleUnitRefresh(arg1)
        end
    elseif event == "UNIT_FLAGS" then
        if ns.IsValidUnitToken(arg1) then
            if UnitIsDeadOrGhost and UnitIsDeadOrGhost(arg1) then
                ns.MarkUnitDeadInCache(arg1)
            end
            ns.ScheduleUnitRefresh(arg1)
        end
    elseif event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE" then
        if ns.ClassHasGroupBuff() and ((IsInRaid and IsInRaid()) or ns.IsAnyIconVisible()) then
            ns.ScheduleRefresh()
        end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
        ns.ForgetRoster()
        ns.DiscoverFrames()
        ns.ScheduleRefresh()
    elseif event == "PLAYER_ROLES_ASSIGNED" or event == "ROLE_CHANGED_INFORM" then
        ns.ForgetRoster()
        ns.ScheduleRefresh()
    elseif event == "SPELLS_CHANGED"
        or event == "PLAYER_TALENT_UPDATE"
        or event == "ACTIVE_TALENT_GROUP_CHANGED"
    then
        ns.RefreshSpells()
        ns.ScheduleRefresh()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.UpdateTickerState()
    elseif event == "PLAYER_DEAD" then
        ns.MarkUnitDeadInCache("player")
        ns.ForgetRoster()
        ns.ScheduleRefresh()
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.ForgetRoster()
        ns.DiscoverFrames()
        ns.ScheduleRefresh()
    elseif event == "CVAR_UPDATE" then
        if arg1 == "ActionButtonUseKeyDown" and ns.RefreshClickRegistrations then
            ns.RefreshClickRegistrations()
        end
    elseif event == "PLAYER_REGEN_ENABLED"
        or event == "PLAYER_ALIVE"
        or event == "PLAYER_UNGHOST"
    then
        ns.ForgetRoster()
        ns.ScheduleRefresh()
    end
end)
