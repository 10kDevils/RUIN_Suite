-- RUIN Exchange: the average cost of what you bought. Runs inside run_features.lua.
local alice, check = T.alice, T.check

print("Exchange: what you paid, averaged like a stock's cost basis")
do
    local env = alice.env
    local ex = env.RUIN_API:GetModule("Exchange")
    local CB = ex.Cost
    local db = env.RUIN_ExchangeDB
    local W = env.RUIN_API.Widgets
    check(CB ~= nil, "Exchange keeps what you paid")
    local money, held = 1000000, {}
    local realMoney, realCount = env.GetMoney, env.GetItemCount
    env.GetMoney = function() return money end
    env.GetItemCount = function(id) return held[id] or 0 end
    local function spend(c) money = money - c; Server.fire(alice, "PLAYER_MONEY") end
    db.costs = {}
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    -- a merchant: 5 Silk Cloth... no: Fine Thread, sold 1 for 1s
    local realInfo, realId = env.GetMerchantItemInfo, env.GetMerchantItemID
    env.GetMerchantItemInfo = function(i) return "Fine Thread", 0, 100, 1, -1, true, false end
    env.GetMerchantItemID = function() return 2321 end
    CB.hooks.merchant(1, 10)
    held[2321] = 10; spend(1000)
    local avg, h, n = CB.Get(2321)
    check(avg == 100 and h == 10 and n == 10, "10 Fine Thread from a merchant at 1s: 1s each (" .. tostring(avg) .. ")")
    -- the auction house, a dearer lot: weighted by how many
    CB.hooks.startCommodity(2321, 30)
    CB.hooks.commodityPrice(140, 4200)
    CB.hooks.confirmCommodity(2321, 30)
    spend(4200)
    avg, h, n = CB.Get(2321)
    check(avg == 130 and h == 40, "plus 30 on the auction house at 1s 40c: 1s 30c each, like a stock's average (" .. tostring(avg) .. ")")
    -- drops cost nothing and don't count
    held[2321] = 55; Server.fire(alice, "BAG_UPDATE_DELAYED"); Server:Advance(1)
    avg, h = CB.Get(2321)
    check(avg == 130 and h == 40, "15 more from drops: the average stays")
    -- using some lowers how many you hold, not what each cost
    held[2321] = 35; Server.fire(alice, "BAG_UPDATE_DELAYED"); Server:Advance(1)
    avg, h = CB.Get(2321)
    check(avg == 130 and h == 20, "20 used: 20 bought ones left, still 1s 30c each (" .. tostring(h) .. ")")
    -- a buy that fails isn't counted
    CB.hooks.merchant(1, 5)
    Server:Advance(5)
    spend(500)
    avg, h = CB.Get(2321)
    check(avg == 130 and h == 20, "a buy whose money never left isn't counted")
    -- all gone: the next purchase starts fresh
    held[2321] = 0; Server.fire(alice, "BAG_UPDATE_DELAYED"); Server:Advance(1)
    CB.hooks.merchant(1, 4); held[2321] = 4; spend(400)
    avg, h = CB.Get(2321)
    check(avg == 100 and h == 4, "sold or used them all: the next purchase is a fresh average")
    -- a buyout on a single auction; a bid that can be outbid isn't a purchase
    env.C_AuctionHouse.GetAuctionInfoByID = function(a) return { itemKey = { itemID = 4306 }, quantity = 20, buyoutAmount = 6000 } end
    CB.hooks.bid(77, 3000); spend(3000)
    check(CB.Get(4306) == nil, "a bid below the buyout isn't counted")
    CB.hooks.bid(77, 6000); spend(6000)
    check(CB.Get(4306) == 300, "a buyout of 20 Silk Cloth for 60s: 3s each")
    -- on the tooltip, with a label
    local lines = ex.PriceLines("|cffffffff|Hitem:2321::|h[Fine Thread]|h|r", 1)
    local found
    for _, l in ipairs(lines or {}) do if l:find("Avg. cost paid:", 1, true) then found = l end end
    check(found and W.PlainMoney(found):find("Avg. cost paid:|r 1s", 1, true) and found:find("4 bought on hand", 1, true),
        "the tooltip says it: \"Avg. cost paid: 1s each · 4 bought on hand\" (" .. W.PlainMoney(found or "") .. ")")
    local lootOnly = ex.PriceLines("|cffffffff|Hitem:2589::|h[Linen Cloth]|h|r", 1)
    local none = true
    for _, l in ipairs(lootOnly or {}) do if l:find("Avg. cost paid", 1, true) then none = false end end
    check(none, "an item you've only looted shows no cost")
    env.C_AuctionHouse.GetAuctionInfoByID = nil
    env.GetMerchantItemInfo, env.GetMerchantItemID = realInfo, realId
    env.GetMoney, env.GetItemCount = realMoney, realCount
    db.costs = {}
end
