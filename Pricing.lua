local addonName, Addon = ...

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

local marketScans, marketKey
local auctionator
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

function Pricing:GetPriceSource()
    if auctionator then return "Auctionator" end
end

function Pricing:GetMarketPrice(itemID, itemLink)
    if auctionator then
        return auctionator.GetAuctionPriceByItemLink(addonName, itemLink)
    end
    if not self:HasListingVerifiedScan() then return end
    return scan.prices[itemID]
end

function Pricing:GetLootValue(itemID, itemLink, quantity)
    local name, _, quality, _, _, _, _, _, _, _, vendorCopper, classID, _, bindType = C_Item.GetItemInfo(itemLink)
    if not name then return end

    if classID == Enum.ItemClass.Questitem and bindType == Enum.ItemBind.OnAcquire then
        return 0, quality
    end

    local vendorValue = (vendorCopper or 0) * quantity
    if bindType == Enum.ItemBind.None or bindType == Enum.ItemBind.OnEquip or bindType == Enum.ItemBind.OnUse then
        local marketCopper = self:GetMarketPrice(itemID, itemLink)
        if not marketCopper then return vendorValue, quality end
        local auctionValue = math.floor(marketCopper * quantity * AUCTION_PAYOUT_PERCENT / 100 + 0.5)
        if auctionValue > vendorValue then
            return auctionValue, quality
        end
    end
    return vendorValue, quality
end

function Pricing:GetScanAge()
    if auctionator then
        -- Auctionator saves the start time of each scan type using time().
        local state = Auctionator.SavedState
        if not state then return end
        local started = math.max(state.TimeOfLastReplicateScan or 0, state.TimeOfLastBrowseScan or 0)
        if started > 0 then return math.max(0, time() - started) end
    elseif scan.lastScan and scan.lastScan > 0 then
        return math.max(0, GetServerTime() - scan.lastScan)
    end
end

function Pricing:GetLastScanFailure()
    if failureMarket == marketKey then return lastScanFailure end
end

function Pricing:IsAuctionHouseOpen()
    return isAuctionHouseOpen
end

local function getCooldown()
    local lastRequest = marketScans.lastScanRequestedAt
    return lastRequest and math.max(0, lastRequest + SCAN_COOLDOWN - GetServerTime()) or 0
end

function Pricing:GetScanStatus()
    if auctionator or not isAuctionHouseOpen then return "hidden" end
    if isNeutralAuctionHouse then return "unsupported" end
    if not isAuctioneerIdentified or not marketKey then return "unidentified" end
    if scanTimeout then
        if scanInterrupted then return "busy" end
        local progress = scanResults and scanResults.count > 0
            and math.floor(scanResults.processed * 100 / scanResults.count) or 0
        return "scanning", progress
    end
    local remaining = getCooldown()
    if remaining > 0 then return "cooldown", remaining end
    if not AH.IsThrottledMessageSystemReady() then return "busy" end
    return "ready"
end

local function scheduleCooldownRefresh()
    if cooldownTimer then
        cooldownTimer:Cancel()
        cooldownTimer = nil
    end
    if auctionator or not isAuctionHouseOpen then return end

    local remaining = getCooldown()
    if remaining > 0 then
        local nextMinute = remaining - (math.ceil(remaining / 60) - 1) * 60
        cooldownTimer = C_Timer.NewTimer(nextMinute, function()
            cooldownTimer = nil
            scheduleCooldownRefresh()
            Addon:OnPricesUpdated()
        end)
    end
end

local function selectMarket(house, initialLogin)
    local ruleset = C_GameRules.GetCurrentGameModeRecordID()
    marketKey = nil
    if house and ruleset and ruleset > 0 then
        marketKey = format("%d:%s", ruleset, house)
    end

    local selected = marketKey and marketScans[marketKey] or EMPTY_SCAN
    if initialLogin or scan ~= selected then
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

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("AUCTION_HOUSE_SHOW")
    events:RegisterEvent("AUCTION_HOUSE_CLOSED")
    events:SetScript("OnEvent", function(frame, event)
        if event == "PLAYER_LOGIN" then
            frame:UnregisterEvent(event)
            -- Auctionator initializes its price database at PLAYER_LOGIN.
            local api = Auctionator and Auctionator.API and Auctionator.API.v1
            if api and api.GetAuctionPriceByItemLink then
                auctionator = api
                if api.RegisterForDBUpdate then
                    api.RegisterForDBUpdate(addonName, function()
                        Addon.Session:RepriceLoot()
                        Addon:OnPricesUpdated()
                    end)
                end
                Addon.Session:RepriceLoot()
            else
                frame:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
                frame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
                selectMarket(UnitFactionGroup("player"), true)
            end
        elseif event == "AUCTION_HOUSE_SHOW" then
            if not auctionator then
                isAuctioneerIdentified = UnitExists("npc")
                local house = isAuctioneerIdentified and UnitFactionGroup("npc")
                isNeutralAuctionHouse = isAuctioneerIdentified and house ~= "Alliance" and house ~= "Horde"
                selectMarket(not isNeutralAuctionHouse and house or UnitFactionGroup("player"))
            end
            isAuctionHouseOpen = true
            scheduleCooldownRefresh()
            Addon:OnAuctionHouseVisibilityChanged()
        elseif event == "AUCTION_HOUSE_CLOSED" then
            isAuctionHouseOpen = false
            scheduleCooldownRefresh()
            Addon:OnAuctionHouseVisibilityChanged()
            if scanTimeout then
                -- Leave the request pending until timeout so a late result can't
                -- be mistaken for a fresh scan after reopening the Auction House.
                scanInterrupted = true
                scanResults = nil
            end
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            if not scanTimeout then return end
            if request.requestedAt then
                marketScans.lastScanRequestedAt = request.requestedAt
                request.requestedAt = nil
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
