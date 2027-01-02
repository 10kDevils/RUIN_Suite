-- Catching members up: long shares arrive whole, what was taken down stays
-- down when someone who missed it comes back, busy orgs answer together, and
-- names on WoW Forever ("Asterion" / "Asterion Sumarr") are one person.
local alice, cara, eve, check, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.errorsSoFar
local Server = Server
local function now() return alice.env.GetServerTime() end

print("Catch-up: a long share arrives whole")
do
    Server:Advance(300)
    local Comms, got, n = alice.ns.Comms, {}, 0
    cara.ns.Comms:Register("CATCHUP", function(d) if not got[d.i] then got[d.i] = true; n = n + 1 end end)
    for i = 1, 150 do Comms:Send("CATCHUP", { i = i }, "ORG", nil, Comms.PRIORITY.BULK) end
    for i = 1, 150 do Comms:Send("CATCHUP", { i = i }, "ORG", nil, Comms.PRIORITY.BULK) end    -- shared twice
    Server:Advance(65)
    check(n > 0 and n < 150, "after a minute some of 150 entries are there (" .. n .. ")")
    local before = Comms.QueuedBulk()
    check(before <= 150, "and the second share of the same list isn't queued again (" .. before .. " waiting)")
    Server:Advance(240)
    check(n == 150, "every one of the 150 arrives (" .. n .. "): the rest used to be dropped after a minute")
    errorsSoFar("long share")
end

print("Catch-up: a new copy of a waiting message takes the old one's place")
do
    local Comms, got = alice.ns.Comms, {}
    cara.ns.Comms:Register("ONOFF", function(d) got[#got + 1] = d.v end)
    for i = 1, 12 do Comms:Send("CATCHUPFILL", { i = i }, "ORG", nil, Comms.PRIORITY.BULK) end
    for _, v in ipairs({ "off", "on", "off" }) do Comms:Send("ONOFF", { v = v }, "ORG", nil, Comms.PRIORITY.BULK) end
    Server:Advance(60)
    check(got[#got] == "off", "off, on, off ends in off (" .. table.concat(got, ",") .. ")")
    errorsSoFar("replaced copy")
end

print("Catch-up: asks in a big org are answered together")
do
    local P, C = cara.ns.Presence, cara.ns.Comms
    local count = P.OnlineCount
    check(C:AskGap() == 0, "a small org answers at once")
    P.OnlineCount = function() return 100 end
    check(C:AskGap() == 150, "with 100 online, answers are 2.5 minutes apart")
    local asks = 0
    C:Register("TestMod:ASK", function() asks = asks + 1 end)
    local A = alice.ns.Comms
    for _ = 1, 5 do A:Send("TestMod:ASK", {}, "ORG"); Server:Advance(6) end
    check(asks == 1, "five people connecting get one answer now (" .. asks .. ")")
    Server:Advance(170)
    check(asks == 2, "and one more for everyone who came meanwhile (" .. asks .. ")")
    for _ = 1, 3 do A:Send("Finder:ASK", {}, "ORG") end
    P.OnlineCount = count
    errorsSoFar("asks")
end

-- A message can wait behind RUIN's regular ones (one a second goes out, up to
-- ten seconds when several meet): wait until it's there, up to 30 s.
local function await(fn)
    for _ = 1, 30 do Server:Advance(1); if fn() then return end end
end

print("Muster: a deleted event stays deleted, a withdrawn sign-up stays withdrawn")
do
    local MA, MC = alice.env.RUIN_API:GetModule("Muster"), cara.env.RUIN_API:GetModule("Muster")
    local da, dc = alice.env.RUIN_MusterDB, cara.env.RUIN_MusterDB
    local when = alice.env.date("%Y-%m-%d %H:%M", now() + 86400)
    local ev = MA:Create("Ghost Raid", when, { kind = "Raid", calendar = false })
    await(function() return dc.events[ev.id] end)
    check(ev and dc.events[ev.id], "Cara has the event")
    MC:SignUp(ev.id, "H")
    local cg = cara.env.RUIN_API:GetPlayerGUID()
    await(function() return da.events[ev.id].signups[cg] end)
    check(da.events[ev.id].signups[cg], "and signed up")
    -- an officer's older copy, from before she withdrew
    local old = alice.ns.DeepCopy(da.events[ev.id])
    Server:Advance(5)
    MC:SignUp(ev.id, nil)
    await(function() return not da.events[ev.id].signups[cg] end)
    check(not da.events[ev.id].signups[cg], "Cara withdraws")
    MA:Send("EVENT", old, "ORG")
    Server:Advance(5)
    check(not dc.events[ev.id].signups[cg], "an older copy of the event doesn't sign her up again")
    MC:SignUp(ev.id, "M")
    await(function() return da.events[ev.id].signups[cg] end)
    check(da.events[ev.id].signups[cg] and da.events[ev.id].signups[cg].role == "M", "she can sign up again")
    -- deleted while someone was away
    MA:Delete(ev.id)
    await(function() return not dc.events[ev.id] end)
    check(not dc.events[ev.id], "Alice deletes the event")
    MC:Send("EVENT", old, "ORG")          -- Cara's stand-in for an officer who missed it
    MA:Send("EVENT", old, "ORG")
    Server:Advance(5)
    check(not da.events[ev.id] and not dc.events[ev.id], "someone's old copy doesn't bring it back")
    -- and whoever still holds it is told
    Server:Advance(20)                    -- (any word about it from the step before is out)
    dc.deleted = {}
    dc.events[ev.id] = alice.ns.DeepCopy(old)
    MC:Send("EVENT", old, "ORG")
    for _ = 1, 90 do Server:Advance(1); if not dc.events[ev.id] then break end end
    check(not dc.events[ev.id], "whoever missed the deletion hears of it when they share it")
    errorsSoFar("deleted events")
end

print("Nobody deletes what isn't theirs by borrowing its id")
do
    local MA, ME = alice.env.RUIN_API:GetModule("Muster"), eve.env.RUIN_API:GetModule("Muster")
    local da, dc = alice.env.RUIN_MusterDB, cara.env.RUIN_MusterDB
    local at = now() + 2 * 86400
    -- Eve (a member) posts and deletes an event under an id Alice doesn't have yet
    local fake = { id = "realraid1", title = "Fake", kind = "Raid", at = at, by = eve.ns.playerName, bg = eve.guid, signups = {}, t = now() }
    ME:Send("EVENT", fake, "ORG"); Server:Advance(5)
    check(da.events.realraid1 ~= nil, "Eve's event arrives under a borrowed id")
    ME:Send("DELETE", { id = "realraid1" }, "ORG"); Server:Advance(5)
    check(da.events.realraid1 == nil, "and she deletes her own")
    -- the real one, from Cara, still gets through and stays
    local real = { id = "realraid1", title = "The real raid", kind = "Raid", at = at, by = cara.ns.playerName, bg = cara.guid, signups = {}, t = now() }
    dc.events.realraid1, dc.deleted = cara.ns.DeepCopy(real), {}
    cara.env.RUIN_API:GetModule("Muster"):Send("EVENT", real, "ORG"); Server:Advance(25)
    check(da.events.realraid1 and da.events.realraid1.title == "The real raid", "the real event still reaches Alice")
    check(dc.events.realraid1 ~= nil, "and no officer tells Cara it's deleted")
    da.events.realraid1, dc.events.realraid1 = nil, nil
    -- the same with a bounty
    local WA, WC, WE = alice.mns.RUIN_Warfront, cara.mns.RUIN_Warfront, eve.env.RUIN_API:GetModule("Warfront")
    local wa, wc = alice.env.RUIN_WarfrontDB, cara.env.RUIN_WarfrontDB
    local b = { id = "realbounty", target = "Meanie", kind = "Player", reward = "", t = now(), exp = now() + 86400 }
    WE:Send("BOUNTY", b, "ORG"); Server:Advance(5)
    WE:Send("BDEL", { id = "realbounty" }, "ORG"); Server:Advance(5)
    wc.bounties.realbounty = { id = "realbounty", target = "Meanie", kind = "Player", reward = "", t = now(), exp = now() + 86400, by = cara.ns.playerName }
    WC.Bounties.Share(); Server:Advance(40)
    check(wa.bounties.realbounty ~= nil and wc.bounties.realbounty ~= nil, "Cara's real bounty survives Eve's")
    wa.bounties.realbounty, wc.bounties.realbounty = nil, nil
    errorsSoFar("borrowed ids")
end

print("Warfront: a bounty an officer removed stays removed")
do
    local WA, WC = alice.mns.RUIN_Warfront, cara.mns.RUIN_Warfront
    alice.env.RUIN_WarfrontDB.practice, cara.env.RUIN_WarfrontDB.practice = false, false
    local da, dc = alice.env.RUIN_WarfrontDB, cara.env.RUIN_WarfrontDB
    local b = WC.Bounties.Post("Comebackkid", "Player", "5g")
    await(function() return da.bounties[b.id] end)
    check(b and da.bounties[b.id], "Cara's bounty reaches Alice")
    local copy = alice.ns.DeepCopy(b)
    WA.Bounties.Remove(b.id)
    await(function() return not da.bounties[b.id] and not dc.bounties[b.id] end)
    check(not da.bounties[b.id] and not dc.bounties[b.id], "Alice (an officer) takes it down")
    dc.bountiesGone = {}
    dc.bounties[b.id] = copy              -- as if Cara had been offline
    WC.Bounties.Share()
    for _ = 1, 90 do Server:Advance(1); if not dc.bounties[b.id] then break end end
    check(not da.bounties[b.id], "Cara's share doesn't bring it back")
    check(not dc.bounties[b.id], "and Cara hears it's gone")
    errorsSoFar("removed bounty")
end

print("Warfront: several members see the same Kill on Sight player")
do
    local S = eve.mns.RUIN_Warfront.Sightings
    local function kosSeen() local n = 0 for _, e in ipairs(S.Active()) do if e.kind == "kos" and e.name == "Crowdpleaser" then n = n + 1 end end return n end
    local toasts, M = 0, eve.env.RUIN_API:GetModule("Warfront")
    local real = M.Toast
    M.Toast = function(self, text, ...) if tostring(text):find("Crowdpleaser") then toasts = toasts + 1 end return real(self, text, ...) end
    for _, c in ipairs({ alice, cara }) do c.mns.RUIN_Warfront.Sightings.Report("kos", "Crowdpleaser (Rogue 60)", { auto = true, name = "Crowdpleaser" }) end
    Server:Advance(5)
    M.Toast = real
    check(kosSeen() == 1 and toasts == 1, ("two reports are one entry and one alert (%d, %d)"):format(kosSeen(), toasts))
    errorsSoFar("same sighting")
end

print("Warfront: kills nobody could name")
do
    local St = eve.mns.RUIN_Warfront.Stats
    local before = St.Me().kills
    for _ = 1, 10 do St.OnKill(St.UNNAMED) end
    check(St.Me().kills == before + 10, "they count")
    check(St.Me().vs[St.UNNAMED] == nil and not St.Me().ach.nem10, "but aren't one rival, or Nemesis")
    errorsSoFar("unnamed kills")
end

print("Names on WoW Forever: the first word is you too")
do
    local env, UN = cara.env, cara.env.UnitName
    env.UnitName = function(u) if u == "player" then return "Cara" end return UN(u) end
    local WC, dc = cara.mns.RUIN_Warfront, cara.env.RUIN_WarfrontDB
    dc.claims.mine = { id = "mine", b = "x", v = "Somebody", by = "Cara Cole", t = now() }
    WC.Bounties.Confirm("mine")
    check(not dc.claims.mine.confirmed, "Cara can't witness her own bounty claim")
    dc.claims.mine = nil
    local EC, da = cara.env.RUIN_API:GetModule("Exchange"), alice.env.RUIN_ExchangeDB
    EC:Request("Forgotten Potion")
    Server:Advance(5)
    local id
    for k, r in pairs(da.requests) do if tostring(r.item):find("Forgotten") then id = k end end
    check(id ~= nil, "Cara's craft request reaches Alice")
    da.requests[id] = nil                 -- as if Alice had been offline
    EC:OnAsk()
    Server:Advance(30)
    check(da.requests[id] ~= nil, "and is shared again with whoever connects later")
    env.UnitName = UN
    errorsSoFar("forever names")
end
