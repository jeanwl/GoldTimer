if GetLocale() ~= "zhTW" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "每小時："
L.TOTAL = "總額："
L.SCAN = "掃描"

-- Context menu
L.TIMER = "碼錶："
L.START_ON_LOOT = "拾取時開始計時"
L.PRICING = "戰利品價值："
L.AUCTION = "拍賣場"
L.DISENCHANT = "分解"
L.LAYOUT = "版面設定："
L.VERTICAL = "垂直"
L.HORIZONTAL = "水平"

-- Session Loot
L.SESSION_LOOT = "本次戰利品"
L.EXCLUDE = "排除"
L.COMBINE_AND_SORT = "合併相同物品並排序"
L.SESSION_LOOT_HINT = "<點擊以查看本次戰利品>"

-- Minimap
L.MINIMAP_HIDE_HINT = "按住Shift鍵點擊可隱藏此按鈕。"
L.MINIMAP_HIDDEN = "Gold Timer 按鈕已隱藏。輸入 /gt minimap 可重新顯示。"

-- Auction House scanning
L.SCANNING = "正在掃描……"
L.SCAN_PROGRESS = "掃描進度：%d%%"
L.SCAN_AUCTIONS = "已取得%s筆拍賣資料"
L.SCAN_KEEP_OPEN = "掃描期間請勿關閉拍賣場。"
L.SCAN_COMPLETE = "掃描完成。"
L.SCAN_TRY_AGAIN = "請稍後再試。"
L.SCAN_VISIT_AH = "請前往拍賣場掃描物品價格。"
L.LAST_SCANNED = "上次掃描：%s前。"
L.NEXT_SCAN = "%s後可再次掃描。"

-- Auction House prices
L.AUCTIONATOR_PRICES = "拍賣場價格由 Auctionator 提供。"
L.PRICES_UPDATED = "拍賣場價格已於%s前更新。"

-- Time formatting
L.FEW_SECONDS = "幾秒"
