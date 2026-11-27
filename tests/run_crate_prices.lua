-- Exchange lists the bundles a Waylaid Crate asks for in its RUIN: Exchange
-- box, each with what it costs on the auction house. Runs inside run_features.lua.
local alice, check = T.alice, T.check

print("Exchange: Waylaid Crate bundles in the Exchange box")
do
    local env = alice.env
    local ex = env.RUIN_API:GetModule("Exchange")
    local db = env.RUIN_ExchangeDB
    local saved = {}
    for id, p in pairs({ [13463] = 1300, [13465] = 1050 }) do saved[id] = db.prices[id]; db.prices[id] = { p = p, t = env.GetServerTime() } end
    saved[13467] = db.prices[13467]; db.prices[13467] = nil
    -- a tooltip whose lines the game wrote
    local lines = { "Waylaid Crate: Flowering Artisan Herbs",
        "Use: Fill the crate with any bundle from the following list:\n- 20 Dreamfoil\n- 20 Mountain Silversage\n- 20 Icecap", "Requires Level 35" }
    local tip = { GetName = function() return "RuinCrateTip" end, NumLines = function() return #lines end }
    for i = 1, 3 do env["RuinCrateTipTextLeft" .. i] = { GetText = function() return lines[i] end } end
    local b = ex.CrateBundles(tip)
    check(b and #b == 3 and b[1].n == 20 and b[1].name == "Dreamfoil" and b[1].id == 13463, "the crate's bundles are read from its tooltip, even items never seen by name")
    local out = ex.CrateLines(b)
    local W = env.RUIN_API.Widgets
    check(out[1]:find("Fill it with", 1, true), "the box says what fills it")
    check(W.PlainMoney(out[2]):find("20 Dreamfoil:|r 2g 60s", 1, true), "each bundle shows its total AH price (" .. W.PlainMoney(out[2]) .. ")")
    check(W.PlainMoney(out[2]):find("(13s each)", 1, true), "and the price of one")
    check(out[4]:find("20 Icecap", 1, true) and out[4]:find("none yet", 1, true), "a reagent with no AH price says none yet")
    check(lines[2]:find("- 20 Dreamfoil\n", 1, true), "the game's own lines are left as they are")
    lines[1] = "Linen Cloth"
    check(ex.CrateBundles(tip) == nil, "other items get no bundle list")
    for id, v in pairs(saved) do db.prices[id] = v end
end

print("Exchange: Waylaid Crates list on the auction house Buy page")
do
    local env = alice.env
    local ex = env.RUIN_API:GetModule("Exchange")
    local db = env.RUIN_ExchangeDB
    local CR = ex.Crates
    check(CR ~= nil, "Exchange has the crate list")
    local mode = 1
    env.AuctionHouseFrameDisplayMode = { Buy = 1, Sell = 3 }
    local f = env.CreateFrame("Frame", "AuctionHouseFrame", env.UIParent)
    env.AuctionHouseFrame = f
    f.GetDisplayMode = function() return mode end
    f.SetDisplayMode = function(self, m) mode = m end
    local typed, started = nil, 0
    f.SearchBar = { SearchBox = { SetText = function(_, t) typed = t end }, StartSearch = function() started = started + 1 end }
    f:Show()
    local savedP = { [11176] = db.prices[11176], [11175] = db.prices[11175], [14343] = db.prices[14343], [14344] = db.prices[14344] }
    db.prices[11176] = { p = 1000, t = env.GetServerTime() }
    db.prices[11175] = { p = 5000, t = env.GetServerTime() }
    db.prices[14343] = { p = 2000, t = env.GetServerTime() }
    db.prices[14344] = nil
    db.crateSel = nil
    check(CR.Build() and CR.ui.dropdown, "a crate dropdown is added to the auction house")
    CR.Update()
    check(CR.ui.dropdown:IsShown(), "shown on the Buy page")
    check(CR.ui.dropdown:GetText():find("Waylaid Crates", 1, true), "it reads Waylaid Crates until one is picked")
    local names = CR.Names()
    check(#names >= 3 and names[1] == "Artisan Curiosities", "it lists each known crate, sorted (" .. table.concat(names, ", ") .. ")")
    CR.Pick("Artisan Curiosities")
    check(typed == '"Dream Dust"' and started == 1, "picking a crate searches for its first filler, exactly (" .. tostring(typed) .. ")")
    check(CR.ui.card:IsShown() and CR.ui.dropdown:GetText():find("Artisan Curiosities", 1, true), "a card lists what fills it")
    local W = env.RUIN_API.Widgets
    local r1 = CR.ui.rows[1]
    check(r1:GetText():find("20 Dream Dust", 1, true) and W.PlainMoney(r1.price:GetText()):find("2g", 1, true), "each row shows the bundle and its cost (" .. W.PlainMoney(r1.price:GetText()) .. ")")
    check(CR.ui.rows[4].price:GetText():find("none yet", 1, true), "a filler with no price says none yet")
    check(CR.ui.card.total:GetText():find("some prices missing", 1, true), "the crate total waits for every price")
    db.prices[14344] = { p = 3000, t = env.GetServerTime() }
    CR.Draw()
    check(W.PlainMoney(CR.ui.card.total:GetText()):find("5g 80s", 1, true), "and adds them up once known (" .. W.PlainMoney(CR.ui.card.total:GetText()) .. ")")
    CR.ui.rows[3]:GetScript("OnClick")(CR.ui.rows[3])
    check(typed == '"Small Brilliant Shard"' and started == 2, "clicking a row searches for that item")
    f:SetDisplayMode(3); CR.Update()
    check(not CR.ui.dropdown:IsShown() and not CR.ui.card:IsShown(), "hidden on the other auction house pages")
    f:SetDisplayMode(1); CR.Update()
    check(CR.ui.dropdown:IsShown() and CR.ui.card:IsShown(), "back on the Buy page, with the card")
    -- a crate hovered is learned
    local lines = { "Waylaid Crate: Artisan Leather", "Use: Fill the crate with any bundle from the following list:\n- 10 Rugged Leather\n- 4 Rugged Hide" }
    local tip = { GetName = function() return "RuinCrateTip2" end, NumLines = function() return #lines end }
    for i = 1, 2 do env["RuinCrateTip2TextLeft" .. i] = { GetText = function() return lines[i] end } end
    ex.CrateBundles(tip)
    check(CR.All()["Artisan Leather"] and CR.All()["Artisan Leather"][2][2] == "Rugged Hide", "a crate seen in a tooltip joins the list")
    -- no search box: the game's browse query
    local q
    f.SearchBar = nil
    local AH = env.C_AuctionHouse
    local realB = AH.SendBrowseQuery
    rawset(AH, "SendBrowseQuery", function(t) q = t end)
    CR.Search("Thorium Ore")
    check(q and q.searchString == '"Thorium Ore"', "without the search box it asks the game directly")
    rawset(AH, "SendBrowseQuery", realB)
    db.crates["Artisan Leather"] = nil
    for id, v in pairs(savedP) do db.prices[id] = v end
    f:Hide()
    env.AuctionHouseFrame = nil
end
