local _, Addon = ...

local Stopwatch = {}
Addon.Stopwatch = Stopwatch

local MONEY_ROW_HEIGHT = 17
local HORIZONTAL_RATE_WIDTH = 118
local HORIZONTAL_TOTAL_WIDTH = 114
local HORIZONTAL_WATCH_GAP = 3
local LEGACY_TRIM_OVERHANG = 8
local DAY = 24 * 60 * 60
local scanUnavailableText = {
    unsupported = "Gold Timer does not support Neutral AH.",
    unidentified = "Gold Timer could not identify this Auction House.",
}
local scanFailureText = {
    closed = "The Auction House closed before the scan finished.",
    missingListings = "Some auction listings did not load before the scan timed out.",
    timeout = "The Auction House didn't return scan results.",
    noBuyouts = "The scan found no listings with buyout prices.",
}
local panel, horizontalBackdrop, rateMoney, totalMoney, rateRow, totalRow, scanButton
local isTrackingEnabled = false
local displayTicker

local function readTimer()
    return StopwatchTicker.timer
end

local function syncPlaying()
    if isTrackingEnabled and Stopwatch_IsPlaying() and not StopwatchTicker.reverse then
        Addon.Session:Start(readTimer)
    else
        Addon.Session:Pause()
    end
end

local function updateGold()
    local session = Addon.Session
    local goldPerHour = math.floor(session:GetGoldPerHour() / 10000 + 0.5)
    local rate = format("%d", goldPerHour)
    if goldPerHour >= 10000 then
        rate = format("%dk", math.floor(goldPerHour / 1000 + 0.5))
    elseif goldPerHour >= 1000 then
        rate = format("%.1f", goldPerHour / 1000):gsub("%.0$", "") .. "k"
    end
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

local function getScanAge()
    local lastScan = Addon.Pricing:GetLastScan()
    if lastScan and lastScan > 0 then return math.max(0, GetServerTime() - lastScan) end
end

local function formatScanAge(age, prefix)
    if age < 60 then return prefix .. " a few seconds ago." end

    local duration, unit = 60, "minute"
    if age >= DAY then
        duration, unit = DAY, "day"
    elseif age >= 60 * 60 then
        duration, unit = 60 * 60, "hour"
    end
    local count = math.floor(age / duration)
    return format("%s %d %s ago.", prefix, count, count == 1 and unit or unit .. "s")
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

local function showScanTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_NONE")
    GameTooltip:ClearLines()
    local pricing = Addon.Pricing
    local status, progressOrRemaining = pricing:GetScanStatus()
    local unavailable = scanUnavailableText[status]
    if unavailable then
        local color = status == "unsupported" and RED_FONT_COLOR or WHITE_FONT_COLOR
        GameTooltip:AddLine(unavailable, color:GetRGB())
        showTooltipBelow(button)
        return
    end
    if status == "scanning" then
        local message = progressOrRemaining == 0 and "Retrieving auctions..." or format("Scanning... %d%%", progressOrRemaining)
        GameTooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
        GameTooltip:AddLine("Keep the Auction House open while scanning.", LIGHTGRAY_FONT_COLOR:GetRGB())
    else
        local failure = scanFailureText[pricing:GetLastScanFailure()]
        local age = getScanAge()
        if status == "cooldown" then
            if not failure and age and age < 60 then
                if pricing:HasPrices() then
                    GameTooltip:AddLine("Scan complete.", GREEN_FONT_COLOR:GetRGB())
                else
                    GameTooltip:AddLine("No AH prices met the listing minimum.", RED_FONT_COLOR:GetRGB())
                end
            end
            local minutes = math.ceil(progressOrRemaining / 60)
            local message = format("Next scan available in %d %s.", minutes, minutes == 1 and "minute" or "minutes")
            GameTooltip:AddLine(message, RED_FONT_COLOR:GetRGB())
            GameTooltip:AddLine("Scans have a 15-minute account-wide cooldown.", WHITE_FONT_COLOR:GetRGB())
        else
            local message = age and formatScanAge(age, "Last scanned") or "The Auction House has never been scanned."
            GameTooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
        end
        if failure then GameTooltip:AddLine(failure, WHITE_FONT_COLOR:GetRGB()) end
    end
    if status == "busy" then
        GameTooltip:AddLine("The AH is busy. Try again shortly.", RED_FONT_COLOR:GetRGB())
    end
    showTooltipBelow(button)
end

local function hideOwnedTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function showLootHint(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:SetText("<Click for Session Loot>", GREEN_FONT_COLOR:GetRGB())
    local pricing = Addon.Pricing
    local age = getScanAge()
    if age then
        local prefix = pricing:HasPrices() and "Auction House prices updated" or "Last Auction House scan:"
        GameTooltip:AddLine(formatScanAge(age, prefix), WHITE_FONT_COLOR:GetRGB())
    end
    if not pricing:HasListingVerifiedScan() or not age then
        GameTooltip:AddLine("No AH prices were found.", RED_FONT_COLOR:GetRGB())
        GameTooltip:AddLine("Visit the Auction House to scan for prices.", RED_FONT_COLOR:GetRGB())
    elseif not pricing:HasPrices() then
        GameTooltip:AddLine("No AH prices met the listing minimum.", RED_FONT_COLOR:GetRGB())
    end
    showTooltipBelow(owner)
end

local function fitHorizontalBackdrop()
    local rightOffset = scanButton:IsShown() and scanButton:GetWidth() or 2
    local stopwatchOverlap = 4
    horizontalBackdrop:ClearAllPoints()
    horizontalBackdrop:SetPoint("TOPLEFT", panel, "TOPLEFT", -HORIZONTAL_WATCH_GAP - stopwatchOverlap, 1)
    horizontalBackdrop:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", rightOffset, -1)
end

function Stopwatch:RefreshPricing()
    if not panel or not panel:IsVisible() then return end
    local status = Addon.Pricing:GetScanStatus()
    local showScan = status ~= "hidden"
    if scanButton:IsShown() ~= showScan then
        scanButton:SetShown(showScan)
        if horizontalBackdrop:IsShown() then fitHorizontalBackdrop() end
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
    local left = row:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    left:SetTexelSnappingBias(0)
    left:SetAtlas("common-coinbox-left")
    left:SetSize(8, MONEY_ROW_HEIGHT)
    left:SetPoint("LEFT")

    local right = row:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    right:SetTexelSnappingBias(0)
    right:SetAtlas("common-coinbox-right")
    right:SetSize(8, MONEY_ROW_HEIGHT)
    right:SetPoint("RIGHT")

    local middle = row:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    middle:SetTexelSnappingBias(0)
    middle:SetAtlas("_common-coinbox-center")
    middle:SetBlendMode(highlight and "ADD" or "BLEND")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    if highlight then
        left:SetBlendMode("ADD")
        right:SetBlendMode("ADD")
    end
    return left, middle, right
end

local function addMoneyRow(labelText, frameType)
    local row = CreateFrame(frameType, nil, panel)
    row:SetHeight(MONEY_ROW_HEIGHT)
    addMoneyRowArt(row, 0)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", row, "LEFT", 7, 0)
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
    scanButton:SetHeight(21)
    panel:ClearAllPoints()
    rateRow:ClearAllPoints()
    totalRow:ClearAllPoints()
    scanButton:ClearAllPoints()

    if horizontal then
        local width = HORIZONTAL_RATE_WIDTH + HORIZONTAL_TOTAL_WIDTH + 1
        local bottomOffset = (StopwatchFrameBackgroundLeft:GetHeight() - MONEY_ROW_HEIGHT) / 2
        panel:SetSize(width, MONEY_ROW_HEIGHT)
        panel:SetPoint("BOTTOMLEFT", watch, "BOTTOMRIGHT", HORIZONTAL_WATCH_GAP, bottomOffset)
        rateRow:SetWidth(HORIZONTAL_RATE_WIDTH)
        rateRow:SetPoint("LEFT", panel, "LEFT", 0, 0)
        totalRow:SetWidth(HORIZONTAL_TOTAL_WIDTH)
        totalRow:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
        scanButton:SetWidth(88)
        scanButton:SetPoint("LEFT", panel, "RIGHT", 0, 1)
        fitHorizontalBackdrop()
    else
        panel:SetHeight(2 * MONEY_ROW_HEIGHT)
        panel:SetPoint("TOPLEFT", watch, "BOTTOMLEFT", 1, 1)
        panel:SetPoint("TOPRIGHT", watch, "BOTTOMRIGHT", 1, 1)
        rateRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
        rateRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
        totalRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -MONEY_ROW_HEIGHT)
        totalRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -MONEY_ROW_HEIGHT)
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

local function openLayoutMenu(owner, button)
    if button ~= "RightButton" or not panel:IsVisible() or not owner:IsMouseOver() then return end
    hideOwnedTooltip(owner)
    MenuUtil.CreateContextMenu(panel, function(_, root)
        root:CreateTitle("Layout")
        root:CreateRadio("Vertical", isLayoutSelected, setLayout, "vertical")
        root:CreateRadio("Horizontal", isLayoutSelected, setLayout, "horizontal")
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

    rateMoney, rateRow = addMoneyRow("Per hour:", "Frame")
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

    totalMoney, totalRow = addMoneyRow("Total:", "Button")
    enableLootButton(totalRow)

    horizontalBackdrop = CreateFrame("Frame", nil, panel)
    horizontalBackdrop:SetFrameLevel(math.max(0, watch:GetFrameLevel() - 1))
    local background = horizontalBackdrop:CreateTexture(nil, "BACKGROUND")
    background:SetPoint("TOPLEFT", horizontalBackdrop, "TOPLEFT", 2, 0)
    background:SetPoint("BOTTOMRIGHT", horizontalBackdrop, "BOTTOMRIGHT")
    background:SetColorTexture(0, 0, 0, 0.7)

    local legacyTrim = horizontalBackdrop:CreateTexture(nil, "BORDER")
    legacyTrim:SetAtlas("Legacy-Progressbar-Frame")
    legacyTrim:SetVertexColor(1, 0.95, 0.89)
    legacyTrim:SetPoint("TOPLEFT", horizontalBackdrop, "TOPLEFT", -LEGACY_TRIM_OVERHANG, 7)
    legacyTrim:SetPoint("BOTTOMRIGHT", horizontalBackdrop, "BOTTOMRIGHT", LEGACY_TRIM_OVERHANG, -9)

    scanButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    scanButton:SetFrameLevel(panel:GetFrameLevel() + 2)
    scanButton:Hide()
    scanButton:SetText("Scan")
    scanButton:SetMotionScriptsWhileDisabled(true)
    scanButton:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Addon.Pricing:Scan()
    end)
    scanButton:SetScript("OnEnter", showScanTooltip)
    scanButton:SetScript("OnLeave", hideOwnedTooltip)
    scanButton:HookScript("OnHide", hideOwnedTooltip)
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
        if not self:IsShown() then panel:Hide() end
    end)

    hooksecurefunc("Stopwatch_Play", syncPlaying)
    hooksecurefunc("Stopwatch_Pause", syncPlaying)
    hooksecurefunc("Stopwatch_Clear", function()
        if not isTrackingEnabled then return end
        isTrackingEnabled = panel:IsShown()
        Addon.Session:Reset()
    end)
    hooksecurefunc("Stopwatch_StartCountdown", function(hours, minutes, seconds)
        -- Starting a countdown overwrites the native count-up clock.
        local duration = (hours or 0) * 3600 + (minutes or 0) * 60 + (seconds or 0)
        if isTrackingEnabled and duration ~= 0 then
            Addon.Session:Reset()
            syncPlaying()
        end
    end)
end

function Stopwatch:IsShown()
    return StopwatchFrame:IsShown() and panel:IsShown()
end

function Stopwatch:GetGoldPanel()
    return panel
end

function Stopwatch:SaveSession()
    if not isTrackingEnabled or StopwatchTicker.reverse then return end

    local snapshot = Addon.Session:GetSnapshot()
    if snapshot then snapshot.stopwatchElapsed = readTimer() end
    return snapshot
end

function Stopwatch:RestoreSession(snapshot)
    Stopwatch_Pause()
    StopwatchTicker.timer = snapshot.stopwatchElapsed
    StopwatchTicker.reverse = false
    StopwatchTicker_Update()

    Addon.Session:Restore(snapshot)
    isTrackingEnabled = true
    if snapshot.playing then Stopwatch_Play() end
end

function Stopwatch:Open()
    isTrackingEnabled = true
    syncPlaying()
    StopwatchFrame:Show()
    panel:Show()
end

function Stopwatch:Close()
    if self:IsShown() then StopwatchFrame:Hide() end
end
