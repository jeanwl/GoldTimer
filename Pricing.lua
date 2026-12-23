local addonName, Addon = ...

local L = Addon.L
local Pricing = {}
Addon.Pricing = Pricing

local AH = C_AuctionHouse
local SCAN_COOLDOWN = 15 * 60
local SCAN_TIMEOUT = 90
local SCAN_BATCH_SIZE = 1000
local SCAN_RETRY_DELAY = 0.2
local AUCTION_PAYOUT_PERCENT = 95
local MIN_LISTINGS = 5
local EMPTY_SCAN = { prices = {} }

local marketScans, marketKey
local auctionator
local scan = EMPTY_SCAN
local isAuctionHouseOpen = false
local isFactionHouse = false
local cooldownTimer
local scanResults, request

function Pricing:HasAuctionator()
    return auctionator ~= nil
end

local function getMarketPrice(itemID, itemLink)
    if auctionator then
        return auctionator.GetAuctionPriceByItemLink(addonName, itemLink)
    end
    return scan.prices[itemID]
end

local function auctionPayout(price, quantity)
    return math.floor((price or 0) * quantity * AUCTION_PAYOUT_PERCENT / 100 + 0.5)
end

local function knowsEnchanting()
    local enchanting = C_TradeSkillUI.GetProfessionSkillLineID(Enum.Profession.Enchanting)
    local first, second = GetProfessions()
    return (first and select(7, GetProfessionInfo(first)) == enchanting)
        or (second and select(7, GetProfessionInfo(second)) == enchanting)
end

-- Unit prices are shared by all stacks of the same item variant.
function Pricing:GetItemPrices(itemID, itemLink)
    local name, _, quality, _, _, _, _, _, _, _, vendorCopper, classID, _, bindType = C_Item.GetItemInfo(itemLink)
    if not name then return end

    local prices = { vendor = vendorCopper or 0, quality = quality }
    if classID == Enum.ItemClass.Questitem and bindType == Enum.ItemBind.OnAcquire then
        prices.vendor = 0
    elseif bindType == Enum.ItemBind.None or bindType == Enum.ItemBind.OnEquip or bindType == Enum.ItemBind.OnUse then
        prices.auction = getMarketPrice(itemID, itemLink)
    end
    if classID == Enum.ItemClass.Armor or classID == Enum.ItemClass.Weapon then
        prices.requiresEnchanting = bindType == Enum.ItemBind.OnAcquire
        prices.disenchant = self:GetDisenchantPrice(itemLink, classID, quality, auctionator, scan.prices)
    end
    return prices
end

function Pricing:GetLootValue(prices, quantity)
    local best = prices.vendor * quantity
    if GoldTimerDB.vendorOnly then return best end

    best = math.max(best, auctionPayout(prices.auction, quantity))
    if GoldTimerDB.disenchant and prices.disenchant and (not prices.requiresEnchanting or knowsEnchanting()) then
        local payout = auctionPayout(prices.disenchant, quantity)
        if payout > best then return payout, true end
    end
    return best
end

function Pricing:GetScanAge()
    if scan.lastScan and scan.lastScan > 0 then
        return math.max(0, GetServerTime() - scan.lastScan)
    end
end

local function getCooldown()
    local lastRequest = marketScans.lastScanRequestedAt
    return lastRequest and math.max(0, lastRequest + SCAN_COOLDOWN - GetServerTime()) or 0
end

local function canShowScanner()
    return isAuctionHouseOpen and isFactionHouse and marketKey ~= nil
end

function Pricing:GetScanStatus()
    if not canShowScanner() then return "unavailable" end
    if request then
        if not scanResults then return "retrieving", request.received or 0 end
        local progress = scanResults.count > 0 and math.floor(scanResults.processed * 100 / scanResults.count) or 0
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
    if not canShowScanner() then return end

    local remaining = getCooldown()
    if remaining > 0 then
        -- The countdown starts at the request, while scan age starts at completion.
        local delay = (remaining - 1) % 60 + 1
        local age = Pricing:GetScanAge()
        if age then delay = math.min(delay, 60 - age % 60) end
        cooldownTimer = C_Timer.NewTimer(delay, function()
            cooldownTimer = nil
            scheduleCooldownRefresh()
            Addon:OnPricesUpdated()
        end)
    end
end

function Pricing:ToggleAuctionPrices()
    GoldTimerDB.vendorOnly = not GoldTimerDB.vendorOnly
    Addon.Session:RevalueLoot()
    Addon:OnPricesUpdated()
end

function Pricing:ToggleDisenchant()
    if GoldTimerDB.vendorOnly then return end
    GoldTimerDB.disenchant = not GoldTimerDB.disenchant
    Addon.Session:RevalueLoot("disenchant")
    Addon:OnPricesUpdated()
end

local function selectMarket(house, initialLogin)
    local ruleset = C_GameRules.GetCurrentGameModeRecordID()
    marketKey = nil
    if house and ruleset and ruleset > 0 then
        marketKey = format("%d:%s", ruleset, house)
    end

    -- Ignore empty scans and older caches built with a different listing minimum.
    local selected = marketKey and marketScans[marketKey]
    if not selected or selected.priceMinListings ~= MIN_LISTINGS or not next(selected.prices) then
        selected = EMPTY_SCAN
    end
    if initialLogin or scan ~= selected then
        scan = selected
        Addon.Session:RefreshPrices()
    end
end

-- Listings can arrive before the replication event. Ignore a previous scan's unchanged list.
local function checkForListings()
    local count = AH.GetNumReplicateItems()
    if count == request.lastCount then return end
    if count > 0 and not request.received then
        marketScans.lastScanRequestedAt = request.requestedAt
    end
    request.lastCount = count
    request.received = count > 0 and count or nil
    Addon:OnPricesUpdated()
end

local function finishScan()
    request.timeout:Cancel()
    if request.ticker then request.ticker:Cancel() end
    scanResults = nil
    request = nil
    scheduleCooldownRefresh()
    Addon:OnPricesUpdated()
end

function Pricing:Scan()
    if self:GetScanStatus() ~= "ready" then return end

    request = {
        requestedAt = GetServerTime(),
        market = marketKey,
        lastCount = AH.GetNumReplicateItems(),
        ticker = C_Timer.NewTicker(1, checkForListings),
        timeout = C_Timer.NewTimer(SCAN_TIMEOUT, finishScan),
    }
    Addon:OnPricesUpdated()
    UIErrorsFrame:AddMessage(L.SCANNING .. " " .. L.SCAN_KEEP_OPEN, YELLOW_FONT_COLOR:GetRGB())
    AH.ReplicateItems()
end

local function newScanResults(count)
    return {
        count = count, index = 0, processed = 0, prices = {}, secondPrices = {}, listingCounts = {},
        pending = {},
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
    local countChanged = count ~= results.count
    if countChanged then
        -- Indices may now refer to different listings. Read the latest list from scratch.
        results = newScanResults(count)
        scanResults = results
        Addon:OnPricesUpdated()
    end
    if countChanged or count == 0 then
        C_Timer.After(SCAN_RETRY_DELAY, function() collectPrices(results) end)
        return
    end

    -- The first pass reads every index. Later passes read only unresolved indices.
    local previousProcessed = results.processed
    local retry = results.retry
    local limit = retry and #retry or count
    local batchEnd = math.min(results.index + SCAN_BATCH_SIZE, limit)
    for index = results.index, batchEnd - 1 do
        local listing = retry and retry[index + 1] or index
        if collectListing(results, listing) then
            results.processed = results.processed + 1
        else
            results.pending[#results.pending + 1] = listing
        end
    end
    if results.processed < count then
        local delay = 0
        results.index = batchEnd
        if batchEnd == limit then
            results.index = 0
            results.retry = results.pending
            results.pending = {}
            delay = SCAN_RETRY_DELAY
        end
        if results.processed ~= previousProcessed then Addon:OnPricesUpdated() end
        C_Timer.After(delay, function() collectPrices(results) end)
        return
    end

    for itemID, lowest in pairs(results.prices) do
        if results.listingCounts[itemID] >= MIN_LISTINGS then
            results.prices[itemID] = results.secondPrices[itemID] or lowest
        else
            results.prices[itemID] = nil
        end
    end
    -- An empty result must not replace the last usable scan.
    if not next(results.prices) then return finishScan() end

    local completedScan = {
        prices = results.prices,
        priceMinListings = MIN_LISTINGS,
        lastScan = GetServerTime(),
    }
    marketScans[request.market] = completedScan
    if marketKey == request.market then
        scan = completedScan
        Addon.Session:RefreshPrices()
    end
    finishScan()
    UIErrorsFrame:AddMessage(L.SCAN_COMPLETE, GREEN_FONT_COLOR:GetRGB())
end

function Pricing:Init(shared)
    marketScans = shared

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:SetScript("OnEvent", function(frame, event)
        if event == "PLAYER_LOGIN" then
            frame:UnregisterEvent(event)
            -- Auctionator initializes its price database at PLAYER_LOGIN.
            local api = Auctionator and Auctionator.API and Auctionator.API.v1
            if api and api.GetAuctionPriceByItemLink then
                auctionator = api
                if api.RegisterForDBUpdate then
                    api.RegisterForDBUpdate(addonName, function()
                        Addon.Session:RefreshPrices()
                        Addon:OnPricesUpdated()
                    end)
                end
                Addon.Session:RefreshPrices()
            else
                frame:RegisterEvent("AUCTION_HOUSE_SHOW")
                frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
                frame:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
                frame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
                selectMarket(UnitFactionGroup("player"), true)
            end
        elseif event == "AUCTION_HOUSE_SHOW" then
            local house = UnitExists("npc") and UnitFactionGroup("npc")
            isFactionHouse = house == "Alliance" or house == "Horde"
            selectMarket(isFactionHouse and house or UnitFactionGroup("player"))
            isAuctionHouseOpen = true
            scheduleCooldownRefresh()
        elseif event == "AUCTION_HOUSE_CLOSED" then
            isAuctionHouseOpen = false
            if request then
                if request.ticker then checkForListings() end
                return finishScan()
            end
            scheduleCooldownRefresh()
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            -- The same list can fire another event as item details arrive.
            if not request or scanResults then return end
            request.ticker:Cancel()
            request.ticker = nil
            marketScans.lastScanRequestedAt = request.requestedAt
            local results = newScanResults(AH.GetNumReplicateItems())
            scanResults = results
            collectPrices(results)
            return
        end
        Addon:OnPricesUpdated()
    end)
end
