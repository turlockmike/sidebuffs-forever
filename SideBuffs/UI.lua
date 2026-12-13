-- ============================================================================
-- SideBuffs - UI.lua
-- Zero-taint side-anchored SecureActionButton overlays & combat fallbacks
-- ============================================================================

local _, ns = ...

-- All overlay references stay in addon-local tables; NEVER write fields onto
-- Blizzard CompactUnitFrames or PlayerFrame.
local overlays = {}
local trackedFrames = {}
local anyIconVisible = false
local hooksInstalled = false
local cachedMultiCol = nil

local VALID_STRATA = {
    BACKGROUND        = true,
    LOW               = true,
    MEDIUM            = true,
    HIGH              = true,
    DIALOG            = true,
    FULLSCREEN        = true,
    FULLSCREEN_DIALOG = true,
    TOOLTIP           = true,
}

-- ─── Forbidden & Supported Frame Validation ──────────────────────────────────

local function IsForbiddenFrame(frame)
    if not frame or type(frame) ~= "table" then return true end
    if frame.IsForbidden then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return true end
    end
    return false
end

function ns.IsSupportedRaidOrPartyFrame(frame)
    if IsForbiddenFrame(frame) then return false end

    local name = frame.GetName and frame:GetName()
    if type(name) == "string" then
        if name:match("^CompactRaidFrame%d+$")
            or name:match("^CompactRaidGroup%d+Member%d+$")
            or name:match("^CompactPartyFrameMember%d+$")
            or name:match("^PartyMemberFrame%d+$")
        then
            return true
        end
        return false
    end

    if PartyFrame and frame.GetParent and frame:GetParent() == PartyFrame then
        local unit = frame.displayedUnit or frame.unit
        if type(unit) == "string" and unit:match("^party%d+$") then
            return true
        end
    end
    return false
end

function ns.GetFrameUnit(frame, isPlayerFrame)
    if isPlayerFrame then return "player" end
    if IsForbiddenFrame(frame) then return nil end
    local unit = frame.displayedUnit or frame.unit
    if ns.IsValidUnitToken(unit) then
        return unit
    end
    return nil
end

-- ─── Visual & Secure Widget Builders ─────────────────────────────────────────

local function AttachIconVisuals(widget, borderR, borderG, borderB)
    local bg = widget:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(widget)
    bg:SetColorTexture(0, 0, 0, 0.88)
    widget.bg = bg

    local tex = widget:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", widget, "TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", -1, 1)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    widget.tex = tex

    local function MakeEdge()
        local e = widget:CreateTexture(nil, "OVERLAY")
        e:SetColorTexture(borderR, borderG, borderB, 0.90)
        return e
    end

    local top    = MakeEdge()
    local bottom = MakeEdge()
    local left   = MakeEdge()
    local right  = MakeEdge()
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", widget, "TOPRIGHT", 0, 0)
    bottom:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 0, 0)
    left:SetWidth(1)
    left:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", 0, 0)
    right:SetWidth(1)
    right:SetPoint("TOPRIGHT", widget, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 0, 0)
    widget.edges = { top, bottom, left, right }

    local text = widget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER", widget, "CENTER", 0, 0)
    if text.SetFont and STANDARD_TEXT_FONT then
        text:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    end
    text:Hide()
    widget.text = text

    local badge = widget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 0, 0)
    if badge.SetFont and STANDARD_TEXT_FONT then
        badge:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    end
    badge:Hide()
    widget.badge = badge

    widget._lastBorderR = borderR
    widget._lastBorderG = borderG
    widget._lastBorderB = borderB
    widget._lastText    = false
    widget._lastBadge   = false
    widget._lastBadgeR  = nil
    widget._lastBadgeG  = nil
    widget._lastBadgeB  = nil
    widget._lastDesat   = false
    widget._lastTex     = nil
    widget._lastAlpha   = nil
end

local function SetWidgetBorderColor(widget, r, g, b)
    if widget._lastBorderR == r and widget._lastBorderG == g and widget._lastBorderB == b then
        return
    end
    local edges = widget.edges
    if not edges then return end
    for i = 1, 4 do
        edges[i]:SetColorTexture(r, g, b, 0.90)
    end
    widget._lastBorderR = r
    widget._lastBorderG = g
    widget._lastBorderB = b
end

local function ShouldUseKeyDown()
    local getter = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
    if type(getter) == "function" then
        local ok, val = pcall(getter, "ActionButtonUseKeyDown")
        if ok and not (issecretvalue and issecretvalue(val)) and type(val) == "boolean" then
            return val
        end
    end
    return true
end

function ns.ApplyClickRegistration(btn)
    if not btn or (InCombatLockdown and InCombatLockdown()) then return end
    local useDown = ShouldUseKeyDown()
    if btn._useKeyDown == useDown then return end
    if useDown then
        btn:RegisterForClicks("LeftButtonDown", "RightButtonDown")
    else
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end
    btn._useKeyDown = useDown
end

function ns.RefreshClickRegistrations()
    if InCombatLockdown and InCombatLockdown() then return end
    for _, ov in pairs(overlays) do
        if ov and ov.buttons then
            for _, btn in pairs(ov.buttons) do
                ns.ApplyClickRegistration(btn)
            end
        end
    end
end

local function CreateSecureIconButton(def)
    if InCombatLockdown and InCombatLockdown() then return nil end

    local btn = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(20)
    btn._lStrata = "MEDIUM"
    btn._lLevel  = 20
    btn:EnableMouse(true)
    ns.ApplyClickRegistration(btn)

    local b = def.border
    AttachIconVisuals(btn, b[1], b[2], b[3])

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 1, 1, 0.30)

    btn:SetScript("OnEnter", function(self)
        if not self._tipPrimary or self:GetAlpha() == 0 then return end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self._tipTitle or "SideBuffs", 1, 0.49, 0.04)
        GameTooltip:AddLine("Left-click: " .. tostring(self._tipPrimary), 1, 1, 1)
        if self._tipSecondary and self._tipSecondary ~= self._tipPrimary then
            GameTooltip:AddLine("Right-click: " .. tostring(self._tipSecondary), 0.85, 0.85, 0.85)
        end
        if self._tipNote then
            GameTooltip:AddLine(tostring(self._tipNote), 1.0, 0.82, 0.25)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    btn._attrsInit = false
    btn:Hide()
    return btn
end

-- Always parent fallback icons to UIParent (never to protected Blizzard frames)
-- so combat never mutates Blizzard children and scale matches secure buttons.
local function CreateFallbackIcon(def)
    local f = CreateFrame("Frame", nil, UIParent)
    f:EnableMouse(false)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(18)
    f._lStrata = "MEDIUM"
    f._lLevel  = 18
    local b = def.border
    AttachIconVisuals(f, b[1], b[2], b[3])
    f:Hide()
    return f
end

local function IsMultiColumnLayout()
    if IsInRaid and IsInRaid() then
        return true
    end
    local minLeft, maxLeft = nil, nil
    for frame in pairs(trackedFrames) do
        local ov = overlays[frame]
        if ov and not ov.isPlayerFrame and not IsForbiddenFrame(frame) and frame.IsVisible and frame:IsVisible() then
            local ok, left = pcall(function() return frame.GetLeft and frame:GetLeft() end)
            if ok and not (issecretvalue and issecretvalue(left)) and ns.IsFiniteNumber(left) then
                if not minLeft or left < minLeft then minLeft = left end
                if not maxLeft or left > maxLeft then maxLeft = left end
                if (maxLeft - minLeft) > 20 then
                    return true
                end
            end
        end
    end
    return false
end

function ns.UpdateLayoutModeCache()
    cachedMultiCol = IsMultiColumnLayout()
end

local function ResolvePlacementMode(isPlayerFrame)
    if isPlayerFrame then
        return "side"
    end
    local mode = (ns.db and ns.db.placement) or "auto"
    if mode == "inside" or mode == "side" then
        return mode
    end
    if cachedMultiCol == nil then
        cachedMultiCol = IsMultiColumnLayout()
    end
    return cachedMultiCol and "inside" or "side"
end

local function GetBottomClearance(targetFrame, baseY)
    local pb = targetFrame and targetFrame.powerBar
    if pb then
        local okShown, shown = pcall(function() return pb.IsShown and pb:IsShown() end)
        if okShown and shown then
            local okH, h = pcall(function() return pb.GetHeight and pb:GetHeight() end)
            if okH and not (issecretvalue and issecretvalue(h)) and ns.IsFiniteNumber(h) and h > 0 and h < 24 then
                return ns.Round(h) + baseY
            end
        end
    end
    return baseY
end

local function SyncWidgetLayer(widget, targetFrame, isFallback)
    local strata = "MEDIUM"
    if targetFrame and targetFrame.GetFrameStrata then
        local okS, s = pcall(targetFrame.GetFrameStrata, targetFrame)
        if okS and not (issecretvalue and issecretvalue(s)) and VALID_STRATA[s] then
            strata = s
        end
    end

    local level = 1
    if targetFrame and targetFrame.GetFrameLevel then
        local okL, l = pcall(targetFrame.GetFrameLevel, targetFrame)
        if okL and not (issecretvalue and issecretvalue(l)) and ns.IsFiniteNumber(l) then
            level = l
        end
    end

    local targetLevel = level + (isFallback and 8 or 10)
    if widget._lStrata ~= strata then
        widget:SetFrameStrata(strata)
        widget._lStrata = strata
    end
    if widget._lLevel ~= targetLevel then
        widget:SetFrameLevel(targetLevel)
        widget._lLevel = targetLevel
    end
end

local function PositionSideWidget(widget, targetFrame, isPlayerFrame, slotIndex)
    local db        = ns.db or ns.DEFAULTS
    local mode      = ResolvePlacementMode(isPlayerFrame)
    local spacing   = db.iconSpacing or 2
    local size, anchor, ox, oy, clearance

    if mode == "inside" then
        size      = db.raidIconSize or 16
        anchor    = db.insideAnchor or "BOTTOMRIGHT"
        ox        = db.insideOffsetX or 2
        oy        = db.insideOffsetY or 2
        clearance = (anchor == "BOTTOMRIGHT" or anchor == "BOTTOMLEFT")
            and GetBottomClearance(targetFrame, oy)
            or oy
    else
        size      = db.iconSize or 20
        anchor    = db.side or "right"
        ox        = isPlayerFrame and (db.playerOffsetX or 4) or (db.offsetX or 3)
        oy        = isPlayerFrame and (db.playerOffsetY or 0) or (db.offsetY or 0)
        clearance = 0
    end

    if widget._lFrame == targetFrame
        and widget._lMode == mode
        and widget._lAnchor == anchor
        and widget._lSize == size
        and widget._lSpace == spacing
        and widget._lOx == ox
        and widget._lOy == oy
        and widget._lClear == clearance
        and widget._lSlot == slotIndex
    then
        return
    end

    widget:SetSize(size, size)
    widget:ClearAllPoints()

    if mode == "inside" then
        if anchor == "BOTTOMLEFT" then
            widget:SetPoint("BOTTOMLEFT", targetFrame, "BOTTOMLEFT", ox + slotIndex * (size + spacing), clearance)
        elseif anchor == "TOPRIGHT" then
            widget:SetPoint("TOPRIGHT", targetFrame, "TOPRIGHT", -(ox + slotIndex * (size + spacing)), -oy)
        else
            widget:SetPoint("BOTTOMRIGHT", targetFrame, "BOTTOMRIGHT", -(ox + slotIndex * (size + spacing)), clearance)
        end
    else
        local isLeft     = (anchor == "left")
        local myPoint    = isLeft and "RIGHT" or "LEFT"
        local theirPoint = isLeft and "LEFT"  or "RIGHT"
        local dir        = isLeft and -1 or 1
        local x          = dir * (ox + slotIndex * (size + spacing))
        widget:SetPoint(myPoint, targetFrame, theirPoint, x, oy)
    end

    widget._lFrame  = targetFrame
    widget._lMode   = mode
    widget._lAnchor = anchor
    widget._lSize   = size
    widget._lSpace  = spacing
    widget._lOx     = ox
    widget._lOy     = oy
    widget._lClear  = clearance
    widget._lSlot   = slotIndex
end

local function HideSlotPair(btn, fallback)
    if fallback and fallback:IsShown() then
        fallback:Hide()
    end
    if btn and btn:IsShown() then
        btn._tipPrimary   = nil
        btn._tipSecondary = nil
        btn._tipNote      = nil
        if InCombatLockdown and InCombatLockdown() then
            if btn._lastAlpha ~= 0 then
                btn:SetAlpha(0)
                btn._lastAlpha = 0
            end
        else
            btn:Hide()
        end
    end
end

local function HideOverlay(ov)
    if not ov then return end
    for bid, fb in pairs(ov.fallbacks) do
        HideSlotPair(ov.buttons[bid], fb)
    end
    for bid, btn in pairs(ov.buttons) do
        if not ov.fallbacks[bid] then
            HideSlotPair(btn, nil)
        end
    end
end

function ns.GetOrCreateOverlay(blizzFrame, isPlayerFrame)
    if IsForbiddenFrame(blizzFrame) then return nil end
    local ov = overlays[blizzFrame]
    if ov then return ov end

    ov = {
        frame         = blizzFrame,
        isPlayerFrame = (isPlayerFrame == true),
        buttons       = {},
        fallbacks     = {},
    }
    overlays[blizzFrame] = ov
    trackedFrames[blizzFrame] = true

    if blizzFrame.HookScript then
        pcall(blizzFrame.HookScript, blizzFrame, "OnHide", function()
            HideOverlay(ov)
            if not ov.isPlayerFrame and ns.isSupportedClass and ns.ScheduleRefresh then
                ns.ScheduleRefresh()
            end
        end)
    end

    return ov
end

local function GetOrCreateFallback(ov, def)
    local fb = ov.fallbacks[def.id]
    if not fb then
        fb = CreateFallbackIcon(def)
        ov.fallbacks[def.id] = fb
    end
    return fb
end

local function ApplyVisualState(widget, def, iconTex, alpha, inRange, expiring, rem, meta)
    if widget._lastTex ~= iconTex then
        widget.tex:SetTexture(iconTex)
        widget._lastTex = iconTex
    end
    local desat = (inRange == false)
    if widget._lastDesat ~= desat and widget.tex and widget.tex.SetDesaturated then
        widget.tex:SetDesaturated(desat)
        widget._lastDesat = desat
    end
    if widget._lastAlpha ~= alpha then
        widget:SetAlpha(alpha)
        widget._lastAlpha = alpha
    end

    if inRange == false then
        SetWidgetBorderColor(widget, 0.48, 0.48, 0.48)
    elseif expiring then
        SetWidgetBorderColor(widget, 1.00, 0.85, 0.15)
    elseif meta and meta.isGroup then
        SetWidgetBorderColor(widget, 0.25, 0.90, 1.00)
    else
        local b = def.border
        SetWidgetBorderColor(widget, b[1], b[2], b[3])
    end

    if expiring then
        local txt = ns.FormatShortTime(rem)
        if widget._lastText ~= txt then
            widget.text:SetText(txt)
            if widget._lastText == false then
                widget.text:Show()
            end
            widget._lastText = txt
        end
    else
        if widget._lastText ~= false then
            widget.text:Hide()
            widget._lastText = false
        end
    end

    if widget.badge then
        local badgeTxt, br, bg, bb = false, nil, nil, nil
        if meta and meta.missingReagent then
            badgeTxt = "!"
            br, bg, bb = 1.00, 0.28, 0.28
        elseif meta and meta.isGroup then
            badgeTxt = (meta.missingCount and meta.missingCount > 0) and tostring(meta.missingCount) or "G"
            br, bg, bb = 1.00, 0.90, 0.25
        end

        if badgeTxt then
            if widget._lastBadge ~= badgeTxt then
                widget.badge:SetText(badgeTxt)
                if widget._lastBadge == false then
                    widget.badge:Show()
                end
                widget._lastBadge = badgeTxt
            end
            if widget._lastBadgeR ~= br or widget._lastBadgeG ~= bg or widget._lastBadgeB ~= bb then
                if widget.badge.SetTextColor then
                    widget.badge:SetTextColor(br, bg, bb)
                end
                widget._lastBadgeR = br
                widget._lastBadgeG = bg
                widget._lastBadgeB = bb
            end
        else
            if widget._lastBadge ~= false then
                widget.badge:Hide()
                widget._lastBadge = false
            end
        end
    end
end

local function NextFreeSlot(slotIndex, occupiedSlots)
    if not occupiedSlots then return slotIndex end
    while occupiedSlots[slotIndex] do
        slotIndex = slotIndex + 1
    end
    return slotIndex
end

-- Returns nextSlotIndex
local function RenderSlot(
    ov, def, slotIndex, occupiedSlots, unit,
    iconTex, alpha, inRange, expiring, rem,
    primarySpell, secondarySpell, primaryLabel, secondaryLabel, tipNote, meta
)
    local db        = ns.db or ns.DEFAULTS
    local inCombat  = (InCombatLockdown and InCombatLockdown()) and true or false
    local wantClick = (db.clickToCast == true)
    local castUnit  = (def.targetFilter == "self") and "player" or unit

    local bid = def.id
    local btn = ov.buttons[bid]
    local fb  = ov.fallbacks[bid]

    if wantClick and not btn and not inCombat then
        btn = CreateSecureIconButton(def)
        ov.buttons[bid] = btn
    end

    -- 1) Out of combat with click-to-cast enabled -> clickable SecureActionButton
    if wantClick and btn and not inCombat then
        if fb and fb:IsShown() then fb:Hide() end

        SyncWidgetLayer(btn, ov.frame, false)
        PositionSideWidget(btn, ov.frame, ov.isPlayerFrame, slotIndex)
        ApplyVisualState(btn, def, iconTex, alpha, inRange, expiring, rem, meta)

        local init = not btn._attrsInit
        if init or btn._boundUnit ~= castUnit then
            btn:SetAttribute("unit", castUnit)
            btn:SetAttribute("unit1", castUnit)
            btn:SetAttribute("unit2", castUnit)
            btn._boundUnit = castUnit
            btn._unit      = castUnit
        end
        if init or btn._boundSpell1 ~= primarySpell then
            btn:SetAttribute("type1", "spell")
            btn:SetAttribute("spell1", primarySpell)
            btn._boundSpell1 = primarySpell
            btn._spell1      = primarySpell
        end
        if init or btn._spell2 ~= secondarySpell then
            if secondarySpell then
                btn:SetAttribute("type2", "spell")
                btn:SetAttribute("spell2", secondarySpell)
            else
                btn:SetAttribute("type2", nil)
                btn:SetAttribute("spell2", nil)
            end
            btn._spell2 = secondarySpell
        end
        btn._attrsInit = true

        local tipTitle = def.tipTitle or "Missing Buff"
        if expiring then
            tipTitle = tipTitle:gsub("^Missing", "Expiring") .. " (" .. ns.FormatShortTime(rem) .. " left)"
        end
        if meta and meta.missingCount and meta.missingCount > 0 and IsInRaid and IsInRaid() then
            tipTitle = string.format("%s (%d missing, %d in range)",
                tipTitle, meta.missingCount, meta.inRangeMissing or 0)
        end

        btn._slotIndex         = slotIndex
        btn._boundIconTex      = iconTex
        btn._tipTitle          = tipTitle
        btn._tipPrimary        = primaryLabel or primarySpell
        btn._tipSecondary      = secondaryLabel or secondarySpell
        btn._tipNote           = tipNote
        btn._boundTipTitle     = tipTitle
        btn._boundTipPrimary   = btn._tipPrimary
        btn._boundTipSecondary = btn._tipSecondary
        btn._boundTipNote      = tipNote

        if not btn:IsShown() then btn:Show() end
        return slotIndex + 1
    end

    -- 2) In combat with an already-shown secure button bound to the same unit ->
    --    keep it at its locked slot & keep its bound icon/spell/tooltip consistent!
    if wantClick and btn and inCombat and btn:IsShown() and btn._boundUnit == castUnit then
        if fb and fb:IsShown() then fb:Hide() end
        btn._tipTitle     = btn._boundTipTitle or def.tipTitle
        btn._tipPrimary   = btn._boundTipPrimary
        btn._tipSecondary = btn._boundTipSecondary
        btn._tipNote      = btn._boundTipNote
        local keptTex = btn._boundIconTex or iconTex
        ApplyVisualState(btn, def, keptTex, alpha, inRange, expiring, rem, meta)
        return slotIndex
    end

    -- 3) Non-secure fallback icon (clickToCast disabled, or buff dropped mid-combat
    --    while secure button was hidden / not yet created / bound to another unit)
    if btn and btn:IsShown() then
        btn._tipPrimary   = nil
        btn._tipSecondary = nil
        btn._tipNote      = nil
        if inCombat then
            if btn._lastAlpha ~= 0 then
                btn:SetAlpha(0)
                btn._lastAlpha = 0
            end
        else
            btn:Hide()
        end
    end

    local useSlot = inCombat and NextFreeSlot(slotIndex, occupiedSlots) or slotIndex
    if occupiedSlots then
        occupiedSlots[useSlot] = true
    end

    fb = GetOrCreateFallback(ov, def)
    SyncWidgetLayer(fb, ov.frame, true)
    PositionSideWidget(fb, ov.frame, ov.isPlayerFrame, useSlot)
    ApplyVisualState(fb, def, iconTex, alpha, inRange, expiring, rem, meta)
    if not fb:IsShown() then fb:Show() end
    return useSlot + 1
end

-- ─── Frame Overlay Refresh ───────────────────────────────────────────────────

function ns.HasVisibleCompactPlayerFrame()
    for frame in pairs(trackedFrames) do
        local ov = overlays[frame]
        if ov and not ov.isPlayerFrame and not IsForbiddenFrame(frame) and frame.IsVisible and frame:IsVisible() then
            local unit = ns.GetFrameUnit(frame, false)
            if unit and UnitExists and UnitExists(unit) and UnitIsUnit and UnitIsUnit(unit, "player") then
                return true
            end
        end
    end
    return false
end

function ns.UpdateFrameOverlay(frame)
    if IsForbiddenFrame(frame) then return end
    local ov = overlays[frame]
    if not ov then return end

    local db = ns.db
    if not ns.isSupportedClass or not db or not db.enabled or not (frame.IsVisible and frame:IsVisible()) then
        HideOverlay(ov)
        return
    end

    if ov.isPlayerFrame then
        if not db.showOnPlayer or ns.HasVisibleCompactPlayerFrame() then
            HideOverlay(ov)
            return
        end
    end

    local unit = ns.GetFrameUnit(frame, ov.isPlayerFrame)
    if not unit then
        HideOverlay(ov)
        return
    end

    if UnitExists and UnitExists(unit) and UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then
        ns.MarkUnitDeadInCache(unit)
        HideOverlay(ov)
        return
    end

    if not ns.UnitIsAliveFriendly(unit) then
        HideOverlay(ov)
        return
    end

    local activeBuffs = ns.activeBuffs
    local expAlpha = db.expiringAlpha or 0.65
    local oorAlpha = db.outOfRangeAlpha or 0.45

    local eligibleAny = false
    for i = 1, #activeBuffs do
        if ns.UnitIsEligibleForBuff(unit, activeBuffs[i]) then
            eligibleAny = true
            break
        end
    end
    if not eligibleAny then
        HideOverlay(ov)
        return
    end

    -- In combat, reserve every slot already occupied by any shown secure button
    -- (including alpha=0 or previous-unit buttons) so fallbacks never collide!
    local inCombat = (InCombatLockdown and InCombatLockdown()) and true or false
    local occupiedSlots = nil
    if inCombat then
        occupiedSlots = {}
        for _, btn in pairs(ov.buttons) do
            if btn:IsShown() and btn._slotIndex ~= nil then
                occupiedSlots[btn._slotIndex] = true
            end
        end
    end

    local scanned = ns.ScanUnit(unit)
    local slotIndex = 0
    local shownAny = false

    for i = 1, #activeBuffs do
        local def = activeBuffs[i]
        local showThis = false
        local expiring = false
        local rem = 0

        if ns.UnitIsEligibleForBuff(unit, def) then
            local entry = scanned and scanned[def.id]
            local status = entry and entry.status or "UNKNOWN"
            rem = entry and entry.rem or 0
            local dur = entry and entry.dur or 0

            if status == "NONE" then
                showThis = true
            elseif ns.IsBuffExpiring(status, rem, dur) then
                showThis = true
                expiring = true
            end
        end

        if showThis then
            local primarySpell, castIcon, secondarySpell, primaryLabel, secondaryLabel, tipNote, meta =
                ns.GetActiveCastSpell(def, unit)
            if primarySpell then
                local primaryRangeRef = (meta and meta.primarySpellID) or primarySpell
                local fallbackRangeRef = (meta and meta.rangeSpellID) or primarySpell
                local inRange = ns.CheckUnitInRange(unit, primaryRangeRef, fallbackRangeRef, frame)
                local baseAlpha = expiring and expAlpha or 1.0
                local alpha = inRange and baseAlpha or math.min(baseAlpha, oorAlpha)
                slotIndex = RenderSlot(
                    ov, def, slotIndex, occupiedSlots, unit,
                    castIcon, alpha, inRange, expiring, rem,
                    primarySpell, secondarySpell, primaryLabel, secondaryLabel, tipNote, meta
                )
                shownAny = true
                anyIconVisible = true
            else
                HideSlotPair(ov.buttons[def.id], ov.fallbacks[def.id])
            end
        else
            HideSlotPair(ov.buttons[def.id], ov.fallbacks[def.id])
        end
    end

    if not shownAny then
        HideOverlay(ov)
    end
end

-- ─── Frame Discovery & Guarded Blizzard Hooks ────────────────────────────────

function ns.DiscoverFrames()
    if PlayerFrame and not IsForbiddenFrame(PlayerFrame) then
        ns.GetOrCreateOverlay(PlayerFrame, true)
    end

    for i = 1, 5 do
        local f = _G["CompactPartyFrameMember" .. i]
        if f and not IsForbiddenFrame(f) then ns.GetOrCreateOverlay(f, false) end
    end
    for i = 1, 40 do
        local f = _G["CompactRaidFrame" .. i]
        if f and not IsForbiddenFrame(f) then ns.GetOrCreateOverlay(f, false) end
    end
    for g = 1, 8 do
        for m = 1, 5 do
            local f = _G["CompactRaidGroup" .. g .. "Member" .. m]
            if f and not IsForbiddenFrame(f) then ns.GetOrCreateOverlay(f, false) end
        end
    end
    for i = 1, 4 do
        local f = _G["PartyMemberFrame" .. i]
        if f and not IsForbiddenFrame(f) then ns.GetOrCreateOverlay(f, false) end
        if PartyFrame and PartyFrame["MemberFrame" .. i] then
            local mf = PartyFrame["MemberFrame" .. i]
            if not IsForbiddenFrame(mf) then ns.GetOrCreateOverlay(mf, false) end
        end
    end

    if PartyFrame and PartyFrame.PartyMemberFramePool and PartyFrame.PartyMemberFramePool.EnumerateActive then
        pcall(function()
            for f in PartyFrame.PartyMemberFramePool:EnumerateActive() do
                if not IsForbiddenFrame(f) and ns.IsSupportedRaidOrPartyFrame(f) then
                    ns.GetOrCreateOverlay(f, false)
                end
            end
        end)
    end
end

function ns.InstallCompactFrameHooks()
    if hooksInstalled then return end
    if type(hooksecurefunc) ~= "function" then return end
    hooksInstalled = true

    if type(_G.CompactUnitFrame_SetUnit) == "function" then
        pcall(hooksecurefunc, "CompactUnitFrame_SetUnit", function(frame)
            if not ns.isSupportedClass or IsForbiddenFrame(frame) then return end
            if ns.IsSupportedRaidOrPartyFrame(frame) then
                ns.GetOrCreateOverlay(frame, false)
                if ns.ScheduleRefresh then
                    ns.ScheduleRefresh()
                end
            end
        end)
    end

    if type(_G.CompactUnitFrame_UpdateAll) == "function" then
        pcall(hooksecurefunc, "CompactUnitFrame_UpdateAll", function(frame)
            if not ns.isSupportedClass or IsForbiddenFrame(frame) then return end
            if not overlays[frame] then
                if not ns.IsSupportedRaidOrPartyFrame(frame) then return end
                ns.GetOrCreateOverlay(frame, false)
            end
            local unit = ns.GetFrameUnit(frame, false)
            if unit and ns.ScheduleUnitRefresh then
                ns.ScheduleUnitRefresh(unit)
            elseif ns.ScheduleRefresh then
                ns.ScheduleRefresh()
            end
        end)
    end
end

-- ─── Accessors & Debug Helpers ───────────────────────────────────────────────

function ns.SetAnyIconVisible(val)
    anyIconVisible = (val == true)
end

function ns.IsAnyIconVisible()
    return anyIconVisible
end

function ns.RecomputeAnyIconVisible()
    for frame in pairs(trackedFrames) do
        local ov = overlays[frame]
        if ov then
            for _, btn in pairs(ov.buttons) do
                if btn:IsShown() and btn:GetAlpha() > 0 then
                    anyIconVisible = true
                    return true
                end
            end
            for _, fb in pairs(ov.fallbacks) do
                if fb:IsShown() then
                    anyIconVisible = true
                    return true
                end
            end
        end
    end
    anyIconVisible = false
    return false
end

function ns.GetOverlayForFrame(frame)
    return overlays[frame]
end

function ns.GetTrackedFrames()
    return trackedFrames
end

function ns.PrintDebug()
    local db = ns.db or ns.DEFAULTS
    local inCombat = (InCombatLockdown and InCombatLockdown()) and true or false
    ns.Say("Debug (class=" .. tostring(ns.playerClass)
        .. ", inCombat=" .. tostring(inCombat)
        .. ", clickToCast=" .. tostring(db.clickToCast)
        .. ", cacheEntries=" .. tostring(ns.GetAuraCacheSize()) .. "):")

    for frame in pairs(trackedFrames) do
        local ov = overlays[frame]
        if ov and not IsForbiddenFrame(frame) and frame.IsVisible and frame:IsVisible() then
            local fname = (frame.GetName and frame:GetName()) or "anon"
            local unit = ns.GetFrameUnit(frame, ov.isPlayerFrame)
            local parts = {}
            for i = 1, #ns.activeBuffs do
                local def = ns.activeBuffs[i]
                local b = ov.buttons[def.id]
                local fb = ov.fallbacks[def.id]
                local bStr = b and string.format("btn(shown=%s,a=%.2f,slot=%s,u=%s,s1=%s,s2=%s)",
                    tostring(b:IsShown()), b:GetAlpha(), tostring(b._slotIndex),
                    tostring(b._boundUnit), tostring(b._boundSpell1), tostring(b._spell2)) or "btn(nil)"
                local fbStr = fb and ("fb(shown=" .. tostring(fb:IsShown()) .. ",slot=" .. tostring(fb._lSlot) .. ")") or "fb(nil)"
                parts[#parts + 1] = def.id .. "[" .. bStr .. "," .. fbStr .. "]"
            end
            if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
                DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s (%s): %s", fname, tostring(unit), table.concat(parts, " ")))
            end
        end
    end
end
