local addonName, Addon = ...

function Addon:ToggleWindows()
    if self.Stopwatch:IsShown() then
        self.Stopwatch:Close()
    else
        self.Stopwatch:Open()
    end
end

function Addon:FormatCompactMoney(copper)
    if copper >= 10000 then copper = copper - copper % 100 end
    return C_CurrencyInfo.GetCoinTextureString(copper, 12)
end

function Addon:OnSessionChanged()
    self.Stopwatch:Refresh()
    self.LootWindow:Refresh()
end

function Addon:OnPricesUpdated()
    self.Stopwatch:RefreshPricing()
end

function Addon:GetWindowStrata()
    return self.Pricing:IsAuctionHouseOpen() and "HIGH" or "LOW"
end

function Addon:OnAuctionHouseVisibilityChanged()
    self.Stopwatch:UpdateStrata()
    self.LootWindow:UpdateStrata()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, loadedName)
    if event == "PLAYER_LOGOUT" then
        GoldTimerDB.session = Addon.Stopwatch:SaveSession()
        GoldTimerDB.stopwatchOpen = StopwatchFrame:IsShown()
        GoldTimerDB.expanded = Addon.Stopwatch:GetGoldPanel():IsShown()
        GoldTimerDB.lootWindowOpen = Addon.LootWindow:IsShown()
        return
    end
    if loadedName ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGOUT")

    GoldTimerDB = GoldTimerDB or {}
    GoldTimerMarketScans = GoldTimerMarketScans or {}

    Addon.Pricing:Init(GoldTimerMarketScans)
    Addon.Stopwatch:Init()
    Addon.Loot:Init()
    Addon.MinimapButton:Init()

    SLASH_GOLDTIMER1 = "/gt"
    SLASH_GOLDTIMER2 = "/goldtimer"
    SlashCmdList.GOLDTIMER = function(message)
        if strtrim(message or ""):lower() == "minimap" then
            Addon.MinimapButton:Show()
        else
            Addon:ToggleWindows()
        end
    end

    --@debug@
    SLASH_GOLDTIMERTEST1 = "/gttest"
    SlashCmdList.GOLDTIMERTEST = function()
        Addon.Loot:Simulate()
    end
    --@end-debug@

    if GoldTimerDB.session then
        Addon.Stopwatch:RestoreSession(GoldTimerDB.session)
        GoldTimerDB.session = nil
        Addon.Loot:LoadUncachedItems()
    end
    if GoldTimerDB.stopwatchOpen then
        -- Older saves only recorded an open window when gold was visible.
        if GoldTimerDB.expanded == false then
            StopwatchFrame:Show()
        else
            Addon.Stopwatch:Open()
        end
    end
    if GoldTimerDB.lootWindowOpen then Addon.LootWindow:Open() end
end)
