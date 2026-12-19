if GetLocale() ~= "ptBR" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "Por hora:"
L.TOTAL = "Total:"
L.SCAN = "Escanear"

-- Context menu
L.TIMER = "Cronômetro:"
L.START_ON_LOOT = "Iniciar ao saquear"
L.PRICING = "Valor do saque:"
L.AUCTION = "Casa de leilões"
L.DISENCHANT = "Desencantar"
L.LAYOUT = "Orientação:"
L.VERTICAL = "Vertical"
L.HORIZONTAL = "Horizontal"

-- Session Loot
L.SESSION_LOOT = "Saque da sessão"
L.EXCLUDE = "Remover da sessão"
L.COMBINE_AND_SORT = "Agrupar e classificar"
L.SESSION_LOOT_HINT = "<Clique para ver o saque da sessão>"

-- Minimap
L.MINIMAP_HIDE_HINT = "Shift + clique para ocultar este botão."
L.MINIMAP_HIDDEN = "Botão do Gold Timer oculto. Digite /gt minimap para exibi-lo novamente."

-- Auction House scanning
L.SCANNING = "Escaneando..."
L.SCAN_PROGRESS = "Escaneando: %d%%"
L.SCAN_AUCTIONS = "Escaneando: %s leilões"
L.SCAN_KEEP_OPEN = "Mantenha a casa de leilões aberta durante a varredura."
L.SCAN_COMPLETE = "Varredura concluída."
L.SCAN_TRY_AGAIN = "Tente novamente em instantes."
L.SCAN_VISIT_AH = "Vá à casa de leilões para escanear os preços."
L.LAST_SCANNED = "Última varredura: há %s."
L.NEXT_SCAN = "Você poderá escanear novamente em %s."

-- Auction House prices
L.AUCTIONATOR_PRICES = "Preços da casa de leilões fornecidos pelo Auctionator."
L.PRICES_UPDATED = "Preços da casa de leilões atualizados há %s."

-- Time formatting
L.FEW_SECONDS = "alguns segundos"
