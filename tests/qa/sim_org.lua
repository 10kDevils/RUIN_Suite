-- QA: two people running the RUIN Companion App, in two guilds of one org.
-- Asterion (guild master of RUINOUS) and Brakka (guild master of Ruin Gaming)
-- log in, link their guilds into the org, and use every feature that talks
-- across the org. Each step is done by one of them the way a player would
-- (or as close as the simulated client allows), and checked on the other's
-- screen. Prints "ok"/"FAIL" per check; with an output folder, writes
-- sim-org.json (one finding per failed check) for report.py.
--
--   texlua qa/run51.lua qa/sim_org.lua [outdir]
local here = (arg[0]:match("^(.*)/") or ".") .. "/.."
local OUT = arg[1]
arg[0], arg[1] = here .. "/sim_org.lua", nil       -- the harness reads arg[1] as the RUIN_Core folder
dofile(here .. "/harness.lua")

local pass, results, section = 0, {}, "setup"
local function check(cond, label)
    results[#results + 1] = { section = section, label = label, ok = cond and true or false }
    if cond then pass = pass + 1; print("  ok   " .. label) else print("  FAIL " .. label) end
end
local function errorsSoFar()
    for _, e in ipairs(Server.errors) do
        print("       " .. e)
        results[#results + 1] = { section = section, label = "Lua error: " .. tostring(e):sub(1, 200), ok = false }
    end
    Server.errors = {}
end
local function chatHas(c, needle)
    for _, line in ipairs(c.chat) do if line:find(needle, 1, true) then return true end end
    return false
end
local function step(name) errorsSoFar(); section = name; print(name) end
local function wait(s) Server:Advance(s or 5) end

local MODULES = { "RUIN_Finder", "RUIN_Pathfinder", "RUIN_Codex", "RUIN_Exchange", "RUIN_Muster", "RUIN_Warfront" }
local A_GUID, B_GUID = "Player-1-00000011", "Player-1-00000012"
Server.guilds["RUINOUS"] = { { name = "Asterion Sumarr", rank = 0, guid = A_GUID } }
Server.guilds["Ruin Gaming"] = { { name = "Brakka Ironhide", rank = 0, guid = B_GUID } }
local A = Server:NewClient({ name = "Asterion Sumarr", guid = A_GUID, guild = "RUINOUS", rank = 0, modules = MODULES })
local B = Server:NewClient({ name = "Brakka Ironhide", guid = B_GUID, guild = "Ruin Gaming", rank = 0, modules = MODULES })
local function mod(c, name) return c.env.RUIN_API:GetModule(name) end

---------------------------------------------------------------------------
step("1. Logging in and linking the guilds")
---------------------------------------------------------------------------
wait(10)
Server:Slash(A, "key create RUIN")
Server:Slash(A, "key addguild Ruin Gaming, 1, RG")
A.ns.Org:SendFullKey("Brakka Ironhide")
wait(20)
local box = B.env.RUIN_ConfirmDialog
check(box and box.onAccept ~= nil, "Brakka is asked to join the org")
if box and box.onAccept then box.onAccept() end
wait(90)
check(A.ns.Comms:IsJoined("ORG") and B.ns.Comms:IsJoined("ORG"), "both are on the org channel")
check(A.ns.Comms:IsJoined("OFFICERS") and B.ns.Comms:IsJoined("OFFICERS"), "both guild masters are on the officer channel")
local online = A.env.RUIN_API:GetOnlineMembers()
check(#online == 2, "Asterion sees 2 RUIN members online (" .. #online .. ")")
check(A.ns.Presence:IsOrgPeer("Brakka Ironhide") and B.ns.Presence:IsOrgPeer("Asterion Sumarr"), "each knows the other as an org member")

---------------------------------------------------------------------------
step("2. Guild chat across the org")
---------------------------------------------------------------------------
Server:GuildSay("RUINOUS", { name = "Asterion Sumarr", guid = A_GUID }, "Ony tonight, bring fire res")
Server:GuildSay("Ruin Gaming", { name = "Brakka Ironhide", guid = B_GUID }, "count me in")
wait(3)
check(chatHas(B, "Ony tonight, bring fire res") and chatHas(B, "RUINOUS"), "Brakka sees Asterion's guild line, tagged RUINOUS")
check(chatHas(A, "count me in"), "Asterion sees Brakka's reply")
Server:GuildSay("RUINOUS", { name = "Asterion Sumarr", guid = A_GUID }, "officers: loot rules", true)
wait(30)
check(chatHas(B, "officers: loot rules"), "officer chat crosses the guilds")

---------------------------------------------------------------------------
step("3. Org roster and Census")
---------------------------------------------------------------------------
A.ns.OrgRoster:AskMissing()
B.ns.OrgRoster:AskMissing()
wait(30)
local function inRoster(c, name)
    for _, m in ipairs(c.ns.OrgRoster:Members()) do if m.name and m.name:find(name, 1, true) then return m end end
end
local bm = inRoster(A, "Brakka")
check(bm ~= nil and bm.guild == "Ruin Gaming", "Brakka is on Asterion's org roster, in Ruin Gaming")
check(inRoster(B, "Asterion") ~= nil, "and Asterion on Brakka's")
local totals = A.ns.Census and A.ns.Census:Totals()
check(totals and (totals.guilds or 0) >= 2, "the Census counts both guilds (" .. tostring(totals and totals.guilds) .. ")")
A.env.RUIN_API:OpenTab("Guild")

---------------------------------------------------------------------------
step("4. Muster: a raid, sign-ups and readiness")
---------------------------------------------------------------------------
local muA, muB = mod(A, "Muster"), mod(B, "Muster")
local ev = muA:Create("Onyxia's Lair", A.env.GetServerTime() + 20 * 3600, { kind = "Raid", desc = "Fire res", size = "40" })
wait(5)
local evB = ev and B.env.RUIN_MusterDB.events[ev.id]
check(evB ~= nil and evB.title == "Onyxia's Lair", "Brakka sees Asterion's raid")
if ev then muB:SignUp(ev.id, "T") end
wait(5)
local s = ev and A.env.RUIN_MusterDB.events[ev.id].signups[B_GUID]
check(s and s.role == "T", "Asterion sees Brakka signed up as tank")
B.mns.RUIN_Muster.Raids.Send(true)
wait(15)
check(A.mns.RUIN_Muster.Raids.Of("Brakka Ironhide") ~= nil, "Asterion sees Brakka's readiness")
if ev then
    local rows, sum = A.mns.RUIN_Muster.Raids.Rows(A.env.RUIN_MusterDB.events[ev.id])
    check(sum.n == 1 and sum.T == 1 and rows[1].r ~= nil, "the raid's Readiness lists Brakka with his")
end

---------------------------------------------------------------------------
step("5. Warfront: Most Wanted and Kill on Sight")
---------------------------------------------------------------------------
local wfA, wfB = mod(A, "Warfront"), mod(B, "Warfront")
local t = B.env.GetServerTime()
local death = { k = "Gankmaster", kg = "Horde Scum", v = "Brakka Ironhide", vg = "Ruin Gaming", z = "Badlands", t = t }
B.mns.RUIN_Warfront.Wanted.AddDeath(death, "Brakka Ironhide")
wfB:Send("WANTED", death, "ORG")
A.mns.RUIN_Warfront.Wanted.AddKill({ k = "Asterion Sumarr", v = "Gankmaster", z = "Badlands", t = t + 60 }, "Asterion Sumarr")
wfA:Send("SLAY", { v = "Gankmaster", z = "Badlands", t = t + 60 }, "ORG")
wait(5)
local mwA = A.mns.RUIN_Warfront.Wanted.MostWanted(false)
check(mwA[1] and mwA[1].name == "Gankmaster", "Brakka's killer is on Asterion's Most Wanted")
local slB = B.mns.RUIN_Warfront.Wanted.Slayers()
check(slB[1] and slB[1].name:find("Asterion", 1, true), "Asterion's revenge kill is on Brakka's Slayers")
-- Brakka was offline for a kill: he catches up at login
B.env.RUIN_WarfrontDB.wanted.kills = {}
wfB:Send("ASK", {}, "ORG")
wait(25)
local kills = B.env.RUIN_WarfrontDB.wanted.kills
check(#kills >= 1, "logging back in, Brakka catches up on the org's kills")
-- Kill on Sight: org-wide reaches the other guild, guild-only doesn't
A.env.RUIN_WarfrontDB.practice = false
local K = A.mns.RUIN_Warfront.KoS
K.Add("Gankmaster", "P", "camps the flight path")
K.Add("Stabby", "P", "RUINOUS business", true)
wait(5)
local KB = B.mns.RUIN_Warfront.KoS
local g = KB.Match("Gankmaster")
check(g and g.why == "camps the flight path" and tostring(g.by):find("Asterion", 1, true), "Asterion's Kill on Sight entry reaches Brakka, with why")
check(KB.Match("Stabby") == nil, "a guild-only entry stays in Asterion's guild")
B.env.RUIN_WarfrontDB.kos.list = {}
wfB:Send("ASK", {}, "ORG")
wait(25)
check(KB.Match("Gankmaster") ~= nil, "logging back in, Brakka catches up on Kill on Sight")
local ge = KB.Match("Gankmaster")
KB.Remove(ge.id)
wait(5)
check(K.Match("Gankmaster") == nil, "Brakka, an officer, takes it off for everyone")

---------------------------------------------------------------------------
step("6. Finder: the Board and Flags")
---------------------------------------------------------------------------
local fiA = mod(A, "Finder")
local listed = fiA:QuickList("Dungeon", "Upper Blackrock Spire", 1, 1, 3)
wait(5)
local entry = mod(B, "Finder").BoardEntry(A_GUID)
check(listed ~= false and entry and entry.a == "Dungeon", "Brakka sees Asterion's group on the Board")
A.mns.RUIN_Finder.Flags.Add("Lootgoblin", "ninja", "rolled need on everything")
wait(5)
local fl = B.mns.RUIN_Finder.Flags.Of("Lootgoblin")
check(fl ~= nil, "Asterion's Ninja flag reaches Brakka")

---------------------------------------------------------------------------
step("7. Exchange: shared prices")
---------------------------------------------------------------------------
mod(A, "Exchange"):OnPrices({ t = A.env.GetServerTime(), l = { 14047, 2400 } }, "Asterion Sumarr")
A.env.RUIN_ExchangeDB.prices[14047] = { p = 2400, t = A.env.GetServerTime(), by = "Asterion Sumarr" }
mod(A, "Exchange"):Send("PRICES", { t = A.env.GetServerTime(), l = { 14047, 2400 } }, "ORG")
wait(10)
local bp = B.env.RUIN_ExchangeDB.prices[14047]
check(bp and bp.p == 2400, "a price Asterion saw is on Brakka's tooltips (Runecloth 24s)")

---------------------------------------------------------------------------
step("8. Codex: boss kills and wishlists")
---------------------------------------------------------------------------
local before = (B.env.RUIN_CodexDB.kills["Blackrock Depths"] or {})["Emperor Dagran Thaurissan"] or 0
mod(A, "Codex"):Send("KILL", { i = "Blackrock Depths", b = "Emperor Dagran Thaurissan" }, "ORG")
wait(5)
local after = (B.env.RUIN_CodexDB.kills["Blackrock Depths"] or {})["Emperor Dagran Thaurissan"] or 0
check(after == before + 1, "Asterion's boss kill counts on Brakka's Journal")
local wlA = A.mns.RUIN_Codex.Wishlist
wlA.Add({ w = { 17078, 1 }, h = {}, c = "PRIEST" }, "Asterion Sumarr")
mod(A, "Codex"):Send("WISH", { w = { 17078, 1 }, h = {}, c = "PRIEST" }, "ORG")
wait(10)
local want = B.mns.RUIN_Codex.Wishlist.For(17078)
check(want[1] and want[1].name:find("Asterion", 1, true), "Asterion's wishlist reaches Brakka")

---------------------------------------------------------------------------
step("9. Pathfinder: quests across the org and in a party")
---------------------------------------------------------------------------
mod(A, "Pathfinder"):Send("QSTAT", { g = A_GUID, l = "5065,5066", d = "", lv = 60 }, "ORG")
wait(10)
local has = mod(B, "Pathfinder"):WhoHas(5065)
check(has and #has >= 1, "Brakka sees who in RUIN has a quest")
-- the two group up
for _, pair in ipairs({ { A, B }, { B, A } }) do
    local c, o = pair[1], pair[2]
    c.partyOf = "sim"
    c.saved = { c.env.IsInGroup, c.env.UnitExists, c.env.UnitName, c.env.GetNumGroupMembers, c.env.IsInRaid, c.mns.RUIN_Pathfinder.QB.Log }
    local real = c.env.UnitName
    c.env.IsInGroup = function() return true end
    c.env.IsInRaid = function() return false end
    c.env.GetNumGroupMembers = function() return 2 end
    c.env.UnitExists = function(u) return u == "party1" or u == "player" end
    c.env.UnitName = function(u) if u == "party1" then return o.name end return real(u) end
end
A.mns.RUIN_Pathfinder.QB.Log = function() return { { id = 5065, ready = false } } end
B.mns.RUIN_Pathfinder.QB.Log = function() return { { id = 5065, ready = true } } end
B.mns.RUIN_Pathfinder.Group.Send(true)
wait(10)
local sum = A.mns.RUIN_Pathfinder.Group.Summary()
check(sum.shared[1] and sum.shared[1].id == 5065, "in a party, Asterion sees the quest they share and Brakka's progress")
for _, c in ipairs({ A, B }) do
    local v = c.saved
    c.env.IsInGroup, c.env.UnitExists, c.env.UnitName, c.env.GetNumGroupMembers, c.env.IsInRaid, c.mns.RUIN_Pathfinder.QB.Log = v[1], v[2], v[3], v[4], v[5], v[6]
    c.partyOf = nil
end

---------------------------------------------------------------------------
step("10. Officers: a newcomer")
---------------------------------------------------------------------------
local wf = A.ns.Welcome.frame
wf:GetScript("OnEvent")(wf, "CHAT_MSG_SYSTEM", "Freshman Fred has joined the guild.")
wait(5)
check(B.env.RUIN_DB.newcomers and B.env.RUIN_DB.newcomers["freshman fred"] ~= nil, "Brakka (an officer) gets RUINOUS's newcomer on his checklist")
B.ns.Welcome.SetIntroduced("Freshman Fred", true)
wait(5)
check(A.env.RUIN_DB.newcomers["freshman fred"].intro == true, "Brakka ticking Introduced shows for Asterion")

---------------------------------------------------------------------------
step("11. Every page opens for both")
---------------------------------------------------------------------------
for _, c in ipairs({ A, B }) do
    for _, page in ipairs({ "Guild", "Finder", "Muster", "Pathfinder", "Codex", "Exchange" }) do
        c.env.RUIN_API:OpenTab(page)
        for _, st in ipairs(c.subtabs) do
            for j = 1, #st.buttons do st:Select(j) end
            st:Select(1)
        end
    end
end
check(true, "pages and sub-tabs opened")
errorsSoFar()

---------------------------------------------------------------------------
local fails = 0
for _, r in ipairs(results) do if not r.ok then fails = fails + 1 end end
print(("%d passed, %d failed, %d addon messages sent"):format(pass, fails, Server.sent or 0))
if OUT then
    -- one finding per failed check, like explore-findings.jsonl (report.py reads both)
    local f = io.open(OUT .. "/sim-org-findings.jsonl", "w")
    if f then
        local function q(v) return ("%q"):format(v):gsub("\\\n", "\\n") end
        for _, r in ipairs(results) do
            if not r.ok then
                local id = "S-" .. string.format("%08x", (function(str) local h = 5381 for i = 1, #str do h = (h * 33 + str:byte(i)) % 4294967296 end return h end)(r.section .. "|" .. r.label))
                f:write(('{"id":%s,"kind":"org-link","severity":"high","message":%s,"count":1,"where":[%s]}\n'):format(q(id), q(r.label), q(r.section)))
            end
        end
        f:close()
    end
end
os.exit(fails == 0 and 0 or 1)
