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
local DAY = 24 * 60 * 60

local panel, horizontalBackdrop, headerDrag
local rateRow, rateMoney, totalRow, totalMoney
local displayTicker
local resetPending

-- Forever also calls Clear inside FinishCountdown. Give its post-hook a chance
-- to cancel the reset before committing it, even if Play follows immediately.
local function applyPendingReset()
    if not resetPending then return end
    resetPending = false
    Addon.Session:Reset()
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

local function addScanLines(tooltip, status, value, age)
    tooltip:ClearLines()
    if status == "retrieving" or status == "scanning" then
        local message = L.SCANNING
        if status == "scanning" then
            message = format(L.SCAN_PROGRESS, value)
        elseif value > 0 then
            message = format(L.SCAN_AUCTIONS, BreakUpLargeNumbers(value))
        end
        tooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
        tooltip:AddLine(L.SCAN_KEEP_OPEN, WHITE_FONT_COLOR:GetRGB())
        return
    end

    if status == "cooldown" and age and age < 60 then
        tooltip:AddLine(L.SCAN_COMPLETE, GREEN_FONT_COLOR:GetRGB())
        return
    end

    if status == "unavailable" then
        tooltip:AddLine(L.SCAN_VISIT_AH, WHITE_FONT_COLOR:GetRGB())
    elseif status == "cooldown" then
        local minutes = math.ceil(value / 60)
        local message = format(L.NEXT_SCAN, D_MINUTES:format(minutes))
        tooltip:AddLine(message, WHITE_FONT_COLOR:GetRGB())
    elseif status == "busy" then
        tooltip:AddLine(L.SCAN_TRY_AGAIN, WHITE_FONT_COLOR:GetRGB())
    end

    if age then
        local historyColor = status == "ready" and WHITE_FONT_COLOR or LIGHTGRAY_FONT_COLOR
        tooltip:AddLine(format(L.LAST_SCANNED, formatScanAge(age)), historyColor:GetRGB())
    end
end

local hoveredScan
local function showScanTooltip(button)
    local tooltip = button:GetElementDescription():GetTooltipFrame()
    local status, value = Addon.Pricing:GetScanStatus()
    local age = Addon.Pricing:GetScanAge()
    if status == "ready" and not age then
        MenuUtil.HideTooltipEx(button, tooltip)
        return
    end
    MenuUtil.ShowTooltipEx(button, tooltip, addScanLines, status, value, age)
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
        header:SetPoint("BOTTOM", totalRow, "TOP", 0, -1)
        headerDrag:Show()
    elseif originalHeaderPoint then
        headerDrag:Hide()
        header:ClearAllPoints()
        header:SetPoint(unpack(originalHeaderPoint))
        originalHeaderPoint = nil
    end
end

function Stopwatch:RefreshPricing()
    if hoveredScan then
        showScanTooltip(hoveredScan)
    elseif totalRow and GameTooltip:IsOwned(totalRow) then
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

    -- The two ends of the stopwatch need different overlaps to meet the shadow.
    horizontalBackdrop:ClearAllPoints()
    horizontalBackdrop:SetPoint("TOPLEFT", panel, "TOPLEFT", left and 0 or -7, 1)
    horizontalBackdrop:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", left and 9 or 0, 0.5)

    rateRow:SetWidth(rateWidth)
    rateRow:SetPoint(near, panel, near, direction * HORIZONTAL_INNER_PADDING, 0)
    totalRow:SetWidth(totalWidth)
    totalRow:SetPoint(near, rateRow, far, direction * HORIZONTAL_GAP, 0)
    panel:SetWidth(HORIZONTAL_INNER_PADDING + rateWidth + HORIZONTAL_GAP + totalWidth + HORIZONTAL_OUTER_PADDING)
end

local function layoutVertical(watch, above)
    local near = above and "BOTTOM" or "TOP"
    local far = above and "TOP" or "BOTTOM"

    -- Anchor to the visible timer so the raised rows fill the old title space.
    local offset = above and StopwatchFrameBackgroundLeft:GetHeight() - 1 or 1
    panel:SetHeight(2 * MONEY_ROW_HEIGHT)
    panel:SetPoint(near .. "LEFT", watch, "BOTTOMLEFT", 1, offset)
    panel:SetPoint(near .. "RIGHT", watch, "BOTTOMRIGHT", 1, offset)

    rateRow:SetPoint(near .. "LEFT", panel)
    rateRow:SetPoint(near .. "RIGHT", panel)
    totalRow:SetPoint(far .. "LEFT", panel)
    totalRow:SetPoint(far .. "RIGHT", panel)
end

local function applyLayout()
    local position = getPosition()
    local horizontal = position == "left" or position == "right"
    horizontalBackdrop:SetShown(horizontal)
    panel:ClearAllPoints()
    rateRow:ClearAllPoints()
    totalRow:ClearAllPoints()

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

local function addPriceOptions(root)
    local prices = root:CreateButton(L.PRICING)
    prices:CreateCheckbox(BUTTON_LAG_AUCTIONHOUSE, function()
        return not GoldTimerDB.vendorOnly
    end, function()
        Addon.Pricing:ToggleAuctionPrices()
    end)
    local disenchant = prices:CreateCheckbox(ROLL_DISENCHANT, function()
        return not GoldTimerDB.vendorOnly and GoldTimerDB.disenchant == true
    end, function()
        Addon.Pricing:ToggleDisenchant()
    end)
    disenchant:SetEnabled(function() return not GoldTimerDB.vendorOnly end)
end

local function openLayoutMenu(owner, button)
    if button ~= "RightButton" or not owner:IsMouseOver() then return end
    hideOwnedTooltip(owner)
    MenuUtil.CreateContextMenu(StopwatchFrame, function(_, root)
        if not Addon.Pricing:HasAuctionator() then
            local scan = root:CreateButton(L.SCAN_AUCTION_HOUSE, function() Addon.Pricing:Scan() end)
            scan:SetEnabled(function() return Addon.Pricing:GetScanStatus() == "ready" end)
            scan:SetOnEnter(function(button)
                hoveredScan = button
                showScanTooltip(button)
            end)
            scan:SetOnLeave(function() hoveredScan = nil end)
            root:CreateDivider()
        end
        root:CreateCheckbox(L.START_ON_LOOT, function()
            return GoldTimerDB.startOnLoot == true
        end, function()
            GoldTimerDB.startOnLoot = not GoldTimerDB.startOnLoot
        end)
        addPriceOptions(root)
        root:CreateDivider()
        root:CreateCheckbox(L.MINIMAP_BUTTON, function()
            return not GoldTimerDB.minimapHidden
        end, function()
            Addon.MinimapButton:Toggle()
        end)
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

function Stopwatch:Init()
    local watch = StopwatchFrame
    panel = CreateFrame("Frame", nil, watch)
    panel:Hide()

    local toggle = CreateFrame("Frame", nil, StopwatchTabFrame, "MaximizeMinimizeButtonFrameTemplate")
    local buttonSize = StopwatchCloseButton:GetWidth()
    toggle:SetSize(buttonSize, buttonSize)
    toggle:SetPoint("RIGHT", StopwatchCloseButton, "LEFT")
    toggle:Minimize()
    toggle:SetOnMaximizedCallback(function() panel:Show() end)
    toggle:SetOnMinimizedCallback(function() panel:Hide() end)

    -- Leave room for the extra button without replacing the native title.
    local point, relativeTo, relativePoint, x, y = StopwatchTitle:GetPoint()
    StopwatchTitle:SetPoint(point, relativeTo, relativePoint, x - buttonSize / 2, y)

    rateMoney, rateRow = addMoneyRow(L.PER_HOUR, "Frame")

    -- The raised title sits outside the stopwatch's native drag area.
    headerDrag = CreateFrame("Frame", nil, panel)
    headerDrag:SetPoint("TOPLEFT", StopwatchTabFrame)
    headerDrag:SetPoint("BOTTOMRIGHT", StopwatchTabFrame, "BOTTOMRIGHT", 1 - 2 * buttonSize, 0)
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

    -- The panel receives clicks in the padding and gaps between controls.
    for _, region in ipairs({ panel, rateRow, headerDrag }) do
        region:EnableMouse(true)
        region:SetScript("OnMouseDown", startDrag)
        region:SetScript("OnMouseUp", releaseDrag)
        region:SetScript("OnHide", stopDrag)
    end

    totalMoney, totalRow = addMoneyRow(FROM_TOTAL, "Button")
    enableLootButton(totalRow)

    createHorizontalBackdrop(watch)
    applyLayout()

    for _, region in ipairs({ watch, StopwatchPlayPauseButton, StopwatchResetButton, StopwatchCloseButton,
        toggle.MaximizeButton, toggle.MinimizeButton, panel, rateRow, totalRow, headerDrag }) do
        region:HookScript("OnMouseUp", openLayoutMenu)
    end

    local function updateHover(frame)
        local overHeader = originalHeaderPoint and (StopwatchTabFrame:IsMouseOver() or StopwatchCloseButton:IsMouseOver())
        if not dragOwner and not panel:IsMouseOver() and not overHeader then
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

    local previousWatchUpdate
    panel:SetScript("OnShow", function()
        previousWatchUpdate = watch:GetScript("OnUpdate") or StopwatchFrame_OnUpdate
        toggle:Maximize(false, true) -- Sync the button without firing its callback.
        updateHeader()
        enablePanelHover(watch)
        self:Refresh()
    end)
    panel:HookScript("OnHide", function()
        updateHeader()
        toggle:Minimize(false, true)
        watch:SetScript("OnUpdate", previousWatchUpdate)
        stopUpdates()
    end)
    -- Hiding the parent preserves the panel's shown state for every way of reopening.
    if GoldTimerDB.expanded then panel:Show() end

    hooksecurefunc("Stopwatch_Play", function()
        applyPendingReset()
        Addon.Session:Start()
    end)
    hooksecurefunc("Stopwatch_Pause", function() Addon.Session:Pause() end)
    hooksecurefunc("Stopwatch_Clear", function()
        Addon.Session:Pause()
        resetPending = true
        C_Timer.After(0, applyPendingReset)
    end)
    hooksecurefunc("Stopwatch_FinishCountdown", function()
        resetPending = false
    end)
end

function Stopwatch:GetGoldPanel()
    return panel
end

function Stopwatch:SaveSession()
    applyPendingReset()
    local snapshot = Addon.Session:GetSnapshot()
    snapshot.running = Addon.Session:IsRunning()
    snapshot.stopwatchElapsed = StopwatchTicker.timer
    snapshot.reverse = StopwatchTicker.reverse
    return snapshot
end

function Stopwatch:RestoreSession(snapshot)
    Stopwatch_Pause()
    Addon.Session:Restore(snapshot)
    StopwatchTicker.timer = snapshot.stopwatchElapsed or snapshot.elapsed
    StopwatchTicker.reverse = snapshot.reverse or false
    StopwatchTicker_Update()
end

function Stopwatch:Open()
    StopwatchFrame:Show()
end
