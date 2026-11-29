-- RUIN fastest-route planner: builds Pathfinder's "Fastest Route" levelling
-- routes from RUIN Quest Data, from level 10 (after a race's starting routes)
-- to 60, in as few routes as fit.
--
--   texlua tests/qa/run51.lua tests/tools/plan_fastest.lua <RUIN_Pathfinder dir> [out file]
--
-- One Alliance character, start to finish: at every point it does what gives
-- the most experience an hour. Unlike plan_routes.lua (which this shares its
-- quest-group engine with, copied below), it
--   * prices quests by what slows them: kills are quick, items from things on
--     the ground are quick, random drops from mobs are slow; a quest paying
--     less than grinding is left out,
--   * holds on to a zone longer (trips cost), and
--   * runs a dungeon with a group where that pays more than questing,
--   * grinds where it is, to a level or a part of one, when that opens the
--     zone's next quests sooner than a trip would.
-- The numbers are estimates for comparing choices, not a promise.
--
-- Only the fastest routes in Routes.lua are replaced (ids "fast_a_NN").
local here = arg[0]:match("^(.*)/") or "."
local PF = assert(arg[1], "usage: plan_routes.lua <RUIN_Pathfinder dir> [out]")
local OUT = arg[2] or (PF .. "/Routes.lua")
local TESTS = here .. "/.."
arg[1], arg[2] = nil, nil      -- the harness reads arg[1] as Core's folder (RUIN_CORE_DIR says where it is)
package.path = TESTS .. "/?.lua;" .. package.path
dofile(TESTS .. "/harness.lua")

local alice = Server:NewClient({ name = "Planner", guid = "Player-1-00000099", guild = "Ashen Order", rank = 0,
                                 modules = { "RUIN_Pathfinder" } })
local env = alice.env
for _, f in ipairs({ "Data.lua", "Fixes.lua" }) do
    local chunk = loadfile(PF .. "/QuestData/" .. f)
    if chunk then setfenv(chunk, env); chunk() end
end
local pf = env.RUIN_API:GetModule("Pathfinder")
local QB = pf.QB
local pns = alice.mns.RUIN_Pathfinder

env.UnitFactionGroup = function() return "Alliance", "Alliance" end
env.UnitClass = function() return "Warrior", "WARRIOR", 1 end
-- zone (area) names: the game gives them in play (C_Map.GetAreaInfo); here, Classic's IDs
-- plus WoW Forever's own zones, as their quests place them (Coming of Age is on Zephras
-- Isle, Friz Frazzlespark at Powderfuse Port in the Riverglades, Hyjal Stags on Mount Hyjal)
local AREA = {
    [1] = "Dun Morogh", [3] = "Badlands", [4] = "Blasted Lands", [8] = "Swamp of Sorrows", [10] = "Duskwood", [11] = "Wetlands",
    [12] = "Elwynn Forest", [14] = "Durotar", [15] = "Dustwallow Marsh", [16] = "Azshara", [17] = "The Barrens",
    [28] = "Western Plaguelands", [33] = "Stranglethorn Vale", [36] = "Alterac Mountains", [38] = "Loch Modan", [40] = "Westfall",
    [41] = "Deadwind Pass", [44] = "Redridge Mountains", [45] = "Arathi Highlands", [46] = "Burning Steppes", [47] = "The Hinterlands",
    [51] = "Searing Gorge", [85] = "Tirisfal Glades", [130] = "Silverpine Forest", [139] = "Eastern Plaguelands", [141] = "Teldrassil",
    [148] = "Darkshore", [215] = "Mulgore", [267] = "Hillsbrad Foothills", [331] = "Ashenvale", [357] = "Feralas", [361] = "Felwood",
    [400] = "Thousand Needles", [405] = "Desolace", [406] = "Stonetalon Mountains", [440] = "Tanaris", [490] = "Un'Goro Crater",
    [493] = "Moonglade", [618] = "Winterspring", [1377] = "Silithus", [1497] = "Undercity", [1519] = "Stormwind City",
    [1537] = "Ironforge", [1637] = "Orgrimmar", [1638] = "Thunder Bluff", [1657] = "Darnassus", [616] = "Mount Hyjal",
    [188] = "Shadowglen", [1769] = "Timbermaw Hold", [16593] = "Zephras Isle", [16591] = "Riverglades", [2817] = "Crystalsong Forest", [16560] = "City of Dalaran", [132] = "Coldridge Valley", [9] = "Northshire Valley",
}
-- which landmass a zone is on: crossing the sea is a boat ride, not a short flight
local KALIMDOR = { [14] = 1, [15] = 1, [16] = 1, [17] = 1, [141] = 1, [148] = 1, [188] = 1, [215] = 1, [331] = 1, [357] = 1,
    [361] = 1, [400] = 1, [405] = 1, [406] = 1, [440] = 1, [490] = 1, [493] = 1, [618] = 1, [1377] = 1, [1637] = 1, [1638] = 1,
    [1657] = 1, [616] = 1, [1769] = 1 }
local SKIP_AREAS = { [16651] = true, [16606] = true }      -- the Magram reputation grind; a battleground's turn-ins
-- a race's starting valley: only in that race's first route
local STARTER = { [9] = { Human = true }, [132] = { Dwarf = true, Gnome = true }, [188] = { NightElf = true },
                  ["16593:1"] = { Zephras = true } }
local function landOf(area) if area == 16593 then return "isle" end return KALIMDOR[area] and "K" or "EK" end
env.C_Map = env.C_Map or {}
env.C_Map.GetAreaInfo = function(a) return AREA[a] end

local RACES = { Human = 1, Dwarf = 3, NightElf = 4, Gnome = 7, Zephras = 1 }    -- Zephras Isle's start is open to every race
local function setRace(r) local id = RACES[r]; local nm = r == "Zephras" and "Human" or r; env.UnitRace = function() return nm, nm, id end end
setRace("Human")

---------------------------------------------------------------------------
-- The game's numbers
---------------------------------------------------------------------------
-- experience from level L to L+1 (Classic's formula)
local function xpToLevel(L)
    local diff = 0
    if L == 29 then diff = 1 elseif L == 30 then diff = 3 elseif L == 31 then diff = 6 elseif L >= 32 then diff = 5 * (L - 30) end
    return math.floor(((8 * L) + diff) * (45 + 5 * L) / 100 + 0.5) * 100
end
-- a quest's experience at its level (Classic's quests, by level), less when it's grey to you
local QXP = { { 1, 80 }, { 5, 300 }, { 10, 750 }, { 15, 1250 }, { 20, 1800 }, { 25, 2350 }, { 30, 2900 }, { 35, 3450 },
              { 40, 4050 }, { 45, 4650 }, { 50, 5250 }, { 55, 5900 }, { 60, 6600 } }
local function questXP(ql, pl)
    local base = QXP[#QXP][2]
    for i = 1, #QXP - 1 do
        local a, b = QXP[i], QXP[i + 1]
        if ql <= b[1] then base = a[2] + (b[2] - a[2]) * (ql - a[1]) / (b[1] - a[1]); break end
    end
    local d = pl - ql
    local f = d <= 5 and 1 or d == 6 and 0.8 or d == 7 and 0.6 or d == 8 and 0.4 or d == 9 and 0.2 or 0.1
    return base * f
end
-- experience for a kill of a mob your level (for grinding and the kills quests need)
local function mobXP(L) return 45 + 5 * L end

local RUN = 7                 -- yards a second on foot
local ZONE_TRIP = 600         -- seconds to get to another zone (flight or run)
local SEA_TRIP = 2400         -- seconds to another continent (boat or tram, the wait, and the flights each side)
local SAME_ZONE_HOP = 90      -- seconds between parts of one zone
local PER_QUEST = 40          -- seconds per quest for talking, looting, reading
local PER_KILL = 22           -- seconds a kill takes, rest included
local PER_DROP = 50           -- seconds per item that drops at random from mobs (the luck of the drops)
local DROP_KILLS = 1.6        -- kills each such item takes, on average (their experience counts)
local PER_OBJECT = 18         -- seconds per thing picked up off the ground or used
local GRIND_KILL = 30         -- seconds a kill takes when grinding, rest included
local MIN_BATCH = 8           -- a trip to another zone is for at least this many quests (fewer: half the value)
local STAY = 1.6              -- another zone must pay this much more than the current one to move on
local PRUNE = 0.8             -- a quest paying less than this share of grinding is left out

-- experience an hour from grinding mobs your level
local function grindRate(L) return mobXP(L) / GRIND_KILL * 3600 end

-- what an objective item costs to collect: things on the ground are quick,
-- random drops from mobs cost the kills and the luck
local function itemCost(itemId)
    local D = env.RUIN_QuestData
    local it = D and D.i and D.i[itemId]
    if type(it) ~= "table" then return PER_DROP, DROP_KILLS end
    local npcs = type(it[2]) == "table" and #it[2] or 0
    local objs = type(it[3]) == "table" and #it[3] or 0
    if npcs == 0 then return PER_OBJECT, 0 end          -- from objects, given, bought or made
    if objs > 0 then return (PER_DROP + PER_OBJECT) / 2, DROP_KILLS / 2 end
    return PER_DROP, DROP_KILLS
end

-- how long a quest's objectives take, and the experience its kills give
local function objectiveCost(qid, pl)
    local o = QB.Field(qid, "objectives")
    local secs, kills = 0, 0
    if type(o) == "table" then
        for _, c in ipairs(type(o[1]) == "table" and o[1] or {}) do kills = kills + (tonumber(c[2]) or 1) end
        for _, g in ipairs(type(o[2]) == "table" and o[2] or {}) do secs = secs + PER_OBJECT * (tonumber(g[2]) or 1) end
        for _, it in ipairs(type(o[3]) == "table" and o[3] or {}) do
            local per, k = itemCost(tonumber(it[1]))
            local n = tonumber(it[2]) or 1
            secs = secs + per * n
            kills = kills + k * n
        end
    end
    -- the kills an item's drops take are already in its time; their experience still counts
    local killSecs = 0
    for _, c in ipairs(type(o) == "table" and type(o[1]) == "table" and o[1] or {}) do killSecs = killSecs + PER_KILL * (tonumber(c[2]) or 1) end
    secs = secs + killSecs
    return math.min(secs, 1500), kills * mobXP(pl) * 0.8
end

---------------------------------------------------------------------------
-- What an Alliance character can do
---------------------------------------------------------------------------
local ALLIANCE_BITS = { 1, 3, 4, 7 }      -- race IDs: Human, Dwarf, Night Elf, Gnome
local function hasBit(mask, id) return math.floor(mask / 2 ^ (id - 1)) % 2 == 1 end
local function allianceQuest(qid, race)
    local races = tonumber(QB.Field(qid, "requiredRaces")) or 0
    if races ~= 0 then
        local n = 0
        for _, id in ipairs(ALLIANCE_BITS) do if hasBit(races, id) then n = n + 1 end end
        if n == 0 then return false end                                  -- Horde only
        if n < #ALLIANCE_BITS and not (race and hasBit(races, RACES[race])) then return false end   -- other races' quest
    end
    if (tonumber(QB.Field(qid, "requiredClasses")) or 0) ~= 0 then return false end       -- class quests come in game, for your class
    return true
end
local function level(qid)
    local l = tonumber(QB.Field(qid, "questLevel"))
    if not l or l < 1 then l = tonumber(QB.Field(qid, "requiredLevel")) or 1 end
    return l
end
local function req(qid) return tonumber(QB.Field(qid, "requiredLevel")) or 1 end

-- the quest groups (zone parts), for a race
local function clusters(race)
    pns.Routes = {}                            -- no hand-written routes: every quest is the planner's
    setRace(race or "Human")
    QB.Forget()
    local out, byName = {}, {}
    for _, z in ipairs(QB.Zones()) do
        local qs = {}
        for _, q in ipairs(z.quests) do if allianceQuest(q, race) then qs[#qs + 1] = q end end
        local st = STARTER[z.area] or STARTER[z.area .. ":" .. z.part]
        local starterOk = not st or (race and st[race])
        if #qs >= 3 and not SKIP_AREAS[z.area] and starterOk then
            local key = st and (z.area .. ":" .. z.part) or z.name      -- a starting area stays apart from the rest of its zone
            local cl = byName[key]
            if not cl then
                cl = { area = z.area, part = z.part, name = z.name, quests = {}, lo = z.lo, hi = z.hi, land = landOf(z.area) }
                byName[key] = cl
                out[#out + 1] = cl
            end
            for _, q in ipairs(qs) do cl.quests[#cl.quests + 1] = q end
            cl.lo, cl.hi = math.min(cl.lo, z.lo), math.max(cl.hi, z.hi)
        end
    end
    return out
end

---------------------------------------------------------------------------
-- The character as it levels
---------------------------------------------------------------------------
local function newChar(L)
    -- done: quests turned in (or handled) so far on this character's way, across every route it took;
    -- skip: quests a visit couldn't finish and hand in (never offered again, but not done either)
    return { L = L, xp = 0, done = {}, skip = {}, t = 0, zone = nil, area = nil, steps = {}, zones = {}, zoneList = {} }
end
local function copyChar(c)
    local n = newChar(c.L)
    n.xp, n.t, n.zone, n.area, n.land = c.xp, 0, c.zone, c.area, c.land
    for k, v in pairs(c.done) do n.done[k] = v end
    for k, v in pairs(c.skip) do n.skip[k] = v end
    return n
end
local function gain(c, xp)
    c.xp = c.xp + xp
    while c.L < 60 and c.xp >= xpToLevel(c.L) do
        c.xp = c.xp - xpToLevel(c.L)
        c.L = c.L + 1
        c.leveled = (c.leveled or 0) + 1
    end
end
local function levelF(c) return c.L + c.xp / xpToLevel(c.L) end

-- prerequisites done, or in the set being planned
local function ready(qid, c, inSet)
    for _, p in ipairs(QB.Prereqs(qid)) do
        if not c.done[p] and not (inSet and inSet[p]) then return false end
    end
    return true
end

-- the quests of a group worth doing now
local function doable(cl, c)
    local list, inSet = {}, {}
    for _, q in ipairs(cl.quests) do
        local ql = level(q)
        if not c.done[q] and not c.skip[q] and req(q) <= c.L + 1 and ql <= c.L + 3 and c.L - ql <= 6 then
            -- only quests that pay better than grinding (slow drops and long walks are left out)
            local s, kx = objectiveCost(q, c.L)
            local eff = (questXP(ql, c.L) + kx) / (PER_QUEST + s + 60) * 3600
            if eff >= grindRate(c.L) * PRUNE then inSet[q] = true end
        end
    end
    -- keep a quest only when what it waits on is done or in the set (in a few passes)
    for _ = 1, 4 do
        for q in pairs(inSet) do if not ready(q, c, inSet) then inSet[q] = nil end end
    end
    for _, q in ipairs(cl.quests) do if inSet[q] then list[#list + 1] = q end end
    return list
end

-- experience an hour from doing a group's quests now, and what goes into it
local function valueRaw(cl, c)
    local list = doable(cl, c)
    if #list < 2 then return 0 end
    local tasks = QB.Planner.build(list, nil, nil)
    if #tasks == 0 then return 0 end
    local order = QB.Planner.greedy(tasks, nil)
    local yards = QB.Planner.length(tasks, order, nil)
    local secs, xp = yards / RUN, 0
    for _, q in ipairs(list) do
        local s, kx = objectiveCost(q, c.L)
        secs = secs + PER_QUEST + s
        xp = xp + questXP(level(q), c.L) + kx
    end
    local trip = (c.zone == nil or c.zone == cl.name) and (c.area == cl.area .. ":" .. cl.part and 0 or SAME_ZONE_HOP)
        or (c.land and c.land ~= cl.land) and SEA_TRIP or ZONE_TRIP
    secs = secs + trip
    return xp / secs * 3600, list, xp, secs, trip
end

-- the same zone, level and finished quests give the same answer: remembered per character
local function tripTo(cl, c)
    return (c.zone == nil or c.zone == cl.name) and (c.area == cl.area .. ":" .. cl.part and 0 or SAME_ZONE_HOP)
        or (c.land and c.land ~= cl.land) and SEA_TRIP or ZONE_TRIP
end
local function value(cl, c)
    local done = 0
    for _, q in ipairs(cl.quests) do if c.done[q] or c.skip[q] then done = done + 1 end end
    local key = cl.name .. ":" .. cl.area .. ":" .. cl.part .. ":" .. c.L .. ":" .. done
    c.vcache = c.vcache or {}
    local hit = c.vcache[key]
    if not hit then
        local _, list, xp, secs, trip = valueRaw(cl, c)
        hit = { xp = xp or 0, secs = (secs or 0) - (trip or 0), list = list }
        c.vcache[key] = hit
    end
    if hit.xp == 0 then return 0 end
    local secs = hit.secs + tripTo(cl, c)
    return hit.xp / secs * 3600, hit.list, hit.xp, secs
end

-- step texts
local function addStep(c, s)
    s.lv = math.floor(levelF(c) * 10 + 0.5) / 10
    s.t = math.floor(c.t / 60 + 0.5)           -- minutes since the route's start
    c.steps[#c.steps + 1] = s
end

-- do a group's quests, in Pathfinder's planned order
local function run(c, cl, list)
    if c.zone ~= cl.name then
        if c.zone then
            local sea = c.land and c.land ~= cl.land
            c.t = c.t + (sea and SEA_TRIP or ZONE_TRIP)
            addStep(c, { act = "go", zone = cl.name, text = sea and ("Travel to %s: take the boat across, then fly or run."):format(cl.name)
                or ("Travel to %s (take a flight if you have the path)."):format(cl.name) })
        end
        c.land = cl.land
        c.zone = cl.name
        if not c.zones[cl.name] then c.zones[cl.name] = true; c.zoneList[#c.zoneList + 1] = cl.name end
        c.hearth = c.hearth or {}
        if #list >= 8 and not c.hearth[cl.name] and c.L >= 6 then
            c.hearth[cl.name] = true
            addStep(c, { act = "note", text = ("Set your hearthstone at the inn nearest %s's quests."):format(cl.name) })
        end
    elseif c.area ~= cl.area .. ":" .. cl.part then
        c.t = c.t + SAME_ZONE_HOP
    end
    c.area = cl.area .. ":" .. cl.part
    if not c.zones[cl.name] then c.zones[cl.name] = true; c.zoneList[#c.zoneList + 1] = cl.name end
    local steps = QB.ZoneRoute(list) or {}
    -- Only what this visit can finish: a quest done earlier on the way (even in an
    -- earlier route, or brought back as a prerequisite from another zone) isn't
    -- offered again, and a quest the visit doesn't hand in isn't taken on (it
    -- would sit in the log at the route's end).
    do
        local handIn = {}
        for _, s in ipairs(steps) do if s.act == "turnin" and s.qid and not c.done[s.qid] then handIn[s.qid] = true end end
        -- and a quest that waits on one of those dropped can't be taken either
        local changed = true
        while changed do
            changed = false
            for q in pairs(handIn) do
                for _, p in ipairs(QB.Prereqs(q)) do
                    if not c.done[p] and not handIn[p] then handIn[q] = nil; changed = true; break end
                end
            end
        end
        local keepQ = function(q) return q and not c.done[q] and handIn[q] end
        local kept = {}
        for _, s in ipairs(steps) do
            if s.act == "complete" and s.qids and #s.qids > 1 then
                local ids, names = {}, {}
                for _, q in ipairs(s.qids) do
                    if keepQ(q) then ids[#ids + 1] = q; local i = QB.Quest(q); names[#names + 1] = i and i.name or ("Quest " .. q) end
                end
                if #ids > 0 then
                    if #ids < #s.qids then
                        s.qid, s.qids = ids[1], ids
                        s.quest = (#names <= 2 and table.concat(names, " + ") or ("%s + %d more"):format(names[1], #names - 1)):sub(1, 60)
                    end
                    kept[#kept + 1] = s
                end
            elseif s.act == "accept" or s.act == "complete" or s.act == "turnin" then
                if keepQ(s.qid) then kept[#kept + 1] = s end
            else
                kept[#kept + 1] = s
            end
        end
        for _, q in ipairs(list) do if not handIn[q] and not c.done[q] then c.skip[q] = true end end
        steps = kept
    end
    local xpOf, timeOf = {}, {}
    for _, q in ipairs(list) do
        local s, kx = objectiveCost(q, c.L)
        timeOf[q], xpOf[q] = s, kx
    end
    local tasks = QB.Planner.build(list, nil, nil)
    local _, yards = QB.Plan(list, nil)
    local walkPer = (yards or 0) / RUN / math.max(1, #steps)
    for _, s in ipairs(steps) do
        c.t = c.t + walkPer + 10
        local qids = s.qids or { s.qid }
        if s.act == "complete" then
            for _, q in ipairs(qids) do
                if timeOf[q] then c.t = c.t + timeOf[q]; gain(c, xpOf[q] or 0); timeOf[q] = nil end
            end
        elseif s.act == "turnin" and s.qid and not c.done[s.qid] then
            c.t = c.t + PER_QUEST * 0.5
            gain(c, questXP(level(s.qid), c.L))
            c.done[s.qid] = true
        elseif s.act == "accept" then
            c.t = c.t + PER_QUEST * 0.5
        end
        if s.qid and (s.act == "accept" or s.act == "turnin" or s.act == "complete") and not s.zone then s.zone = cl.name end
        addStep(c, s)
        if c.leveled then
            c.leveled = nil
            if c.L % 2 == 0 and c.L >= 4 then
                addStep(c, { act = "note", train = c.L, text = ("Level %d: visit your class trainer for new spells when you're next in town."):format(c.L) })
            end
        end
    end
    -- quests in a prerequisite chain from elsewhere count as done once they're in the steps,
    -- and every quest this visit took on is handled (one with no hand-in step won't be offered again)
    for _, s in ipairs(steps) do if s.act == "turnin" and s.qid then c.done[s.qid] = true end end
end

---------------------------------------------------------------------------
-- Grinding: to a level, or a part of one
---------------------------------------------------------------------------
-- "level 25", "70% through level 43"
local function levelText(T)
    local L = math.floor(T + 1e-6)
    local pct = math.floor((T - L) * 100 + 0.5)
    if pct <= 2 then return ("level %d"):format(L) end
    if pct >= 98 then return ("level %d"):format(L + 1) end
    return ("%d%% through level %d"):format(pct, L)
end
local function xpTo(c, T)
    local need, L, xp = 0, c.L, c.xp
    while L + xp / xpToLevel(L) < T - 1e-9 and L < 60 do
        local goal = (L + 1 <= T) and xpToLevel(L) or math.floor((T - L) * xpToLevel(L))
        need = need + (goal - xp)
        if L + 1 <= T then L, xp = L + 1, 0 else xp = goal end
    end
    return math.max(0, need)
end
local function grindTo(c, T, zone, why)
    local need = xpTo(c, T)
    if need <= 0 then return end
    local kills = math.ceil(need / mobXP(c.L))
    c.t = c.t + need / grindRate(c.L) * 3600
    local from = c.L
    gain(c, need)
    -- one step for one stretch of grinding in one place
    local last = c.steps[#c.steps]
    if last and last.grind and last.zone == zone then
        kills = kills + last.grind.kills
        from = last.grind.from
        c.steps[#c.steps] = nil
    end
    addStep(c, { act = "go", zone = zone, grind = { kills = kills, from = from },
        text = ("Kill level %d-%d mobs around %s until %s (%s)%s."):format(from - 1, math.max(from + 1, c.L), zone or "here", levelText(T),
            kills < 10 and "a few kills" or ("about %d kills"):format(kills), why and (", " .. why) or "") })
    if c.leveled then
        c.leveled = nil
        if c.L % 2 == 0 then addStep(c, { act = "note", train = c.L, text = ("Level %d: visit your class trainer for new spells when you're next in town."):format(c.L) }) end
    end
end

-- the level (with its part) at which a group's next few quests open up
local function unlockAt(cl, c, few)
    local opens = {}
    for _, q in ipairs(cl.quests) do
        if not c.done[q] and not c.skip[q] and ready(q, c) then
            local need = math.max(req(q) - 1, level(q) - 3)
            if need > levelF(c) then opens[#opens + 1] = need end
        end
    end
    table.sort(opens)
    return opens[few or 3]
end

---------------------------------------------------------------------------
-- Dungeons (you make a group)
---------------------------------------------------------------------------
local DUNGEON_RUN = 75 * 60     -- a run with a group, start to finish
local DUNGEON_FORM = 15 * 60    -- finding the group and getting there
local DUNGEON_PICKUP = 90       -- each quest picked up outside, on the way
local DUNGEON_XP = 1.5          -- your share of the mobs (elites give double), against grinding alone for the same time
local DUNGEON_LAND = { ["Ragefire Chasm"] = "K", ["Wailing Caverns"] = "K", ["Blackfathom Deeps"] = "K", ["Razorfen Kraul"] = "K",
    ["Razorfen Downs"] = "K", ["Zul'Farrak"] = "K", ["Maraudon"] = "K", ["Dire Maul"] = "K" }
local function dungeonQuests(d, c)
    local list, set = {}, {}
    for _, e in ipairs(QB.DungeonQuests(d) or {}) do
        local q = e.id
        local ql = level(q)
        if allianceQuest(q) and not c.done[q] and not c.skip[q] and req(q) <= c.L + 1 and ql <= c.L + 4 and c.L - ql <= 5 then
            list[#list + 1] = e; set[q] = true
        end
    end
    -- only what's open now (its earlier quests done, or in this run)
    local out = {}
    for _, e in ipairs(list) do
        local ok = true
        for _, p in ipairs(QB.Prereqs(e.id)) do if not c.done[p] and not set[p] then ok = false end end
        if ok then out[#out + 1] = e end
    end
    return out
end
local function dungeonValue(d, c)
    if d.raid or (c.dungeons and c.dungeons[d.name]) then return 0 end
    local lo, hi = tostring(d.levels):match("(%d+)%-(%d+)")
    lo, hi = tonumber(lo), tonumber(hi)
    if not lo or c.L < lo + 1 or c.L > hi - 2 then return 0 end
    local qs = dungeonQuests(d, c)
    if #qs < 2 then return 0 end
    local xp = grindRate(c.L) * DUNGEON_XP * DUNGEON_RUN / 3600
    for _, e in ipairs(qs) do xp = xp + questXP(level(e.id), c.L) end
    local land = DUNGEON_LAND[d.name] or "EK"
    local trip = (c.land and c.land ~= land) and SEA_TRIP or ZONE_TRIP
    local secs = DUNGEON_RUN + DUNGEON_FORM + #qs * (PER_QUEST + DUNGEON_PICKUP) + trip
    return xp / secs * 3600, qs, xp, secs, land
end
local function runDungeon(c, d, qs, land)
    local set = {}
    for _, e in ipairs(qs) do set[e.id] = true end
    local steps = QB.DungeonRoute(d, qs) or {}
    local sea = c.land and c.land ~= land
    c.t = c.t + (sea and SEA_TRIP or ZONE_TRIP) + DUNGEON_FORM
    addStep(c, { act = "go", text = ("Dungeon: pick up the quests for %s below, make a group and run it (about %d minutes with the group)."):format(d.name, DUNGEON_RUN / 60) })
    local ran = false
    for _, s in ipairs(steps) do
        if not s.qid or set[s.qid] then
            c.t = c.t + 10
            if s.act == "accept" then c.t = c.t + PER_QUEST * 0.5 + DUNGEON_PICKUP end
            if not ran and (s.act == "complete" or (s.act ~= "accept" and s.act ~= "turnin")) then
                ran = true
                c.t = c.t + DUNGEON_RUN
                gain(c, grindRate(c.L) * DUNGEON_XP * DUNGEON_RUN / 3600)
            end
            if s.act == "turnin" and s.qid and not c.done[s.qid] then
                if not ran then ran = true; c.t = c.t + DUNGEON_RUN; gain(c, grindRate(c.L) * DUNGEON_XP * DUNGEON_RUN / 3600) end
                c.t = c.t + PER_QUEST * 0.5
                gain(c, questXP(level(s.qid), c.L))
                c.done[s.qid] = true
            end
            addStep(c, s)
            if c.leveled then
                c.leveled = nil
                if c.L % 2 == 0 then addStep(c, { act = "note", train = c.L, text = ("Level %d: visit your class trainer for new spells when you're next in town."):format(c.L) }) end
            end
        end
    end
    if not ran then c.t = c.t + DUNGEON_RUN; gain(c, grindRate(c.L) * DUNGEON_XP * DUNGEON_RUN / 3600) end
    for _, e in ipairs(qs) do c.done[e.id] = true end
    c.dungeons = c.dungeons or {}
    c.dungeons[d.name] = true
    c.land, c.zone, c.area = land, "dungeon:" .. d.name, nil
end

---------------------------------------------------------------------------
-- The fastest way: one character from START_LEVEL to 60
---------------------------------------------------------------------------
local START_LEVEL = tonumber(os.getenv("FAST_START") or "") or 10
-- the starting valleys and races' own zones are the starting routes' (they take you to about 10);
-- Zephras Isle is out of reach from the other starts at that level, so it's left out
local HOME_ZONES = { ["Elwynn Forest"] = true, ["Dun Morogh"] = true, ["Teldrassil"] = true, ["Zephras Isle"] = true }
local cls = {}
for _, cl in ipairs(clusters("Human")) do
    if not STARTER[cl.area] and not STARTER[cl.area .. ":" .. cl.part] and not HOME_ZONES[cl.name] then cls[#cls + 1] = cl end
end
QB.Forget(); setRace("Human"); pns.Routes = {}
local dungeons = {}
for _, d in ipairs(pns.DungeonQuestIndex or {}) do if not d.raid then dungeons[#dungeons + 1] = d end end

local SEA_STAY = 0.75          -- a zone across the sea is worth this much of its rate (the trip breaks the flow)
local BACK_AGAIN = 0.75        -- a zone you already left, for fewer than a dozen quests
local BRIDGE = 2.0             -- grind up to this many levels where you are to open the next quests here
local c = newChar(START_LEVEL)
local guard = 0
while c.L < 60 and guard < 500 do
    guard = guard + 1
    local best, bestV, bestList, bestD, bestDq, bestLand
    for _, cl in ipairs(cls) do
        local v, list = value(cl, c)
        if c.zone == cl.name then v = v * STAY
        elseif list and #list < 3 then v = 0
        elseif list and #list < MIN_BATCH then v = v * 0.5 end
        -- no going back and forth: another continent, or a zone already left, must pay well more
        if c.zone ~= cl.name and list then
            if c.land and c.land ~= cl.land then v = v * SEA_STAY end
            if c.left and c.left[cl.name] and #list < 12 then v = v * BACK_AGAIN end
        end
        if v > (bestV or 0) then best, bestV, bestList, bestD = cl, v, list, nil end
    end
    for _, d in ipairs(dungeons) do
        local v, qs, _, _, land = dungeonValue(d, c)
        if v > (bestV or 0) then best, bestV, bestD, bestDq, bestLand = nil, v, d, qs, land end
    end
    -- worse than grinding: grind instead (here, until the next quests open up)
    local here
    for _, cl in ipairs(cls) do if cl.name == c.zone then here = cl end end
    local moving = bestD or (best and best.name ~= c.zone)
    -- smoothing: a little grinding where you are, so this zone's next quests open, beats a trip away
    local bridged = false
    if here and moving then
        local T
        for _, cl in ipairs(cls) do
            if cl.name == c.zone then
                local t = unlockAt(cl, c, 3)
                if t and (not T or t < T) then T = t end
            end
        end
        if T and T - levelF(c) <= BRIDGE then
            local c2 = copyChar(c)
            local gx = xpTo(c2, T)
            gain(c2, gx); c2.zone, c2.area, c2.land = c.zone, c.area, c.land
            local qv, qx, qs = 0, 0, 0
            for _, cl in ipairs(cls) do
                if cl.name == c.zone then
                    local v, list, xp, secs = value(cl, c2)
                    if list and #list >= 3 and v > qv then qv, qx, qs = v, xp, secs end
                end
            end
            if qx > 0 then
                local combined = (gx + qx) / (gx / grindRate(c.L) * 3600 + qs) * 3600
                if combined >= (bestV or 0) * 0.92 / STAY then
                    grindTo(c, T, c.zone, "so the next quests here open up")
                    bridged = true
                end
            end
        end
    end
    if not bridged then
        if not bestV or bestV < grindRate(c.L) then
            -- nothing pays better than grinding: grind until something opens up (at most a level at a time)
            local T
            for _, cl in ipairs(cls) do
                local t = unlockAt(cl, c, 4)
                if t and (not T or t < T) then T = t end
            end
            T = math.min(T or (c.L + 1), c.L + 1)
            if T <= levelF(c) + 0.02 then T = math.min(60, levelF(c) + 0.5) end
            local zone = c.zone and not c.zone:find("^dungeon:") and c.zone
            if not zone then
                local bd
                for _, cl in ipairs(cls) do
                    local d = math.abs((cl.lo + cl.hi) / 2 - c.L)
                    if not bd or d < bd then zone, bd = cl.name, d end
                end
            end
            grindTo(c, T, zone, "until quests open up")
        elseif bestD then
            if c.zone then c.left = c.left or {}; c.left[c.zone] = true end
            runDungeon(c, bestD, bestDq, bestLand)
        else
            if c.zone and c.zone ~= best.name then c.left = c.left or {}; c.left[c.zone] = true end
            run(c, best, bestList)
        end
    end
    if os.getenv("PLAN_DEBUG") then io.stderr:write(("L%.2f %s %.0f min\n"):format(levelF(c), tostring(c.zone), c.t / 60)) end
end
io.stderr:write(("fastest: %d steps, %.1f hours, level %.2f\n"):format(#c.steps, c.t / 3600, levelF(c)))

---------------------------------------------------------------------------
-- Split into as few routes as fit (a route ends at a trip to another zone)
---------------------------------------------------------------------------
local BREAK_AT = 230        -- a route ends at the next trip after this many steps
local MAX_STEPS = 290
local segs, cur = {}, {}
for i, s in ipairs(c.steps) do
    local trip = s.act == "go" and s.text and (s.text:find("^Travel to %u[^:]*[:%(]") or s.text:find("^Dungeon:"))
    if (#cur >= BREAK_AT and trip) or #cur >= MAX_STEPS then segs[#segs + 1] = cur; cur = {} end
    cur[#cur + 1] = s
end
if #cur > 0 then
    -- a short last part joins the one before when it fits
    if #segs > 0 and #segs[#segs] + #cur <= MAX_STEPS + 20 then
        for _, s in ipairs(cur) do table.insert(segs[#segs], s) end
    else segs[#segs + 1] = cur end
end
local routes = {}
for i, steps in ipairs(segs) do
    local lo = i == 1 and START_LEVEL or routes[i - 1].endLevel          -- each picks up where the one before ends
    local last = steps[#steps].lv or 60
    local hi = i == #segs and 60 or math.floor(last)
    local t0 = steps[1].t or 0
    local zones, seen = {}, {}
    for _, s in ipairs(steps) do
        s.t = (s.t or 0) - t0
        local z = s.zone
        if z and not seen[z] and not tostring(z):find("^dungeon:") then seen[z] = true; zones[#zones + 1] = z end
    end
    local xp = 0
    for L = lo, hi - 1 do xp = xp + xpToLevel(L) end
    local minutes = steps[#steps].t
    routes[i] = { id = ("fast_a_%02d"):format(lo), title = ("%d-%d Fastest Route"):format(lo, hi), startLevel = lo, endLevel = hi,
                  steps = steps, zones = zones, minutes = minutes, xph = math.floor(xp / math.max(1, minutes * 60) * 3600 / 100) * 100 }
end
table.insert(routes[1].steps, 1, { act = "note", lv = START_LEVEL, t = 0,
    text = ("Levels 1-%d: play your race's starting routes (Levelling) first; this route picks up at level %d in %s%s."):format(START_LEVEL, START_LEVEL,
        routes[1].zones[1] or "the next zone", (routes[1].zones[1] == "Darkshore") and " (from Stormwind or Ironforge: the boat at Menethil Harbor to Auberdine; from Darnassus: the boat at Rut'theran Village)" or "") })
for i, r in ipairs(routes) do
    local n = routes[i + 1]
    if n then
        r.next = { n.id }
        r.steps[#r.steps + 1] = { act = "note", next = { n.id }, lv = r.steps[#r.steps].lv, t = r.minutes, text = "Route done. Start next: " .. n.title }
    else
        r.steps[#r.steps + 1] = { act = "note", lv = 60, t = r.minutes, text = "Level 60: route done." }
    end
    io.stderr:write(("  %s: %d steps, %d min, %s\n"):format(r.title, #r.steps, r.minutes, table.concat(r.zones, ", ")))
end

---------------------------------------------------------------------------
-- Write them into Routes.lua (the fastest routes are replaced; nothing else changes)
---------------------------------------------------------------------------
local function q(s) return ("%q"):format(s) end
local src = io.open(PF .. "/Routes.lua"):read("*a")
-- drop the old fastest routes (each starts at "\n    {\n        id = \"fast_" and ends at its "\n    },")
while true do
    local s = src:find('\n    {\n        id = "fast_', 1, true)
    if not s then break end
    local e = src:find("\n    },", s + 1, true)
    src = src:sub(1, s - 1) .. src:sub(e + #"\n    },")
end
src = src:gsub("\n    %-%- fastest Alliance levelling routes[^\n]*", "")
local lines = { "", "    -- fastest Alliance levelling routes (tests/tools/plan_fastest.lua), " .. os.date("%Y-%m-%d") }
local function w(s) lines[#lines + 1] = s end
for _, r in ipairs(routes) do
    local zs = {}
    for _, z in ipairs(r.zones) do zs[#zs + 1] = q(z) end
    local nx = {}
    for _, id in ipairs(r.next or {}) do nx[#nx + 1] = q(id) end
    w(("    {\n        id = %s, title = %s, faction = \"Alliance\", author = \"RUIN planner\", zone = %s, levels = %s, plan = true, fastest = true,"):format(
        q(r.id), q(r.title), q(r.zones[1] or ""), q(r.startLevel .. "-" .. r.endLevel)))
    w(("        startLevel = %d, endLevel = %d, minutes = %d, xph = %d, zones = { %s }, next = { %s },"):format(
        r.startLevel, r.endLevel, r.minutes, r.xph, table.concat(zs, ", "), table.concat(nx, ", ")))
    w("        steps = {")
    for _, s in ipairs(r.steps) do
        local parts = { "act = " .. q(s.act) }
        if s.quest then parts[#parts + 1] = "quest = " .. q(s.quest) end
        if s.qid then parts[#parts + 1] = "qid = " .. s.qid end
        if s.qids and #s.qids > 1 then
            local t = {}
            for _, x in ipairs(s.qids) do t[#t + 1] = tostring(x) end
            parts[#parts + 1] = "qids = { " .. table.concat(t, ", ") .. " }"
        end
        if s.text and s.text ~= "" then parts[#parts + 1] = "text = " .. q(s.text) end
        if s.zone and s.act == "go" and not tostring(s.zone):find("^dungeon:") then parts[#parts + 1] = "zone = " .. q(s.zone) end
        if s.train then parts[#parts + 1] = "train = " .. s.train end
        if s.next then
            local t = {}
            for _, x in ipairs(s.next) do t[#t + 1] = q(x) end
            parts[#parts + 1] = "next = { " .. table.concat(t, ", ") .. " }"
        end
        parts[#parts + 1] = ("lv = %s, t = %d"):format(tostring(s.lv), math.floor((s.t or 0) + 0.5))
        w("            { " .. table.concat(parts, ", ") .. " },")
    end
    w("        },")
    w("    },")
end
local anchor = "\n    -- routes that aren't Alliance levelling"
local at = src:find(anchor, 1, true)
assert(at, "Routes.lua: no place for the fastest routes")
src = src:sub(1, at - 1) .. table.concat(lines, "\n") .. src:sub(at)
local fh = assert(io.open(OUT, "w"))
fh:write(src)
fh:close()
io.stderr:write(("wrote %d fastest routes to %s\n"):format(#routes, OUT))
