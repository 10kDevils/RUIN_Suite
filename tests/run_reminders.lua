-- Pathfinder: pick-up reminders.
local alice, check, chatHas, errorsSoFar = T.alice, T.check, T.chatHas, T.errorsSoFar

print("Pathfinder: pick-up reminders")
do
    local env = alice.env
    local pf = env.RUIN_API:GetModule("Pathfinder")
    local QB = pf.QB
    local saved = {}
    for _, k in ipairs({ "Has", "Spots", "Spot", "InLog", "Done", "Quest", "ZoneQuests", "AreaOf", "Prereqs", "Field", "ForMe", "ChainFrom" }) do saved[k] = QB[k] end
    local Map = env.RUIN_API.Map
    local realPos = Map.PlayerPos
    local px, py = 0.10, 0.10
    Map.PlayerPos = function() return 1429, px, py end
    local function at(x, y) return { { map = 1429, x = x, y = y } } end
    local world = {
        [501] = { name = "Wolves at the Gate", start = at(0.30, 0.30), obj = at(0.80, 0.80), giver = "Marshal Gryan" },
        [502] = { name = "Kobold Candles", start = at(0.60, 0.20), obj = at(0.15, 0.70), giver = "William Pestle" },
    }
    local have = {}
    QB.Has = function() return true end
    QB.Spots = function(q, which) local w = world[q]; return w and (which == "start" and w.start or which == "objective" and w.obj) or {} end
    QB.Spot = function(q, which) return QB.Spots(q, which)[1] end
    QB.InLog = function(q) return have[q] and true or false, false end
    QB.Done = function() return false end
    QB.Quest = function(q) local w = world[q]; return w and { id = q, name = w.name, starts = { w.giver }, level = 10, req = 1 } end
    QB.ZoneQuests = function() return { { id = 502, level = 10 } } end
    QB.AreaOf = function() return 12 end
    QB.Prereqs = function() return {} end
    local fields = {}               -- [qid] = { field = value }: what the quest database says
    QB.Field = function(q, f) return fields[q] and fields[q][f] end
    QB.ForMe = function() return true end
    local chain = {}
    QB.ChainFrom = function(q) return chain[q] or {} end
    local cdb, adb = env.RUIN_PathfinderCharDB, env.RUIN_PathfinderDB
    local savedRoute, savedStep = cdb.route, cdb.step
    adb.custom["remind-test"] = { id = "remind-test", name = "Remind test", steps = {
        { act = "accept", quest = "Wolves at the Gate", qid = 501 }, { act = "complete", quest = "Wolves at the Gate", qid = 501 } } }
    cdb.route, cdb.step = "remind-test", 1
    pf.ResetReminders()

    -- walk up to the giver, then away without taking it
    px, py = 0.30, 0.302
    pf.CheckReminders()
    check(not chatHas(alice, "walked past"), "no reminder while you're at the giver")
    px, py = 0.30, 0.45
    pf.CheckReminders()
    check(chatHas(alice, "You walked past") and chatHas(alice, "Marshal Gryan"), "walking away without it: reminded who gives it")
    local lines = 0
    for _, l in ipairs(alice.chat) do if tostring(l):find("You walked past", 1, true) then lines = lines + 1 end end
    check(lines == 1, "one line in chat, not two (" .. lines .. ")")
    local list, win = pf.Alerts()
    check(win and win:IsShown() and list[1] and list[1].msg:find("You walked past", 1, true) and list[1].qid, "and in Pathfinder's alert window, with the quest to mark on the map")
    check(win.rows[1].mark:IsShown(), "which has a Mark on map button")
    local openedMap
    local realOpen = alice.env.OpenWorldMap
    alice.env.OpenWorldMap = function(m) openedMap = m end
    win.rows[1].mark._scripts.OnClick(win.rows[1].mark, "LeftButton")
    alice.env.OpenWorldMap = realOpen
    check(openedMap ~= nil and chatHas(alice, "Marked on your map: pick up"), "that opens the map on the giver, with a pin (" .. tostring(openedMap) .. ")")
    check(not win:IsShown() and #pf.Alerts() == 0, "and closes the alert window")
    -- only once
    local before = #alice.chat
    px, py = 0.30, 0.302; pf.CheckReminders(); px, py = 0.30, 0.45; pf.CheckReminders()
    local again = 0
    for i = before + 1, #alice.chat do if tostring(alice.chat[i]):find("walked past", 1, true) then again = again + 1 end end
    check(again == 0, "and only once")
    -- walking into a zone quest's targets without the quest
    px, py = 0.15, 0.70
    pf.CheckReminders()
    check(chatHas(alice, "Kobold Candles") and chatHas(alice, "William Pestle"), "in a quest's target area without it: reminded where to pick it up")
    -- a quest you have: no reminder
    have[501] = true
    pf.ResetReminders()
    px, py = 0.80, 0.80
    local n0 = #alice.chat
    pf.CheckReminders()
    local said = false
    for i = n0 + 1, #alice.chat do if tostring(alice.chat[i]):find("Wolves", 1, true) then said = true end end
    check(not said, "nothing for a quest you already have")

    -- quests you can't take yet get no reminder
    have[501] = nil
    local done = {}
    QB.Done = function(q) return done[q] or false end
    local function remindsFor(q, x, y)
        pf.ResetReminders()
        px, py = 0.10, 0.10; pf.CheckReminders()
        px, py = x, y
        local n = #alice.chat
        pf.CheckReminders()
        for i = n + 1, #alice.chat do if tostring(alice.chat[i]):find(world[q].name, 1, true) then return true end end
        return false
    end
    QB.Prereqs = function(q) return q == 502 and { 490 } or {} end
    check(not remindsFor(502, 0.15, 0.70) and not pf.CanTakeNow(502), "no reminder for a quest whose earlier quest you haven't done")
    done[490] = true
    check(remindsFor(502, 0.15, 0.70), "once it's done, the reminder comes")
    QB.Prereqs = function() return {} end
    chain[502] = { 480 }
    check(not pf.CanTakeNow(502), "nor one whose data only says another quest leads into it, until that one's done")
    done[480] = true
    check(pf.CanTakeNow(502), "(done: fine)")
    fields[502] = { exclusiveTo = { 470 } }
    done[470] = true
    check(not pf.CanTakeNow(502), "nor one ruled out by a quest you chose instead")
    fields[502] = { preQuestSingle = { -460 } }
    done[460] = true
    check(not pf.CanTakeNow(502), "nor one closed by a quest you've done")
    fields[502] = { requiredMaxLevel = 5 }
    check(not pf.CanTakeNow(502), "nor one you've outgrown")
    fields[502] = nil
    check(not pf.CanTakeNow(99999), "nor a quest the database doesn't know")
    check(pf.CanTakeNow(502), "and one you can take is still fine")

    for k, v in pairs(saved) do QB[k] = v end
    Map.PlayerPos = realPos
    cdb.route, cdb.step = savedRoute, savedStep
    adb.custom["remind-test"] = nil
    errorsSoFar("pick-up reminders")
end

print("Pathfinder: no reminders to pick up hand-in quests")
do
    local env = alice.env
    local pf = env.RUIN_API:GetModule("Pathfinder")
    local QB = pf.QB
    if QB.Quest(7791) then
        check(QB.TurnInOnly(7791) == true, "A Donation of Wool is a hand-in: nothing to pick up")
        check(QB.TurnInOnly(33) == false, "Wolves Across the Border is picked up first (same giver, but it has a task)")
        check(QB.TurnInOnly(5481) == false, "Gordo's Task is picked up first")
        local n = 0
        for _, id in ipairs({ 7791, 7802, 7813 }) do if QB.TurnInOnly(id) then n = n + 1 end end
        check(n == 3, "every faction's donation quest (" .. n .. " of 3)")
    end
    -- the reminders leave them out
    local saved = {}
    for _, k in ipairs({ "Has", "Spots", "Spot", "InLog", "Done", "Quest", "ZoneQuests", "AreaOf", "Prereqs", "Field", "ForMe", "ChainFrom", "TurnInOnly", "CanTakeNow" }) do saved[k] = QB[k] end
    local Map = env.RUIN_API.Map
    local realPos = Map.PlayerPos
    local px, py = 0.10, 0.10
    Map.PlayerPos = function() return 1429, px, py end
    local function at(x, y) return { { map = 1429, x = x, y = y } } end
    QB.Has = function() return true end
    QB.Spots = function(q, which) return which == "start" and at(0.30, 0.30) or at(0.70, 0.70) end
    QB.Spot = function(q, which) return QB.Spots(q, which)[1] end
    QB.InLog = function() return false, false end
    QB.Done = function() return false end
    QB.Quest = function(q) return { id = q, name = "Hand-in " .. q, starts = { "Clothier" }, level = 10, req = 1 } end
    QB.ZoneQuests = function() return { { id = 602, level = 10 } } end
    QB.AreaOf = function() return 12 end
    QB.Prereqs = function() return {} end
    QB.Field = function() return nil end
    QB.ForMe = function() return true end
    QB.ChainFrom = function() return {} end
    QB.CanTakeNow = function() return true end
    QB.TurnInOnly = function() return true end
    local cdb, adb = env.RUIN_PathfinderCharDB, env.RUIN_PathfinderDB
    local savedRoute, savedStep = cdb.route, cdb.step
    adb.custom["handin-test"] = { id = "handin-test", name = "Hand-in test", steps = { { act = "accept", quest = "Hand-in 601", qid = 601 } } }
    cdb.route, cdb.step = "handin-test", 1
    pf.ResetReminders()
    local before = #alice.chat
    px, py = 0.30, 0.302; pf.CheckReminders()
    px, py = 0.30, 0.45; pf.CheckReminders()
    px, py = 0.70, 0.70; pf.CheckReminders()
    local said = false
    for i = before + 1, #alice.chat do
        local l = tostring(alice.chat[i])
        if l:find("walked past", 1, true) or l:find("targets are here", 1, true) then said = true end
    end
    check(not said, "no walked-past or targets-here reminder for a hand-in")
    QB.TurnInOnly = function() return false end
    pf.ResetReminders()
    px, py = 0.30, 0.302; pf.CheckReminders()
    px, py = 0.30, 0.45; pf.CheckReminders()
    check(chatHas(alice, "You walked past"), "the same quest that does need picking up still gets one")
    for k, v in pairs(saved) do QB[k] = v end
    Map.PlayerPos = realPos
    adb.custom["handin-test"] = nil
    cdb.route, cdb.step = savedRoute, savedStep
    pf.ResetReminders()
end
