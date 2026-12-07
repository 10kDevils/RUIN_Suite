-- RUIN Core: Settings > Customization, the game frames' looks moved from
-- Pathfinder, with Pathfinder's tracker and waypoint sections added to it.
-- Runs inside run_features.lua.
local alice, check = T.alice, T.check

print("Core: Settings > Customization")
do
    local env, ns = alice.env, alice.ns
    local CU = ns.Customize
    check(CU and env.RUIN_API.Looks and env.RUIN_API.Minimap and env.RUIN_API.Objectives and env.RUIN_API.WorldMap,
        "the game frames' looks are Core's")
    check(alice.mns.RUIN_Pathfinder.Minimap == env.RUIN_API.Minimap, "Pathfinder uses Core's")
    ns.UI:SelectSettingsTab("Customization")
    local st = ns.UI.settings.tabs
    st:Select(2)
    local titles = table.concat(CU.titles or {}, ",")
    check(titles == "Game Frames,Tracker,Waypoint,Pathfinder Controls", "the tab holds Game Frames and Pathfinder's sections (" .. titles .. ")")
    local pfNames
    for _, t in ipairs(alice.subtabs) do
        if t.names and t.names[1] == "Quests" then pfNames = table.concat(t.names, ",") end
    end
    check(pfNames == nil or pfNames == "Quests,Guide,Routes,Record,Group", "Pathfinder no longer has its own Customization tab")
    -- one look for everything, the tracker and waypoint included
    local pf = env.RUIN_API:GetModule("Pathfinder")
    local L = env.RUIN_API.Looks
    check(L.SetAllStyles("codex") and L.AllStyles() == "codex" and pf.TrackerStyle() == "codex" and pf.PinStyle() == "codex"
        and env.RUIN_API.WorldMap.Style() == "codex", "All styles reaches the frames, the tracker and the waypoint")
    L.SetAllStyles("blizzard")
    -- the looks set in Pathfinder come along once
    local to = {}
    CU.Migrate(to, { mmStyle = "muster", otAlpha = 0.5, route = "x" })
    check(to.mmStyle == "muster" and to.otAlpha == 0.5 and to.route == nil, "the frame looks you set in Pathfinder carry over")
    local again = { lookFromPathfinder = true }
    CU.Migrate(again, { mmStyle = "muster" })
    check(again.mmStyle == nil, "only once")
    check(env.RUIN_CoreCharDB and env.RUIN_CoreCharDB.lookFromPathfinder, "kept per character in Core")
    -- the experience bar: modern looks flatten it on a panel, Blizzard gives everything back
    local XP = env.RUIN_API.XPBar
    local function region(alpha)
        local r = { a = alpha }
        function r:SetAlpha(a) self.a = a end
        function r:GetAlpha() return self.a end
        return r
    end
    local fillTex = { tex = "Interface\\TargetingFrame\\UI-StatusBar" }
    function fillTex:SetTexture(t) self.tex = t end
    function fillTex:GetTexture() return self.tex end
    local bar = env.CreateFrame("Frame", "RuinTestXPBar", env.UIParent)
    bar:SetSize(1024, 13)
    bar.col = { 0.58, 0, 0.55 }
    function bar:GetStatusBarTexture() return fillTex end
    function bar:SetStatusBarColor(r, g, b) self.col = { r, g, b } end
    function bar:GetStatusBarColor() return self.col[1], self.col[2], self.col[3] end
    env.MainMenuExpBar = bar
    env.MainMenuXPBarTexture0, env.MainMenuXPBarTexture1 = region(1), region(1)
    check(XP.SetStyle("pathfinder") and fillTex.tex:find("WHITE8X8") and env.MainMenuXPBarTexture0.a == 0,
        "a modern look flattens the experience bar and hides its art")
    local a = env.RUIN_API.Looks.Scheme("pathfinder").accent
    check(#XP.errors == 0, "no errors styling the bar (" .. tostring(XP.errors[1]) .. ")"); check(math.abs(bar.col[1] - a[1]) < 0.01 and math.abs(bar.col[2] - a[2]) < 0.01, "in the look's color")
    check(L.AllStyles() ~= "pathfinder", "All styles reads mixed while only the bar differs")
    XP.SetStyle("blizzard")
    check(fillTex.tex == "Interface\\TargetingFrame\\UI-StatusBar" and env.MainMenuXPBarTexture0.a == 1
        and math.abs(bar.col[1] - 0.58) < 0.01, "Blizzard gives the bar back as it was")
    check(L.SetAllStyles("codex") and XP.Style() == "codex", "All styles includes the experience bar")
    L.SetAllStyles("blizzard")
    env.MainMenuExpBar, env.MainMenuXPBarTexture0, env.MainMenuXPBarTexture1 = nil, nil, nil
    -- newer clients: the bars sit in a status tracking container, each a frame holding a StatusBar
    local fill2 = { tex = "atlas-fill" }
    function fill2:SetTexture(t) self.tex = t end
    function fill2:GetTexture() return self.tex end
    local sb = env.CreateFrame("Frame", nil, env.UIParent)
    sb:SetSize(800, 10)
    sb.col = { 1, 1, 1 }
    function sb:GetStatusBarTexture() return fill2 end
    function sb:SetStatusBarColor(r, g, b) self.col = { r, g, b } end
    function sb:GetStatusBarColor() return self.col[1], self.col[2], self.col[3] end
    local tick = env.CreateFrame("Button", nil, sb)
    tick:SetSize(16, 16)
    local tickArt = region(1)
    function tick:GetNormalTexture() return tickArt end
    local expBar = { StatusBar = sb, ExhaustionTick = tick, ExhaustionLevelFillBar = { SetTexture = function() end, SetVertexColor = function() end } }
    local frameArt = region(1)
    env.MainStatusTrackingBarContainer = { bars = { expBar }, BarFrameTexture = frameArt }
    check(XP.Report():find("xp", 1, true), "a bar in the status tracking container is found: " .. XP.Report())
    XP.SetStyle("muster")
    check(fill2.tex:find("WHITE8X8") and frameArt.a == 0, "and styled, with the container's frame art hidden")
    check(tickArt.a == 0 and #XP.errors == 0, "the rested marker's art gives way to a glow in the look's accent")
    XP.SetStyle("blizzard")
    check(fill2.tex == "atlas-fill" and frameArt.a == 1 and tickArt.a == 1, "and given back, the marker too")
    env.MainStatusTrackingBarContainer = nil
    st:Select(1)
end

print("Core: the objective tracker keeps up with quest progress")
do
    local env, ns = T.alice.env, T.alice.ns
    local OT = ns.Objectives
    local f = env.ObjectiveTrackerFrame or env.CreateFrame("Frame", "ObjectiveTrackerFrame", env.UIParent)
    env.ObjectiveTrackerFrame = f
    f:Show()
    local updates = 0
    local realMgr = env.ObjectiveTrackerManager
    env.ObjectiveTrackerManager = { UpdateAll = function() updates = updates + 1 end }
    local QL = env.C_QuestLog
    local saved = { QL.GetNumQuestWatches, QL.GetQuestIDForQuestWatchIndex, QL.GetQuestObjectives, QL.IsComplete }
    local have = 3
    QL.GetNumQuestWatches = function() return 1 end
    QL.GetQuestIDForQuestWatchIndex = function() return 501 end
    QL.GetQuestObjectives = function() return { { numFulfilled = have, numRequired = 10, finished = false } } end
    QL.IsComplete = function() return false end
    local realCombat = env.InCombatLockdown
    local combat = false
    env.InCombatLockdown = function() return combat end
    local function news() Server.fire(T.alice, "QUEST_LOG_UPDATE"); Server:Advance(0.5) end
    news()
    local first = updates
    check(first >= 1, "quest news: the game is asked to redraw the tracker")
    news()
    check(updates == first, "nothing changed: no extra redraw")
    have = 4
    news()
    check(updates == first + 1, "a kill counted (3/10 -> 4/10): one redraw")
    have = 5
    for _ = 1, 5 do Server.fire(T.alice, "QUEST_WATCH_UPDATE") end
    Server:Advance(0.5)
    check(updates == first + 2, "a burst of quest events: one redraw")
    combat = true
    have = 6
    news()
    check(updates == first + 2, "not in combat (the tracker's item buttons are protected then)")
    combat = false
    Server.fire(T.alice, "PLAYER_REGEN_ENABLED"); Server:Advance(0.5)
    check(updates == first + 3, "but right after it")
    f:Hide()
    have = 7
    news()
    check(updates == first + 3, "not while the tracker is hidden")
    -- a RUIN error never breaks the game's own update
    f:Show()
    local realRefresh = OT.Refresh
    OT.Refresh = function() error("boom") end
    local ok = pcall(function() if f.Update then f:Update() end end)
    check(ok, "an error in RUIN's restyle doesn't stop the game's tracker update")
    OT.Refresh = realRefresh
    QL.GetNumQuestWatches, QL.GetQuestIDForQuestWatchIndex, QL.GetQuestObjectives, QL.IsComplete = saved[1], saved[2], saved[3], saved[4]
    env.InCombatLockdown = realCombat
    env.ObjectiveTrackerManager = realMgr
end

print("Core: tooltip lines with coins and links wrap by what you see")
do
    local W = T.alice.env.RUIN_API.Widgets
    local g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
    local s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
    local one = "One craft: 36" .. s .. " 58" .. g .. " from RUIN prices"
    check(W.Wrap(one) == one, "a short line with coin icons isn't broken (it reads as " .. W.SeenLen(one) .. " characters)")
    local link = "|cffffffff|Hitem:4305::|h[Bolt of Silk Cloth]|h|r"
    local line = "4 x " .. link .. "  34" .. s
    check(W.Wrap(line) == line, "nor one with an item link")
    local long = "4 x " .. link .. " and a much longer explanation of where it comes from and why it costs 34" .. s
    local w = W.Wrap(long)
    local ok = true
    for l in (w .. "\n"):gmatch("(.-)\n") do
        local opens = select(2, l:gsub("|H", "")); local closes = select(2, l:gsub("|h", ""))
        if opens * 2 ~= closes then ok = false end
    end
    check(w ~= long and ok, "a long one breaks, but never inside a link")
end
