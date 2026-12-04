local _, Addon = ...

local Pricing = {}
Addon.Pricing = Pricing

local AH = C_AuctionHouse
local SCAN_COOLDOWN = 15 * 60
local SCAN_TIMEOUT = 30
local SCAN_BATCH_SIZE = 500
local SCAN_RETRY_DELAY = 0.2
local AUCTION_PAYOUT_PERCENT = 95

local db
local externalPriceItemID
local isAuctionHouseOpen = false
local scanTimeout, cooldownTimer
local scanResults, scanInterrupted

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
        return math.floor(marketCopper * quantity * AUCTION_PAYOUT_PERCENT / 100 + 0.5)
    end
    return (vendorCopper or 0) * quantity
end

function Pricing:GetLastScan()
    return db.lastScan
end

function Pricing:GetLastScanRequest()
    return db.lastScanRequested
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
        local progress = scanResults and math.floor(scanResults.index * 100 / scanResults.count) or 0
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

local function finishScan()
    scanTimeout:Cancel()
    scanTimeout = nil
    scanResults = nil
    Addon:OnPricesUpdated()
end

function Pricing:Scan()
    if self:GetScanStatus() ~= "ready" then return end

    scanInterrupted = false
    db.lastScanRequested = GetServerTime()
    scanTimeout = C_Timer.NewTimer(SCAN_TIMEOUT, finishScan)
    scheduleCooldownRefresh()
    Addon:OnPricesUpdated()
    AH.ReplicateItems()
end

local function collectPrices(results)
    if scanResults ~= results then return end
    if AH.GetNumReplicateItems() ~= results.count then
        finishScan()
        return
    end

    local startIndex = results.index
    local batchEnd = math.min(startIndex + SCAN_BATCH_SIZE, results.count)
    local prices, secondPrices = results.prices, results.secondPrices
    for index = startIndex, batchEnd - 1 do
        local _, _, quantity, _, _, _, _, _, _, buyoutCopper,
            _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(index)
        -- The numeric listing fields can be usable before item names and icons load.
        if not buyoutCopper or not itemID or itemID <= 0 or not quantity or quantity <= 0 then
            break
        end
        if buyoutCopper > 0 then
            local unitCopper = math.max(1, math.floor(buyoutCopper / quantity))
            local lowest = prices[itemID]
            if not lowest or unitCopper < lowest then
                prices[itemID] = unitCopper
                secondPrices[itemID] = lowest
            elseif unitCopper > lowest then
                secondPrices[itemID] = math.min(secondPrices[itemID] or unitCopper, unitCopper)
            end
        end
        results.index = index + 1
    end
    if results.index < results.count then
        if results.index > startIndex then Addon:OnPricesUpdated() end
        local delay = results.index < batchEnd and SCAN_RETRY_DELAY or 0
        C_Timer.After(delay, function() collectPrices(results) end)
        return
    end

    if next(prices) then
        for itemID, secondLowest in pairs(secondPrices) do
            prices[itemID] = secondLowest
        end
        db.prices = prices
        db.lastScan = GetServerTime()
        Addon.Session:RepriceLoot()
    end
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
                finishScan()
                return
            end
            -- The same list can fire another event as item details arrive.
            if scanResults then return end
            local count = AH.GetNumReplicateItems()
            if count <= 0 then return end
            local results = { index = 0, count = count, prices = {}, secondPrices = {} }
            scanResults = results
            collectPrices(results)
            return
        end
        Addon:OnPricesUpdated()
    end)
end
