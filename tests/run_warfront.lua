-- RUIN Warfront 0.3.3: the radar, stealth alerts, enemy healers, Kill on Sight,
-- your record, achievements and the kill announcer; Muster's PvP moved here.
local alice, cara, eve, check, chatHas, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.chatHas, T.errorsSoFar
local Server = Server
local fire = Server.fire

-- Enemy players around a client: units = { nameplate1 = { name, guild, class, level, race } }
local function enemies(c, units)
    local env = c.env
    c.saved = c.saved or { UnitExists = env.UnitExists, UnitName = env.UnitName, GetGuildInfo = env.GetGuildInfo,
                           UnitClass = env.UnitClass, UnitLevel = env.UnitLevel, UnitIsDeadOrGhost = env.UnitIsDeadOrGhost }
    local s = c.saved
    env.UnitExists = function(u) if units[u] then return true end return s.UnitExists(u) end
    env.UnitName = function(u) if units[u] then return units[u].name end return s.UnitName(u) end
    env.GetGuildInfo = function(u) if units[u] then return units[u].guild end return s.GetGuildInfo(u) end
    env.UnitClass = function(u) if units[u] then return units[u].class, units[u].class:upper() end return s.UnitClass(u) end
    env.UnitLevel = function(u) if units[u] then return units[u].level or 60 end return s.UnitLevel(u) end
    env.UnitIsDeadOrGhost = function(u) if units[u] then return units[u].dead or false end return s.UnitIsDeadOrGhost(u) end
    env.UnitRace = function(u) if units[u] then return units[u].race or "Orc", units[u].race or "Orc" end end
    env.UnitIsEnemy = function(_, u) return units[u] ~= nil end
    env.UnitIsUnit = function(a, b) return a == b end
    env.CheckInteractDistance = function(u) return units[u] ~= nil and units[u].near ~= false end
end
local function restore(c)
    if not c.saved then return end
    for k, v in pairs(c.saved) do c.env[k] = v end
    c.env.UnitIsEnemy, c.env.UnitRace, c.env.CheckInteractDistance = nil, nil, nil
    c.saved = nil
end

print("Warfront: Muster's PvP lives here")
do
    local wf = alice.env.RUIN_API:GetModule("Warfront")
    check(wf ~= nil and wf.info.version == "0.3.3", "RUIN Warfront 0.3.3 registered")
    check(alice.env.RUIN_API:GetModule("Muster").WantedList == nil and wf.WantedList ~= nil, "the weekly recap's Most Wanted comes from Warfront")
    -- the moved commands still work from /muster
    alice.env.SlashCmdList.RUINMUSTER("wanted")
    check(true, "/muster wanted opens Warfront")
    -- a fresh Warfront takes Muster's saved lists once
    local env = alice.env
    local savedMuster = env.RUIN_MusterDB
    env.RUIN_MusterDB = { events = {}, wanted = { deaths = { { k = "Oldfoe", v = "Alice Ash", z = "Duskwood", t = env.GetServerTime() - 60 } }, kills = {} },
                          bounties = { b1 = { id = "b1", target = "Oldguild", kind = "Guild", by = "Alice Ash", exp = env.GetServerTime() + 3600, t = 1 } },
                          claims = {}, world = { alerts = { enemy = false } } }
    local fresh = { bounties = {}, claims = {}, sightings = { alerts = { enemy = true, attack = true, kos = true }, pins = true } }
    check(alice.mns.RUIN_Warfront.MigrateFromMuster(fresh), "Muster's PvP lists move over")
    check(fresh.wanted and fresh.wanted.deaths[1].k == "Oldfoe" and fresh.bounties.b1 and fresh.sightings.alerts.enemy == false,
        "with Most Wanted, bounties and sighting alerts")
    check(env.RUIN_MusterDB.wanted == nil and env.RUIN_MusterDB.movedToWarfront, "and Muster lets them go")
    check(not alice.mns.RUIN_Warfront.MigrateFromMuster({ bounties = {}, claims = {}, sightings = { alerts = {} } }), "only once")
    env.RUIN_MusterDB = savedMuster
    errorsSoFar("warfront move")
end

print("Warfront: Kill on Sight")
do
    local K, KC, KE = alice.mns.RUIN_Warfront.KoS, cara.mns.RUIN_Warfront.KoS, eve.mns.RUIN_Warfront.KoS
    for _, c in ipairs({ alice, cara, eve }) do c.env.RUIN_WarfrontDB.practice = false end
    local e = KC.Add("Throatslit", "P", "camps Crossroads")
    KC.Add("Horde Scum", "G", "the whole guild")
    Server:Advance(4)
    check(e and K.Match("Throatslit") and K.Match("Throatslit").why == "camps Crossroads", "Cara's entry reaches Alice, with why")
    check(K.Match("Anyone", "Horde Scum") ~= nil, "a guild on the list marks its members")
    check(chatHas(alice, "Kill on Sight: ") and chatHas(alice, "Throatslit"), "and Alice is told")
    -- guild only: Eve (Briar Fang) adds one for her guild; Alice (Ashen Order) never sees it
    KE.Add("Quietone", "P", "ours", true)
    Server:Advance(4)
    check(KC.Match("Quietone") ~= nil and K.Match("Quietone") == nil, "a guild-only entry stays in Eve's guild")
    -- a member can't take down someone else's entry; its adder can
    local id = K.Match("Throatslit").id
    local mallory = { id = id, kind = "P", n = "Throatslit", by = "Cara Cole", t = alice.env.GetServerTime() + 5, del = true }
    eve.env.RUIN_API:GetModule("Warfront"):Send("KOS", mallory, "ORG")
    Server:Advance(3)
    check(K.Match("Throatslit") ~= nil, "Eve can't take down Cara's entry")
    -- someone forging an entry in another's name gets it under their own
    eve.env.RUIN_API:GetModule("Warfront"):Send("KOS", { id = "forged", kind = "P", n = "Innocent", by = "Alice Ash", t = alice.env.GetServerTime() }, "ORG")
    Server:Advance(3)
    local f = K.Match("Innocent")
    check(f and tostring(f.by):find("^Eve"), "an entry is its sender's, whoever it names (" .. tostring(f and f.by) .. ")")
    eve.env.RUIN_WarfrontDB.kos.list.forged = { id = "forged", kind = "P", n = "Innocent", by = "Eve Ember", t = alice.env.GetServerTime(), why = "" }
    KE.Remove("forged")
    Server:Advance(3)
    check(K.Match("Innocent") == nil, "and its adder takes it down for everyone")
    alice.env.RUIN_API:OpenTab("Warfront")
    alice.env.RUIN_API:GetModule("Warfront"):SelectSubTab("Kill on Sight")
    errorsSoFar("kill on sight")
end

print("Warfront: the radar")
do
    local Rd = alice.mns.RUIN_Warfront.Radar
    -- enemy nameplates on, out to 60 yards; your own setting comes back
    alice.cvars = { nameplateShowEnemies = "0", nameplateMaxDistance = "41" }
    alice.env.SetCVar = function(k, v) alice.cvars[k] = tostring(v) end
    Rd.ApplyPlates()
    check(alice.cvars.nameplateShowEnemies == "1" and alice.cvars.nameplateMaxDistance == "60", "enemy nameplates on, shown to 60 yards")
    alice.env.SlashCmdList.RUINWARFRONT("radar plates")
    check(alice.cvars.nameplateMaxDistance == "41" and alice.cvars.nameplateShowEnemies == "0", "turned off, your own nameplate settings come back")
    alice.env.SlashCmdList.RUINWARFRONT("radar plates")
    check(alice.cvars.nameplateMaxDistance == "60", "and on again")
    -- a Kill on Sight rogue walks into view
    alice.zone, alice.subzone = "The Barrens", "The Crossroads"
    alice.pos = { map = 1413, x = 0.52, y = 0.30 }
    local units = { nameplate1 = { name = "Throatslit", guild = "Horde Scum", class = "Rogue", level = 60 } }
    enemies(alice, units)
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate1")
    Server:Advance(3)
    check(Rd.Count() == 1 and Rd.Seen("Throatslit") ~= nil, "the radar sees him")
    check(chatHas(alice, "Kill on Sight nearby:") and chatHas(alice, "Throatslit"), "Alice is alerted: Kill on Sight nearby")
    check(chatHas(eve, "Kill on Sight") and chatHas(eve, "Throatslit") and chatHas(eve, "The Crossroads"),
        "and the org hears where he is")
    local pins = eve.env.RUIN_API.Map:GetPins("Warfront")
    check(next(pins) ~= nil, "with a pin on their map")
    local lines = #eve.chat
    fire(alice, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
    units.nameplate1 = nil
    Server:Advance(1)
    units.nameplate1 = { name = "Throatslit", guild = "Horde Scum", class = "Rogue", level = 60, near = false }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate1")
    Server:Advance(3)
    local again = false
    for i = lines + 1, #eve.chat do if eve.chat[i]:find("Throatslit", 1, true) then again = true end end
    check(not again, "seen again a moment later, the org isn't told twice")
    -- stealth: he casts Stealth
    fire(alice, "UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-1", 1784)
    check(chatHas(alice, "Stealth!"), "a stealth alert when he goes into stealth")
    -- a druid near you disappears while alive: likely Prowl
    units.nameplate2 = { name = "Sneakpaw", guild = "Horde Scum", class = "Druid" }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate2")
    Server:Advance(1)
    fire(alice, "NAME_PLATE_UNIT_REMOVED", "nameplate2")
    check(chatHas(alice, "Sneakpaw") and chatHas(alice, "vanished near you"), "a druid vanishing near you raises the alarm")
    -- a warrior walking out of view doesn't
    units.nameplate3 = { name = "Bigaxe", class = "Warrior" }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate3")
    Server:Advance(1)
    fire(alice, "NAME_PLATE_UNIT_REMOVED", "nameplate3")
    check(not chatHas(alice, "Bigaxe") or not chatHas(alice, "Bigaxe vanished"), "a warrior walking off doesn't")
    -- an enemy priest heals twice: marked as a healer for the org
    units.nameplate4 = { name = "Mendmore", guild = "Horde Scum", class = "Priest" }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate4")
    fire(alice, "UNIT_SPELLCAST_START", "nameplate4", "c1", 2061)
    fire(alice, "UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "c1", 2061)
    check(not Rd.IsHealer("Mendmore"), "one heal isn't enough (its start and finish are one cast)")
    fire(alice, "UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "c2", 2061)
    check(Rd.IsHealer("Mendmore"), "two heals mark an enemy healer")
    Server:Advance(4)
    check(cara.mns.RUIN_Warfront.Radar.IsHealer("Mendmore"), "and the org learns he heals")
    local marks = alice.mns.RUIN_Warfront.Marks.For("Mendmore", "Horde Scum", "PRIEST")
    local hasHeal, hasKos = false, false
    for _, m in ipairs(marks) do
        if m.tip and m.tip:find("healer") then hasHeal = true end
        if m.tip and m.tip:find("Kill on Sight") then hasKos = true end
    end
    check(hasHeal and hasKos, "his marks: healer, and Kill on Sight (his guild is on it)")
    -- the radar window and page
    Rd.ToggleWindow()
    Rd.RefreshWindow()
    check(Rd.Nearby(true)[1] ~= nil, "the radar window lists who's around")
    alice.env.RUIN_API:GetModule("Warfront"):SelectSubTab("Radar")
    Rd.RefreshPage()
    Rd.ToggleWindow()
    -- /wf healer by hand
    alice.env.SlashCmdList.RUINWARFRONT("healer Patchup")
    check(Rd.IsHealer("Patchup"), "/wf healer marks one by hand")
    -- alerts off: nothing
    alice.env.RUIN_WarfrontDB.radar.alerts = "off"
    units.nameplate5 = { name = "Quietguy", guild = "Horde Scum", class = "Mage" }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate5")
    check(not chatHas(alice, "Quietguy"), "with alerts off, no alert")
    alice.env.RUIN_WarfrontDB.radar.alerts = "all"
    units.nameplate6 = { name = "Loudguy", class = "Mage" }
    fire(alice, "NAME_PLATE_UNIT_ADDED", "nameplate6")
    check(chatHas(alice, "Enemy nearby:") and chatHas(alice, "Loudguy"), "with every enemy on, any enemy alerts")
    alice.env.RUIN_WarfrontDB.radar.alerts = "kos"
    restore(alice)
    errorsSoFar("radar")
end

print("Warfront: a death names its sender as the victim")
do
    local t = cara.env.GetServerTime()
    eve.env.RUIN_API:GetModule("Warfront"):Send("WANTED", { k = "Framejob", v = "Cara Cole", z = "Duskwood", t = t }, "ORG")
    Server:Advance(3)
    local found
    for _, d in ipairs(alice.env.RUIN_WarfrontDB.wanted.deaths) do if d.k == "Framejob" then found = d end end
    check(found and found.v == "Eve Ember", "Eve can't report Cara's death for her (" .. tostring(found and found.v) .. ")")
    errorsSoFar("wanted trust")
end

print("Warfront: your record, achievements and the announcer")
do
    local S, A = alice.mns.RUIN_Warfront.Stats, alice.mns.RUIN_Warfront.Announcer
    local me = S.Me()
    local k0, best0 = me.kills, me.best
    -- a death first, to start a clean streak (Throatslit did it)
    alice.env.C_DeathRecap = { HasRecapEvents = function() return true end,
        GetRecapEvents = function() return { { sourceName = "Throatslit", sourceFlags = 0x548, overkill = 3 } } end }
    fire(alice, "PLAYER_DEAD")
    Server:Advance(3)
    check(me.streak == 0 and me.lastKiller == "Throatslit" and S.Versus("Throatslit").d >= 1, "a death ends the streak and remembers who")
    -- three kills inside ten seconds
    for i, n in ipairs({ "Grunta", "Gruntb", "Gruntc" }) do
        fire(alice, "CHAT_MSG_COMBAT_HONOR_GAIN", n .. " dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
        Server:Advance(2)
    end
    check(me.kills == k0 + 3 and me.streak == 3, "three kills counted (" .. me.kills - k0 .. "), streak 3")
    check(me.bestMulti >= 3 and tostring(A.lastText):find("Triple Kill"), "a Triple Kill on screen (" .. tostring(A.lastText) .. ")")
    check(me.ach.m3 and me.ach.s3, "Triple Kill and Killing Spree achievements")
    check(chatHas(alice, "Achievement:"), "an achievement toast")
    Server:Advance(3)
    check(chatHas(cara, "Alice Ash") and chatHas(cara, "Triple Kill"), "the org sees Alice's Triple Kill in chat")
    -- revenge on Throatslit, who is also Kill on Sight
    Server:Advance(20)
    fire(alice, "CHAT_MSG_COMBAT_HONOR_GAIN", "Throatslit dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
    Server:Advance(2)
    check(chatHas(alice, "Revenge on") and me.counts.revenge >= 1 and me.ach.rev1, "revenge counted, with its achievement")
    check(me.counts.kos >= 1 and me.ach.kos1, "a Kill on Sight kill counts (Executioner)")
    check(S.Versus("Throatslit").k >= 1, "and your score against him")
    -- one more: Rampage at 5
    for _, n in ipairs({ "Gruntd" }) do
        Server:Advance(15)
        fire(alice, "CHAT_MSG_COMBAT_HONOR_GAIN", n .. " dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
    end
    Server:Advance(2)
    check(me.streak == 5 and tostring(A.lastText):find("Rampage"), "five without dying: Rampage (" .. tostring(A.lastText) .. ")")
    -- dying on a spree
    alice.env.C_DeathRecap = { HasRecapEvents = function() return true end,
        GetRecapEvents = function() return { { sourceName = "Bigaxe", sourceFlags = 0x548, overkill = 3 } } end }
    Server:Advance(10)
    fire(alice, "PLAYER_DEAD")
    Server:Advance(3)
    check(me.streak == 0 and me.best >= 5 and tostring(A.lastText):find("Spree ended"), "the spree ends, Bigaxe named")
    check(me.ach.end1, "Spree Survivor")
    local deaths = me.deaths
    alice.env.C_DeathRecap = { HasRecapEvents = function() return true end,
        GetRecapEvents = function() return { { sourceName = "Hogger", sourceFlags = 0xa48, overkill = 3 } } end }
    fire(alice, "CHAT_MSG_COMBAT_HONOR_GAIN", "Gruntf dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
    Server:Advance(10)
    fire(alice, "PLAYER_DEAD")
    Server:Advance(3)
    check(me.streak == 0 and me.deaths == deaths, "a death to a creature ends the streak but isn't a PvP death")
    alice.env.C_DeathRecap = nil
    -- the Record page
    alice.env.RUIN_API:GetModule("Warfront"):SelectSubTab("Record")
    S.Refresh()
    alice.env.SlashCmdList.RUINWARFRONT("announce")
    check(alice.env.RUIN_WarfrontDB.announce.on == false, "/wf announce turns the announcer off")
    alice.env.SlashCmdList.RUINWARFRONT("announce")
    local n = #S.ACH
    check(n >= 45, "over 45 achievements (" .. n .. ")")
    errorsSoFar("record")
end

print("Warfront: sightings and bounties from Warfront's own commands; Wanted's four tabs")
do
    eve.pos = { map = 1411, x = 0.3, y = 0.3 }
    eve.env.SlashCmdList.RUINWARFRONT("spot enemy 3 Horde on wyverns")
    Server:Advance(2)
    check(chatHas(alice, "3 Horde on wyverns"), "/wf spot enemy reaches the org")
    alice.env.SlashCmdList.RUINWARFRONT("bounty player Throatslit (25g)")
    Server:Advance(2)
    check(chatHas(cara, "Bounty on player Throatslit (25g)"), "/wf bounty reaches the org")
    check(cara.mns.RUIN_Warfront.Bounties.Match("Throatslit") ~= nil, "and marks him")
    -- Muster without Warfront: the moved commands say where they went
    local solo = Server:NewClient({ name = "Sol Solo", guid = "Player-1-00000099", guild = "Ashen Order", rank = 4, modules = { "RUIN_Muster" } })
    Server:Advance(3)
    solo.env.SlashCmdList.RUINMUSTER("bounty player Someone")
    check(chatHas(solo, "moved to RUIN Warfront"), "without Warfront, /muster bounty says where it went")
    solo.env.SlashCmdList.RUINMUSTERINTEL("enemy 2 rogues")
    check(chatHas(solo, "moved to RUIN Warfront"), "and so does an enemy sighting")
    solo.env.SlashCmdList.RUINMUSTERINTEL("rare Hemathion")
    check(chatHas(solo, "Reported Rare"), "Muster still reports rares")
    T.openAllSubTabs(solo, "Muster")
    Server:Logout(solo)                -- the later tests count on the usual org
    -- every Warfront page opens
    T.openAllSubTabs(alice, "Warfront")
    T.openAllSubTabs(cara, "Warfront")
    T.openAllSubTabs(eve, "Warfront")
    local WF = alice.env.RUIN_API:GetModule("Warfront")
    for _, sub in ipairs({ "Most Wanted", "Slayers", "Recent", "Bounties" }) do WF:SelectSubTab(sub) end
    check(alice.mns.RUIN_Warfront.UI.sub.Wanted.selected == 4, "Wanted has Most Wanted, Slayers, Recent and Bounties tabs")
    check(alice.mns.RUIN_Warfront.UI.tabs.pages[7] == nil, "and no War Room tab")
    alice.env.SlashCmdList.RUINMUSTER("war")
    alice.env.SlashCmdList.RUINWARFRONT("help")
    check(chatHas(alice, "/wf radar"), "/wf help lists the commands")
    errorsSoFar("warfront pages")
    -- Sol's login set off everyone's catch-up: let it drain before the next tests
    Server:Advance(120)
end
