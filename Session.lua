local _, Addon = ...

local Session = {}
Addon.Session = Session

local history = {}
local totalCopper = 0
local elapsedSeconds = 0
local readTimer, startedAt

function Session:IsRunning()
    return readTimer ~= nil
end

function Session:GetElapsed()
    if readTimer then
        return elapsedSeconds + math.max(0, readTimer() - startedAt)
    end
    return elapsedSeconds
end

function Session:GetSnapshot()
    local elapsed = self:GetElapsed()
    local playing = self:IsRunning()
    if not playing and elapsed == 0 and #history == 0 then return end

    return { elapsed = elapsed, playing = playing, loot = history }
end

function Session:Restore(snapshot)
    history = snapshot.loot
    elapsedSeconds = snapshot.elapsed
    readTimer = nil
    totalCopper = 0
    for _, entry in ipairs(history) do
        totalCopper = totalCopper + entry.valueCopper
    end
end

function Session:Start(nativeTimer)
    if self:IsRunning() then return end
    readTimer = nativeTimer
    startedAt = nativeTimer()
    Addon:OnSessionChanged()
end

function Session:Pause()
    if not self:IsRunning() then return end
    elapsedSeconds = self:GetElapsed()
    readTimer = nil
    Addon:OnSessionChanged()
end

function Session:Reset()
    readTimer = nil
    elapsedSeconds = 0
    totalCopper = 0
    history = {}
    Addon:OnSessionChanged()
end

function Session:GetTotalValue()
    return totalCopper
end

function Session:GetGoldPerHour()
    local elapsed = self:GetElapsed()
    return elapsed > 0 and totalCopper * 3600 / elapsed or 0
end

local function addEntry(entry)
    entry.index = #history + 1
    history[entry.index] = entry
    totalCopper = totalCopper + entry.valueCopper
    Addon:OnSessionChanged()
    return entry
end

function Session:AddLoot(itemID, link, quantity, valueCopper, quality, disenchant)
    if not self:IsRunning() then return end
    return addEntry({
        itemID = itemID,
        link = link,
        quality = quality,
        disenchant = disenchant,
        quantity = quantity,
        valueCopper = valueCopper,
    })
end

function Session:AddMoney(copper)
    if self:IsRunning() and copper > 0 then
        addEntry({ valueCopper = copper })
    end
end

function Session:ResolveLootValue(entry, valueCopper, quality, disenchant)
    -- Item data can arrive after a pause or after the session was cleared.
    if history[entry.index] ~= entry then return end
    totalCopper = totalCopper + valueCopper - entry.valueCopper
    entry.valueCopper = valueCopper
    entry.disenchant = disenchant
    entry.quality = entry.quality or quality
    Addon:OnSessionChanged()
end

function Session:RepriceLoot()
    local pricing = Addon.Pricing
    local changed = false
    for _, entry in ipairs(history) do
        if entry.link then
            local valueCopper, quality, disenchant = pricing:GetLootValue(entry.itemID, entry.link, entry.quantity)
            if not entry.quality and quality then
                entry.quality = quality
                changed = true
            end
            if valueCopper and (valueCopper ~= entry.valueCopper or entry.disenchant ~= disenchant) then
                entry.disenchant = disenchant
                totalCopper = totalCopper + valueCopper - entry.valueCopper
                entry.valueCopper = valueCopper
                changed = true
            end
        end
    end
    if changed then Addon:OnSessionChanged() end
end

function Session:GetLootHistory()
    return history
end

function Session:GetRecentLoot(count)
    local recent = {}
    local oldestIndex = count and math.max(1, #history - count + 1) or 1
    for index = #history, oldestIndex, -1 do
        recent[#recent + 1] = history[index]
    end
    return recent
end

local function getVariantKey(entry)
    local link = entry.link
    return link and (link:match("|H(item:[^|]+)|h") or link) or 0
end

function Session:RemoveLoot(entry, combined)
    if not entry or history[entry.index] ~= entry then return end

    local variantKey = combined and getVariantKey(entry)
    local nextIndex, lastIndex = entry.index, #history
    for index = entry.index, lastIndex do
        local current = history[index]
        if current == entry or (variantKey and getVariantKey(current) == variantKey) then
            totalCopper = totalCopper - current.valueCopper
        else
            history[nextIndex] = current
            current.index = nextIndex
            nextIndex = nextIndex + 1
        end
    end
    for index = nextIndex, lastIndex do history[index] = nil end
    Addon:OnSessionChanged()
end

function Session:GetCombinedLoot()
    local combined, byVariant = {}, {}
    for _, entry in ipairs(history) do
        local key = getVariantKey(entry)
        local row = byVariant[key]
        if not row then
            row = {
                itemID = entry.itemID,
                link = entry.link,
                index = entry.index,
                quantity = 0,
                valueCopper = 0,
            }
            combined[#combined + 1] = row
            byVariant[key] = row
        end
        row.disenchant = row.disenchant or entry.disenchant
        row.quality = row.quality or entry.quality
        row.quantity = row.quantity + (entry.quantity or 0)
        row.valueCopper = row.valueCopper + entry.valueCopper
    end
    table.sort(combined, function(a, b)
        if a.valueCopper == b.valueCopper then return a.index < b.index end
        return a.valueCopper > b.valueCopper
    end)
    return combined
end
