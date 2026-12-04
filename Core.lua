local addonName, Addon = ...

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
        GoldTimerDB.stopwatchOpen = Addon.Stopwatch:IsShown()
        GoldTimerDB.lootWindowOpen = Addon.LootWindow:IsShown()
        return
    end
    if loadedName ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGOUT")

    GoldTimerDB = GoldTimerDB or { prices = {} }

    Addon.Pricing:Init(GoldTimerDB)
    Addon.Stopwatch:Init()
    Addon.Loot:Init()

    SLASH_GOLDTIMER1 = "/gt"
    SLASH_GOLDTIMER2 = "/goldtimer"
    SlashCmdList.GOLDTIMER = function()
        Addon.Stopwatch:Open()
    end

    SLASH_GOLDTIMERTEST1 = "/gttest"
    SlashCmdList.GOLDTIMERTEST = function()
        Addon.Loot:Simulate()
    end

    if GoldTimerDB.stopwatchOpen then Addon.Stopwatch:Open() end
    if GoldTimerDB.lootWindowOpen then Addon.LootWindow:Open() end
end)
