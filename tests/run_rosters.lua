-- Sharing a big guild's roster (1000 members) with the rest of the org at the
-- pace the game allows: pages kept as they arrive, then only what changed.
--   lua5.1 run_rosters.lua
dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local passed, failed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1; print("  ok   " .. what) else failed = failed + 1; print("  FAIL " .. what) end
end

local N = 990
local big = { { name = "Sova Light", rank = 0, guid = "Player-1-00000001" } }
for i = 2, N do
    big[i] = { name = ("Member%04d Vale"):format((i * 7919) % 10000), rank = 3 + i % 5, guid = ("Player-1-%08X"):format(i + 100), level = 60,
               zone = "Winterspring", note = "alt of someone", online = i % 10 == 0 }
end
Server.guilds["Big Guild"] = big
Server.guilds["Small Guild"] = { { name = "Evan Ash", rank = 0, guid = "Player-1-0000F001" }, { name = "Lena Late", rank = 3, guid = "Player-1-0000F002" } }
local sova = Server:NewClient({ name = "Sova Light", guid = "Player-1-00000001", guild = "Big Guild", rank = 0 })
local evan = Server:NewClient({ name = "Evan Ash", guid = "Player-1-0000F001", guild = "Small Guild", rank = 0 })
Server:Advance(10)
Server:Slash(sova, "key create RUIN")
Server:Slash(sova, "key addguild Small Guild, 1, Small")
sova.ns.Org:SendFullKey("Evan Ash")
Server:Advance(20)
evan.env.RUIN_ConfirmDialog.onAccept()

local function copy(c) local r = c.ns.db.orgRosters; return r and r.guilds["Big Guild"] end
local function find(c, name) for _, m in ipairs(copy(c) and copy(c).members or {}) do if m.name == name then return m end end end
print("A 990-member guild's roster")
Server:Advance(240)
local r = copy(evan)
check(r and #r.members > 200 and r.partial, "shows what has arrived so far (" .. tostring(r and #r.members) .. " after 4 minutes)")
check(evan.ns.Org:VerifyMember("Sova Light") ~= false, "nobody is taken for a stranger over a roster that's still arriving")
-- someone who logs in halfway gets the rest of it, then what they missed
local lena = Server:NewClient({ name = "Lena Late", guid = "Player-1-0000F002", guild = "Small Guild", rank = 3 })
Server:Advance(600)
r = copy(evan)
check(r and #r.members == N and not r.partial and (r.f or 0) > 0, "all of it is there within 15 minutes (" .. tostring(r and #r.members) .. ")")
check(copy(lena) and #copy(lena).members > 100, "a member who logged in halfway has the part sent since (" .. tostring(copy(lena) and #copy(lena).members) .. ")")
Server:Advance(1500)
check(copy(lena) and #copy(lena).members == N and not copy(lena).partial, "and the rest after the next round")

print("After that, only what changed")
local gone = big[500].name
big[7].zone, big[8].online = "Tanaris", true
table.remove(big, 500)
big[#big + 1] = { name = "Nora New", rank = 5, guid = "Player-1-0000EEEE", level = 12 }
local sent = sova.sent
sova.env.C_GuildInfo.GuildRoster()
Server:Advance(400)
check(find(evan, big[7].name).zone == "Tanaris" and find(evan, big[8].name).online, "a member's new zone and state arrive")
check(find(evan, "Nora New") and not find(evan, gone), "so do members who joined and left")
check(sova.sent - sent < 60, "without sending everyone again (" .. (sova.sent - sent) .. " messages)")

print("Who may say what")
local gm
sova.ns.Comms:Send("OROSTER", { gu = "Small Guild", u = 1, m = { "Sova Light\t60\tWARRIOR\t\t0\t\t1\t" } }, "ORG", nil, 1)
Server:Advance(5)
check(not (evan.ns.db.orgRosters.guilds["Small Guild"]), "nobody sends another guild's roster")
-- a stranger who says they're in the guild can't crown a guild master
evan.ns.Presence:SendOrgHello(false)
Server:Advance(3)
lena.ns.Comms:Send("OHELLO", { g = lena.guid, v = lena.ns.VERSION, gu = "Big Guild", kr = 1 }, "ORG", nil, 1)
Server:Advance(3)
lena.ns.Comms:Send("OROSTER", { gu = "Big Guild", u = 1, m = { "Lena Late\t60\tWARRIOR\t\t0\t\t1\t" }, x = { "Sova Light" } }, "ORG", nil, 1)
Server:Advance(3)
for _, m in ipairs(copy(evan).members) do if m.rank == 0 then gm = (gm and gm .. "," or "") .. m.name end end
check(gm == "Sova Light", "a stranger's change can't crown or remove a guild master (" .. tostring(gm) .. ")")

print("Leaders who are away")
big[1].online, big[1].lastOnline = false, { 0, 0, 9, 0 }
sova.env.C_GuildInfo.GuildRoster()
Server:Advance(400)
local away = false
for _, c in ipairs({ sova, evan }) do for _, line in ipairs(c.chat) do if tostring(line):find("has been away", 1, true) then away = true end end end
check(sova.ns.roster[sova.ns.NormalizeName("Sova Light")].lastOnline and not away, "nobody's absence is announced in chat")
big[1].online, big[1].lastOnline = true, nil

print("Your own characters")
sova.ns.db.ownRoster = nil
local k = evan.ns.Org:Get()
evan.ns.db.orgRosters.guilds["Big Guild"] = nil
evan.ns.db.ownRoster = { org = k.org, guild = "Big Guild", t = evan.env.GetServerTime(), lines = { "Sova Light\t60\tWARRIOR\tTanaris\t0\t\t0\t2", "Otto Own\t60\tMAGE\tTanaris\t4\t\t0\t5" } }
evan.ns:Fire("CHANNELS_CHANGED")
Server:Advance(21)
check(find(evan, "Otto Own"), "a guild one of your characters is in is there from this computer, without waiting")

check(#Server.errors == 0, "no Lua errors")
for _, e in ipairs(Server.errors) do print("       " .. e) end
print(("\n%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
