local _, Addon = ...

local Loot = {}
Addon.Loot = Loot
local events
local disenchantState, disenchantUntil

-- Translate Blizzard format strings into patterns, including reordered arguments.
local function compileFormat(formatString)
    local parts, arguments = {}, {}
    local offset = 1
    while true do
        local first, last, position, kind = formatString:find("%%(%d*%$?)([sd])", offset)
        parts[#parts + 1] = formatString:sub(offset, first and first - 1 or nil):gsub("%p", "%%%0")
        if not first then break end
        parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
        arguments[#arguments + 1] = tonumber(position:match("%d+")) or #arguments + 1
        offset = last + 1
    end
    return { pattern = table.concat(parts), arguments = arguments }
end

local function matchMessage(message, formats)
    for _, formatInfo in ipairs(formats) do
        local captures = { message:match("^" .. formatInfo.pattern .. "$") }
        if captures[1] then
            local values = {}
            for index, argument in ipairs(formatInfo.arguments) do
                values[argument] = captures[index]
            end
            return unpack(values, 1, #formatInfo.arguments)
        end
    end
end

local function compileFormats(...)
    local formats = {}

    -- Keep raw formats and also match resolved Korean particles and Russian coin names.
    local function addFormat(text)
        if not text then return end
        formats[#formats + 1] = compileFormat(text)
        local first, last, a, b = text:find("|1([^;]*);([^;]*);")
        if first then
            local before, after = text:sub(1, first - 1), text:sub(last + 1)
            addFormat(before .. a .. after)
            addFormat(before .. b .. after)
        end
        local prefix, forms, suffix = text:match("^(.-)|4([^;]+);(.*)$")
        if forms then
            for form in forms:gmatch("[^:]+") do
                addFormat(prefix .. form .. suffix)
            end
        end
    end

    for index = 1, select("#", ...) do
        addFormat(select(index, ...))
    end
    return formats
end

local function loadItemValue(entry)
    Item:CreateFromItemLink(entry.link):ContinueOnItemLoad(function()
        local valueCopper, quality, disenchant = Addon.Pricing:GetLootValue(entry.itemID, entry.link, entry.quantity)
        if valueCopper then Addon.Session:ResolveLootValue(entry, valueCopper, quality, disenchant) end
    end)
end

function Loot:LoadUncachedItems()
    for _, entry in ipairs(Addon.Session:GetLootHistory()) do
        if entry.link and (not entry.quality or not C_Item.IsItemDataCachedByID(entry.link)) then
            loadItemValue(entry)
        end
    end
end

-- Some locales use identical messages for looted items and vendor purchases.
local function isMerchantItem(itemID, multiple)
    if multiple then
        if LOOT_ITEM_SELF_MULTIPLE ~= LOOT_ITEM_PUSHED_SELF_MULTIPLE then return false end
    elseif LOOT_ITEM_SELF ~= LOOT_ITEM_PUSHED_SELF then
        return false
    end
    if not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant) then return false end
    for index = 1, GetMerchantNumItems() do
        if GetMerchantItemID(index) == itemID then return true end
    end
    return false
end

local function trackItem(message, itemFormats, startTimer)
    local link, count = matchMessage(message, itemFormats)
    if not link then return end
    local itemID = tonumber(link:match("|Hitem:(%d+)"))
    local quantity = tonumber(count) or 1
    if not itemID or quantity <= 0 then return end
    if isMerchantItem(itemID, count ~= nil) then return end

    if disenchantState and Addon.DisenchantMaterials[itemID]
        and (disenchantState == "open" or GetTime() < disenchantUntil) then
        disenchantState = nil
        return
    end

    if startTimer then Stopwatch_Play() end
    local session, pricing = Addon.Session, Addon.Pricing
    local valueCopper, quality, disenchant = pricing:GetLootValue(itemID, link, quantity)
    local entry = session:AddLoot(itemID, link, quantity, valueCopper or 0, quality, disenchant)
    if entry and not valueCopper then loadItemValue(entry) end
end

local coinValues = { gold = 10000, silver = 100, copper = 1 }

local function readMoney(amount, coinFormats)
    local separator = LARGE_NUMBER_SEPERATOR
    if separator and separator ~= "" then
        local grouping = "(%d)" .. separator:gsub("%p", "%%%0") .. "(%d%d%d)"
        local groups
        repeat
            amount, groups = amount:gsub(grouping, "%1%2")
        until groups == 0
    end
    amount = amount:gsub("|[TA]([^|]+)|[ta]", function(texture)
        local name = texture:lower()
        local coin = name:match("ui%-(%a+)icon") or name:match("coin%-(%a+)")
        return coinValues[coin] and "\001" .. coin .. "\002" or ""
    end)

    local copper = 0
    for quantity, coin in amount:gmatch("(%d+)%s*\001(%a+)\002") do
        copper = copper + tonumber(quantity) * coinValues[coin]
    end
    if copper > 0 then return copper end

    for _, coin in ipairs(coinFormats) do
        for _, form in ipairs(coin.formats) do
            local quantity = amount:match(form.pattern)
            if quantity then
                copper = copper + tonumber(quantity) * coin.value
                break
            end
        end
    end
    return copper
end

function Loot:Init()
    -- The loot-slot events don't identify the recipient and can miss awards
    -- delivered outside the loot window. Use confirmed self-loot messages once.
    local itemFormats = compileFormats(LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_SELF)
    local moneyFormats = compileFormats(YOU_LOOT_MONEY_GUILD, LOOT_MONEY_SPLIT_GUILD,
        YOU_LOOT_MONEY, LOOT_MONEY_SPLIT)
    local coinFormats = {
        { value = 10000, formats = compileFormats(GOLD_AMOUNT) },
        { value = 100, formats = compileFormats(SILVER_AMOUNT) },
        { value = 1, formats = compileFormats(COPPER_AMOUNT) },
    }

    events = CreateFrame("Frame")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterEvent("LOOT_READY")
    events:RegisterEvent("LOOT_CLOSED")
    events:RegisterEvent("CHAT_MSG_LOOT")
    events:RegisterEvent("CHAT_MSG_MONEY")
    events:SetScript("OnEvent", function(_, event, message, castGUID, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if not issecretvalue(spellID) and spellID == 13262 then
                -- Allow an immediate auto-loot result without a visible loot window.
                disenchantState, disenchantUntil = "cast", GetTime() + 2
            end
            return
        elseif event == "LOOT_READY" then
            -- Forever can send READY and CLOSED twice for one disenchant.
            if disenchantState == "cast" and GetTime() < disenchantUntil then
                disenchantState = "open"
            elseif disenchantState == "closed" then
                disenchantState = nil
            end
            return
        elseif event == "LOOT_CLOSED" then
            -- The chat message can arrive just after the window closes.
            if disenchantState == "open" then
                disenchantState, disenchantUntil = "closed", GetTime() + 0.5
            end
            return
        end

        local startTimer = not Addon.Session:IsRunning()
        if startTimer and not Addon.Stopwatch:CanStartOnLoot() then return end
        if issecretvalue(message) then return end
        if event == "CHAT_MSG_LOOT" then
            trackItem(message, itemFormats, startTimer)
        else
            local amount = matchMessage(message, moneyFormats)
            local copper = amount and readMoney(amount, coinFormats)
            if copper and copper > 0 then
                if startTimer then Stopwatch_Play() end
                Addon.Session:AddMoney(copper)
            end
        end
    end)
end

--@debug@
function Loot:Simulate()
    local history = Addon.Session:GetLootHistory()
    local samples = {
        { itemID = 10620, quantity = 3 }, -- Thorium Ore
        { itemID = 12365, quantity = 2 }, -- Dense Stone
        { itemID = 13463, quantity = 2 }, -- Dreamfoil
        { itemID = 14047, quantity = 3 }, -- Runecloth
        { itemID = 13465, quantity = 1 }, -- Mountain Silversage
        { itemID = 7911,  quantity = 2 }, -- Truesilver Ore
        { itemID = 13464, quantity = 3 }, -- Golden Sansam
        { itemID = 10620, quantity = 4 }, -- Thorium Ore
        { itemID = 12365, quantity = 3 }, -- Dense Stone
        { itemID = 12363, quantity = 1 }, -- Arcane Crystal
        { itemID = 13466, quantity = 2 }, -- Plaguebloom
        { itemID = 14047, quantity = 2 }, -- Runecloth
        { itemID = 13463, quantity = 3 }, -- Dreamfoil
        { itemID = 11822, quantity = 1 }, -- Omnicast Boots
        { itemID = 13465, quantity = 2 }, -- Mountain Silversage
        { itemID = 10620, quantity = 2 }, -- Thorium Ore
        { itemID = 12800, quantity = 1 }, -- Azerothian Diamond
    }

    -- Load links first so every simulated chat message arrives before we pause.
    local function playSamples()
        if Addon.Session:GetLootHistory() ~= history then return end
        local elapsed = 15 * 60 + 32
        Addon.Stopwatch:RestoreSession({
            elapsed = elapsed, stopwatchElapsed = elapsed, loot = history,
        })
        Addon.Stopwatch:Open()
        Stopwatch_Play()
        local onEvent = events:GetScript("OnEvent")
        onEvent(events, "CHAT_MSG_MONEY", format(YOU_LOOT_MONEY, C_CurrencyInfo.GetCoinText(12500)))
        for _, sample in ipairs(samples) do
            local message = sample.quantity > 1 and format(LOOT_ITEM_SELF_MULTIPLE, sample.link, sample.quantity)
                or format(LOOT_ITEM_SELF, sample.link)
            onEvent(events, "CHAT_MSG_LOOT", message)
        end
        Stopwatch_Pause()
    end

    local pending = #samples
    for _, sample in ipairs(samples) do
        local item = Item:CreateFromItemID(sample.itemID)
        item:ContinueOnItemLoad(function()
            sample.link = item:GetItemLink()
            pending = pending - 1
            if pending == 0 then playSamples() end
        end)
    end
end
--@end-debug@
