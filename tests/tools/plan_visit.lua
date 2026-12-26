-- What both route planners share about levels: a quest is only picked up once the
-- character is high enough for it. Loaded by plan_routes.lua and plan_fastest.lua:
--
--   local V = dofile(TOOLS .. "/plan_visit.lua")(E)
--
-- E: QB, D (the quest data), level(qid), req(qid), questXP(ql, L),
--    objectiveCost(qid, L), xpToLevel(L), levelF(c), gain(c, xp), addStep(c, step),
--    RUN and PER_QUEST.
--
-- A visit may count on quests that open up a level on, when the quests before
-- them are enough to get there. It starts with what's open and plans the rest of
-- the visit again each time a level opens more.
return function(E)
    local QB, level, req, levelF = E.QB, E.level, E.req, E.levelF
    local V = {}

    -- The experience numbers are estimates, so a level reached on the way counts
    -- once the character is a little past it. The level a route starts at, or one a
    -- step says to grind to (c.sure), counts as it is.
    V.MARGIN = 0.1
    V.HARD = 4            -- a target this many levels above you is too much on your own

    function V.high(c, q)
        local r = req(q)
        return r <= (c.sure or 1) or levelF(c) >= r + V.MARGIN
    end

    -- the level of the toughest thing a quest has you kill (0: nothing, or not known)
    local tough = {}
    function V.toughest(q)
        if tough[q] then return tough[q] end
        local D, top = E.D, 0
        local function lowest(ids)
            local lo
            for _, id in ipairs(ids) do
                local n = D.n and D.n[id]
                local lv = type(n) == "table" and tonumber(n[2])
                -- (9999: the data doesn't know its level; a friend's is someone to talk to)
                if lv and lv < 100 and not (type(n[8]) == "string" and n[8]:find("A")) then lo = lo and math.min(lo, lv) or lv end
            end
            return lo or 0
        end
        local o = QB.Field(q, "objectives")
        if type(o) == "table" then
            for _, x in ipairs(type(o[1]) == "table" and o[1] or {}) do top = math.max(top, lowest({ x[1] })) end
            for _, x in ipairs(type(o[3]) == "table" and o[3] or {}) do
                local it = D.i and D.i[x[1]]
                if type(it) == "table" and type(it[2]) == "table" and not (type(it[3]) == "table" and #it[3] > 0) then
                    top = math.max(top, lowest(it[2]))
                end
            end
        end
        tough[q] = top
        return top
    end
    function V.tooTough(c, q) return V.toughest(q) > c.L + V.HARD end

    -- of the quests left, those that can be picked up now, or once others of them are handed in
    local function open(c, left, have)
        local set = {}
        for q in pairs(left) do if have[q] or V.high(c, q) then set[q] = true end end
        local changed = true
        while changed do
            changed = false
            for q in pairs(set) do
                if not have[q] then
                    for _, p in ipairs(QB.Prereqs(q)) do
                        if not c.done[p] and not set[p] then set[q] = nil; changed = true; break end
                    end
                end
            end
        end
        return set
    end

    -- the quests of the list a visit gets to: those open now, and those the experience on the way opens
    function V.reach(c, list)
        local left = {}
        for _, q in ipairs(list) do left[q] = true end
        local s = { L = c.L, xp = c.xp, sure = c.sure, done = c.done }
        local counted = {}
        while true do
            local set, more = open(s, left, {}), false
            for _, q in ipairs(list) do
                if set[q] and not counted[q] then
                    counted[q], more = true, true
                    local _, kx = E.objectiveCost(q, c.L)
                    E.gain(s, E.questXP(level(q), c.L) + kx)
                end
            end
            if not more then break end
        end
        local out = {}
        for _, q in ipairs(list) do if counted[q] then out[#out + 1] = q end end
        return out
    end

    local function name(q) local i = QB.Quest(q); return i and i.name or ("Quest " .. q) end
    -- a planned stop as a route step (as QB.ZoneRoute writes them)
    local function stepOf(t)
        if t.qids then
            local names, texts = {}, {}
            for _, q in ipairs(t.qids) do
                names[#names + 1] = name(q)
                local d = QB.DoText(q)
                if d ~= "" then texts[#texts + 1] = d end
            end
            return { act = "complete", quest = QB.GroupLabel(names):sub(1, 60), qid = t.qids[1], qids = { unpack(t.qids) },
                     text = QB.JoinTexts(texts):sub(1, 120) }
        end
        local text = t.kind == "accept" and QB.AcceptText(t.qid) or t.kind == "turnin" and QB.TurninText(t.qid) or QB.DoText(t.qid)
        return { act = t.kind, quest = name(t.qid), qid = t.qid, text = (text or ""):sub(1, 120) }
    end

    -- Do the list's quests in Pathfinder's planned order. Ones that didn't open in
    -- the end stay for a later visit; ones that can't be handed in are never offered
    -- again (c.skip). leveled(c) is called after a step that gained a level.
    function V.visit(c, zone, list, leveled)
        local left, have, timeOf, xpOf, pos = {}, {}, {}, {}, nil
        for _, q in ipairs(list) do
            if not c.done[q] then left[q] = true end
            timeOf[q], xpOf[q] = E.objectiveCost(q, c.L)
        end
        while true do
            local set, now, n = open(c, left, have), {}, 0
            for _, q in ipairs(list) do if set[q] then now[#now + 1] = q end end
            for _ in pairs(left) do n = n + 1 end
            if #now == 0 then break end
            local plan, yards = QB.Plan(now, pos, have)
            local handIn = {}
            for _, t in ipairs(plan) do if t.kind == "turnin" then handIn[t.qid] = true end end
            local lost = false
            for _, q in ipairs(now) do
                if not handIn[q] then left[q], c.skip[q], lost = nil, true, true end
            end
            if not lost then
                local walk = (yards or 0) / E.RUN / math.max(1, #plan)
                for _, t in ipairs(plan) do
                    c.t = c.t + walk + 10
                    if t.kind == "accept" then
                        c.t = c.t + E.PER_QUEST * 0.5
                        have[t.qid] = "log"
                    elseif t.kind == "complete" then
                        for _, q in ipairs(t.qids or { t.qid }) do
                            if timeOf[q] then c.t = c.t + timeOf[q]; E.gain(c, xpOf[q] or 0); timeOf[q] = nil end
                            have[q] = "ready"
                        end
                    else
                        c.t = c.t + E.PER_QUEST * 0.5
                        E.gain(c, E.questXP(level(t.qid), c.L))
                        c.done[t.qid] = true
                        left[t.qid], have[t.qid], n = nil, nil, n - 1
                        set[t.qid] = nil
                    end
                    pos = t.at or pos
                    local s = stepOf(t)
                    s.zone = zone
                    E.addStep(c, s)
                    leveled(c)
                    -- high enough for more of the visit's quests now: plan the rest again with them
                    if n > 0 then
                        local more = false
                        for q in pairs(open(c, left, have)) do if not set[q] then more = true; break end end
                        if more then break end
                    end
                end
            end
        end
    end

    -- a number that changes when a route's steps do: Pathfinder finds your place again
    -- on a route that an update rebuilt
    function V.stamp(steps)
        local h = 7
        for _, s in ipairs(steps) do
            local line = s.act .. (s.qid or "") .. (s.qid and "" or s.text or "")
            for i = 1, #line do h = (h * 31 + line:byte(i)) % 1000000007 end
        end
        return h
    end

    return V
end
