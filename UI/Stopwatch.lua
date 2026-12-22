local _, Addon = ...
local L = Addon.L

local Stopwatch = {}
Addon.Stopwatch = Stopwatch

local MONEY_ROW_HEIGHT = 17
local MIN_HORIZONTAL_RATE_WIDTH = 118
local RATE_VALUE_SPACE = 62 -- 42 for the amount and coin, 6 for the gap, 7 on each side.
local MIN_HORIZONTAL_TOTAL_WIDTH = 114
local TOTAL_VALUE_SPACE = 84 -- 64 for two amounts and coins, plus the same gap and padding.
local HORIZONTAL_INNER_PADDING = 4
local HORIZONTAL_OUTER_PADDING = 6
local HORIZONTAL_GAP = 4
local SCAN_PADDING = 3
local DAY = 24 * 60 * 60

local panel, horizontalBackdrop, scanButton, headerDrag
local rateRow, rateMoney, totalRow, totalMoney
local pausedTimer
local lastTimer, lastRead
local displayTicker

local function readTimer()
    -- Blizzard replaces the count-up time before the countdown hook runs.
    if StopwatchTicker.reverse then
        if Addon.Session:IsRunning() then return lastTimer + (GetTime() - lastRead) end
        return lastTimer
    end
    lastTimer, lastRead = StopwatchTicker.timer, GetTime()
    return lastTimer
end

local function restorePausedTimer()
    Stopwatch_Pause()
    StopwatchTicker.timer = pausedTimer
    pausedTimer = nil
    StopwatchTicker.reverse = false
    StopwatchTicker_Update()
end

local function syncPlaying()
    if not panel:IsShown() then return end
    if Stopwatch_IsPlaying() and not StopwatchTicker.reverse then
        Addon.Session:Start(readTimer)
    else
        Addon.Session:Pause()
        readTimer()
    end
end

local function closeGoldTimer()
    pausedTimer = readTimer()
    panel:Hide()
    Addon.Session:Pause()
    if not StopwatchTicker.reverse then Stopwatch_Clear() end
end

local function updateGold()
    local session = Addon.Session
    local goldPerHour = math.floor(session:GetGoldPerHour() / 10000 + 0.5)
    local rate = AbbreviateNumbers(goldPerHour)
    MoneyFrame_Update(rateMoney, math.max(1, goldPerHour) * 10000)
    rateMoney.GoldButton:SetText(rate .. (rateMoney.colorblind and GOLD_AMOUNT_SYMBOL or ""))
    local total = session:GetTotalValue()
    if total >= 100000 then
        total = total - total % 10000
    elseif total >= 1000 then
        total = total - total % 100
    end
    MoneyFrame_Update(totalMoney, total, total == 0)
end

local function stopUpdates()
    if displayTicker then
        displayTicker:Cancel()
        displayTicker = nil
    end
end

local function formatScanAge(age)
    if age < 60 then return L.FEW_SECONDS end
    if age < 3600 then return D_MINUTES:format(math.floor(age / 60)) end
    if age < DAY then return D_HOURS:format(math.floor(age / 3600)) end
    return D_DAYS:format(math.floor(age / DAY))
end

local function showTooltipBelow(anchor)
    local anchorX = anchor:GetCenter()
    local screenX = UIParent:GetCenter()
    GameTooltip:ClearAllPoints()
    if anchorX < screenX then
        GameTooltip:SetPoint("TOPLEFT", anchor, "BOTTOMRIGHT", 0, -3)
    else
        GameTooltip:SetPoint("TOPRIGHT", anchor, "BOTTOMLEFT", 0, -3)
    end
    GameTooltip:Show()
end

local function hideOwnedTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function showScanTooltip(button)
    local pricing = Addon.Pricing
    local status, value = pricing:GetScanStatus()
    local age = pricing:GetScanAge()
    if status == "ready" and not age then return hideOwnedTooltip(button) end

    GameTooltip:SetOwner(button, "ANCHOR_NONE")
    GameTooltip:ClearLines()
    if status == "retrieving" or status == "scanning" then
        local message = L.SCANNING
        if status == "scanning" then
            message = format(L.SCAN_PROGRESS, value)
        elseif value > 0 then
            message = format(L.SCAN_AUCTIONS, BreakUpLargeNumbers(value))
        end
        GameTooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
        GameTooltip:AddLine(L.SCAN_KEEP_OPEN, WHITE_FONT_COLOR:GetRGB())
        return showTooltipBelow(button)
    end

    if status == "cooldown" and age and age < 60 then
        GameTooltip:AddLine(L.SCAN_COMPLETE, GREEN_FONT_COLOR:GetRGB())
        return showTooltipBelow(button)
    end

    if status == "cooldown" then
        local minutes = math.ceil(value / 60)
        local message = format(L.NEXT_SCAN, D_MINUTES:format(minutes))
        GameTooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
    elseif status == "busy" then
        GameTooltip:AddLine(L.SCAN_TRY_AGAIN, WHITE_FONT_COLOR:GetRGB())
    end

    if age then
        local historyColor = status == "ready" and WHITE_FONT_COLOR or LIGHTGRAY_FONT_COLOR
        GameTooltip:AddLine(format(L.LAST_SCANNED, formatScanAge(age)), historyColor:GetRGB())
    end
    showTooltipBelow(button)
end

local function showLootHint(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:SetText(L.SESSION_LOOT_HINT, GREEN_FONT_COLOR:GetRGB())
    if GoldTimerDB.vendorOnly then return showTooltipBelow(owner) end

    local pricing = Addon.Pricing
    if pricing:HasAuctionator() then
        GameTooltip:AddLine(L.AUCTIONATOR_PRICES, WHITE_FONT_COLOR:GetRGB())
        return showTooltipBelow(owner)
    end

    local age = pricing:GetScanAge()
    if age then
        GameTooltip:AddLine(format(L.PRICES_UPDATED, formatScanAge(age)), WHITE_FONT_COLOR:GetRGB())
    else
        GameTooltip:AddLine(L.SCAN_VISIT_AH, WHITE_FONT_COLOR:GetRGB())
    end
    showTooltipBelow(owner)
end

local function getPosition()
    local layout = GoldTimerDB.layout
    -- Preserve the original horizontal and vertical settings.
    if layout == "horizontal" or layout == "right" then return "right" end
    if layout == "above" or layout == "left" then return layout end
    return "below"
end

local originalHeaderPoint
local function updateHeader()
    local header = StopwatchTabFrame
    if panel:IsVisible() and getPosition() == "above" then
        originalHeaderPoint = originalHeaderPoint or { header:GetPoint() }
        header:ClearAllPoints()
        header:SetPoint("BOTTOM", scanButton:IsShown() and scanButton or totalRow, "TOP", 0, -1)
        headerDrag:Show()
    elseif originalHeaderPoint then
        headerDrag:Hide()
        header:ClearAllPoints()
        header:SetPoint(unpack(originalHeaderPoint))
        originalHeaderPoint = nil
    end
end

local function updateHorizontalWidth()
    local width = rateRow:GetWidth() + HORIZONTAL_GAP + totalRow:GetWidth()
    if scanButton:IsShown() then
        width = width + scanButton:GetWidth() + 2 * SCAN_PADDING
    else
        width = width + HORIZONTAL_OUTER_PADDING
    end
    panel:SetWidth(HORIZONTAL_INNER_PADDING + width)
end

function Stopwatch:RefreshPricing()
    if not panel or not panel:IsVisible() then return end
    local status = Addon.Pricing:GetScanStatus()
    local showScan = status ~= "hidden"
    if scanButton:IsShown() ~= showScan then
        scanButton:SetShown(showScan)
        if horizontalBackdrop:IsShown() then updateHorizontalWidth() end
        updateHeader()
    end
    scanButton:SetEnabled(status == "ready")

    if scanButton:IsVisible() and GameTooltip:IsOwned(scanButton) then
        showScanTooltip(scanButton)
    elseif GameTooltip:IsOwned(totalRow) then
        showLootHint(totalRow)
    end
end

function Stopwatch:Refresh()
    if not panel:IsVisible() then return end
    updateGold()
    if Addon.Session:IsRunning() then
        displayTicker = displayTicker or C_Timer.NewTicker(1, updateGold)
    else
        stopUpdates()
    end
end

local function addMoneyRowArt(row, sublevel, highlight)
    local function createTexture(atlas)
        local texture = row:CreateTexture(nil, "BACKGROUND", nil, sublevel)
        texture:SetTexelSnappingBias(0)
        texture:SetAtlas(atlas)
        if highlight then texture:SetBlendMode("ADD") end
        return texture
    end

    local left = createTexture("common-coinbox-left")
    left:SetSize(8, MONEY_ROW_HEIGHT)
    left:SetPoint("LEFT")

    local right = createTexture("common-coinbox-right")
    right:SetSize(8, MONEY_ROW_HEIGHT)
    right:SetPoint("RIGHT")

    local middle = createTexture("_common-coinbox-center")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    return left, middle, right
end

local function addMoneyRow(labelText, frameType)
    local row = CreateFrame(frameType, nil, panel)
    row:SetHeight(MONEY_ROW_HEIGHT)
    addMoneyRowArt(row, 0)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", row, "LEFT", 7, 0)
    row.label = label
    label:SetText(labelText)
    label:SetTextColor(LIGHTGRAY_FONT_COLOR:GetRGB())

    local money = CreateFrame("Frame", nil, row, "SmallMoneyFrameTemplate")
    MoneyFrame_SetType(money, "STATIC")
    money:UnregisterAllEvents()
    money:SetScript("OnShow", nil)
    -- The template places the rightmost coin 13 pixels inside its own right edge.
    money:SetPoint("RIGHT", row, "RIGHT", 6, 0)
    return money, row
end

local function layoutHorizontal(watch, left)
    local rateWidth = math.max(MIN_HORIZONTAL_RATE_WIDTH, math.ceil(rateRow.label:GetStringWidth()) + RATE_VALUE_SPACE)
    local totalWidth = math.max(MIN_HORIZONTAL_TOTAL_WIDTH, math.ceil(totalRow.label:GetStringWidth()) + TOTAL_VALUE_SPACE)
    local near = left and "RIGHT" or "LEFT"
    local far = left and "LEFT" or "RIGHT"
    local direction = left and -1 or 1

    panel:SetHeight(StopwatchFrameBackgroundLeft:GetHeight() - 2)
    panel:SetPoint("BOTTOM" .. near, watch, "BOTTOM" .. far, 0, 1)

    -- Tuck the adjoining edge under the stopwatch.
    horizontalBackdrop:ClearAllPoints()
    horizontalBackdrop:SetPoint("TOPLEFT", panel, "TOPLEFT", left and 0 or -7, 1)
    horizontalBackdrop:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", left and 7 or 0, 0.5)

    rateRow:SetWidth(rateWidth)
    rateRow:SetPoint(near, panel, near, direction * HORIZONTAL_INNER_PADDING, 0)
    totalRow:SetWidth(totalWidth)
    totalRow:SetPoint(near, rateRow, far, direction * HORIZONTAL_GAP, 0)
    scanButton:SetSize(88, 21)
    scanButton:SetPoint(near, totalRow, far, direction * SCAN_PADDING, 1)
    updateHorizontalWidth()
end

local function layoutVertical(watch, above)
    local near = above and "BOTTOM" or "TOP"
    local far = above and "TOP" or "BOTTOM"
    local scanOffset = above and -1 or 1

    -- Anchor to the visible timer so the raised rows fill the old title space.
    local offset = above and StopwatchFrameBackgroundLeft:GetHeight() - 1 or 1
    panel:SetHeight(2 * MONEY_ROW_HEIGHT)
    panel:SetPoint(near .. "LEFT", watch, "BOTTOMLEFT", 1, offset)
    panel:SetPoint(near .. "RIGHT", watch, "BOTTOMRIGHT", 1, offset)

    rateRow:SetPoint(near .. "LEFT", panel)
    rateRow:SetPoint(near .. "RIGHT", panel)
    totalRow:SetPoint(far .. "LEFT", panel)
    totalRow:SetPoint(far .. "RIGHT", panel)
    scanButton:SetHeight(21)
    scanButton:SetPoint(near .. "LEFT", panel, far .. "LEFT", -1, scanOffset)
    scanButton:SetPoint(near .. "RIGHT", panel, far .. "RIGHT", 0, scanOffset)
end

local function applyLayout()
    local position = getPosition()
    local horizontal = position == "left" or position == "right"
    horizontalBackdrop:SetShown(horizontal)
    panel:ClearAllPoints()
    rateRow:ClearAllPoints()
    totalRow:ClearAllPoints()
    scanButton:ClearAllPoints()

    if horizontal then
        layoutHorizontal(StopwatchFrame, position == "left")
    else
        layoutVertical(StopwatchFrame, position == "above")
    end
    updateHeader()
end

local function setPosition(position)
    GoldTimerDB.layout = position
    applyLayout()
end

local function isPositionSelected(position)
    return getPosition() == position
end

function Addon:AddPriceOptions(root)
    root:CreateTitle(L.PRICING)
    root:CreateCheckbox(BUTTON_LAG_AUCTIONHOUSE, function()
        return not GoldTimerDB.vendorOnly
    end, function()
        Addon.Pricing:ToggleAuctionPrices()
    end)
    local disenchant = root:CreateCheckbox(ROLL_DISENCHANT, function()
        return not GoldTimerDB.vendorOnly and GoldTimerDB.disenchant == true
    end, function()
        Addon.Pricing:ToggleDisenchant()
    end)
    disenchant:SetEnabled(function() return not GoldTimerDB.vendorOnly end)
end

local function openLayoutMenu(owner, button)
    if button ~= "RightButton" or not panel:IsVisible() or not owner:IsMouseOver() then return end
    hideOwnedTooltip(owner)
    MenuUtil.CreateContextMenu(panel, function(_, root)
        root:CreateCheckbox(L.START_ON_LOOT, function()
            return GoldTimerDB.startOnLoot == true
        end, function()
            GoldTimerDB.startOnLoot = not GoldTimerDB.startOnLoot
        end)
        root:CreateDivider()
        Addon:AddPriceOptions(root)
        root:CreateDivider()
        local position = root:CreateButton(HUD_EDIT_MODE_SETTING_BAGS_DIRECTION)
        position:CreateRadio(HUD_EDIT_MODE_SETTING_BAGS_DIRECTION_UP, isPositionSelected, setPosition, "above")
        position:CreateRadio(HUD_EDIT_MODE_SETTING_BAGS_DIRECTION_DOWN, isPositionSelected, setPosition, "below")
        position:CreateRadio(HUD_EDIT_MODE_SETTING_BAGS_DIRECTION_LEFT, isPositionSelected, setPosition, "left")
        position:CreateRadio(HUD_EDIT_MODE_SETTING_BAGS_DIRECTION_RIGHT, isPositionSelected, setPosition, "right")
    end)
end

local function enableLootButton(button)
    local highlight = { addMoneyRowArt(button, 1, true) }
    local function setHighlight(alpha)
        for _, texture in ipairs(highlight) do texture:SetAlpha(alpha) end
    end
    local function clearHighlight(owner)
        setHighlight(0)
        hideOwnedTooltip(owner)
    end

    setHighlight(0)
    button:SetScript("OnEnter", function(owner)
        setHighlight(0.1)
        showLootHint(owner)
    end)
    button:SetScript("OnLeave", clearHighlight)
    button:SetScript("OnHide", clearHighlight)
    button:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" then setHighlight(0.2) end
    end)
    button:SetScript("OnMouseUp", function(owner, mouseButton)
        if mouseButton == "LeftButton" then
            setHighlight(owner:IsMouseOver() and 0.1 or 0)
        end
    end)
    button:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Addon.LootWindow:Toggle()
    end)
end

local function createHorizontalBackdrop(watch)
    horizontalBackdrop = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    horizontalBackdrop:SetFrameLevel(math.max(0, watch:GetFrameLevel() - 1))
    horizontalBackdrop:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    horizontalBackdrop:SetBackdropColor(0.06, 0.045, 0.03, 0.4)
    horizontalBackdrop:SetBackdropBorderColor(0.65, 0.65, 0.65, 1)

    local shadow = horizontalBackdrop:CreateTexture(nil, "BACKGROUND", nil, -1)
    shadow:SetPoint("TOPLEFT", horizontalBackdrop, "BOTTOMLEFT", 2, 1)
    shadow:SetPoint("TOPRIGHT", horizontalBackdrop, "BOTTOMRIGHT", -2, 1)
    shadow:SetHeight(3)
    shadow:SetColorTexture(1, 1, 1, 1)
    shadow:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.45))
end

local function createScanButton()
    scanButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    scanButton:SetFrameLevel(panel:GetFrameLevel() + 2)
    scanButton:Hide()
    scanButton:SetText(L.SCAN)
    scanButton:SetMotionScriptsWhileDisabled(true)
    scanButton:SetScript("OnClick", function(button)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Addon.Pricing:Scan()
        -- A first scan starts without an existing tooltip to refresh.
        if button:IsMouseOver() and not GameTooltip:IsOwned(button) then showScanTooltip(button) end
    end)
    scanButton:SetScript("OnEnter", showScanTooltip)
    scanButton:SetScript("OnLeave", hideOwnedTooltip)
    scanButton:HookScript("OnHide", hideOwnedTooltip)
end

function Stopwatch:UpdateStrata()
    if panel:IsVisible() then
        StopwatchFrame:SetFrameStrata(Addon:GetWindowStrata())
    end
end

function Stopwatch:Init()
    local watch = StopwatchFrame
    panel = CreateFrame("Frame", nil, watch)
    panel:Hide()
    panel:EnableMouse(true)

    rateMoney, rateRow = addMoneyRow(L.PER_HOUR, "Frame")

    -- The raised title sits outside the stopwatch's native drag area.
    headerDrag = CreateFrame("Frame", nil, panel)
    headerDrag:SetPoint("TOPLEFT", StopwatchTabFrame)
    headerDrag:SetPoint("BOTTOMRIGHT", StopwatchTabFrame, "BOTTOMRIGHT", 1 - StopwatchCloseButton:GetWidth(), 0)
    headerDrag:Hide()

    local dragOwner
    local function startDrag(region, button)
        if button ~= "LeftButton" then return end
        dragOwner = region
        StopwatchFrame_OnDragStart(watch)
    end
    local function stopDrag(region)
        if region ~= dragOwner then return end
        dragOwner = nil
        watch:StopMovingOrSizing()
    end
    local function releaseDrag(region, button)
        if button == "LeftButton" then stopDrag(region) end
    end

    -- Start on press so the cursor can't leave either thin region before drag detection.
    for _, region in ipairs({ rateRow, headerDrag }) do
        region:EnableMouse(true)
        region:SetScript("OnMouseDown", startDrag)
        region:SetScript("OnMouseUp", releaseDrag)
        region:SetScript("OnHide", stopDrag)
    end

    totalMoney, totalRow = addMoneyRow(FROM_TOTAL, "Button")
    enableLootButton(totalRow)

    createHorizontalBackdrop(watch)
    createScanButton()
    applyLayout()

    for _, region in ipairs({ watch, StopwatchPlayPauseButton, StopwatchResetButton, StopwatchCloseButton,
        panel, rateRow, totalRow, scanButton, headerDrag }) do
        region:HookScript("OnMouseUp", openLayoutMenu)
    end

    local function updateHover(frame)
        local overHeaderArea = originalHeaderPoint and (totalRow:IsMouseOver()
            or StopwatchTabFrame:IsMouseOver() or StopwatchCloseButton:IsMouseOver()
            or (scanButton:IsShown() and scanButton:IsMouseOver()))
        if not dragOwner and not overHeaderArea and not rateRow:IsMouseOver() then
            StopwatchFrame_OnUpdate(frame)
        elseif not frame.prevMouseIsOver then
            UIFrameFadeIn(StopwatchTabFrame, CHAT_FRAME_FADE_TIME)
            frame.prevMouseIsOver = true
        end
    end
    -- Blizzard restores its hover script after a click or drag on the stopwatch.
    local function enablePanelHover(frame)
        if panel:IsVisible() then frame:SetScript("OnUpdate", updateHover) end
    end
    watch:HookScript("OnMouseUp", enablePanelHover)
    watch:HookScript("OnDragStop", enablePanelHover)

    local previousWatchStrata, previousWatchTitle, previousWatchUpdate
    panel:SetScript("OnShow", function()
        previousWatchStrata = watch:GetFrameStrata()
        previousWatchTitle = StopwatchTitle:GetText()
        previousWatchUpdate = watch:GetScript("OnUpdate") or StopwatchFrame_OnUpdate
        StopwatchTitle:SetText("Gold Timer")
        updateHeader()
        enablePanelHover(watch)
        self:UpdateStrata()
        self:RefreshPricing()
        self:Refresh()
    end)
    panel:SetScript("OnHide", function()
        updateHeader()
        watch:SetFrameStrata(previousWatchStrata)
        StopwatchTitle:SetText(previousWatchTitle)
        watch:SetScript("OnUpdate", previousWatchUpdate)
        stopUpdates()
    end)
    watch:HookScript("OnHide", function(self)
        if self:IsShown() or not panel:IsShown() then return end
        closeGoldTimer()
    end)

    hooksecurefunc("Stopwatch_Play", syncPlaying)
    hooksecurefunc("Stopwatch_Pause", syncPlaying)
    hooksecurefunc("Stopwatch_Clear", function()
        if not panel:IsShown() then return end
        lastTimer = 0
        Addon.Session:Reset()
    end)
    hooksecurefunc("Stopwatch_StartCountdown", function()
        if panel:IsShown() and StopwatchTicker.reverse then closeGoldTimer() end
    end)
end

function Stopwatch:IsShown()
    return StopwatchFrame:IsShown() and panel:IsShown()
end

function Stopwatch:CanStartOnLoot()
    return GoldTimerDB.startOnLoot and self:IsShown() and not StopwatchTicker.reverse
end

function Stopwatch:GetGoldPanel()
    return panel
end

function Stopwatch:SaveSession()
    local snapshot = Addon.Session:GetSnapshot()
    if snapshot then snapshot.stopwatchElapsed = pausedTimer or readTimer() end
    return snapshot
end

function Stopwatch:RestoreSession(snapshot, closed)
    Addon.Session:Restore(snapshot)
    pausedTimer = snapshot.stopwatchElapsed
    if closed or StopwatchTicker.reverse then return end
    restorePausedTimer()
    if snapshot.playing then Stopwatch_Play() end
end

function Stopwatch:Open()
    if StopwatchTicker.reverse then return end
    if pausedTimer then restorePausedTimer() end
    StopwatchFrame:Show()
    panel:Show()
    syncPlaying()
end

function Stopwatch:Close()
    if self:IsShown() then StopwatchFrame:Hide() end
end
