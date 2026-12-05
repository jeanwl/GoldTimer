local _, Addon = ...

local Pricing = {}
Addon.Pricing = Pricing

local AH = C_AuctionHouse
local SCAN_COOLDOWN = 15 * 60
local SCAN_TIMEOUT = 60
local SCAN_BATCH_SIZE = 500
local SCAN_RETRY_DELAY = 0.2
local AUCTION_PAYOUT_PERCENT = 95

local db
local externalPriceItemID
local isAuctionHouseOpen = false
local scanTimeout, cooldownTimer
local scanResults, scanInterrupted
local lastScanFailure

local function getAuctionatorPrice(itemID)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and type(api.GetAuctionPriceByItemID) == "function" then
        local price = api.GetAuctionPriceByItemID("Gold Timer", itemID)
        if type(price) == "number" and price > 0 then return price end
    end
end

function Pricing:HasExternalPrices()
    if externalPriceItemID and not getAuctionatorPrice(externalPriceItemID) then
        externalPriceItemID = nil
    end
    return externalPriceItemID ~= nil
end

function Pricing:HasPrices()
    return next(db.prices) ~= nil
end

function Pricing:GetMarketPrice(itemID)
    local price = getAuctionatorPrice(itemID)
    if price then
        local firstPrice = externalPriceItemID == nil
        externalPriceItemID = itemID
        if firstPrice then Addon:OnPricesUpdated() end
        return price
    end
    price = db.prices[itemID]
    if price and price > 0 then return price end
end

function Pricing:GetLootValue(itemID, itemLink, quantity)
    local marketCopper = self:GetMarketPrice(itemID)
    local name, _, quality, _, _, _, _, _, _, _, vendorCopper, _, _, bindType = C_Item.GetItemInfo(itemLink)
    if not name then return end

    if quality ~= Enum.ItemQuality.Poor and marketCopper and (bindType == Enum.ItemBind.None
        or bindType == Enum.ItemBind.OnEquip or bindType == Enum.ItemBind.OnUse) then
        return math.floor(marketCopper * quantity * AUCTION_PAYOUT_PERCENT / 100 + 0.5), quality
    end
    return (vendorCopper or 0) * quantity, quality
end

function Pricing:GetLastScan()
    return db.lastScan
end

function Pricing:GetLastScanRequest()
    return db.lastScanRequested
end

function Pricing:GetLastScanFailure()
    return lastScanFailure
end

function Pricing:IsAuctionHouseOpen()
    return isAuctionHouseOpen
end

local function getCooldown()
    local lastRequest = db.lastScanRequested or db.lastScan
    return lastRequest and math.max(0, lastRequest + SCAN_COOLDOWN - GetServerTime()) or 0
end

function Pricing:GetScanStatus()
    if not isAuctionHouseOpen then return "hidden" end
    if scanTimeout and not scanInterrupted then
        local progress = scanResults and scanResults.count > 0
            and math.floor(scanResults.processed * 100 / scanResults.count) or 0
        return "scanning", progress
    end
    if self:HasExternalPrices() then return "hidden" end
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

local function finishScan(failure)
    scanTimeout:Cancel()
    scanTimeout = nil
    scanResults = nil
    lastScanFailure = failure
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
    db.lastScanRequested = GetServerTime()
    scanTimeout = C_Timer.NewTimer(SCAN_TIMEOUT, onScanTimeout)
    scheduleCooldownRefresh()
    Addon:OnPricesUpdated()
    AH.ReplicateItems()
end

local function newScanResults(count)
    return {
        count = count, index = 0, processed = 0, prices = {}, secondPrices = {},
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
    for itemID, secondLowest in pairs(results.secondPrices) do
        results.prices[itemID] = secondLowest
    end
    db.prices = results.prices
    db.lastScan = GetServerTime()
    Addon.Session:RepriceLoot()
    finishScan()
end

function Pricing:Init(saved)
    db = saved
    scheduleCooldownRefresh()

    local events = CreateFrame("Frame")
    events:RegisterEvent("AUCTION_HOUSE_SHOW")
    events:RegisterEvent("AUCTION_HOUSE_CLOSED")
    events:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    events:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    events:SetScript("OnEvent", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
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
