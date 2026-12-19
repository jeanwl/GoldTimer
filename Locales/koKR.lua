if GetLocale() ~= "koKR" then return end

local _, Addon = ...
local L = Addon.L

-- Stopwatch (keep these labels short)
L.PER_HOUR = "시간당:"
L.TOTAL = "합계:"
L.SCAN = "검색"

-- Context menu
L.TIMER = "초시계:"
L.START_ON_LOOT = "전리품 획득 시 시작"
L.PRICING = "전리품 가치:"
L.AUCTION = "경매장"
L.DISENCHANT = "마력 추출"
L.LAYOUT = "방향:"
L.VERTICAL = "수직"
L.HORIZONTAL = "수평"

-- Session Loot
L.SESSION_LOOT = "이번 세션의 전리품"
L.EXCLUDE = "세션에서 제외"
L.COMBINE_AND_SORT = "동일 아이템 통합 및 정렬"
L.SESSION_LOOT_HINT = "<클릭하여 이번 세션의 전리품 보기>"

-- Minimap
L.MINIMAP_HIDE_HINT = "버튼을 숨기려면 Shift 클릭"
L.MINIMAP_HIDDEN = "Gold Timer 버튼을 숨겼습니다. 다시 표시하려면 /gt minimap 명령어를 입력하세요."

-- Auction House scanning
L.SCANNING = "검색 중..."
L.SCAN_PROGRESS = "검색 진행률: %d%%"
L.SCAN_AUCTIONS = "검색된 경매: %s건"
L.SCAN_KEEP_OPEN = "검색 중에는 경매장 창을 닫지 마세요."
L.SCAN_COMPLETE = "검색이 완료되었습니다."
L.SCAN_TRY_AGAIN = "잠시 후 다시 시도하세요."
L.SCAN_VISIT_AH = "경매장에서 시세를 검색하세요."
L.LAST_SCANNED = "마지막 검색: %s 전"
L.NEXT_SCAN = "%s 후에 다시 검색할 수 있습니다."

-- Auction House prices
L.AUCTIONATOR_PRICES = "경매장 시세는 Auctionator에서 제공합니다."
L.PRICES_UPDATED = "경매장 시세 업데이트: %s 전"

-- Time formatting
L.FEW_SECONDS = "몇 초"
