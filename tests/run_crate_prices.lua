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

print("Exchange: Waylaid Crates dropdown, where the Buy list has no categories")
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
    check(typed == '"Small Brilliant Shard"' and started == 1, "picking a crate searches for its cheapest filler, exactly (" .. tostring(typed) .. ")")
    check(CR.ui.card:IsShown() and CR.ui.dropdown:GetText():find("Artisan Curiosities", 1, true), "a card lists what fills it")
    local W = env.RUIN_API.Widgets
    local r1 = CR.ui.rows[1]
    check(r1:GetText():find("20 Dream Dust", 1, true) and W.PlainMoney(r1.price:GetText()):find("2g", 1, true), "each row shows the bundle and its cost (" .. W.PlainMoney(r1.price:GetText()) .. ")")
    check(CR.ui.rows[4].price:GetText():find("none yet", 1, true), "a filler with no price says none yet")
    check(W.PlainMoney(CR.ui.card.total:GetText()):find("Cheapest fill:|r 6 Small Brilliant Shard", 1, true) and W.PlainMoney(CR.ui.card.totalPrice:GetText()) == "1g 20s", "the card names the cheapest bundle, since any one fills it (" .. W.PlainMoney(CR.ui.card.totalPrice:GetText()) .. ")")
    check(not CR.ui.card.total:GetText():find("Whole", 1, true), "no whole-crate total")
    db.prices[14344] = { p = 3000, t = env.GetServerTime() }
    CR.Draw()
    check(CR.ui.card.total:GetText():find("2 Large Brilliant Shard", 1, true) and W.PlainMoney(CR.ui.card.totalPrice:GetText()) == "60s", "a newly priced cheaper bundle takes its place")
    CR.ui.rows[3]:GetScript("OnClick")(CR.ui.rows[3])
    check(typed == '"Small Brilliant Shard"' and started == 2, "clicking a row searches for that item")
    CR.ui.rows[1]:GetScript("OnClick")(CR.ui.rows[1])
    check(typed == '"Dream Dust"' and started == 3, "any row")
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
    db.crates["Artisan Leather"] = nil; CR.Dirty()   -- (what Exchange learns goes through Learn, which does this)
    for id, v in pairs(savedP) do db.prices[id] = v end
    f:Hide()
    env.AuctionHouseFrame = nil
end

print("Exchange: Waylaid Crates category in the auction house Buy list")
do
    local env = alice.env
    local ex = env.RUIN_API:GetModule("Exchange")
    local db = env.RUIN_ExchangeDB
    local CR = ex.Crates
    -- a fresh auction house with the game's category list
    CR.ui.dropdown, CR.ui.card, CR.ui.category = nil, nil, nil
    local mode = 1
    env.AuctionHouseFrameDisplayMode = { Buy = 1, Sell = 3 }
    local f = env.CreateFrame("Frame", "AuctionHouseFrame2", env.UIParent)
    env.AuctionHouseFrame = f
    f.GetDisplayMode = function() return mode end
    local typed, started = nil, 0
    f.SearchBar = { SearchBox = { SetText = function(_, t) typed = t end, GetText = function() return typed end },
                    StartSearch = function() started = started + 1 end }
    local refreshed = 0
    local list = { selectedCategoryIndex = nil }
    function list:OnFilterClicked() end
    function list:UpdateCategories() refreshed = refreshed + 1 end
    function list:GetSelectedCategory() return self.selectedCategoryIndex, self.selectedSubCategoryIndex, self.selectedSubSubCategoryIndex end
    f.CategoriesList = list
    env.AuctionCategories = { { name = "Weapons", filters = {} }, { name = "Quest Items", filters = {} }, { name = "Miscellaneous", filters = {} }, { name = "WoW Token", filters = {} } }
    f:Show()
    check(CR.Build() and CR.ui.category and not CR.ui.dropdown, "the crates go in the Buy list, not a dropdown")
    local cats = env.AuctionCategories
    check(cats[4] == CR.ui.category and cats[4].name == "Waylaid Crates", "as a category right after Miscellaneous")
    check(refreshed >= 1, "and the list is redrawn to show it")
    local subs = CR.ui.category.subCategories
    check(#subs == 4 and subs[1].name == "Apprentice" and subs[2].name == "Journeyman" and subs[3].name == "Expert" and subs[4].name == "Artisan",
          "under it: Apprentice, Journeyman, Expert and Artisan")
    check(#subs[4].subCategories == 3 and subs[4].subCategories[1].name == "Artisan Curiosities" and type(subs[4].subCategories[1].filters) == "table",
          "each crate under the tier its name carries")
    check(CR.Tier("Earthly Expert Herbs") == "Expert" and CR.Tier("Apprentice Parts") == "Apprentice" and CR.Tier("Expertise Box") == nil, "the tier is a whole word of the name")
    local function click(a, b, c)
        list.selectedCategoryIndex, list.selectedSubCategoryIndex, list.selectedSubSubCategoryIndex = a, b, c
        list:OnFilterClicked()
        Server:Advance(0.2)
    end
    local saved = { [11176] = db.prices[11176], [11175] = db.prices[11175], [14343] = db.prices[14343], [14344] = db.prices[14344] }
    db.prices[11176] = { p = 1000, t = env.GetServerTime() }
    db.prices[11175] = { p = 5000, t = env.GetServerTime() }
    db.prices[14343] = nil
    db.prices[14344] = nil
    local AH = env.C_AuctionHouse
    local keysAsked
    local realK, realM = rawget(AH, "SearchForItemKeys"), rawget(AH, "MakeItemKey")
    rawset(AH, "MakeItemKey", function(id) return { itemID = id } end)
    rawset(AH, "SearchForItemKeys", function(keys) keysAsked = keys end)
    typed = '"Thorium Ore"'
    CR.lastSearch = "Thorium Ore"
    click(4, 4, 1)
    check(CR.ui.card:IsShown() and db.crateSel == "Artisan Curiosities", "clicking a crate opens its card")
    check(keysAsked and #keysAsked == 4 and keysAsked[1].itemID == 11176 and keysAsked[4].itemID == 14344, "and lists every reagent that fills it in the results")
    check(typed == "", "an old crate search is cleared from the search box")
    local W = env.RUIN_API.Widgets
    check(CR.ui.rows[1]:GetText():find("ReadyCheck-Ready", 1, true) and CR.ui.rows[1]:GetText():find("20 Dream Dust", 1, true), "the cheapest bundle has a mark by it")
    check(not CR.ui.rows[2]:GetText():find("ReadyCheck", 1, true), "only that one")
    CR.ui.rows[2]:GetScript("OnClick")(CR.ui.rows[2])
    check(typed == '"Greater Nether Essence"', "clicking a bundle on the card searches for that item")
    click(4, 2)
    check(not CR.ui.card:IsShown(), "a tier alone opens no card")
    local n = started
    click(4, 4, 1)
    CR.ui.rows[2]:GetScript("OnClick")(CR.ui.rows[2])
    n = started
    click(1)
    check(typed == "" and started > n and not CR.ui.card:IsShown(), "another category clears the crate search and hides the card")
    rawset(AH, "SearchForItemKeys", realK); rawset(AH, "MakeItemKey", realM)
    -- a learned crate joins the category
    CR.Learn("Waylaid Crate: Artisan Leather", { { n = 10, name = "Rugged Leather" } })
    local found
    for _, s2 in ipairs(CR.ui.category.subCategories[4].subCategories) do if s2.name == "Artisan Leather" then found = s2 end end
    check(found, "a crate hovered joins its tier")
    db.crates["Artisan Leather"] = nil; CR.Dirty()   -- (what Exchange learns goes through Learn, which does this)
    for id, v in pairs(saved) do db.prices[id] = v end
    f:Hide()
    env.AuctionHouseFrame, env.AuctionCategories = nil, nil
end

print("Exchange: filling Waylaid Crates from your bags")
do
    local env = alice.env
    local ex = env.RUIN_API:GetModule("Exchange")
    local db = env.RUIN_ExchangeDB
    local CR = ex.Crates
    local saved = { [13463] = db.prices[13463], [13465] = db.prices[13465], [13466] = db.prices[13466], [13467] = db.prices[13467] }
    db.prices[13463] = { p = 1300, t = env.GetServerTime() }     -- Dreamfoil
    db.prices[13465] = { p = 900, t = env.GetServerTime() }      -- Mountain Silversage
    db.prices[13466] = { p = 400, t = env.GetServerTime() }      -- Plaguebloom (not enough of it)
    db.prices[13467] = nil                                       -- Icecap
    alice.items[990001] = { name = "Waylaid Crate: Flowering Artisan Herbs", link = "|cffffffff|Hitem:990001::|h[Waylaid Crate: Flowering Artisan Herbs]|h|r", q = 1 }
    alice.items[990002] = { name = "Sealed Waylaid Crate: Flowering Artisan Herbs", link = "|cffffffff|Hitem:990002::|h[Sealed Waylaid Crate: Flowering Artisan Herbs]|h|r", q = 1 }
    local counts = { [13463] = 40, [13465] = 25, [13466] = 5, [13467] = 20 }
    local realCount = env.GetItemCount
    env.GetItemCount = function(id) return counts[id] or 0 end
    local realBag = alice.bag
    alice.bag = { { itemID = 990001, stackCount = 1, hyperlink = alice.items[990001].link }, { itemID = 2589, stackCount = 5 },
                  { itemID = 990001, stackCount = 1, hyperlink = alice.items[990001].link }, { itemID = 990002, stackCount = 1, hyperlink = alice.items[990002].link } }
    local f = CR.Fillable()
    check(#f == 2 and f[1].slot == 1 and f[2].slot == 3, "the unfilled crates in your bags are found (" .. #f .. "), not sealed ones")
    -- the reagent bag (bag 5) too
    local CC = env.C_Container
    local realN, realI = CC.GetContainerNumSlots, CC.GetContainerItemInfo
    CC.GetContainerNumSlots = function(bag) if bag == 5 then return 1 end return realN(bag) end
    CC.GetContainerItemInfo = function(bag, slot) if bag == 5 then return alice.bag[1] end return realI(bag, slot) end
    Server.fire(alice, "BAG_UPDATE_DELAYED")     -- (the game says so whenever the bags change)
    f = CR.Fillable()
    check(#f == 3 and f[3].bag == 5, "and in the reagent bag")
    -- reagents in the reagent bag count, even where the game's own count leaves them out
    env.GetItemCount = function() return 0 end
    CC.GetContainerNumSlots = function(bag) if bag == 5 then return 2 end return realN(bag) end
    CC.GetContainerItemInfo = function(bag, slot)
        if bag == 5 then return slot == 1 and { itemID = 13467, stackCount = 15 } or { itemID = 13467, stackCount = 5 } end
        return realI(bag, slot)
    end
    Server:Advance(0.1)
    local c2 = CR.FillChoice("Flowering Artisan Herbs")
    check(c2 and c2.name == "Icecap", "reagents in the reagent bag are counted, across stacks (" .. tostring(c2 and c2.name) .. ")")
    env.GetItemCount = function(id) return counts[id] or 0 end
    CC.GetContainerNumSlots, CC.GetContainerItemInfo = realN, realI
    Server.fire(alice, "BAG_UPDATE_DELAYED")
    Server:Advance(0.1)
    local c = CR.FillChoice("Flowering Artisan Herbs")
    check(c and c.name == "Mountain Silversage" and c.n == 20, "it fills with the cheapest bundle you carry enough of (" .. tostring(c and c.name) .. ")")
    local page = env.CreateFrame("Frame", nil, env.UIParent)
    local b = CR.FillButton(page, 37)
    check(CR.RefreshFill() == 2 and b.count:GetText() == "2", "the button counts the crates you can fill (" .. tostring(b.count:GetText()) .. ")")
    check(b.arrow and b.icon and CR.ARROW:find("CrateFillArrow", 1, true), "it's the crate's icon with the green arrow going in")
    env.C_Item = env.C_Item or {}
    local realIcon = rawget(env.C_Item, "GetItemIconByID")
    rawset(env.C_Item, "GetItemIconByID", function(id) return id == 990001 and 132762 or nil end)
    CR.RefreshFill()
    check(db.crateIcon == 132762 and CR.Icon(nil) == 132762, "the button uses the Waylaid Crate's own icon, and keeps it")
    rawset(env.C_Item, "GetItemIconByID", realIcon)
    -- a stack of crates counts each crate, as far as the reagents go
    alice.bag[1].stackCount = 3
    Server.fire(alice, "BAG_UPDATE_DELAYED")
    Server:Advance(0.1)
    check(CR.RefreshFill() == 4, "a stack of 3 and one more is 4 crates (" .. CR.FillCount() .. ")")
    counts[13467] = 0
    Server.fire(alice, "BAG_UPDATE_DELAYED")
    Server:Advance(0.1)
    check(CR.FillCount() == 3, "but no more than the reagents fill: 40 Dreamfoil and 25 Silversage fill 3 (" .. CR.FillCount() .. ")")
    counts[13467] = 20
    alice.bag[1].stackCount = 1
    Server:Advance(0.1)
    CR.RefreshFill()
    check(b.secure ~= nil and CR.keyButton ~= nil, "it's the game's secure button (and one for a key binding)")
    local attrs = {}
    b.secure.SetAttribute = function(_, k, v) attrs[k] = v end
    b.secure.GetAttribute = function(_, k) return attrs[k] end
    b.secure:GetScript("PreClick")(b.secure)
    check(b.secure:GetAttribute("type") == "item" and b.secure:GetAttribute("item") == "0 1", "a click uses the first crate (" .. tostring(b.secure:GetAttribute("item")) .. ")")
    attrs.item = "0 3"
    b.secure:GetScript("PreClick")(b.secure)
    check(attrs.item == "0 3", "the same press isn't aimed again")
    attrs.item = "0 1"
    -- with the reagent in your bags, the same press picks it for the crate
    alice.bag[5] = { itemID = 13465, stackCount = 5 }
    alice.bag[6] = { itemID = 13465, stackCount = 20 }
    Server:Advance(1)
    CR.filling = nil
    b.secure:GetScript("PreClick")(b.secure)
    check(attrs.type == "macro" and attrs.macrotext == "/use 0 1\n/use 0 6", "a click uses the crate and picks the biggest stack of the cheapest bundle (" .. tostring(attrs.macrotext) .. ")")
    alice.bag[5], alice.bag[6] = nil, nil
    Server:Advance(1)
    CR.filling = nil
    b.secure:GetScript("PreClick")(b.secure)
    -- beside your bags while they're open
    local bags = env.CreateFrame("Frame", "ContainerFrame1", env.UIParent)
    env.ContainerFrame1 = bags
    bags:Hide()
    CR.HookBags()
    CR.RefreshFill()
    check(CR.ui.bagButton and not CR.ui.bagButton:IsShown(), "the bag button waits for your bags to open")
    bags:Show()
    CR.RefreshFill()
    check(CR.ui.bagButton:IsShown() and CR.ui.bagButton.count:GetText() == "2", "and sits beside them when there's a crate to fill")
    bags:Hide()
    CR.PlaceBagButton()
    check(not CR.ui.bagButton:IsShown(), "it goes with them")
    bags:Show()
    local printed = {}
    local realPrint = ex.Print
    ex.Print = function(_, m) printed[#printed + 1] = m end
    CR.Report()
    ex.Print = realPrint
    local all = table.concat(printed, "\n")
    check(all:find("Bags open: ContainerFrame1", 1, true) and all:find("Flowering Artisan Herbs in bag 0 slot 1: fill with 20 Mountain Silversage", 1, true),
          "/exchange crates says where your bags are and what each crate gets")
    bags:Hide()
    env.ContainerFrame1 = nil
    -- a bag addon's window, named after its skin
    Server:Advance(3)
    local bg = env.CreateFrame("Frame", "Baganator_CategoryViewBackpackViewFrameblizzard", env.UIParent)
    env.Baganator_CategoryViewBackpackViewFrameblizzard = bg
    bg:Show()
    CR.bagsOpened = true                                  -- as when you press your bag key
    local _, bn = CR.OpenBags()
    check(bn == "Baganator_CategoryViewBackpackViewFrameblizzard", "Baganator's bag window is found (" .. tostring(bn) .. ")")
    CR.RefreshFill()
    check(CR.ui.bagButton:IsShown(), "and the button sits beside it")
    bg:Hide()
    CR.PlaceBagButton()
    check(not CR.ui.bagButton:IsShown(), "and goes when it closes")
    bg:Show()                                             -- opened its own way, no bag key
    Server:Advance(1)
    check(CR.ui.bagButton:IsShown(), "opened without the game's bag keys, the button still follows it")
    bg:Hide()
    Server:Advance(1)
    check(not CR.ui.bagButton:IsShown(), "both ways")
    local inner = env.CreateFrame("Frame", "Baganator_SingleViewBackpackViewFrameScroll", bg)
    inner.GetParent = function() return bg end
    check(not CR.IsBagWindow("Baganator_SingleViewBackpackViewFrameScroll", inner), "a frame inside the window isn't taken for it")
    env.Baganator_CategoryViewBackpackViewFrameblizzard = nil
    -- its choice window: the cheapest you carry enough of is picked
    local picked
    local opts = {
        { text = "20 dreamfoil", pick = function() picked = "Dreamfoil" end },
        { text = "20 mountain silversage", pick = function() picked = "Silversage" end },
        { text = "20 plaguebloom", pick = function() picked = "Plaguebloom" end },
        { text = "20 icecap", pick = function() picked = "Icecap" end },
    }
    check(CR.Answer(opts) and picked == "Silversage", "the window is answered with the cheapest bundle you carry (" .. tostring(picked) .. ")")
    picked = nil
    check(not CR.Answer(opts) and picked == nil, "only once per crate")
    -- the game's player choice window
    Server:Advance(1)
    CR.filling = nil
    b.secure:GetScript("PreClick")(b.secure)
    local sent
    rawset(env, "C_PlayerChoice", { GetCurrentPlayerChoiceInfo = function() return { options = {
        { header = "20 Dreamfoil", buttons = { { id = 11, text = "Choose" } } },
        { header = "20 Mountain Silversage", buttons = { { id = 12, text = "Choose" } } } } } end,
        SendPlayerChoiceResponse = function(id) sent = id end })
    Server.fire(alice, "PLAYER_CHOICE_UPDATE")
    check(sent == 12, "the game's choice window gets the cheapest option (" .. tostring(sent) .. ")")
    -- nothing left to fill
    counts = {}
    env.GetItemCount = function() return 0 end
    check(CR.RefreshFill() == 0 and b.count:GetText() == "", "with nothing to fill the count goes")
    Server:Advance(1)
    b.secure:GetScript("PreClick")(b.secure)
    check(b.secure:GetAttribute("type") == nil, "and a click does nothing")
    rawset(env, "C_PlayerChoice", nil)
    env.GetItemCount = realCount
    alice.bag = realBag
    CR.filling = nil
    for id, v in pairs(saved) do db.prices[id] = v end
end
