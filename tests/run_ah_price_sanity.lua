-- Exchange: auction house prices that make sense. A bag sold as a commodity
-- (one price each, listed 50 at a time), prices under the vendor price, and
-- the tooltip updating as you search.
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar
local Server = Server

print("Exchange: sensible auction house prices")
do
    local env = alice.env
    local X = env.RUIN_API:GetModule("Exchange")
    local db = env.RUIN_ExchangeDB
    local BAG = 4245                                         -- Red Mageweave Bag: sells to a vendor for 25s, stacks to 1
    local realInfo = env.GetItemInfo
    env.GetItemInfo = function(id)
        if tonumber(id) == BAG or tostring(id):find("item:" .. BAG, 1, true) then
            return "Red Mageweave Bag", "|cffffffff|Hitem:4245::|h[Red Mageweave Bag]|h|r", 1, 35, 0, "Container", "Bag", 1, "INVTYPE_BAG", 133643, 2500
        end
        return realInfo(id)
    end
    check(X.ReplicateUnit(BAG, 19980, 50) == 19980, "a bag listed 50 at a time is priced each, not split 50 ways")
    check(X.ReplicateUnit(2589, 400, 20) == 20, "a stack of linen is split per cloth")
    check(X.ReplicateUnit(BAG, 400, 1) == nil, "a price under the vendor's is a misread, dropped")
    -- a saved price under the vendor's isn't used
    db.prices[BAG] = { p = 396, t = env.GetServerTime(), by = "Alice Abbott" }
    check(X.ExpectedPrice(BAG) == nil and X.PriceOf(BAG) == nil, "a saved price under what a vendor pays is ignored")
    -- nor is a share under it
    X:OnPrices({ t = env.GetServerTime() + 1, l = { BAG, 300 } }, "Cara Cole")
    check(db.prices[BAG].p == 396, "and a share under it is turned away")

    -- searching the item: its price comes in and the tooltip on it is shown again
    local refreshed = 0
    local realTip = env.GameTooltip
    env.GameTooltip = setmetatable({
        IsShown = function() return true end,
        GetItem = function() return "Red Mageweave Bag", "|cffffffff|Hitem:4245::|h[Red Mageweave Bag]|h|r" end,
        RefreshData = function() refreshed = refreshed + 1 end,
    }, { __index = realTip })
    local real = env.C_AuctionHouse
    local rows = { { buyoutAmount = 20799, quantity = 30 }, { buyoutAmount = 19980, quantity = 30 }, { buyoutAmount = 19999, quantity = 1 } }
    env.C_AuctionHouse = setmetatable({
        GetNumItemSearchResults = function() return #rows end,
        GetItemSearchResultInfo = function(_, i) return rows[i] end,
        GetNumCommoditySearchResults = function() return 2 end,
        GetCommoditySearchResultInfo = function(_, i) return ({ { unitPrice = 19980 }, { unitPrice = 150 } })[i] end,
    }, { __index = real })
    Server.fire(alice, "ITEM_SEARCH_RESULTS_UPDATED", { itemID = BAG })
    check(db.prices[BAG].p == 19980, "searching the bag reads 1g 99s 80c each (" .. tostring(db.prices[BAG].p) .. ")")
    check(refreshed == 1, "and the tooltip on it updates right then")
    db.prices[BAG] = nil
    Server.fire(alice, "COMMODITY_SEARCH_RESULTS_UPDATED", BAG)
    check(db.prices[BAG] and db.prices[BAG].p == 19980 and refreshed == 2, "a commodity search too, skipping a listing under the vendor price")
    env.C_AuctionHouse, env.GameTooltip, env.GetItemInfo = real, realTip, realInfo
    db.prices[BAG] = nil
    errorsSoFar("sensible auction house prices")
end
