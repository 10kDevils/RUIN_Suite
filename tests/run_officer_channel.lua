-- Core: the officer channel reaches every officer, even when the traffic is
-- heavy: a key that carries it is never cut off halfway (Comms), and one that
-- arrives after a newer edit still hands it over (OrgKey).
local alice, cara, check, errorsSoFar = T.alice, T.cara, T.check, T.errorsSoFar
local Server = Server

print("Core: the officer channel gets through")
do
    local A, C = alice.ns.Org, cara.ns.Org
    for _ = 1, 30 do
        Server:Advance(1)
        if C:Get().oc and A:Get().oc and C:Get().oc.n == A:Get().oc.n and C:Rev() == A:Rev() then break end
    end
    check(C:Get().oc and C:Get().oc.n == A:Get().oc.n, "before: Cara has the officer channel")

    -- the key with the channel (rev N), then a newer edit (rev N+1) whose member copy comes first
    local old = alice.ns.DeepCopy(A:Get())
    check(A:SetBlockWords({ "chanword" }), "Alice edits the key")
    Server:Advance(20)
    check(C:Rev() == A:Rev(), "and Cara takes the edit")
    local ck = C:Get()
    local saved = ck.oc
    ck.oc = nil                    -- as if the member copy came and the officer channel's whisper didn't yet
    alice.ns.Comms:Send("ORGKEY", { k = old }, "PEER", "Cara Cole", alice.ns.Comms.PRIORITY.ALERT)
    for _ = 1, 30 do
        Server:Advance(1)
        if C:Get().oc then break end
    end
    check(C:Get().oc and C:Get().oc.n == saved.n, "the older key still hands Cara the officer channel")
    check(C:Rev() == A:Rev() and C:Get().bw and C:Get().bw[1] == "chanword", "and keeps the newer edit")

    -- an older key naming another officer channel than the current key's is no use
    local wrong = alice.ns.DeepCopy(old)
    wrong.oc = { n = "ruinnotreal0000", p = "nope" }
    C:Get().oc = nil
    alice.ns.Comms:Send("ORGKEY", { k = wrong }, "PEER", "Cara Cole", alice.ns.Comms.PRIORITY.ALERT)
    Server:Advance(15)
    check(C:Get().oc == nil, "a channel the current key doesn't name isn't taken")
    C:Get().oc = saved
    cara.ns.Org:ApplyChannels()

    -- heavy traffic: a long message whose first parts went out goes out whole,
    -- even past the minute anything waits in the queue
    local Comms = alice.ns.Comms
    local got = {}
    cara.ns.Comms:Register("WFTESTLONG", function(d) got[#got + 1] = d end)
    local big = {}
    for i = 1, 400 do big[i] = ("filler%04d"):format(i) end
    local busy = 0
    for i = 1, 54 do                -- a backlog ahead of it: about a minute
        if Comms:Send("WFTESTFILL", { i = i, pad = ("x"):rep(200) }, "PEER", "Cara Cole", Comms.PRIORITY.ALERT) then busy = busy + 1 end
    end
    local parts, tap = 0, Server.tap
    Server.tap = function(c, prefix, text, ...)
        if c == alice and tostring(text):find("WFTESTLONG", 1, true) then parts = parts + 1 end
        if tap then tap(c, prefix, text, ...) end
    end
    check(Comms:Send("WFTESTLONG", { list = big }, "PEER", "Cara Cole", Comms.PRIORITY.ALERT), "a long message queued behind " .. busy .. " others")
    Server:Advance(400)
    Server.tap = tap
    check(parts == 0 or #got == 1, "once its first part goes out, it all arrives (" .. parts .. " parts sent, " .. #got .. " received)")
    errorsSoFar("officer channel")
end
