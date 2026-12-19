local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "Por hora:"
L.TOTAL = "Total:"
L.SCAN = "Escanear"

-- Context menu
L.TIMER = "Cronómetro:"
L.START_ON_LOOT = "Iniciar al despojar"
L.PRICING = "Valor del botín:"
L.AUCTION = "Casa de subastas"
L.DISENCHANT = "Desencantar"
L.LAYOUT = locale == "esMX" and "Disposición:" or "Diseño:"
L.VERTICAL = "Vertical"
L.HORIZONTAL = "Horizontal"

-- Session Loot
L.SESSION_LOOT = "Botín de la sesión"
L.EXCLUDE = "Excluir"
L.COMBINE_AND_SORT = "Agrupar y ordenar"
L.SESSION_LOOT_HINT = "<Haz clic para ver el botín de la sesión>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Mayús+clic para ocultar este botón."
L.MINIMAP_HIDDEN = "Se ha ocultado el botón de Gold Timer. Escribe /gt minimap para volver a mostrarlo."

-- Auction House scanning
L.SCANNING = "Escaneando..."
L.SCAN_PROGRESS = "Escaneando: %d%%"
L.SCAN_AUCTIONS = "Escaneando: %s subastas"
L.SCAN_KEEP_OPEN = "No cierres la casa de subastas durante el escaneo."
L.SCAN_COMPLETE = "Escaneo completado."
L.SCAN_TRY_AGAIN = "Vuelve a intentarlo en unos instantes."
L.SCAN_VISIT_AH = "Visita la casa de subastas para escanear los precios."
L.LAST_SCANNED = "Último escaneo: hace %s."
L.NEXT_SCAN = "Podrás volver a escanear en %s."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Precios de la casa de subastas según Auctionator."
L.PRICES_UPDATED = "Precios de la casa de subastas actualizados hace %s."

-- Time formatting
L.FEW_SECONDS = "unos segundos"
