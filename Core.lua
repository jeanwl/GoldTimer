local addonName, Addon = ...
local restoreLootWindow = false

function Addon:ToggleWindows()
    local lootWindowShown = self.LootWindow:IsShown()
    if self.Stopwatch:IsShown() or lootWindowShown then
        restoreLootWindow = lootWindowShown
        self.Stopwatch:Close()
        if lootWindowShown then self.LootWindow:Toggle() end
    else
        self.Stopwatch:Open()
        if restoreLootWindow then
            self.LootWindow:Open()
            restoreLootWindow = false
        end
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
        GoldTimerDB.stopwatchOpen = Addon.Stopwatch:IsShown()
        GoldTimerDB.lootWindowOpen = Addon.LootWindow:IsShown()
        return
    end
    if loadedName ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGOUT")

    GoldTimerDB = GoldTimerDB or {}
    -- Remove legacy per-character Auction House fields. This cleanup can be dropped
    -- once upgrades from versions that used the old database structure are no longer supported.
    GoldTimerDB.prices = nil
    GoldTimerDB.priceMinListings = nil
    GoldTimerDB.lastScan = nil
    GoldTimerDB.lastScanRequested = nil
    GoldTimerDB.lastRequestMarket = nil
    GoldTimerDB.lastScannerGUID = nil
    GoldTimerDB.lastScannerName = nil
    GoldTimerDB.lastAuctionHouse = nil
    GoldTimerDB.unidentifiedScan = nil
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

    SLASH_GOLDTIMERTEST1 = "/gttest"
    SlashCmdList.GOLDTIMERTEST = function()
        Addon.Loot:Simulate()
    end

    if GoldTimerDB.session then
        Addon.Stopwatch:RestoreSession(GoldTimerDB.session)
        GoldTimerDB.session = nil
        Addon.Loot:LoadUncachedItems()
    end
    if GoldTimerDB.stopwatchOpen then Addon.Stopwatch:Open() end
    if GoldTimerDB.lootWindowOpen then Addon.LootWindow:Open() end
end)
