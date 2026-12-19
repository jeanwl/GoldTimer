local _, Addon = ...

-- Always load English first. Other locales override individual entries.
local L = {}
Addon.L = L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "Per hour:"
L.TOTAL = "Total:"
L.SCAN = "Scan"

-- Context menu
L.TIMER = "Timer:"
L.START_ON_LOOT = "Start on loot"
L.PRICING = "Loot Value:"
L.AUCTION = "Auction House"
L.DISENCHANT = "Disenchant"
L.LAYOUT = "Layout:"
L.VERTICAL = "Vertical"
L.HORIZONTAL = "Horizontal"

-- Session Loot
L.SESSION_LOOT = "Session Loot"
L.EXCLUDE = "Exclude"
L.COMBINE_AND_SORT = "Combine and sort"
L.SESSION_LOOT_HINT = "<Click for Session Loot>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Shift-click to hide this button."
L.MINIMAP_HIDDEN = "Gold Timer button hidden. Type /gt minimap to restore it."

-- Auction House scanning
L.SCANNING = "Scanning..."
L.SCAN_PROGRESS = "Scanning: %d%%"
L.SCAN_AUCTIONS = "Scanning: %s auctions"
L.SCAN_KEEP_OPEN = "Keep the Auction House open while scanning."
L.SCAN_COMPLETE = "Scan complete."
L.SCAN_TRY_AGAIN = "Try again shortly."
L.SCAN_VISIT_AH = "Visit the Auction House to scan for prices."
L.LAST_SCANNED = "Last scanned %s ago."
L.NEXT_SCAN = "Next scan available in %s."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Auction House prices from Auctionator."
L.PRICES_UPDATED = "Auction House prices updated %s ago."

-- Time formatting
L.FEW_SECONDS = "a few seconds"
