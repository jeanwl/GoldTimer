local _, Addon = ...
local L = Addon.L

local LootWindow = {}
Addon.LootWindow = LootWindow

local ROW_HEIGHT = 46
local ICON_SIZE = 37
local ICON_INSET = 5
local TEXT_GAP = 8
local ITEM_TEXT_INSET = ICON_INSET + ICON_SIZE + TEXT_GAP
local ITEM_LINE_OFFSET = 7
local frame

local function hideOwnedTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function showItemTooltip(row)
    if not row.link then return end
    local windowX = frame:GetCenter()
    local screenX = UIParent:GetCenter()
    local anchor = windowX > screenX and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
    GameTooltip:SetOwner(row, anchor)
    local quantity = row.quantity
    if quantity <= 1 then
        GameTooltip:SetHyperlink(row.link)
        return
    end

    local info = CreateBaseTooltipInfo("GetHyperlink", row.link)
    info.linePreCall = function(tooltip, line)
        if line.type ~= Enum.TooltipDataLineType.SellPrice or not line.price or tooltip.isShopping then return end

        local maxPrice = line.maxPrice
        if maxPrice and maxPrice > 0 then maxPrice = maxPrice * quantity end
        GameTooltip_OnTooltipAddMoney(tooltip, line.price * quantity, maxPrice)
        return true
    end
    GameTooltip:ProcessInfo(info)
end

local function addRemoveButton(row)
    local button = CreateFrame("Button", nil, row)
    button:SetSize(14, 14)
    button:SetPoint("BOTTOMRIGHT", -7, 5)
    button:RegisterForClicks("LeftButtonUp")
    button:Hide()

    local texture = button:CreateTexture(nil, "ARTWORK")
    texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    texture:SetAllPoints()
    texture:SetAlpha(0.8)

    local function clearHover()
        texture:SetAlpha(0.8)
        row:UnlockHighlight()
        hideOwnedTooltip(button)
    end

    button:SetScript("OnEnter", function()
        texture:SetAlpha(1)
        row:LockHighlight()
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.EXCLUDE)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        clearHover()
        if not row:IsMouseOver() then button:Hide() end
    end)
    button:SetScript("OnHide", clearHover)
    button:SetScript("OnClick", function()
        local data = row:GetElementData()
        if not data then return end
        local session = Addon.Session
        local entry = session:GetLootHistory()[data.index]
        if not entry or entry.link ~= row.link then return end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        button:Hide()
        session:RemoveLoot(entry, frame.combined:GetChecked())
    end)
    return button
end

local function initRow(row, entry)
    if not row.icon then
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetAtlas("looting_itemcard_bg")
        row.background:SetAllPoints()

        local border = row:CreateTexture(nil, "BORDER")
        border:SetAtlas("looting_itemcard_stroke_normal")
        border:SetAllPoints()

        local highlight = row:CreateTexture(nil, "OVERLAY")
        highlight:SetAtlas("looting_itemcard_stroke_clickstate")
        highlight:SetAllPoints()
        highlight:SetAlpha(0.7)
        row:SetHighlightTexture(highlight, "ADD")

        row.removeButton = addRemoveButton(row)
        row:SetScript("OnEnter", function(self)
            self.removeButton:Show()
            showItemTooltip(self)
        end)
        row:SetScript("OnLeave", function(self)
            hideOwnedTooltip(self)
            if not self.removeButton:IsMouseOver() then self.removeButton:Hide() end
        end)
        row:HookScript("OnHide", function(self)
            hideOwnedTooltip(self)
            self.removeButton:Hide()
        end)
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(self)
            if self.link and IsModifiedClick() then HandleModifiedItemClick(self.link) end
        end)
        row.icon = CreateFrame("ItemButton", nil, row)
        row.icon:SetSize(ICON_SIZE, ICON_SIZE)
        row.icon:SetPoint("TOPLEFT", ICON_INSET, -4)
        row.icon:EnableMouse(false)
        -- The remove button stays visible while the row or its button is hovered.
        row.removeButton:HookScript("OnShow", function() row.icon:LockHighlight() end)
        row.removeButton:HookScript("OnHide", function() row.icon:UnlockHighlight() end)

        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        row.name:SetJustifyH("LEFT")

        row.value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.value:SetJustifyH("LEFT")
        row.value:SetWordWrap(false)
        row.value:SetMaxLines(1)
    end

    if row.link ~= entry.link then
        hideOwnedTooltip(row)
        row.removeButton:Hide()
    end
    row.link = entry.link
    local isItem = entry.link ~= nil
    local quantity = isItem and entry.quantity or 0
    row.quantity = quantity
    local quality = Enum.ItemQuality.Common
    local hasValue = entry.valueCopper > 0
    local amount = hasValue and Addon:FormatCompactMoney(entry.valueCopper) or ""
    local iconTexture
    row.value:ClearAllPoints()
    if isItem then
        local name, _, itemQuality = C_Item.GetItemInfo(entry.link)
        quality = entry.quality or itemQuality or quality
        iconTexture = C_Item.GetItemIconByID(entry.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark"
        name = name or entry.link:match("|h%[(.-)%]|h") or entry.link
        local nameOffset = hasValue and ITEM_LINE_OFFSET or 0
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", row, "LEFT", ITEM_TEXT_INSET, nameOffset)
        row.name:SetPoint("RIGHT", row, "RIGHT", hasValue and -6 or -25, nameOffset)
        row.name:SetWordWrap(not hasValue)
        row.name:SetMaxLines(hasValue and 1 or 2)
        row.name:SetText(name)
        row.value:SetPoint("LEFT", row, "LEFT", ITEM_TEXT_INSET, -ITEM_LINE_OFFSET)
        row.value:SetPoint("RIGHT", row, "RIGHT", -25, -ITEM_LINE_OFFSET)
    else
        iconTexture = C_CurrencyInfo.GetCoinIcon(entry.valueCopper)
        -- A leading 1 has extra space before its visible stroke in the loot font.
        local inset = amount:sub(1, 1) == "1" and TEXT_GAP - 1 or TEXT_GAP
        row.value:SetPoint("LEFT", row.icon, "RIGHT", inset, -0.5)
        row.value:SetPoint("RIGHT", row, "RIGHT", -25, 0)
    end
    row.name:SetShown(isItem)
    if entry.disenchant then
        local icon = C_Spell.GetSpellTexture(13262) -- Disenchant
        if icon then amount = amount .. "  |T" .. icon .. ":12:12|t" end
    end
    row.value:SetText(amount)
    row.value:SetShown(hasValue)

    local color = ITEM_QUALITY_COLORS[quality] or WHITE_FONT_COLOR
    row.name:SetTextColor(color.r, color.g, color.b)
    row.background:SetVertexColor(color.r, color.g, color.b)
    SetItemButtonQuality(row.icon, quality, entry.link, true, false, not isItem)
    row.icon.icon:SetTexture(iconTexture)
    row.icon.Count:SetText(quantity)
    row.icon.Count:SetShown(quantity > 1)
    if row:IsMouseMotionFocus() then
        row.removeButton:Show()
        showItemTooltip(row)
    end
end

function LootWindow:Refresh()
    if not frame or not frame:IsVisible() then return end

    local session = Addon.Session
    local entries = frame.combined:GetChecked() and session:GetCombinedLoot() or session:GetRecentLoot()
    local dataProvider = CreateDataProvider()
    dataProvider:InsertTable(entries)
    local scrollBox = frame.ScrollBox
    local scrollPercentage = scrollBox:HasDataProvider() and scrollBox:GetScrollPercentage()
        or frame.lootScrollPercentage or 0
    scrollBox:SetDataProvider(dataProvider)
    scrollBox:SetScrollPercentage(scrollPercentage)
end

local function savePosition(window)
    GoldTimerDB.lootWindowPosition = {
        x = window:GetLeft() - UIParent:GetLeft(),
        y = window:GetTop() - UIParent:GetTop(),
    }
end

local function buildWindow()
    -- Show four loot cards by default and allow resizing down to two.
    local width, defaultHeight, minHeight, maxHeight = 220, 262, 166, 800
    local footerHeight, footerBottom = 30, 6
    local listBottom = footerBottom + footerHeight + 2
    local height = math.max(minHeight, math.min(maxHeight, GoldTimerDB.lootWindowHeight or defaultHeight))
    -- Keep the whole panel below bags while following stopwatch visibility.
    local visibility = CreateFrame("Frame", nil, UIParent)
    visibility:SetFrameStrata("LOW")
    local function syncVisibility()
        visibility:SetShown(StopwatchFrame:IsShown())
    end
    StopwatchFrame:HookScript("OnShow", syncVisibility)
    StopwatchFrame:HookScript("OnHide", syncVisibility)
    syncVisibility()

    frame = CreateFrame("Frame", nil, visibility, "ScrollingFlatPanelTemplate")
    frame:Hide()
    frame:SetSize(width, height)
    local position = GoldTimerDB.lootWindowPosition
    if position then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", position.x, position.y)
    else
        local panelLeft, panelBottom, panelWidth = Addon.Stopwatch:GetGoldPanel():GetRect()
        if panelLeft then
            local x = panelLeft - UIParent:GetLeft() + (panelWidth - width) / 2
            local y = panelBottom - UIParent:GetTop() - 30
            frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
        else
            frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 150, -150)
        end
    end
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(width, minHeight, width, maxHeight)
    frame:EnableMouse(true)
    frame:SetTitle(L.SESSION_LOOT)
    frame.ClosePanelButton:SetScript("OnClick", function() frame:Hide() end)

    local motion
    local function stopWindowMotion()
        if not motion then return end
        frame:StopMovingOrSizing()
        if motion == "resize" then
            GoldTimerDB.lootWindowHeight = frame:GetHeight()
        else
            savePosition(frame)
        end
        motion = nil
    end
    local function releaseWindow(_, button)
        if button == "LeftButton" then stopWindowMotion() end
    end
    frame:HookScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            motion = "move"
            frame:StartMoving()
        end
    end)
    frame:HookScript("OnMouseUp", releaseWindow)

    local resize = CreateFrame("Button", nil, frame)
    resize:SetSize(32, 12)
    resize:SetPoint("TOP", frame, "BOTTOM", 0, 3)
    resize:SetFrameLevel(600)
    local grip = resize:CreateTexture(nil, "OVERLAY")
    grip:SetAllPoints()
    grip:SetAtlas("lootroll-resizehandle")
    resize:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            motion = "resize"
            frame:StartSizing("BOTTOM", true)
        end
    end)
    resize:SetScript("OnMouseUp", releaseWindow)

    local footer = CreateFrame("Frame", nil, frame, "InsetFrameTemplate3")
    footer:SetPoint("BOTTOMLEFT", 10, footerBottom)
    footer:SetPoint("BOTTOMRIGHT", -8, footerBottom)
    footer:SetHeight(footerHeight)

    local combined = CreateFrame("CheckButton", nil, footer, "UICheckButtonTemplate")
    frame.combined = combined
    combined:SetSize(24, 24)
    combined:SetPoint("LEFT", footer, "LEFT", 4, 0)
    local label = combined:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local labelGap = 5
    label:SetPoint("LEFT", combined, "RIGHT", labelGap, 0)
    label:SetText(L.COMBINE_AND_SORT)
    combined:SetHitRectInsets(0, -label:GetStringWidth() - labelGap, 0, 0)
    combined:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        frame.ScrollBox:ScrollToBegin()
        LootWindow:Refresh()
    end)

    local scrollBox, scrollBar = frame.ScrollBox, frame.ScrollBar
    local view = CreateScrollBoxListLinearView(6, 6, 6, 6, 2)
    view:SetElementExtent(ROW_HEIGHT)
    view:SetElementInitializer("Button", initRow)
    -- Reserve the scrollbar gutter inside the fixed-width panel.
    scrollBox:ClearAllPoints()
    scrollBox:SetPoint("TOPLEFT", 4, -22)
    scrollBox:SetPoint("BOTTOMRIGHT", -18, listBottom)
    scrollBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -16, listBottom + 2)
    ScrollUtil.InitScrollBoxWithScrollBar(scrollBox, scrollBar, view)
    scrollBar:SetHideIfUnscrollable(false)
    scrollBox:SetShadowsFrameLevel(scrollBox.ScrollTarget:GetFrameLevel() + 15)
    scrollBox:SetShadowsScale(0.2)
    local upperShadow = scrollBox:GetUpperShadowTexture()
    upperShadow:SetTexCoord(0, 1, 1, 0)
    upperShadow:SetPoint("TOPLEFT", 30, 0)
    upperShadow:SetPoint("TOPRIGHT", -30, 0)
    local lowerShadow = scrollBox:GetLowerShadowTexture()
    lowerShadow:SetPoint("BOTTOMLEFT", 30, 0)
    lowerShadow:SetPoint("BOTTOMRIGHT", -30, 0)

    frame:SetScript("OnShow", function()
        LootWindow:Refresh()
    end)
    frame:HookScript("OnHide", function(self)
        stopWindowMotion()
        self.lootScrollPercentage = scrollBox:GetScrollPercentage()
        scrollBox:RemoveDataProvider()
    end)
end

function LootWindow:IsShown()
    return frame ~= nil and frame:IsShown()
end

function LootWindow:Open()
    if not frame then buildWindow() end
    frame:Show()
    if not GoldTimerDB.lootWindowPosition then savePosition(frame) end
end

function LootWindow:Toggle()
    if self:IsShown() then
        frame:Hide()
    else
        self:Open()
    end
end
