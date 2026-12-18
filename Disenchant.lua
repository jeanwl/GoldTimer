local addonName, Addon = ...

-- Expected material counts per 1,000 disenchants, using Auctionator v359's
-- Classic probabilities. Each row is min/max item level, then item ID/count pairs.
-- For example, 75% of 1-2 dust gives 1,125 dust per 1,000 items.
-- Keep the original precision for repeating percentages before flooring copper.
local oneToThree = 7.3333333333333 * (1 + 2 + 3) * 10
local twoToFour = 33.333333333333 * (2 + 3 + 4) * 10

local greenArmor = {
    { 5, 15, 10940, 1200, 10938, 300 },
    { 16, 20, 10940, 1875, 10939, 300, 10978, 50 },
    { 21, 25, 10940, 3750, 10998, 225, 10978, 100 },
    { 26, 30, 11083, 1125, 11082, 300, 11084, 50 },
    { 31, 35, 11083, 2625, 11134, 300, 11138, 50 },
    { 36, 40, 11137, 1125, 11135, 300, 11139, 50 },
    { 41, 45, 11137, 2625, 11174, 300, 11177, 50 },
    { 46, 50, 11176, 1125, 11175, 300, 11178, 50 },
    { 51, 55, 11176, 2625, 16202, 300, 14343, 50 },
    { 56, 60, 16204, 1125, 16203, 300, 14344, 50 },
    { 61, 65, 16204, 2625, 16203, 500, 14344, 50 },
    { 66, 80, 22445, 1500, 22447, oneToThree, 22448, 30 },
    { 81, 99, 22445, 1875, 22447, 550, 22448, 30 },
    { 100, 120, 22445, 2625, 22446, 330, 22449, 30 },
    { 121, 151, 34054, 1500, 34056, 330, 34053, 30 },
    { 152, 200, 34054, 4125, 34055, 330, 34052, 30 },
}

local greenWeapons = {
    { 6, 15, 10940, 300, 10938, 1200 },
    { 16, 20, 10940, 500, 10939, 1125, 10978, 50 },
    { 21, 25, 10940, 750, 10939, 1125, 10978, 100 },
    { 26, 30, 11083, 300, 10939, 1125, 11084, 50 },
    { 31, 35, 11083, 700, 11134, 1125, 11138, 50 },
    { 36, 40, 11137, 300, 11135, 1125, 11139, 50 },
    { 41, 45, 11137, 700, 11174, 1125, 11177, 50 },
    { 46, 50, 11176, 300, 11175, 1125, 11178, 50 },
    { 51, 55, 11176, 770, 16202, 1125, 14343, 50 },
    { 56, 60, 16204, 330, 16203, 1125, 14344, 50 },
    { 61, 65, 16204, 770, 16203, 1875, 14344, 50 },
    { 66, 99, 22445, 550, 22447, 1875, 22448, 30 },
    { 100, 120, 22445, 770, 22446, 1125, 22449, 30 },
    { 121, 151, 34054, oneToThree, 34056, 1125, 34053, 30 },
    { 152, 200, 34054, 1210, 34055, 1125, 34052, 30 },
}

local rare = {
    { 11, 25, 10978, 1000 },
    { 26, 30, 11084, 1000 },
    { 31, 35, 11138, 1000 },
    { 36, 40, 11139, 1000 },
    { 41, 45, 11177, 1000 },
    { 46, 50, 11178, 1000 },
    { 51, 55, 14343, 1000 },
    { 56, 65, 14344, 995, 20725, 5 },
    { 66, 99, 22448, 995, 20725, 5 },
    { 100, 120, 22449, 995, 22450, 5 },
    { 121, 164, 34053, 995, 34057, 5 },
    { 165, 280, 34052, 995, 34057, 5 },
}

local epic = {
    { 40, 45, 11177, twoToFour },
    { 46, 50, 11178, twoToFour },
    { 51, 55, 14343, twoToFour },
    { 56, 60, 20725, 1000 },
    { 61, 80, 20725, 1500 },
    { 95, 100, 22450, 1500 },
    { 105, 164, 22450, 1665 },
    { 165, 280, 34057, 1000 },
}

local greaterEssence = { [22447] = 22446, [34056] = 34055 }

-- Use the same material IDs for loot filtering, even when Auctionator prices gear.
local materials = {}
for _, yields in ipairs({ greenArmor, greenWeapons, rare, epic }) do
    for _, band in ipairs(yields) do
        for i = 3, #band, 2 do
            materials[band[i]] = true
        end
    end
end
Addon.DisenchantMaterials = materials

function Addon.Pricing:GetDisenchantPrice(link, classID, quality, auctionator, prices)
    local weapon = classID == Enum.ItemClass.Weapon
    local yields
    if quality == Enum.ItemQuality.Uncommon then
        yields = weapon and greenWeapons or greenArmor
    elseif quality == Enum.ItemQuality.Rare then
        yields = rare
    elseif quality == Enum.ItemQuality.Epic then
        yields = epic
    else
        return
    end

    if auctionator then
        if auctionator.GetDisenchantPriceByItemLink then
            return auctionator.GetDisenchantPriceByItemLink(addonName, link)
        end
        return
    end

    local level = C_Item.GetDetailedItemLevelInfo(link)
    if not level then return end
    for _, band in ipairs(yields) do
        if level >= band[1] and level <= band[2] then
            local total = 0
            for i = 3, #band, 2 do
                local material, count = band[i], band[i + 1]
                local price = prices[material] or 0
                local greater = prices[greaterEssence[material]]
                if greater then price = math.min(price, math.floor(greater / 3)) end
                -- Epic weapons in this band yield more Nexus Crystals than armor.
                if weapon and yields == epic and band[1] == 61 then count = 1665 end
                total = total + price * count
            end
            return math.floor(total / 1000)
        end
    end
end
