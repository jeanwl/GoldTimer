local _, Addon = ...

local Pricing = {}
Addon.Pricing = Pricing

local AH = C_AuctionHouse
local SCAN_COOLDOWN = 15 * 60
local SCAN_TIMEOUT = 90
local SCAN_BATCH_SIZE = 500
local SCAN_RETRY_DELAY = 0.2
local AUCTION_PAYOUT_PERCENT = 95
local MIN_LISTINGS = 5
local EMPTY_SCAN = {}

local marketScans, marketKey, ruleset
local scan = EMPTY_SCAN
local isAuctionHouseOpen = false
local isAuctioneerIdentified = false
local isNeutralAuctionHouse = false
local scanTimeout, cooldownTimer
local scanResults, scanInterrupted
local request, lastScanFailure, failureMarket

function Pricing:HasListingVerifiedScan()
    return scan.priceMinListings == MIN_LISTINGS
end

function Pricing:HasPrices()
    return self:HasListingVerifiedScan() and next(scan.prices) ~= nil
end

function Pricing:GetMarketPrice(itemID)
    if not self:HasListingVerifiedScan() then return end
    return scan.prices[itemID]
end

function Pricing:GetLootValue(itemID, itemLink, quantity)
    local marketCopper = self:GetMarketPrice(itemID)
    local name, _, quality, _, _, _, _, _, _, _, vendorCopper, classID, _, bindType = C_Item.GetItemInfo(itemLink)
    if not name then return end

    if classID == Enum.ItemClass.Questitem and bindType == Enum.ItemBind.OnAcquire then
        return 0, quality
    end

    local vendorValue = (vendorCopper or 0) * quantity
    if marketCopper and (bindType == Enum.ItemBind.None
        or bindType == Enum.ItemBind.OnEquip or bindType == Enum.ItemBind.OnUse) then
        local auctionValue = math.floor(marketCopper * quantity * AUCTION_PAYOUT_PERCENT / 100 + 0.5)
        if auctionValue > vendorValue then
            return auctionValue, quality
        end
    end
    return vendorValue, quality
end

function Pricing:GetLastScan()
    return scan.lastScan
end

local function getRulesetName()
    local rules = Enum.GameRule
    if C_GameRules.IsGameRuleActive(rules.HardcoreRuleset) then return "Hardcore" end
    local pvp = C_GameRules.IsGameRuleActive(rules.PvPRuleset)
    if C_GameRules.IsGameRuleActive(rules.RPRuleset) then return pvp and "RP-PvP" or "RP" end
    return pvp and "PvP" or "PvE"
end

function Pricing:GetScanAttribution()
    local latest = marketScans.lastAccountScan
    if not latest then return end

    local detail, accountScanTime
    local faction = UnitFactionGroup("player")
    if latest.ruleset and ruleset and latest.ruleset ~= ruleset then
        detail = latest.rulesetName or "Other ruleset"
    elseif latest.faction and faction and latest.faction ~= faction then
        detail = (latest.faction == "Alliance" and FACTION_ALLIANCE or FACTION_HORDE) or latest.faction
    end
    if latest.market ~= marketKey or (latest.lastScan or 0) > (scan.lastScan or 0) then
        accountScanTime = latest.lastScan
    end
    local playerGUID = UnitGUID("player")
    if playerGUID and latest.lastScannerGUID and latest.lastScannerGUID ~= playerGUID then
        return latest.lastScannerName, detail, accountScanTime
    end
    return nil, detail, accountScanTime
end

function Pricing:GetLastScanFailure()
    if failureMarket == marketKey then return lastScanFailure end
end

function Pricing:IsAuctionHouseOpen()
    return isAuctionHouseOpen
end

local function getCooldown()
    local latest = marketScans.lastAccountScan
    local lastRequest = latest and latest.requestedAt
    return lastRequest and math.max(0, lastRequest + SCAN_COOLDOWN - GetServerTime()) or 0
end

function Pricing:GetScanStatus()
    if not isAuctionHouseOpen then return "hidden" end
    if isNeutralAuctionHouse then return "unsupported" end
    if not isAuctioneerIdentified or not marketKey then return "unidentified" end
    if scanTimeout then
        if scanInterrupted then return "busy" end
        local progress = scanResults and scanResults.count > 0
            and math.floor(scanResults.processed * 100 / scanResults.count) or 0
        return "scanning", progress
    end
    if getCooldown() > 0 then return "cooldown" end
    if not AH.IsThrottledMessageSystemReady() then return "busy" end
    return "ready"
end

local function scheduleCooldownRefresh()
    if cooldownTimer then cooldownTimer:Cancel() end
    local remaining = getCooldown()
    if remaining > 0 then
        cooldownTimer = C_Timer.NewTimer(remaining, function()
            cooldownTimer = nil
            scheduleCooldownRefresh()
            Addon:OnPricesUpdated()
        end)
    end
end

local function selectMarket(house)
    ruleset = C_GameRules.GetCurrentGameModeRecordID()
    if ruleset == 0 then ruleset = nil end
    marketKey = nil
    if house and ruleset and ruleset > 0 then
        marketKey = format("%d:%s", ruleset, house)
    end

    local selected = marketKey and marketScans[marketKey] or EMPTY_SCAN
    if scan ~= selected then
        scan = selected
        Addon.Session:RepriceLoot()
    end
end

local function finishScan(failure)
    scanTimeout:Cancel()
    scanTimeout = nil
    scanResults = nil
    lastScanFailure = failure
    failureMarket = request.market
    request = nil
    Addon:OnPricesUpdated()
end

local function onScanTimeout()
    if scanInterrupted then
        finishScan("closed")
    elseif scanResults and #scanResults.pending > 0 then
        finishScan("missingListings")
    else
        finishScan("timeout")
    end
end

function Pricing:Scan()
    if self:GetScanStatus() ~= "ready" then return end

    scanInterrupted = false
    lastScanFailure = nil
    request = {
        requestedAt = GetServerTime(),
        market = marketKey,
        faction = UnitFactionGroup("player"),
        ruleset = ruleset,
        rulesetName = getRulesetName(),
        lastScannerGUID = UnitGUID("player"),
        lastScannerName = GetUnitName("player", true),
    }
    scanTimeout = C_Timer.NewTimer(SCAN_TIMEOUT, onScanTimeout)
    Addon:OnPricesUpdated()
    AH.ReplicateItems()
end

local function newScanResults(count)
    return {
        count = count, index = 0, processed = 0, prices = {}, secondPrices = {}, listingCounts = {},
        pending = {}, retryIndex = 1, retryCount = 0,
    }
end

local function collectListing(results, index)
    local _, _, quantity, _, _, _, _, _, _, buyoutCopper,
        _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(index)
    if not buyoutCopper or not itemID or itemID <= 0 or not quantity or quantity <= 0 then
        return false
    end
    if buyoutCopper == 0 then return true end

    local listingCounts = results.listingCounts
    listingCounts[itemID] = (listingCounts[itemID] or 0) + 1
    local prices, secondPrices = results.prices, results.secondPrices
    local unitCopper = math.max(1, math.floor(buyoutCopper / quantity))
    local lowest = prices[itemID]
    if not lowest or unitCopper < lowest then
        prices[itemID] = unitCopper
        secondPrices[itemID] = lowest
    elseif unitCopper > lowest then
        secondPrices[itemID] = math.min(secondPrices[itemID] or unitCopper, unitCopper)
    end
    return true
end

local function collectPrices(results)
    if scanResults ~= results then return end
    local count = AH.GetNumReplicateItems()
    if count ~= results.count then
        -- Indices may now refer to different listings. Read the latest list from scratch.
        local replacement = newScanResults(count)
        scanResults = replacement
        Addon:OnPricesUpdated()
        C_Timer.After(SCAN_RETRY_DELAY, function() collectPrices(replacement) end)
        return
    end
    if count == 0 then
        C_Timer.After(SCAN_RETRY_DELAY, function() collectPrices(results) end)
        return
    end

    local previousProcessed = results.processed
    local pending = results.pending
    local delay = 0
    if results.index < count then
        local batchEnd = math.min(results.index + SCAN_BATCH_SIZE, count)
        for index = results.index, batchEnd - 1 do
            if collectListing(results, index) then
                results.processed = results.processed + 1
            else
                pending[#pending + 1] = index
            end
        end
        results.index = batchEnd
        if batchEnd == count then delay = SCAN_RETRY_DELAY end
    else
        local batchEnd = math.min(results.retryIndex + SCAN_BATCH_SIZE - 1, #pending)
        for slot = results.retryIndex, batchEnd do
            local index = pending[slot]
            if collectListing(results, index) then
                results.processed = results.processed + 1
            else
                -- Compact unresolved listings for the next pass.
                results.retryCount = results.retryCount + 1
                pending[results.retryCount] = index
            end
        end
        results.retryIndex = batchEnd + 1
        if batchEnd == #pending then
            for slot = #pending, results.retryCount + 1, -1 do pending[slot] = nil end
            results.retryIndex, results.retryCount = 1, 0
            delay = SCAN_RETRY_DELAY
        end
    end
    if results.processed < count then
        if results.processed ~= previousProcessed then Addon:OnPricesUpdated() end
        C_Timer.After(delay, function() collectPrices(results) end)
        return
    end

    if not next(results.prices) then
        finishScan("noBuyouts")
        return
    end
    for itemID, lowest in pairs(results.prices) do
        if results.listingCounts[itemID] >= MIN_LISTINGS then
            results.prices[itemID] = results.secondPrices[itemID] or lowest
        else
            results.prices[itemID] = nil
        end
    end
    local completedScan = {
        prices = results.prices,
        priceMinListings = MIN_LISTINGS,
        lastScan = GetServerTime(),
    }
    marketScans[request.market] = completedScan
    if marketKey == request.market then
        scan = completedScan
        Addon.Session:RepriceLoot()
    end
    finishScan()
end

function Pricing:Init(shared)
    marketScans = shared
    for key, cachedScan in pairs(marketScans) do
        if key:match(":Neutral$") then
            marketScans[key] = nil
        elseif key ~= "lastAccountScan" then
            cachedScan.requestedAt = nil
            cachedScan.lastScannerGUID = nil
            cachedScan.lastScannerName = nil
        end
    end
    scheduleCooldownRefresh()

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("AUCTION_HOUSE_SHOW")
    events:RegisterEvent("AUCTION_HOUSE_CLOSED")
    events:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    events:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    events:SetScript("OnEvent", function(frame, event)
        if event == "PLAYER_LOGIN" then
            frame:UnregisterEvent(event)
            selectMarket(UnitFactionGroup("player"))
        elseif event == "AUCTION_HOUSE_SHOW" then
            isAuctioneerIdentified = UnitExists("npc")
            local house = isAuctioneerIdentified and UnitFactionGroup("npc")
            isNeutralAuctionHouse = isAuctioneerIdentified and house ~= "Alliance" and house ~= "Horde"
            selectMarket(not isNeutralAuctionHouse and house or UnitFactionGroup("player"))
            isAuctionHouseOpen = true
            Addon:OnAuctionHouseVisibilityChanged()
        elseif event == "AUCTION_HOUSE_CLOSED" then
            isAuctionHouseOpen = false
            Addon:OnAuctionHouseVisibilityChanged()
            if scanTimeout then
                -- Leave the request pending until timeout so a late result can't
                -- be mistaken for a fresh scan after reopening the Auction House.
                scanInterrupted = true
                scanResults = nil
            end
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            if not scanTimeout then return end
            if not request.lastScan then
                request.lastScan = GetServerTime()
                marketScans.lastAccountScan = request
                scheduleCooldownRefresh()
            end
            if scanInterrupted then
                finishScan("closed")
                return
            end
            -- The same list can fire another event as item details arrive.
            if scanResults then return end
            local results = newScanResults(AH.GetNumReplicateItems())
            scanResults = results
            collectPrices(results)
            return
        end
        Addon:OnPricesUpdated()
    end)
end
