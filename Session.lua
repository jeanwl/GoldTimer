local _, Addon = ...

local Session = {}
Addon.Session = Session

local history = {}
local variants = {}
local totalCopper = 0
local elapsedSeconds = 0
local startedAt

local function getVariantKey(entry)
    local link = entry.link
    return link and (link:match("|H(item:[^|]+)|h") or link) or 0
end

-- Keep prices and item-load callbacks out of saved loot history.
local function trackEntry(entry)
    local key = getVariantKey(entry)
    local variant = variants[key]
    if not variant then
        variant = { key = key }
        variants[key] = variant
    end
    variant[#variant + 1] = entry
    totalCopper = totalCopper + entry.valueCopper
    return variant
end

function Session:IsRunning()
    return startedAt ~= nil
end

function Session:GetElapsed()
    if startedAt then
        return elapsedSeconds + (GetTime() - startedAt)
    end
    return elapsedSeconds
end

function Session:GetSnapshot()
    return { elapsed = self:GetElapsed(), loot = history }
end

function Session:Restore(snapshot)
    elapsedSeconds = snapshot.elapsed
    startedAt = nil
    if history == snapshot.loot then return end

    history = snapshot.loot
    variants = {}
    totalCopper = 0
    for _, entry in ipairs(history) do trackEntry(entry) end
end

function Session:Start()
    if self:IsRunning() then return end
    startedAt = GetTime()
    Addon:OnSessionChanged()
end

function Session:Pause()
    if not self:IsRunning() then return end
    elapsedSeconds = self:GetElapsed()
    startedAt = nil
    Addon:OnSessionChanged()
end

function Session:Reset()
    startedAt = nil
    elapsedSeconds = 0
    totalCopper = 0
    history = {}
    variants = {}
    Addon:OnSessionChanged()
end

function Session:GetTotalValue()
    return totalCopper
end

function Session:GetGoldPerHour()
    local elapsed = self:GetElapsed()
    return elapsed > 0 and totalCopper * 3600 / elapsed or 0
end

local function valueEntry(entry, prices)
    local value, disenchant = Addon.Pricing:GetLootValue(prices, entry.quantity)
    if entry.valueCopper == value and entry.disenchant == disenchant and entry.quality == prices.quality then
        return false
    end
    totalCopper = totalCopper + value - entry.valueCopper
    entry.valueCopper = value
    entry.disenchant = disenchant
    entry.quality = prices.quality
    return true
end

local function valueVariant(variant)
    local changed = false
    for _, entry in ipairs(variant) do
        if valueEntry(entry, variant.prices) then changed = true end
    end
    return changed
end

local function refreshVariant(variant)
    local item = variant[1]
    if not item.link or variant.loading then return end
    local prices = Addon.Pricing:GetItemPrices(item.itemID, item.link)
    if prices then
        variant.prices = prices
        return
    end

    -- Keep the last good values while waiting, even across scans or setting changes.
    variant.loading = true
    Item:CreateFromItemLink(item.link):ContinueOnItemLoad(function()
        if variants[variant.key] ~= variant then return end
        variant.loading = nil
        local loaded = Addon.Pricing:GetItemPrices(item.itemID, item.link)
        if not loaded then return end
        variant.prices = loaded
        if valueVariant(variant) then Addon:OnSessionChanged() end
    end)
end

local function addEntry(entry)
    entry.index = #history + 1
    history[entry.index] = entry
    local variant = trackEntry(entry)
    if entry.link then
        if not variant.prices then refreshVariant(variant) end
        if variant.prices then valueEntry(entry, variant.prices) end
    end
    Addon:OnSessionChanged()
end

function Session:AddLoot(itemID, link, quantity)
    if not self:IsRunning() then return end
    addEntry({ itemID = itemID, link = link, quantity = quantity, valueCopper = 0 })
end

function Session:AddMoney(copper)
    if self:IsRunning() and copper > 0 then
        addEntry({ valueCopper = copper })
    end
end

function Session:RevalueLoot(source)
    local changed = false
    for _, variant in pairs(variants) do
        local prices = variant.prices
        if prices and (not source or prices[source]) then
            if valueVariant(variant) then changed = true end
        end
    end
    if changed then Addon:OnSessionChanged() end
end

function Session:RefreshPrices()
    for _, variant in pairs(variants) do refreshVariant(variant) end
    self:RevalueLoot()
end

function Session:GetLootHistory()
    return history
end

function Session:GetRecentLoot()
    local recent = {}
    for index = #history, 1, -1 do
        recent[#recent + 1] = history[index]
    end
    return recent
end

function Session:RemoveLoot(entry, combined)
    if not entry or history[entry.index] ~= entry then return end

    local key = getVariantKey(entry)
    local variant = variants[key]
    if combined or #variant == 1 then
        variants[key] = nil
    else
        for i, member in ipairs(variant) do
            if member == entry then
                table.remove(variant, i)
                break
            end
        end
    end
    local removed = combined and variant or { entry }
    local nextIndex, lastIndex = removed[1].index, #history
    for _, member in ipairs(removed) do
        totalCopper = totalCopper - member.valueCopper
        history[member.index] = nil
    end
    for index = nextIndex, lastIndex do
        local current = history[index]
        if current then
            history[nextIndex] = current
            current.index = nextIndex
            nextIndex = nextIndex + 1
        end
    end
    for index = nextIndex, lastIndex do history[index] = nil end
    Addon:OnSessionChanged()
end

function Session:GetCombinedLoot()
    local combined = {}
    for _, variant in pairs(variants) do
        local first = variant[1]
        local row = {
            itemID = first.itemID,
            link = first.link,
            index = first.index,
            quantity = 0,
            valueCopper = 0,
        }
        for _, entry in ipairs(variant) do
            row.disenchant = row.disenchant or entry.disenchant
            row.quality = row.quality or entry.quality
            row.quantity = row.quantity + (entry.quantity or 0)
            row.valueCopper = row.valueCopper + entry.valueCopper
        end
        combined[#combined + 1] = row
    end
    table.sort(combined, function(a, b)
        if a.valueCopper == b.valueCopper then return a.index < b.index end
        return a.valueCopper > b.valueCopper
    end)
    return combined
end
