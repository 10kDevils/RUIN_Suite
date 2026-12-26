-- Every step of every route can be done when you get to it: high enough for
-- each quest you're sent to pick up, its earlier quests handed in, nothing it
-- rules out taken, no target far above you. Built-in routes, and the zone and
-- dungeon routes Pathfinder builds, for both factions. Runs inside run_features.lua.
local check, errorsSoFar = T.check, T.errorsSoFar

print("Pathfinder: every route step can be done at the level you reach it")
do
    Server.guilds["Route Check"] = { { name = "Vera Vale", rank = 0, guid = "Player-1-000000C1" } }
    local vera = Server:NewClient({ name = "Vera Vale", guid = "Player-1-000000C1", guild = "Route Check", rank = 0,
                                    modules = { "RUIN_Pathfinder" }, questData = true })
    local env = vera.env
    local P = vera.mns.RUIN_Pathfinder
    local QB, D = P.QB, env.RUIN_QuestData
    local PF = env.RUIN_API:GetModule("Pathfinder")
    local RACE = { Human = 1, Dwarf = 3, NightElf = 4, Orc = 2 }
    local function be(faction, race)
        env.UnitFactionGroup = function() return faction, faction end
        env.UnitRace = function() return race, race, RACE[race] end
        QB.Forget()
    end
    local function list(v) return type(v) == "table" and v or {} end
    local function told(bad) return #bad == 0 and "" or (": " .. table.concat(bad, "; ", 1, math.min(5, #bad)) .. (#bad > 5 and (" and " .. (#bad - 5) .. " more") or "")) end

    -- the level of the toughest thing a quest has you kill, when known
    local function toughest(q)
        local top = 0
        for _, x in ipairs(list(list(QB.Field(q, "objectives"))[1])) do
            local n = D.n[x[1]]
            local lv = type(n) == "table" and tonumber(n[2])
            if lv and lv < 100 and not (type(n[8]) == "string" and n[8]:find("A")) then top = math.max(top, lv) end
        end
        return top
    end

    local byId, from = {}, {}
    for _, r in ipairs(P.Routes) do byId[r.id] = r end
    -- the route before each: the one it was planned from (a bracket's best comes first in the list)
    for best = 1, 3 do
        for _, r in ipairs(P.Routes) do local id = (r.next or {})[best]; if id then from[id] = from[id] or r end end
    end
    -- what the routes before this one hand in
    local function before(r)
        local done, seen = {}, {}
        r = r.follows and byId[r.follows] or from[r.id]
        while r and not seen[r.id] do
            seen[r.id] = true
            for _, s in ipairs(r.steps) do if s.act == "turnin" and s.qid then done[s.qid] = true end end
            r = r.follows and byId[r.follows] or from[r.id]
        end
        return done
    end

    local early, waits, ruled, tough, order, falls, planned = {}, {}, {}, {}, {}, {}, 0
    for _, r in ipairs(P.Routes) do
        be(r.faction == "Horde" and "Horde" or "Alliance", r.faction == "Horde" and "Orc"
            or (r.id:find("dun_morogh") or r.id:find("coldridge")) and "Dwarf" or (r.id:find("teldrassil") or r.id:find("shadowglen")) and "NightElf" or "Human")
        local done, took, last = r.plan and before(r) or {}, {}, 0
        if r.plan then planned = planned + 1 end
        for i, s in ipairs(r.steps) do
            local lv = s.lv or tonumber((r.levels or ""):match("^%d+")) or 1
            local where = ("%s step %d %s"):format(r.id, i, tostring(s.quest))
            if lv < last then falls[#falls + 1] = where end
            last = lv
            if s.act == "accept" and s.qid and QB.Field(s.qid, "name") then
                local q = s.qid
                local need = tonumber(QB.Field(q, "requiredLevel")) or 1
                if need > math.floor(lv + 1e-6) then early[#early + 1] = ("%s needs %d at %s"):format(where, need, lv) end
                local single = false
                for _, p in ipairs(list(QB.Field(q, "preQuestSingle"))) do if done[p] then single = true end end
                if r.plan or r.id == "hall_of_thanes" then
                    for _, p in ipairs(single and {} or QB.Prereqs(q)) do if not done[p] then waits[#waits + 1] = where .. " before " .. tostring(QB.Field(p, "name")) end end
                end
                for _, x in ipairs(list(QB.Field(q, "exclusiveTo"))) do if took[x] then ruled[#ruled + 1] = where end end
                took[q] = true
            elseif (s.act == "complete" or s.act == "turnin") and s.qid then
                for _, q in ipairs(s.qids or { s.qid }) do
                    if not took[q] then order[#order + 1] = where end
                    if r.plan and s.act == "complete" and toughest(q) > lv + 4 then tough[#tough + 1] = ("%s (%d at %s)"):format(where, toughest(q), lv) end
                end
                if s.act == "turnin" then done[s.qid] = true end
            end
        end
    end
    check(planned >= 20, "the planned routes are there to check (" .. planned .. ")")
    check(#early == 0, "no route sends you to a quest before you're high enough for it" .. told(early))
    check(#waits == 0, "or before its earlier quests are handed in" .. told(waits))
    check(#ruled == 0, "or to one that another quest on the route rules out" .. told(ruled))
    check(#order == 0, "every quest is picked up before it's done or handed in" .. told(order))
    check(#tough == 0, "and nothing to kill is more than 4 levels above you" .. told(tough))
    check(#falls == 0, "the expected level never goes down along a route" .. told(falls))
    local tenth
    for _, s in ipairs(byId.fast_a_10.steps) do if s.act == "accept" and s.quest == "Washed Ashore" then tenth = s.lv end end
    check(not tenth or tenth >= 11, "Washed Ashore waits for level 11 (" .. tostring(tenth) .. ")")

    -- the routes built from the quest data
    for _, who in ipairs({ { "Alliance", "Human" }, { "Horde", "Orc" } }) do
        be(who[1], who[2])
        local level = 1
        env.UnitLevel = function() return level end
        local zoneBad, dungeonBad, zones, dungeons = {}, {}, 0, 0
        local function walk(name, steps, lv, bad)
            local on, done, took = {}, {}, {}
            for _, s in ipairs(steps) do if s.act == "accept" then on[s.qid] = true end end
            for i, s in ipairs(steps) do
                local where = ("%s step %d %s"):format(name, i, tostring(s.quest))
                if s.reach then lv = math.max(lv, s.reach) end
                if s.act == "accept" then
                    if (tonumber(QB.Field(s.qid, "requiredLevel")) or 1) > lv then bad[#bad + 1] = where .. " (too low)" end
                    for _, p in ipairs(QB.Prereqs(s.qid)) do if on[p] and not done[p] then bad[#bad + 1] = where .. " (waits on another)" end end
                    if (tonumber(QB.Field(s.qid, "requiredClasses")) or 0) == 0 then
                        for _, x in ipairs(list(QB.Field(s.qid, "exclusiveTo"))) do if took[x] then bad[#bad + 1] = where .. " (ruled out)" end end
                    end
                    took[s.qid] = true
                elseif s.act == "turnin" then done[s.qid] = true end
            end
        end
        for _, z in ipairs(QB.Zones()) do
            zones = zones + 1
            local lo
            for _, q in ipairs(z.quests) do local l = tonumber(QB.Field(q, "questLevel")); if l and l > 0 then lo = math.min(lo or l, l) end end
            walk(z.name, QB.ZoneRoute(z.quests) or {}, lo or 1, zoneBad)
        end
        for _, d in ipairs(P.DungeonQuestIndex) do
            local qs = QB.DungeonQuests(d)
            if qs and #qs > 0 then
                dungeons = dungeons + 1
                level = tonumber(tostring(d.levels):match("^%d+")) or 60
                walk(d.name, QB.DungeonRoute(d, qs) or {}, level, dungeonBad)
            end
        end
        check(zones > 20 and #zoneBad == 0, ("%s zone routes: level by level, in the order quests need (%d)"):format(who[1], zones) .. told(zoneBad))
        check(dungeons > 10 and #dungeonBad == 0, ("%s dungeon routes: only quests you can take, in order (%d)"):format(who[1], dungeons) .. told(dungeonBad))
    end

    -- a "you need level N" step ticks itself off once you're there
    local level = 20
    env.UnitLevel = function() return level end
    check(not PF:StepDone({ act = "note", reach = 21 }), "a level step stays until you reach the level")
    level = 21
    check(PF:StepDone({ act = "note", reach = 21 }), "and is done when you do")

    -- an update rebuilt your route: your place is found from the quests you've done
    be("Alliance", "Human")
    level = 10
    local r = byId.fast_a_10
    local realDone = QB.Done
    local n, doneQ, want = 0, {}, nil
    for i, s in ipairs(r.steps) do
        if s.act == "turnin" and n < 3 then doneQ[s.qid] = true; n = n + 1 end
    end
    QB.Done = function(q) return doneQ[q] or false end
    for i, s in ipairs(r.steps) do if s.qid and not doneQ[s.qid] then want = i; break end end
    local at = PF.FindPlace(r)
    check(at <= want and at >= want - 2, ("a rebuilt route picks up at the first quest you haven't done (%d, %d)"):format(at, want))
    level = 15
    check((r.steps[PF.FindPlace(r) + 1].lv or 0) >= 13.9, "not back at quests far below your level")
    QB.Done = realDone
    local db = env.RUIN_PathfinderCharDB
    level = 10
    db.route, db.step, db.routeBuilt = "fast_a_10", 40, "fast_a_10:1"
    PF:OnEnable()
    check(db.step == 1 and db.routeBuilt == "fast_a_10:" .. r.built, "a saved step from an older build of the route isn't kept")
    db.step = 5
    PF:OnEnable()
    check(db.step == 5, "one from this build is")
    errorsSoFar("route steps")
end
