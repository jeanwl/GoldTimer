local _, Addon = ...

local Stopwatch = {}
Addon.Stopwatch = Stopwatch

local GOLD_COIN = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t"
local DAY = 24 * 60 * 60
local scanFailureText = {
    closed = "The Auction House closed before the scan finished.",
    missingListings = "Some auction listings did not load before the scan timed out.",
    timeout = "The Auction House scan timed out.",
    noBuyouts = "The scan found no listings with buyout prices.",
}
local panel, rateText, totalText, scanButton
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
    rateText:SetText(rate .. GOLD_COIN .. GRAY_FONT_COLOR_CODE .. "/h|r")
    local total = session:GetTotalValue()
    if total >= 100000 then
        total = total - total % 10000
    elseif total >= 1000 and total < 10000 then
        total = total - total % 100
    end
    totalText:SetText(Addon:FormatCompactMoney(total))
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

local function formatScanAge(age)
    if age < 60 then return "AH scanned a few seconds ago" end

    local duration, unit = 60, "minute"
    if age >= DAY then
        duration, unit = DAY, "day"
    elseif age >= 60 * 60 then
        duration, unit = 60 * 60, "hour"
    end
    local count = math.floor(age / duration)
    return format("AH scanned %d %s ago", count, count == 1 and unit or unit .. "s")
end

local function showTooltipBelow(anchor)
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
    GameTooltip:Show()
end

local function showScanTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_NONE")
    GameTooltip:ClearLines()
    local pricing = Addon.Pricing
    local status = pricing:GetScanStatus()
    if status == "scanning" then
        GameTooltip:AddLine("Do not close AH while scanning", WHITE_FONT_COLOR:GetRGB())
    else
        local age = getScanAge()
        GameTooltip:AddLine(age and formatScanAge(age) or "AH has never been scanned.", WHITE_FONT_COLOR:GetRGB())
    end
    if status == "cooldown" then
        local lastRequest = pricing:GetLastScanRequest()
        if lastRequest and lastRequest > (pricing:GetLastScan() or 0) then
            local reason = scanFailureText[pricing:GetLastScanFailure()]
            GameTooltip:AddLine(reason or "The recent scan attempt did not update prices.", WHITE_FONT_COLOR:GetRGB())
        end
        GameTooltip:AddLine("AH can only be scanned every 15 minutes.", RED_FONT_COLOR:GetRGB())
    elseif status == "busy" then
        GameTooltip:AddLine("The AH is busy. Try again shortly.", RED_FONT_COLOR:GetRGB())
    end
    showTooltipBelow(button)
end

local function hideOwnedTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function showLootHint()
    GameTooltip:SetOwner(panel, "ANCHOR_NONE")
    GameTooltip:SetText("<Click for Session Loot>", GREEN_FONT_COLOR:GetRGB())
    if not Addon.Pricing:HasExternalPrices() then
        local age = getScanAge()
        if not Addon.Pricing:HasPrices() or not age then
            GameTooltip:AddLine("No AH prices found. Visit AH to scan prices.", RED_FONT_COLOR:GetRGB())
        elseif age > DAY then
            GameTooltip:AddLine(formatScanAge(age), WHITE_FONT_COLOR:GetRGB())
        end
    end
    showTooltipBelow(scanButton:IsShown() and scanButton or panel)
end

function Stopwatch:RefreshPricing()
    if not panel or not panel:IsVisible() then return end
    local status, progress = Addon.Pricing:GetScanStatus()
    scanButton:SetShown(status ~= "hidden")
    scanButton:SetEnabled(status == "ready")
    scanButton:SetText(progress and format("Scanning... %d%%", progress) or "Scan AH")

    if scanButton:IsVisible() and GameTooltip:IsOwned(scanButton) then
        showScanTooltip(scanButton)
    elseif GameTooltip:IsOwned(panel) then
        showLootHint()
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

local function setGoldBorder(button, brightness)
    button:SetBackdropBorderColor(0.76 * brightness, 0.60 * brightness, 0.32 * brightness, 1)
end

local function addGoldText(side, inset)
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint(side, panel, inset, 0)
    text:SetTextColor(1, 1, 1)
    return text
end

function Stopwatch:UpdateStrata()
    if panel:IsVisible() then
        StopwatchFrame:SetFrameStrata(Addon:GetWindowStrata())
    end
end

function Stopwatch:Init()
    local watch = StopwatchFrame
    panel = CreateFrame("Button", nil, watch, "BackdropTemplate")
    panel:Hide()
    panel:SetSize(132, 22)
    panel:SetPoint("TOP", watch, "BOTTOM", 0, 2)
    panel:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    panel:SetBackdropColor(0.23, 0.20, 0.15, 0.85)
    setGoldBorder(panel, 1)
    panel:SetScript("OnClick", function() Addon.LootWindow:Toggle() end)
    panel:SetScript("OnEnter", function(button)
        setGoldBorder(button, 1.1)
        showLootHint()
    end)
    panel:SetScript("OnLeave", function(button)
        setGoldBorder(button, 1)
        hideOwnedTooltip(button)
    end)
    panel:SetScript("OnMouseDown", function(button, mouseButton)
        if mouseButton == "LeftButton" then setGoldBorder(button, 1.2) end
    end)
    panel:SetScript("OnMouseUp", function(button, mouseButton)
        if mouseButton == "LeftButton" then
            setGoldBorder(button, button:IsMouseOver() and 1.1 or 1)
        end
    end)

    rateText = addGoldText("LEFT", 8)
    totalText = addGoldText("RIGHT", -8)

    scanButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    scanButton:SetHeight(22)
    scanButton:SetPoint("TOPLEFT", panel, "BOTTOMLEFT")
    scanButton:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT")
    scanButton:SetText("Scan AH")
    scanButton:SetMotionScriptsWhileDisabled(true)
    scanButton:SetScript("OnClick", function() Addon.Pricing:Scan() end)
    scanButton:SetScript("OnEnter", showScanTooltip)
    scanButton:SetScript("OnLeave", hideOwnedTooltip)
    scanButton:HookScript("OnHide", hideOwnedTooltip)

    local previousWatchStrata
    panel:SetScript("OnShow", function()
        previousWatchStrata = watch:GetFrameStrata()
        self:UpdateStrata()
        self:RefreshPricing()
        self:Refresh()
    end)
    panel:SetScript("OnHide", function()
        watch:SetFrameStrata(previousWatchStrata)
        setGoldBorder(panel, 1)
        stopUpdates()
        hideOwnedTooltip(panel)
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

function Stopwatch:Open()
    isTrackingEnabled = true
    syncPlaying()
    StopwatchFrame:Show()
    panel:Show()
end
