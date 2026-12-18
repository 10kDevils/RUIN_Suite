-- Warfront (Most Wanted moved from Muster): Most Wanted catches up. A member who was away gets the org's kills
-- and deaths from the last week when they connect, not just their own.
local alice, cara, eve, check, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.errorsSoFar
local Server = Server

print("Warfront: Most Wanted catches up on the org's kills and deaths")
do
    local AW, CW = alice.mns.RUIN_Warfront.Wanted, cara.mns.RUIN_Warfront.Wanted
    local now = alice.env.GetServerTime()
    -- what the org saw while Cara was away (an hour and a day ago)
    AW.AddKill({ k = "Alice Ash", v = "Rogueface", z = "Ashenvale", t = now - 3600 }, "Alice Ash")
    AW.AddDeath({ k = "Stabbsy", v = "Eve Ember", z = "Hillsbrad", t = now - 86400 }, "Eve Ember")
    eve.mns.RUIN_Warfront.Wanted.AddDeath({ k = "Stabbsy", v = "Eve Ember", z = "Hillsbrad", t = now - 86400 }, "Eve Ember")
    eve.mns.RUIN_Warfront.Wanted.AddKill({ k = "Eve Ember", v = "Sneakpeek", z = "Arathi", t = now - 7200 }, "Eve Ember")
    -- Cara saw none of it
    local cdb = cara.env.RUIN_WarfrontDB
    cdb.wanted = nil
    -- (an earlier test's catch-up share can still be waiting its turn: wait
    -- for both kills, up to 40 s, then let the rest settle)
    Server:Advance(10)
    cara.env.RUIN_API:GetModule("Warfront"):Send("ASK", {}, "ORG")
    local function has(list, k, v)
        for _, e in ipairs(list) do if e.k == k and e.v == v then return true end end
        return false
    end
    for _ = 1, 40 do
        Server:Advance(1)
        local k = (cdb.wanted or {}).kills or {}
        if has(k, "Alice Ash", "Rogueface") and has(k, "Eve Ember", "Sneakpeek") then break end
    end
    Server:Advance(20)
    local w = cdb.wanted or {}
    check(has(w.kills or {}, "Alice Ash", "Rogueface") and has(w.kills or {}, "Eve Ember", "Sneakpeek"), "Cara gets the org's kills from while she was away")
    check(has(w.deaths or {}, "Stabbsy", "Eve Ember"), "and its deaths")
    local n = 0
    for _, e in ipairs(w.deaths or {}) do if e.k == "Stabbsy" then n = n + 1 end end
    check(n == 1, "a death sent by the victim and passed on by others counts once")
    check(CW.Slayers()[1] ~= nil and #CW.Slayers() >= 2, "both slayers are on her Slayers list")
    -- passing on a kill for someone outside the org is turned away
    local before = #(cdb.wanted.kills)
    -- (sent the way an older Muster sends them: still understood)
    local M = alice.env.RUIN_API:GetModule("Muster")
    M:Send("SLAY", { k = "Random Stranger", v = "Someone", t = now - 60, r = 1 }, "ORG")
    Server:Advance(3)
    check(#cdb.wanted.kills == before, "a passed-on kill by someone outside the org is ignored")
    -- an own kill can't be claimed for another member
    M:Send("SLAY", { k = "Eve Ember", v = "Fakeface", t = now - 30 }, "ORG")
    Server:Advance(3)
    check(has(cdb.wanted.kills, "Alice Ash", "Fakeface") and not has(cdb.wanted.kills, "Eve Ember", "Fakeface"), "a live kill is always the sender's own")
    errorsSoFar("Most Wanted catch-up")
end
