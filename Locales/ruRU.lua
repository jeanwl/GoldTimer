if GetLocale() ~= "ruRU" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "В час:"
L.TOTAL = "Итого:"
L.SCAN = "Сканировать"

-- Context menu
L.TIMER = "Таймер:"
L.START_ON_LOOT = "Запускать при сборе добычи"
L.PRICING = "Стоимость добычи:"
L.AUCTION = "Аукционный дом"
L.DISENCHANT = "Распылить"
L.LAYOUT = "Ориентация:"
L.VERTICAL = "Вертикально"
L.HORIZONTAL = "Горизонтально"

-- Session Loot
L.SESSION_LOOT = "Добыча за сеанс"
L.EXCLUDE = "Исключить из расчёта"
L.COMBINE_AND_SORT = "Группировать и сортировать"
L.SESSION_LOOT_HINT = "<Щёлкните, чтобы посмотреть добычу за сеанс>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Щёлкните, удерживая Shift, чтобы скрыть кнопку."
L.MINIMAP_HIDDEN = "Кнопка Gold Timer скрыта. Введите /gt minimap, чтобы вернуть её."

-- Auction House scanning
L.SCANNING = "Сканирование..."
L.SCAN_PROGRESS = "Сканирование: %d%%"
L.SCAN_AUCTIONS = "Получено лотов: %s"
L.SCAN_KEEP_OPEN = "Не закрывайте окно аукциона во время сканирования."
L.SCAN_COMPLETE = "Сканирование завершено."
L.SCAN_TRY_AGAIN = "Повторите попытку позже."
L.SCAN_VISIT_AH = "Посетите аукционный дом, чтобы узнать цены."
L.LAST_SCANNED = "Последнее сканирование: %s назад."
L.NEXT_SCAN = "Через %s можно повторить сканирование."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Цены на аукционе от Auctionator."
L.PRICES_UPDATED = "Цены на аукционе обновлены %s назад."

-- Time formatting
L.FEW_SECONDS = "несколько секунд"
