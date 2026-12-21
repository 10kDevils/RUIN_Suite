-- Raid readiness, loot wishlists, selling with profit, the weekly recap,
-- group quest sync and the welcome for new members.
local alice, cara, eve, check, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.errorsSoFar
local Server = Server
local DEC_9 = 1796828400

---------------------------------------------------------------------------
print("Muster: raid readiness")
do
    local env = alice.env
    local RD = alice.mns.RUIN_Muster.Raids
    local saved = { env.C_QuestLog, env.UnitResistance, env.C_Container, env.GetItemInfoInstant, env.C_Item }
    env.C_QuestLog = setmetatable({ IsQuestFlaggedCompleted = function(id) return id == 6502 end }, { __index = saved[1] })
    env.UnitResistance = function(_, i) if i == 2 then return 0, 64 end return 0, 0 end
    env.C_Container = setmetatable({
        GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
        GetContainerItemInfo = function(bag, slot) return ({ { itemID = 13457, stackCount = 5 }, { itemID = 2589, stackCount = 20 }, { itemID = 13512, stackCount = 2 } })[slot] end,
    }, { __index = saved[3] })
    env.C_Item = setmetatable({ GetItemInfoInstant = function(id)
        if id == 13457 then return id, "Consumable", "Potion", "", 0, 0, 1 end
        if id == 13512 then return id, "Consumable", "Flask", "", 0, 0, 3 end
        return id, "Trade Goods", "Cloth", "", 0, 7, 5
    end }, { __index = saved[5] })
    local mine = RD.Mine()
    check(mine.o == 1 and mine.f == 64 and mine.k == 7, ("you read as attuned, 64 fire resistance, 7 consumables (%s, %s, %s)"):format(mine.o, mine.f, mine.k))
    RD.Send(true)
    Server:Advance(15)
    local seen = cara.mns.RUIN_Muster.Raids.Of("Alice Ash")
    check(seen and seen.o and seen.f == 64 and seen.k == 7, "the org sees Alice's readiness")
    check(RD.RaidOf({ title = "Onyxia Tuesday" }) == "Onyxia's Lair" and RD.RaidOf({ title = "Hyjal clear" }) == "Hyjal Summit"
        and RD.RaidOf({ title = "Monday ony" }) == "Onyxia's Lair" and RD.RaidOf({ title = "Stratholme" }) == nil, "an event's raid is read from its title")
    -- a raid tomorrow: its sign-ups with readiness, and the day-before reminder
    local mu = env.RUIN_API:GetModule("Muster")
    local ev = mu:Create("Onyxia's Lair", env.GetServerTime() + 20 * 3600, { kind = "Raid" })
    check(ev ~= nil, "a raid event is posted")
    if ev then
        local id = type(ev) == "table" and ev.id or ev
        mu:SignUp(id, "T")
        local MI = alice.mns.RUIN_Muster.MusterInternals or alice.mns.RUIN_Muster.MusterUI
        local evt = env.RUIN_MusterDB.events[id]
        local rows, sum, raid = RD.Rows(evt)
        check(raid == "Onyxia's Lair" and sum.n == 1 and sum.T == 1 and sum.attuned == 1 and rows[1].r and rows[1].r.f == 64,
            "the raid's sign-ups list their readiness: 1 tank, attuned")
        local n = alice.mns.RUIN_Muster.Attendance.CheckReminders()
        check(n == 1 and env.RUIN_MusterDB.reminded[id][1440] == true and not env.RUIN_MusterDB.reminded[id][30], "a day before, the raid's sign-ups get a reminder")
        check(alice.mns.RUIN_Muster.Attendance.CheckReminders() == 0, "once")
        mu:Delete(id)
    end
    env.C_QuestLog, env.UnitResistance, env.C_Container, env.GetItemInfoInstant, env.C_Item = saved[1], saved[2], saved[3], saved[4], saved[5]
    errorsSoFar("raid readiness")
end

---------------------------------------------------------------------------
print("Codex + Muster: raid loot wishlists")
do
    local env = alice.env
    local ns = alice.mns.RUIN_Codex
    local WL, G = ns.Wishlist, ns.Gear
    local realTime, realLevel, realFor, realR60, realWorn = env.GetServerTime, env.UnitLevel, ns.Loot.For, G.Result60, env.GetInventoryItemLink
    local cns = cara.mns.RUIN_Codex
    local cRealTime, cRealFor = cara.env.GetServerTime, cns.Loot.For
    local function fakeFor(real)
        return function(dg)
            if dg.name == "Onyxia's Lair" then return { bosses = { { name = "Onyxia", items = { { id = 17078 }, { id = 18205 } } } }, trash = {} } end
            return real(dg)
        end
    end
    env.GetServerTime = function() return DEC_9 + 3600 end
    cara.env.GetServerTime = function() return DEC_9 + 3600 end
    ns.Releases.Forget(); cns.Releases.Forget()
    ns.Loot.For, cns.Loot.For = fakeFor(realFor), fakeFor(cRealFor)
    -- drop the raid loot each client worked out with the real loot tables
    -- (once Onyxia is open for real, it was already built before the fake)
    local function forget(W)
        for i = 1, 60 do
            local name = debug.getupvalue(W.RaidLoot, i)
            if not name then break end
            if name == "raidCache" then debug.setupvalue(W.RaidLoot, i, nil) end
        end
    end
    forget(WL); forget(cns.Wishlist)
    env.UnitLevel = function() return 60 end
    env.GetInventoryItemLink = function(_, slot) return slot == 2 and "|cffa335ee|Hitem:18205::|h[Eskhandar's Collar]|h|r" or nil end
    local function e(id) return { id = id, link = "item:" .. id, score = 1 } end
    local res = { slots = { [1] = e(1), choices = { [1] = { e(1), e(17078), e(3) }, [2] = { e(18205) } } } }
    G.Result60 = function() return res end
    local mine = WL.Mine()
    check(mine.w[1] == 17078 and mine.w[2] == 2 and #mine.w == 2, "your 2nd best head piece drops from Onyxia: it's on your wishlist")
    check(mine.h[1] == 18205, "and the Onyxia neck you wear counts as one you have")
    WL.Send(true)
    Server:Advance(15)
    local want, has = cns.Wishlist.For(17078)
    check(want[1] and want[1].name == "Alice Ash" and want[1].rank == 2, "the org sees Alice wants it (2nd best)")
    local _, has2 = cns.Wishlist.For(18205)
    check(has2[1] and has2[1].name == "Alice Ash", "and that she has the neck")
    local line = cns.Wishlist.TooltipLine(17078)
    check(line and line:find("RUIN wishlist", 1, true) and line:find("2nd", 1, true), "the item's tooltip says who wants it")
    local rows, shown = cara.mns.RUIN_Muster.Raids.WishRows("Onyxia's Lair")
    check(shown == "Onyxia's Lair" and rows[1] and rows[1].boss == "Onyxia" and rows[2] and rows[2].id == 17078, "Muster's Wishlist lists it under Onyxia")
    -- a list sent for someone else is theirs, not the sender's
    check(cns.Wishlist.Of("Alice Ash")[1] == 17078, "each list is the sender's own")
    G.Result60, ns.Loot.For, cns.Loot.For = realR60, realFor, cRealFor
    env.GetServerTime, env.UnitLevel, env.GetInventoryItemLink, cara.env.GetServerTime = realTime, realLevel, realWorn, cRealTime
    ns.Releases.Forget(); cns.Releases.Forget()
    forget(WL); forget(cns.Wishlist)
    errorsSoFar("wishlists")
end

---------------------------------------------------------------------------
print("Exchange: selling with profit in mind")
do
    local env = alice.env
    local X = env.RUIN_API:GetModule("Exchange")
    local P = alice.mns.RUIN_Exchange.Profit
    check(P.BreakEven(1, 10000, 2000) == 10843, "paid 1g, vendor 20s: list at 1g 8s 43c to sell at no loss (" .. tostring(P.BreakEven(1, 10000, 2000)) .. ")")
    check(X.AHNet(10843, 1, 2000) >= 10000 and X.AHNet(10842, 1, 2000) < 10000, "and not a copper less")
    local realExp, realCost = X.ExpectedPrice, X.CraftCost
    X.ExpectedPrice = function(id) return id == 900 and 5000 or nil end
    X.CraftCost = function() return 3000, {} end
    local profit = P.CraftProfit(900, 1, { { 2589, 2 } })
    check(profit == math.floor(5000 * 0.95) - 1 - 3000, "a craft selling for 50s from 30s of reagents makes its profit (" .. tostring(profit) .. ")")
    local text = P.Append("12s/pt", { { 2589, 2 } }, 900, 1)
    check(text:find("12s/pt", 1, true) and text:find("+", 1, true), "the profession row shows the profit next to its price per point")
    X.CraftCost = function() return 9000, {} end
    check(P.Append("12s/pt", { { 2589, 2 } }, 900, 1) == "12s/pt", "a craft at a loss shows nothing extra")
    X.ExpectedPrice, X.CraftCost = realExp, realCost
    errorsSoFar("selling with profit")
end

---------------------------------------------------------------------------
print("Core: the weekly recap")
do
    local ns = alice.ns
    local Rc = ns.Recap
    local realMembers = ns.OrgRoster.Members
    local roster = { { name = "Alice Ash", level = 58, class = "MAGE" }, { name = "Cara Cole", level = 60, class = "PRIEST" }, { name = "Eve Ember", level = 30 } }
    ns.OrgRoster.Members = function() return roster end
    alice.env.RUIN_DB.recap = nil
    check(Rc.Snapshot(Rc.WeekStart() - 7 * 86400), "a picture of the org is kept for the week")
    roster = { { name = "Alice Ash", level = 60, class = "MAGE" }, { name = "Cara Cole", level = 60, class = "PRIEST" }, { name = "Eve Ember", level = 34 },
               { name = "Newby Nu", level = 12 } }
    local r = Rc.Build()
    check(r.gained == 6 and #r.sixties == 1 and r.sixties[1].name == "Alice Ash" and #r.joined == 1 and r.joined[1].name == "Newby Nu",
        "a week later: 6 levels gained, Alice made 60, Newby joined")
    local lines = table.concat(Rc.Lines(r), "\n")
    check(lines:find("6 levels gained", 1, true) and lines:find("New level 60s", 1, true) and lines:find("Newby Nu", 1, true), "the letter says so")
    check(lines:find("Bank", 1, true) and lines:find("Top Slayers", 1, true) and lines:find("Bosses down", 1, true),
        "with the bank (Exchange), Slayers (Warfront) and bosses (Codex)")
    check(Rc.Check() == true and Rc.Check() == false, "it shows once, on the first login of the week")
    ns.OrgRoster.Members = realMembers
    errorsSoFar("weekly recap")
end

---------------------------------------------------------------------------
print("Pathfinder: quests with your group")
do
    local function joinParty(list)
        for _, c in ipairs(list) do
            c.partyOf = "q1"
            c.realUnitName = c.realUnitName or c.env.UnitName
            c.env.IsInGroup = function() return c.partyOf ~= nil end
            c.env.UnitExists = function(u) return u == "party1" and c.partyOf ~= nil or (u == "player") end
            c.env.UnitName = function(u)
                if u == "party1" then for _, o in ipairs(list) do if o ~= c then return o.name end end end
                return c.realUnitName(u)
            end
            c.env.UnitLevel = function() return 20 end
            c.env.GetNumGroupMembers = function() return c.partyOf and 2 or 0 end
            c.env.IsInRaid = function() return false end
        end
    end
    local saved = {}
    for _, c in ipairs({ alice, cara }) do saved[c] = { c.env.IsInGroup, c.env.UnitExists, c.env.UnitName, c.env.UnitLevel, c.mns.RUIN_Pathfinder.QB.Log, c.env.C_QuestLog, c.mns.RUIN_Pathfinder.QB.CanTakeNow, c.env.GetNumGroupMembers, c.env.IsInRaid } end
    joinParty({ alice, cara })
    local logs = { [alice] = { { id = 100, title = "Quest 100", ready = false }, { id = 101, title = "Quest 101", ready = true }, { id = 300, title = "Quest 300", ready = false } }, [cara] = { { id = 100, title = "Quest 100", ready = false }, { id = 101, title = "Quest 101", ready = false }, { id = 200, title = "Quest 200", ready = false } } }
    local objs = { [alice] = { [100] = { { numFulfilled = 3, numRequired = 8 } }, [101] = {} }, [cara] = { [100] = { { numFulfilled = 8, numRequired = 8 } }, [101] = { { numFulfilled = 1, numRequired = 4 } } } }
    for _, c in ipairs({ alice, cara }) do
        local QB = c.mns.RUIN_Pathfinder.QB
        QB.Log = function() return logs[c] end
        QB.CanTakeNow = function(id) return id == 200 end
        c.env.C_QuestLog = setmetatable({ GetQuestObjectives = function(id) return objs[c][id] or {} end,
            GetTitleForQuestID = function(id) return "Quest " .. id end }, { __index = saved[c][6] })
    end
    alice.mns.RUIN_Pathfinder.Group.Send(true)
    cara.mns.RUIN_Pathfinder.Group.Send(true)
    Server:Advance(15)
    local s = alice.mns.RUIN_Pathfinder.Group.Summary()
    local q100
    for _, e in ipairs(s.shared) do if e.id == 100 then q100 = e end end
    local cara100
    for _, w in ipairs(q100 and q100.who or {}) do if w.name == "Cara Cole" then cara100 = w.prog end end
    check(#s.shared == 2 and cara100 == "8/8", "the quests you share, with Cara's progress (" .. tostring(cara100) .. ")")
    check(s.canTake[1] and s.canTake[1].id == 200 and s.canTake[1].from == "Cara Cole", "Cara's quest you could take too")
    check(s.share[1] and s.share[1].id == 300 and s.share[1].missing[1] == "Cara Cole", "and yours worth sharing with her")
    for _, c in ipairs({ alice, cara }) do
        local v = saved[c]
        c.env.IsInGroup, c.env.UnitExists, c.env.UnitName, c.env.UnitLevel = v[1], v[2], v[3], v[4]
        c.mns.RUIN_Pathfinder.QB.Log, c.env.C_QuestLog, c.mns.RUIN_Pathfinder.QB.CanTakeNow = v[5], v[6], v[7]
        c.env.GetNumGroupMembers, c.env.IsInRaid = v[8], v[9]
        c.partyOf = nil
    end
    errorsSoFar("group quests")
end

---------------------------------------------------------------------------
print("Core: welcoming new members")
do
    local W = alice.ns.Welcome
    check(W.JoinedName("Bob Bly has joined the guild.") == "Bob Bly" and W.JoinedName("Bob Bly has left the guild.") == nil, "a join message names the newcomer")
    local f = W.frame
    f:GetScript("OnEvent")(f, "CHAT_MSG_SYSTEM", "Newt Nimble has joined the guild.")
    Server:Advance(3)
    local mine = alice.env.RUIN_DB.newcomers["newt nimble"]
    check(mine and mine.intro == false, "officers get the newcomer on their checklist")
    local theirs = cara.env.RUIN_DB.newcomers and cara.env.RUIN_DB.newcomers["newt nimble"]
    check(theirs ~= nil, "every officer of the org does")
    local hasRUIN, rank, intro = W.Checks(mine)
    check(hasRUIN == false and intro == false, "no RUIN yet, not introduced")
    W.SetIntroduced("Newt Nimble", true)
    Server:Advance(10)
    check(cara.env.RUIN_DB.newcomers["newt nimble"].intro == true, "an officer ticks Introduced for all officers")
    -- the tour
    W.StartTour()
    local i, n = W.TourStep()
    check(i == 1 and n >= 5 and alice.env.RUIN_DB.toured == true, ("the tour starts at page 1 of %d"):format(n))
    W.Next()
    check(select(1, W.TourStep()) == 2, "Next goes on")
    W.EndTour()
    check(select(1, W.TourStep()) == 0, "and Skip ends it")
    errorsSoFar("welcome")
end
