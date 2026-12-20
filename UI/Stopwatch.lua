local _, Addon = ...
local L = Addon.L

local Stopwatch = {}
Addon.Stopwatch = Stopwatch

local MONEY_ROW_HEIGHT = 17
local MIN_HORIZONTAL_RATE_WIDTH = 118
local RATE_VALUE_SPACE = 62 -- 42 for the amount and coin, 6 for the gap, 7 on each side.
local MIN_HORIZONTAL_TOTAL_WIDTH = 114
local TOTAL_VALUE_SPACE = 84 -- 64 for two amounts and coins, plus the same gap and padding.
local HORIZONTAL_LEFT_PADDING = 4
local HORIZONTAL_RIGHT_PADDING = 6
local HORIZONTAL_GAP = 4
local SCAN_PADDING = 3
local DAY = 24 * 60 * 60

local panel, horizontalBackdrop, scanButton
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

local function updateHorizontalWidth()
    local width = rateRow:GetWidth() + HORIZONTAL_GAP + totalRow:GetWidth()
    if scanButton:IsShown() then
        width = width + scanButton:GetWidth() + 2 * SCAN_PADDING
    else
        width = width + HORIZONTAL_RIGHT_PADDING
    end
    panel:SetWidth(HORIZONTAL_LEFT_PADDING + width)
end

function Stopwatch:RefreshPricing()
    if not panel or not panel:IsVisible() then return end
    local status = Addon.Pricing:GetScanStatus()
    local showScan = status ~= "hidden"
    if scanButton:IsShown() ~= showScan then
        scanButton:SetShown(showScan)
        if horizontalBackdrop:IsShown() then updateHorizontalWidth() end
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

local function getLayout()
    return GoldTimerDB.layout == "horizontal" and "horizontal" or "vertical"
end

local function applyLayout()
    local watch = StopwatchFrame
    local horizontal = getLayout() == "horizontal"
    horizontalBackdrop:SetShown(horizontal)
    panel:ClearAllPoints()
    rateRow:ClearAllPoints()
    totalRow:ClearAllPoints()
    scanButton:ClearAllPoints()

    if horizontal then
        local rateWidth = math.max(MIN_HORIZONTAL_RATE_WIDTH, math.ceil(rateRow.label:GetStringWidth()) + RATE_VALUE_SPACE)
        local totalWidth = math.max(MIN_HORIZONTAL_TOTAL_WIDTH, math.ceil(totalRow.label:GetStringWidth()) + TOTAL_VALUE_SPACE)
        panel:SetHeight(StopwatchFrameBackgroundLeft:GetHeight() - 2)
        panel:SetPoint("BOTTOMLEFT", watch, "BOTTOMRIGHT", 0, 1)
        rateRow:SetWidth(rateWidth)
        rateRow:SetPoint("LEFT", panel, "LEFT", HORIZONTAL_LEFT_PADDING, 0)
        totalRow:SetWidth(totalWidth)
        totalRow:SetPoint("LEFT", rateRow, "RIGHT", HORIZONTAL_GAP, 0)
        scanButton:SetSize(88, 21)
        scanButton:SetPoint("LEFT", totalRow, "RIGHT", SCAN_PADDING, 1)
        updateHorizontalWidth()
    else
        panel:SetHeight(2 * MONEY_ROW_HEIGHT)
        panel:SetPoint("TOPLEFT", watch, "BOTTOMLEFT", 1, 1)
        panel:SetPoint("TOPRIGHT", watch, "BOTTOMRIGHT", 1, 1)
        rateRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
        rateRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
        totalRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -MONEY_ROW_HEIGHT)
        totalRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -MONEY_ROW_HEIGHT)
        scanButton:SetHeight(21)
        scanButton:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", -1, 1)
        scanButton:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, 1)
    end
end

local function setLayout(layout)
    GoldTimerDB.layout = layout
    applyLayout()
end

local function isLayoutSelected(layout)
    return getLayout() == layout
end

function Addon:AddPriceOptions(root)
    root:CreateTitle(L.PRICING)
    root:CreateCheckbox(L.AUCTION, function()
        return not GoldTimerDB.vendorOnly
    end, function()
        Addon.Pricing:ToggleAuctionPrices()
    end)
    local disenchant = root:CreateCheckbox(L.DISENCHANT, function()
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
        root:CreateTitle(L.TIMER)
        root:CreateCheckbox(L.START_ON_LOOT, function()
            return GoldTimerDB.startOnLoot == true
        end, function()
            GoldTimerDB.startOnLoot = not GoldTimerDB.startOnLoot
        end)
        root:CreateDivider()
        Addon:AddPriceOptions(root)
        root:CreateDivider()
        root:CreateTitle(L.LAYOUT)
        root:CreateRadio(L.VERTICAL, isLayoutSelected, setLayout, "vertical")
        root:CreateRadio(L.HORIZONTAL, isLayoutSelected, setLayout, "horizontal")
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
    -- Tuck the left edge under the stopwatch.
    horizontalBackdrop = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    horizontalBackdrop:SetFrameLevel(math.max(0, watch:GetFrameLevel() - 1))
    horizontalBackdrop:SetPoint("TOPLEFT", panel, "TOPLEFT", -7, 1)
    horizontalBackdrop:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0.5)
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
    rateRow:EnableMouse(true)
    rateRow:RegisterForDrag("LeftButton")
    local draggingRateRow
    rateRow:SetScript("OnDragStart", function()
        draggingRateRow = true
        StopwatchFrame_OnDragStart(watch)
    end)
    local function stopRateDrag()
        if draggingRateRow then
            draggingRateRow = false
            watch:StopMovingOrSizing()
        end
    end
    rateRow:SetScript("OnDragStop", stopRateDrag)

    totalMoney, totalRow = addMoneyRow(L.TOTAL, "Button")
    enableLootButton(totalRow)

    createHorizontalBackdrop(watch)
    createScanButton()
    applyLayout()

    for _, region in ipairs({ watch, StopwatchPlayPauseButton, StopwatchResetButton, StopwatchCloseButton,
        panel, rateRow, totalRow, scanButton }) do
        region:HookScript("OnMouseUp", openLayoutMenu)
    end

    local function updateHover(frame)
        if not rateRow:IsMouseOver() then
            StopwatchFrame_OnUpdate(frame)
        elseif not frame.prevMouseIsOver then
            UIFrameFadeIn(StopwatchTabFrame, CHAT_FRAME_FADE_TIME)
            frame.prevMouseIsOver = true
        end
    end
    -- Blizzard restores its hover script after a click or drag on the stopwatch.
    local function enableRateHover(frame)
        if panel:IsVisible() then frame:SetScript("OnUpdate", updateHover) end
    end
    watch:HookScript("OnMouseUp", enableRateHover)
    watch:HookScript("OnDragStop", enableRateHover)

    local previousWatchStrata, previousWatchTitle, previousWatchUpdate
    panel:SetScript("OnShow", function()
        previousWatchStrata = watch:GetFrameStrata()
        previousWatchTitle = StopwatchTitle:GetText()
        previousWatchUpdate = watch:GetScript("OnUpdate") or StopwatchFrame_OnUpdate
        StopwatchTitle:SetText("Gold Timer")
        enableRateHover(watch)
        self:UpdateStrata()
        self:RefreshPricing()
        self:Refresh()
    end)
    panel:SetScript("OnHide", function()
        stopRateDrag()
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
