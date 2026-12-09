-- QA: the org as it really is. The admin plays a low-rank character
-- (Asterion, rank 6 in RUINOUS, whose officers are ranks 0-3); a RUINOUS
-- member and a Ruin Gaming member are online; the data key changes (a member
-- left); someone logs in after the change. Org chat, org warnings, Muster
-- events and the other cross-org features must reach everyone.
--   texlua qa/run51.lua qa/sim_org_live.lua
local here = (arg[0]:match("^(.*)/") or ".") .. "/.."
arg[0], arg[1] = here .. "/sim_org_live.lua", nil
dofile(here .. "/harness.lua")

local pass, fail = 0, 0
local function check(c, label) if c then pass = pass + 1; print("  ok   " .. label) else fail = fail + 1; print("  FAIL " .. label) end end
local function errs() for _, e in ipairs(Server.errors) do print("       " .. e); fail = fail + 1 end; Server.errors = {} end
local function has(c, s) for _, l in ipairs(c.chat) do if l:find(s, 1, true) then return true end end return false end
local function wait(s) Server:Advance(s or 5) end
local MODS = { "RUIN_Finder", "RUIN_Pathfinder", "RUIN_Codex", "RUIN_Exchange", "RUIN_Muster" }

-- the admin makes the org on their guild-master character, then plays an alt
Server.guilds["RUINOUS"] = {
    { name = "Vaxildan Sumarr", rank = 0, guid = "Player-1-00000040" },
    { name = "Asterion Sumarr", rank = 6, guid = "Player-1-00000041" },
    { name = "Cade Corvin", rank = 7, guid = "Player-1-00000042" },
    { name = "Leaver Lee", rank = 7, guid = "Player-1-00000043" },
    { name = "Olga Oak", rank = 2, guid = "Player-1-00000047" },
}
Server.guilds["Ruin Gaming"] = {
    { name = "Brakka Ironhide", rank = 0, guid = "Player-1-00000044" },
    { name = "Dora Dune", rank = 5, guid = "Player-1-00000045" },
    { name = "Finn Frost", rank = 5, guid = "Player-1-00000046" },
}
print("1. Setting up the org")
local V = Server:NewClient({ name = "Vaxildan Sumarr", guid = "Player-1-00000040", guild = "RUINOUS", rank = 0, modules = MODS })
local Bk = Server:NewClient({ name = "Brakka Ironhide", guid = "Player-1-00000044", guild = "Ruin Gaming", rank = 0, modules = MODS })
wait(10)
Server:Slash(V, "key create RUIN")
Server:Slash(V, "key addguild RUINOUS, 3, RUINOUS")
Server:Slash(V, "key addguild Ruin Gaming, 1, RG")
V.ns.Org:SendFullKey("Brakka Ironhide"); wait(20)
local box = Bk.env.RUIN_ConfirmDialog; if box and box.onAccept then box.onAccept() end
wait(90)
check(V.ns.Comms:IsJoined("ORG") and Bk.ns.Comms:IsJoined("ORG"), "the guild masters are on the org channel")
-- members log in; guild masters hand them the key
local C = Server:NewClient({ name = "Cade Corvin", guid = "Player-1-00000042", guild = "RUINOUS", rank = 7, modules = MODS })
local D = Server:NewClient({ name = "Dora Dune", guid = "Player-1-00000045", guild = "Ruin Gaming", rank = 5, modules = MODS })
local F = Server:NewClient({ name = "Finn Frost", guid = "Player-1-00000046", guild = "Ruin Gaming", rank = 5, modules = MODS })
wait(150)
check(F.ns.Org:DataKey() ~= nil, "Finn has the key too")
Server:Logout(F)
for _, c in ipairs({ C, D }) do check(c.ns.Org:Get() and c.ns.Comms:IsJoined("ORG") and c.ns.Org:DataKey() ~= nil, c.ns.playerName .. " has the key, the data key and the org channel") end
-- the guild masters log out; the admin logs in on an alt on the same account
Server:Logout(V); Server:Logout(Bk)
wait(5)
local A = Server:NewClient({ name = "Asterion Sumarr", guid = "Player-1-00000041", guild = "RUINOUS", rank = 6, modules = MODS, db = V.env.RUIN_DB })
wait(90)
check(A.ns.Org:IsAdmin(), "Asterion is the org admin (an alt on the admin's account)")
errs()

local function round(label)
    print(label)
    local tag = tostring(math.random(100000, 999999))
    A.env.SlashCmdList.RUINORG("hello org " .. tag); wait(5)
    check(has(C, "hello org " .. tag), "Cade (RUINOUS) sees Asterion's org chat")
    check(has(D, "hello org " .. tag), "Dora (Ruin Gaming) sees Asterion's org chat")
    D.env.SlashCmdList.RUINORG("reply " .. tag); wait(5)
    check(has(A, "reply " .. tag) and has(C, "reply " .. tag), "Dora's org chat reaches RUINOUS")
    A.env.SlashCmdList.RUINORGWARN("warn " .. tag); wait(5)
    check(has(C, "warn " .. tag) and has(D, "warn " .. tag), "Asterion's org warning reaches both guilds")
    local M = A.env.RUIN_API:GetModule("Muster")
    A.env.RUIN_MusterDB.practice = false
    local ev = M:Create("Raid " .. tag, "2027-01-10 20:00", { kind = "Raid" })
    wait(20)
    check(ev ~= nil, "Asterion can create the event")
    check(ev and C.env.RUIN_MusterDB.events[ev.id] ~= nil, "Cade sees Asterion's Muster event")
    check(ev and D.env.RUIN_MusterDB.events[ev.id] ~= nil, "Dora sees Asterion's Muster event")
    errs()
end
round("2. Everyone online")

print("3. A member leaves: the admin changes the data key")
local before = A.ns.Org:DataKeyHex()
local ok = A.ns.Org:RotateDataKey()
local got
for i = 1, 60 do wait(5); if not got and D.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex() then got = i * 5 end end
print("       Dora had the new data key after " .. tostring(got) .. " s")
check(ok and A.ns.Org:DataKeyHex() ~= before, "the admin's client made a new data key")
check(C.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex(), "Cade (same guild) got it")
check(D.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex(), "Dora (other guild, no officer online) got it")
errs()
round("4. After the new data key")

print("5. Someone logs in after the change")
F = Server:NewClient({ name = "Finn Frost", guid = "Player-1-00000046", guild = "Ruin Gaming", rank = 5, modules = MODS, db = F.env.RUIN_DB })
local fgot
for i = 1, 60 do wait(5); if not fgot and F.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex() then fgot = i * 5 end end
print("       Finn had the new data key after " .. tostring(fgot) .. " s")
check(F.ns.Org:Get() ~= nil and F.ns.Org:Get().dkr == A.ns.Org:Get().dkr, "Finn (logged in after) gets the new org key")
check(F.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex(), "and the current data key")
A.env.SlashCmdList.RUINORG("late hello"); wait(5)
check(has(F, "late hello"), "Finn sees org chat")
errs()
print("6. Back after a change, with nobody from their guild online")
Server:Logout(F)
A.ns.Org:RotateDataKey()
wait(120)
Server:Logout(D)
F = Server:NewClient({ name = "Finn Frost", guid = "Player-1-00000046", guild = "Ruin Gaming", rank = 5, modules = MODS, db = F.env.RUIN_DB })
local alone
for i = 1, 60 do wait(5); if not alone and F.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex() then alone = i * 5 end end
print("       Finn had the new data key after " .. tostring(alone) .. " s")
check(alone ~= nil and F.ns.Org:Get().rev == A.ns.Org:Get().rev, "Finn catches up from the org channel (the admin answers)")
A.env.SlashCmdList.RUINORG("hello again"); wait(5)
check(has(F, "hello again"), "and sees org chat again")
errs()
-- the same, for a member who hasn't updated RUIN yet (the 0.9.5 release)
local OLD = os.getenv("RUIN_OLD_CORE")
if OLD then
    print("7. Back after a change on RUIN 0.9.5, nobody from their guild online")
    Server:Logout(F)
    A.ns.Org:RotateDataKey()
    wait(120)
    F = Server:NewClient({ name = "Finn Frost", guid = "Player-1-00000046", guild = "Ruin Gaming", rank = 5, modules = MODS, db = F.env.RUIN_DB, coreDir = OLD })
    local old
    local revAt
    for i = 1, 80 do wait(5); if not revAt and F.ns.Org:Get().rev == A.ns.Org:Get().rev then revAt = i * 5 end; if not old and F.ns.Org:DataKeyHex() == A.ns.Org:DataKeyHex() then old = i * 5 end end
    print("       org key after " .. tostring(revAt) .. " s")
    print("       Finn had the new data key after " .. tostring(old) .. " s")
    check(old ~= nil, "an updated member online brings Finn's older RUIN up to date")
    A.env.SlashCmdList.RUINORG("hello old"); wait(5)
    check(has(F, "hello old"), "and he sees org chat again")
    errs()
end
print(("%d passed, %d failed"):format(pass, fail))
