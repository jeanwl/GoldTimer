if GetLocale() ~= "frFR" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "Par heure :"
L.TOTAL = "Total :"
L.SCAN = "Scanner"

-- Context menu
L.TIMER = "Chronomètre :"
L.START_ON_LOOT = "Démarrer à la collecte"
L.PRICING = "Valeur du butin :"
L.AUCTION = "Hôtel des ventes"
L.DISENCHANT = "Désenchantement"
L.LAYOUT = "Disposition :"
L.VERTICAL = "Verticale"
L.HORIZONTAL = "Horizontale"

-- Session Loot
L.SESSION_LOOT = "Butin de la session"
L.EXCLUDE = "Exclure"
L.COMBINE_AND_SORT = "Regrouper et trier"
L.SESSION_LOOT_HINT = "<Cliquez pour afficher le butin de la session>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Maj-clic pour masquer ce bouton."
L.MINIMAP_HIDDEN = "Le bouton de Gold Timer est masqué. Tapez /gt minimap pour le réafficher."

-- Auction House scanning
L.SCANNING = "Scan en cours..."
L.SCAN_PROGRESS = "Scan en cours : %d %%"
L.SCAN_AUCTIONS = "Scan en cours : %s ventes"
L.SCAN_KEEP_OPEN = "Ne fermez pas l’hôtel des ventes pendant le scan."
L.SCAN_COMPLETE = "Scan terminé."
L.SCAN_TRY_AGAIN = "Réessayez dans un instant."
L.SCAN_VISIT_AH = "Rendez-vous à l’hôtel des ventes pour scanner les prix."
L.LAST_SCANNED = "Dernier scan : il y a %s."
L.NEXT_SCAN = "Prochain scan possible dans %s."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Prix de l’hôtel des ventes fournis par Auctionator."
L.PRICES_UPDATED = "Prix de l’hôtel des ventes mis à jour il y a %s."

-- Time formatting
L.FEW_SECONDS = "quelques secondes"
