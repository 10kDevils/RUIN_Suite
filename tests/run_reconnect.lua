-- A guild left behind on an older org key (nobody with the new one is online
-- there) finds its way back to the rest of the org by itself.
--   RUIN_OLD_CORE=dir: the members left behind run that copy of RUIN Core
--   lua5.1 run_reconnect.lua
dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local passed, failed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1; print("  ok   " .. what) else failed = failed + 1; print("  FAIL " .. what) end
end
local OLD = os.getenv("RUIN_OLD_CORE"); if OLD == "" then OLD = nil end
local G = { evan = "Player-1-0000F001", sova = "Player-1-00000001", mia = "Player-1-00000002", ned = "Player-1-00000003", xan = "Player-1-00000009" }
Server.guilds["Big Guild"] = { { name = "Sova Light", rank = 0, guid = G.sova }, { name = "Mia Moss", rank = 5, guid = G.mia }, { name = "Ned Nash", rank = 5, guid = G.ned } }
Server.guilds["Small Guild"] = { { name = "Evan Ash", rank = 0, guid = G.evan } }
local function login(name, guid, guild, rank, db, core)
    local c = Server:NewClient({ name = name, guid = guid, guild = guild, rank = rank, db = db, coreDir = core })
    c.ns.MIN_SUPPORTED = c.ns.CRYPTO_VERSION     -- the org runs encrypted
    return c
end
local function connected(a, b) return a.ns.Presence:OrgPeerByName(b.name) ~= nil and b.ns.Presence:OrgPeerByName(a.name) ~= nil end
local function roster(c) return c.ns.db.orgRosters and c.ns.db.orgRosters.guilds["Big Guild"] end

local evan = login("Evan Ash", G.evan, "Small Guild", 0)
local sova = login("Sova Light", G.sova, "Big Guild", 0)
Server:Advance(10)
Server:Slash(evan, "key create RUIN")
Server:Slash(evan, "key addguild Big Guild, 1, Big")
evan.ns.Org:SendFullKey("Sova Light")
Server:Advance(20)
sova.env.RUIN_ConfirmDialog.onAccept()
local mia = login("Mia Moss", G.mia, "Big Guild", 5, nil, OLD)
local ned = login("Ned Nash", G.ned, "Big Guild", 5, nil, OLD)
Server:Advance(400)
check(connected(evan, mia) and connected(evan, ned) and roster(evan), "everyone is connected at first")
check(evan.ns.Org:Encrypted(), "and the org runs encrypted")

print("The whole guild was offline when the org got a new key")
Server:Logout(sova); Server:Logout(mia); Server:Logout(ned)
Server:Advance(600)
evan.ns.Org:ChooseNewKey(nil)
Server:Advance(60)
local oldRev = mia.ns.Org:Rev()
mia = login("Mia Moss", G.mia, "Big Guild", 5, mia.ns.db, OLD)
Server:Advance(5)
check(mia.ns.Org:Rev() == oldRev and oldRev < evan.ns.Org:Rev(), "a member logs in with the older key")
ned = login("Ned Nash", G.ned, "Big Guild", 5, ned.ns.db, OLD)
Server:Advance(420)
check(mia.ns.Org:Rev() == evan.ns.Org:Rev(), "they get the new key within a few minutes")
check(connected(evan, mia), "and are connected again")
check(connected(evan, ned), "so is their guildmate")
for _, c in ipairs({ evan, mia, ned }) do
    local n = 0
    for _, l in ipairs(c.chat) do if tostring(l):find("runs RUIN", 1, true) then n = n + 1 end end
    check(n == 0, "no version lines in " .. c.name .. "'s chat")
end

print("They were offline for days, and so was the roster")
Server:Logout(mia); Server:Logout(ned)
Server:Advance(600)
for _, s in pairs({ roster(evan) }) do s.t = s.t - 4 * 86400; if s.f then s.f = s.f - 4 * 86400 end end
evan.ns.Org:RotateDataKey()
Server:Advance(30)
mia = login("Mia Moss", G.mia, "Big Guild", 5, mia.ns.db, OLD)
Server:Advance(420)
check(mia.ns.Org:DataKey() ~= nil and connected(evan, mia), "a roster copy four days old still vouches for them")

print("Who gets nothing")
Server:Logout(mia)
Server:Advance(600)
local xdb = mia.ns.DeepCopy and mia.ns.DeepCopy(mia.ns.db)
table.remove(Server.guilds["Big Guild"], 2)
for i, m in ipairs(roster(evan).members) do if m.name == "Mia Moss" then table.remove(roster(evan).members, i) break end end
evan.ns.Org:ChooseNewKey(nil)
Server:Advance(60)
mia = login("Mia Moss", G.mia, nil, nil, xdb, OLD)
Server:Advance(900)
check(mia.ns.Org:Rev() < evan.ns.Org:Rev(), "someone no longer on the guild's roster isn't sent the new key")

print("A member who never had the org key, and no guild master online")
local RANK6 = "Player-1-0000F006"
table.insert(Server.guilds["Big Guild"], { name = "Asta Ash", rank = 6, guid = RANK6 })
local zed = login("Zed Zane", "Player-1-00000008", "Big Guild", 8, nil, OLD)
table.insert(Server.guilds["Big Guild"], { name = "Zed Zane", rank = 8, guid = "Player-1-00000008" })
Server:Advance(120)
check(zed.ns.Org:Get() == nil, "has no key")
Server:Logout(evan)
local asta = login("Asta Ash", RANK6, "Big Guild", 6, evan.ns.db)      -- the admin's low-ranked character
Server:Advance(90)
local d = zed.env.RUIN_ConfirmDialog
check(zed.ns.Org:Get() == nil and d and d.onAccept, "is asked, not signed up without a word")
local offers = 0
Server.tap = function(c, _, text, ct) if c == asta and ct == "WHISPER" and text:find("FULLKEY", 1, true) then offers = offers + 1 end end
Server:Advance(600)
Server.tap = nil
check(offers == 0, "and only once")
if d and d.onAccept then d.onAccept() end
Server:Advance(90)
check(zed.ns.Org:Rev() == asta.ns.Org:Rev() and not zed.ns.Org:HasOfficerPart(), "gets the member key on a yes")
check(zed.ns.Org:DataKey() ~= nil and connected(asta, zed), "and is connected")
Server:Logout(asta)
evan = login("Evan Ash", G.evan, "Small Guild", 0, asta.ns.db)
Server:Advance(200)
check(connected(evan, zed), "also with the other guild")

print("A channel the game isn't ready to send on")
local real, fails = evan.env.C_ChatInfo.SendAddonMessage, 0
evan.env.C_ChatInfo.SendAddonMessage = function(p, t, ct, tg) if ct == "CHANNEL" and fails < 2 then fails = fails + 1; return 7 end return real(p, t, ct, tg) end
local seen = 0
Server.tap = function(c, _, _, ct) if c == evan and ct == "CHANNEL" then seen = seen + 1 end end
evan.ns.Presence:SendOrgHello(false)
Server:Advance(15)
Server.tap = nil
check(fails == 2 and seen >= 1, "the message goes out a moment later instead of being lost")

check(#Server.errors == 0, "no Lua errors")
for _, e in ipairs(Server.errors) do print("       " .. e) end
print(("\n%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
