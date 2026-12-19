if GetLocale() ~= "deDE" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "Pro Std.:"
L.TOTAL = "Gesamt:"
L.SCAN = "Scannen"

-- Context menu
L.TIMER = "Stoppuhr:"
L.START_ON_LOOT = "Beim Plündern starten"
L.PRICING = "Beutewert:"
L.AUCTION = "Auktionshaus"
L.DISENCHANT = "Entzaubern"
L.LAYOUT = "Ausrichtung:"
L.VERTICAL = "Vertikal"
L.HORIZONTAL = "Horizontal"

-- Session Loot
L.SESSION_LOOT = "Beute dieser Sitzung"
L.EXCLUDE = "Aus der Sitzung entfernen"
L.COMBINE_AND_SORT = "Gruppieren und sortieren"
L.SESSION_LOOT_HINT = "<Klicken, um die Beute dieser Sitzung anzuzeigen>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Umschalt-Klick, um das Symbol auszublenden."
L.MINIMAP_HIDDEN = "Das Symbol von Gold Timer wurde ausgeblendet. Mit /gt minimap könnt Ihr es wieder einblenden."

-- Auction House scanning
L.SCANNING = "Scan läuft..."
L.SCAN_PROGRESS = "Scan läuft: %d%%"
L.SCAN_AUCTIONS = "Scan läuft: %s Auktionen"
L.SCAN_KEEP_OPEN = "Lasst das Auktionshaus während des Scans geöffnet."
L.SCAN_COMPLETE = "Scan abgeschlossen."
L.SCAN_TRY_AGAIN = "Versucht es gleich noch einmal."
L.SCAN_VISIT_AH = "Besucht das Auktionshaus, um die Preise zu scannen."
L.LAST_SCANNED = "Der letzte Scan liegt %s zurück."
L.NEXT_SCAN = "Nächster Scan in %s möglich."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Auktionshauspreise von Auctionator."
L.PRICES_UPDATED = "Die Auktionshauspreise sind %s alt."

-- Time formatting
L.FEW_SECONDS = "ein paar Sekunden"
