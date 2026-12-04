-- Codex: Best in Slot lists only gear you can get on WoW Forever now
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar

print("Codex: only gear you can get now")
do
    local env = alice.env
    local ns = alice.mns.RUIN_Codex
    local Rl, G = ns.Releases, ns.Gear
    local realTime = env.GetServerTime
    local DEC_9 = 1796828400
    local function at(t) env.GetServerTime = function() return t end; Rl.Forget() end
    at(DEC_9 - 3600)
    check(not Rl.RaidOpen("Naxxramas") and not Rl.RaidOpen("Molten Core") and not Rl.RaidOpen("Onyxia's Lair"), "before the 9th no raid is open")
    check(Rl.PlaceOpen("Stratholme") and Rl.PlaceOpen("Hall of Thanes"), "dungeons are open")
    check(not Rl.QuestOpen("Vestments of the Oracle", 3428) and not Rl.QuestOpen("The Fall of Kel'Thuzad", 3456), "quests inside a closed raid are out")
    check(not Rl.QuestOpen("Stalwart's Battlegear", 1377) and not Rl.QuestOpen("Imperial Qiraji Regalia", 3428) and not Rl.QuestOpen("The Path of the Protector", 440),
        "and quests elsewhere that need a closed raid's drops")
    check(Rl.QuestOpen("Epic Armaments of Battle - Friend of the Dawn", 139) and Rl.QuestOpen("General Drakkisath's Demise", 1583), "other quests are in")
    check(not Rl.QuestOpen("The Forging of Quel'Serrar", 2159), "Onyxia's quests wait for Onyxia")
    -- raid loot in the lists: Naxxramas and Onyxia's Lair
    local realFor = ns.Loot.For
    local fake = { ["Naxxramas"] = 990001, ["Onyxia's Lair"] = 990002 }
    ns.Loot.For = function(dg)
        if fake[dg.name] then return { bosses = { { name = "Boss", items = { { id = fake[dg.name] } } } }, trash = {} } end
        return realFor(dg)
    end
    local naxx, ony = fake["Naxxramas"], fake["Onyxia's Lair"]
    local function listed(id)
        for _, c in ipairs(G.Gather(60)) do if c.id == id then return true end end
        return false
    end
    check(naxx and ony and not listed(naxx) and not listed(ony), "before the 9th neither Naxxramas nor Onyxia's loot is in Best in Slot")
    at(DEC_9 + 60)
    check(Rl.RaidOpen("Onyxia's Lair") and Rl.RaidOpen("Barrow Deeps") and Rl.RaidOpen("Hyjal Summit") and not Rl.RaidOpen("Naxxramas"),
        "on the 9th Onyxia's Lair, Barrow Deeps and Hyjal Summit open, the rest stay closed")
    check(Rl.QuestOpen("The Forging of Quel'Serrar", 2159) and not Rl.QuestOpen("Rise, Thunderfury!", -344), "Onyxia's quests come in; Molten Core's stay out")
    check(listed(ony) and not listed(naxx), "and Onyxia's loot joins the lists, Naxxramas's doesn't")
    ns.Loot.For = realFor
    env.GetServerTime = realTime
    Rl.Forget()
    errorsSoFar("gear you can get now")
end
