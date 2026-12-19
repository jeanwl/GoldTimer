if GetLocale() ~= "zhCN" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "每小时："
L.TOTAL = "总计："
L.SCAN = "扫描"

-- Context menu
L.TIMER = "秒表："
L.START_ON_LOOT = "拾取时开始计时"
L.PRICING = "战利品价值："
L.AUCTION = "拍卖行"
L.DISENCHANT = "分解"
L.LAYOUT = "布局："
L.VERTICAL = "垂直"
L.HORIZONTAL = "水平"

-- Session Loot
L.SESSION_LOOT = "本次战利品"
L.EXCLUDE = "排除"
L.COMBINE_AND_SORT = "合并相同物品并排序"
L.SESSION_LOOT_HINT = "<点击查看本次战利品>"

-- Minimap
L.MINIMAP_HIDE_HINT = "按住Shift点击以隐藏此按钮。"
L.MINIMAP_HIDDEN = "Gold Timer 按钮已隐藏。输入 /gt minimap 可重新显示。"

-- Auction House scanning
L.SCANNING = "正在扫描……"
L.SCAN_PROGRESS = "扫描进度：%d%%"
L.SCAN_AUCTIONS = "已获取%s条拍卖信息"
L.SCAN_KEEP_OPEN = "扫描期间请勿关闭拍卖行。"
L.SCAN_COMPLETE = "扫描完成。"
L.SCAN_TRY_AGAIN = "请稍后重试。"
L.SCAN_VISIT_AH = "请前往拍卖行扫描物品价格。"
L.LAST_SCANNED = "上次扫描：%s前。"
L.NEXT_SCAN = "%s后可再次扫描。"

-- Auction House prices
L.AUCTIONATOR_PRICES = "拍卖行价格由 Auctionator 提供。"
L.PRICES_UPDATED = "拍卖行价格已于%s前更新。"

-- Time formatting
L.FEW_SECONDS = "几秒"
