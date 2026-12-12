local _, Addon = ...

local MinimapButton = {}
Addon.MinimapButton = MinimapButton

local POCKET_WATCH_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"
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
    button = CreateFrame("Button", "GoldTimerMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(POCKET_WATCH_ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local iconMask = button:CreateMaskTexture()
    iconMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    iconMask:SetAllPoints(icon)
    icon:AddMaskTexture(iconMask)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(self)
        if IsShiftKeyDown() then
            GoldTimerDB.minimapHidden = true
            self:Hide()
            print("Gold Timer minimap button is now hidden. Type /gt minimap to show it again.")
        else
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            Addon:ToggleWindows()
        end
    end)
    button:SetScript("OnEnter", function(self)
        if self:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Gold Timer")
        GameTooltip:AddLine("Shift-click to hide this button.", 0.8, 0.8, 0.8)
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
    button:SetShown(not GoldTimerDB.minimapHidden)

    if AddonCompartmentFrame then
        AddonCompartmentFrame:RegisterAddon({
            text = "Gold Timer",
            icon = POCKET_WATCH_ICON,
            func = function() Addon:ToggleWindows() end,
        })
    end
end

function MinimapButton:Show()
    GoldTimerDB.minimapHidden = nil
    button:Show()
end
