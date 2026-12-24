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

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, loadedName, isReloadingUi)
    if event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent(event)
        if isReloadingUi then Stopwatch_Play() end
        return
    end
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

    -- TODO: Remove these legacy aliases in a future cleanup.
    SLASH_GOLDTIMER1 = "/gt"
    SLASH_GOLDTIMER2 = "/goldtimer"
    SlashCmdList.GOLDTIMER = function() Stopwatch_Toggle() end

    --@debug@
    SLASH_GOLDTIMERTEST1 = "/gttest"
    SlashCmdList.GOLDTIMERTEST = function()
        Addon.Loot:Simulate()
    end
    --@end-debug@

    local snapshot = GoldTimerDB.session
    if not snapshot then return end
    GoldTimerDB.session = nil
    Addon.Stopwatch:RestoreSession(snapshot)
    if snapshot.running then self:RegisterEvent("PLAYER_ENTERING_WORLD") end

    local unfinished = snapshot.running or snapshot.elapsed > 0 or StopwatchTicker.timer > 0 or #snapshot.loot > 0
    if not unfinished then return end
    if GoldTimerDB.stopwatchOpen then Addon.Stopwatch:Open() end
    if GoldTimerDB.lootWindowOpen then Addon.LootWindow:Open() end
end)
