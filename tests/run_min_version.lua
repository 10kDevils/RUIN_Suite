-- Core: the org's minimum version lists the releases since the org was made.
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar

print("Core: minimum version choices")
do
    local ns = alice.ns
    local Org = ns.Org
    local k = Org:Get()
    if not k then
        check(false, "Alice has an org key")
    else
        local saved = { t = k.t, mv = k.mv, ver = ns.VERSION }
        ns.VERSION = "0.9.5"
        k.t = 1795100000                  -- between 0.8.4 and 0.8.5
        k.mv = "0.7.2"
        local c = table.concat(Org:MinVersionChoices(), ",")
        check(c == "0.7.2,0.8.4,0.8.5,0.8.6,0.8.9,0.8.10,0.9.0,0.9.1,0.9.2,0.9.3,0.9.5",
            "from the release current when the org was made, every release since; the minimum set now stays (" .. c .. ")")
        k.mv = "0.8.9"
        c = table.concat(Org:MinVersionChoices(), ",")
        check(c == "0.8.4,0.8.5,0.8.6,0.8.9,0.8.10,0.9.0,0.9.1,0.9.2,0.9.3,0.9.5", "no duplicates when the minimum is one of them")
        check(not c:find("0.6.0", 1, true) and not c:find("0.7.0", 1, true), "releases from before the org are left out")
        -- a newer release, run here for the first time: noted and listed from now on
        ns.VERSION = "0.9.6"
        alice.env.RUIN_DB.releasesSeen = nil
        c = table.concat(Org:MinVersionChoices(), ",")
        check(c:find("0.9.6", 1, true) and alice.env.RUIN_DB.releasesSeen["0.9.6"] ~= nil, "a new version is kept track of as it comes")
        ns.VERSION = "0.9.5"
        check(not table.concat(Org:MinVersionChoices(), ","):find("0.9.6", 1, true), "but never one newer than you run")
        k.t, k.mv, ns.VERSION = saved.t, saved.mv, saved.ver
        alice.env.RUIN_DB.releasesSeen = nil
    end
    errorsSoFar("minimum version choices")
end
