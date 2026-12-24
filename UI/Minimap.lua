local addonName, Addon = ...

local MinimapButton = {}
Addon.MinimapButton = MinimapButton

local button

local function placeButton()
    local angle = GoldTimerDB.minimapAngle or math.rad(200)
    local radius = math.max(Minimap:GetWidth(), Minimap:GetHeight()) / 2 + 8
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function dragButton()
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    GoldTimerDB.minimapAngle = math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)
    placeButton()
end

local function hideTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

function MinimapButton:Init()
    local iconTexture = C_AddOns.GetAddOnMetadata(addonName, "IconTexture")

    button = CreateFrame("Button", "GoldTimerMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(iconTexture)
    icon:SetSize(24, 24)
    icon:SetPoint("TOPLEFT", 4, -4)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local iconMask = button:CreateMaskTexture()
    iconMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    iconMask:SetAllPoints(icon)
    icon:AddMaskTexture(iconMask)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Stopwatch_Toggle()
    end)
    button:SetScript("OnEnter", function(self)
        if self:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(STOPWATCH_TITLE)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", hideTooltip)
    button:SetScript("OnDragStart", function(self)
        hideTooltip(self)
        self:SetScript("OnUpdate", dragButton)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        hideTooltip(self)
    end)

    placeButton()
    Minimap:HookScript("OnSizeChanged", placeButton)
    button:SetShown(not GoldTimerDB.minimapHidden)

    if AddonCompartmentFrame then
        AddonCompartmentFrame:RegisterAddon({
            text = STOPWATCH_TITLE,
            icon = iconTexture,
            func = function() Addon.Stopwatch:Open() end,
        })
    end
end

function MinimapButton:Toggle()
    GoldTimerDB.minimapHidden = not GoldTimerDB.minimapHidden
    button:SetShown(not GoldTimerDB.minimapHidden)
end
