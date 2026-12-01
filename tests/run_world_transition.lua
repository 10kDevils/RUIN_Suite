-- Loading screens: the suite leaves the game alone while the world is
-- rebuilt (boats, zeppelins, portals). Runs inside run_features.lua.
local alice, check = T.alice, T.check

print("Core: nothing touches the game during a loading screen")
do
    local env, ns = alice.env, alice.ns
    check(ns.loading == false and env.RUIN_API.InTransition() == false, "in the world: not loading")
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    check(ns.loading == true and env.RUIN_API.InTransition() == true, "the world going: loading")
    -- messages wait
    local before = (alice.sent or 0)
    ns.Comms:Send("PING", {}, "PEER", "Cara Cole")
    Server:Advance(1)
    check((alice.sent or 0) == before, "messages are held through it")
    -- the minimap isn't fitted, the experience bar isn't restyled, reminders aren't checked
    local MMn = ns.Minimap
    MMn.Apply()
    check(MMn.applyWaiting == true, "the minimap waits")
    local calls = 0
    local realBars = ns.XPBar.Bars
    ns.XPBar.Bars = function() calls = calls + 1; return {} end
    ns.XPBar.Refresh()
    local pf = env.RUIN_API:GetModule("Pathfinder")
    local checks, realCheck = 0, pf.CheckReminders
    pf.CheckReminders = function() checks = checks + 1 end
    Server:Advance(4)
    check(checks == 0, "Pathfinder's reminders wait")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server:Advance(1)
    check(ns.loading == true, "still settling a moment after the world is back")
    local settled = false
    ns:Subscribe("WORLD_SETTLED", function() settled = true end)
    Server:Advance(1.5)
    check(ns.loading == false and settled, "then settled, and the suite is told")
    check(MMn.applyWaiting == nil, "the minimap is fitted once it's over")
    Server:Advance(1)
    check((alice.sent or 0) > before, "held messages go out")
    Server:Advance(2.5)
    check(checks >= 1, "reminders resume")
    pf.CheckReminders = realCheck
    ns.XPBar.Bars = realBars
    -- a loading screen that starts again while settling keeps it held
    Server.fire(alice, "LOADING_SCREEN_ENABLED")
    Server.fire(alice, "LOADING_SCREEN_DISABLED")
    Server:Advance(1)
    Server.fire(alice, "LOADING_SCREEN_ENABLED")
    Server:Advance(1.5)
    check(ns.loading == true, "a second loading screen right after the first keeps it held")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server:Advance(2.5)
    check(ns.loading == false, "until the world is back for good")
end

print("Core: a loading screen that never says it's over doesn't hold things for good")
do
    local env, ns = alice.env, alice.ns
    local settled = 0
    ns:Subscribe("WORLD_SETTLED", function() settled = settled + 1 end)
    -- the world goes and the game never says it's back (an aborted transfer)
    local mine, realTap = 0, Server.tap
    Server.tap = function(c, ...) if c == alice then mine = mine + 1 end if realTap then return realTap(c, ...) end end
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    ns.Comms:Send("PING", {}, "PEER", "Cara Cole")
    Server:Advance(115)
    check(ns.loading == true and mine == 0, "held for most of two minutes")
    Server:Advance(8)
    check(ns.loading == false and settled == 1, "then let go after two minutes, and the suite is told")
    Server:Advance(1)
    check(mine > 0, "the held message goes out")
    Server.tap = realTap
    -- a stray LOADING_SCREEN_ENABLED after the world came back
    settled = 0
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server.fire(alice, "LOADING_SCREEN_DISABLED")
    Server.fire(alice, "LOADING_SCREEN_ENABLED")
    Server:Advance(100)
    check(ns.loading == true, "a stray loading screen event holds things a while")
    Server:Advance(23)
    check(ns.loading == false and settled == 1, "but not past two minutes")
    -- a normal loading screen settles once, and the fallback doesn't fire again later
    settled = 0
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    Server:Advance(5)
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server:Advance(70)
    check(ns.loading == false and settled == 1, "a normal loading screen settles exactly once")
    -- a loading screen that really lasts longer than the safety net (a slow disk)
    settled = 0
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    Server.fire(alice, "LOADING_SCREEN_ENABLED")
    Server:Advance(125)
    check(ns.loading == false and settled == 1, "a very long loading screen is let go after two minutes")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server.fire(alice, "LOADING_SCREEN_DISABLED")
    check(ns.loading == true, "when the world really comes back it is held again")
    Server:Advance(1)
    check(ns.loading == true and settled == 1, "for the usual moment")
    Server:Advance(1.5)
    check(ns.loading == false and settled == 2, "then settled again, and the suite is told")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server:Advance(3)
    check(ns.loading == false and settled == 2, "a later return with no loading screen isn't held")
end

print("Core: chat channels are left alone during a loading screen")
do
    -- the org was disbanded earlier in the run: put alice on a channel for this
    local who = alice
    local env, ns = who.env, who.ns
    local hadOrg = ns.Comms:IsJoined("ORG")
    if not hadOrg then ns.Comms:SetChannel("ORG", "ruintransit", "pw"); Server:Advance(10) end
    check(ns.Comms:IsJoined("ORG"), "on the org channel")
    local swaps, joins, lists = 0, 0, 0
    local rs, rj, rl, rn = env.C_ChatInfo.SwapChatChannelsByChannelIndex, env.JoinTemporaryChannel, env.GetChannelList, env.GetChannelName
    env.C_ChatInfo.SwapChatChannelsByChannelIndex = function(...) swaps = swaps + 1; return rs(...) end
    env.JoinTemporaryChannel = function(...) joins = joins + 1; return rj(...) end
    env.GetChannelList = function(...) lists = lists + 1; return rl(...) end
    -- while loading the game may briefly report RUIN's channel as gone
    env.GetChannelName = function(n) if ns.loading then return 0 end return rn(n) end
    Server.fire(who, "PLAYER_LEAVING_WORLD")
    Server.fire(who, "LOADING_SCREEN_ENABLED")
    Server.fire(who, "CHANNEL_UI_UPDATE")
    Server:Advance(40)
    check(lists == 0 and swaps == 0 and joins == 0, "no reordering or rejoining while loading (" .. lists .. " lists, " .. swaps .. " swaps, " .. joins .. " joins)")
    local sorts, realSort = 0, ns.Comms.SortChannels
    ns.Comms.SortChannels = function(...) sorts = sorts + 1; return realSort(...) end
    local atSettle
    ns:Subscribe("WORLD_SETTLED", function() if atSettle == nil then atSettle = sorts end end)
    Server.fire(who, "PLAYER_ENTERING_WORLD")
    Server.fire(who, "LOADING_SCREEN_DISABLED")
    Server:Advance(1.5)
    check(lists == 0 and swaps == 0 and joins == 0, "nor while the world settles")
    Server:Advance(1)
    check(atSettle and atSettle > 0, "channel upkeep runs once the world has settled")
    check(ns.Comms:IsJoined("ORG") and joins == 0, "still in the org channel, not rejoined")
    ns.Comms.SortChannels = realSort
    if not hadOrg then ns.Comms:SetChannel("ORG", nil); Server:Advance(20) end
    env.C_ChatInfo.SwapChatChannelsByChannelIndex, env.JoinTemporaryChannel, env.GetChannelList, env.GetChannelName = rs, rj, rl, rn
end

print("Pathfinder: a tracked quest survives a loading screen")
do
    -- (alice's earlier tests marked this quest as one the game can't place)
    local who = T.eve
    local env, ns = who.env, who.ns
    local pf = env.RUIN_API:GetModule("Pathfinder")
    local tr = env.RUIN_PathfinderTracker
    local function tick(dt) Server:Advance(dt); tr.nav._scripts.OnUpdate(tr.nav, dt) end
    who.pos = { map = 1411, x = 0.40, y = 0.68 }
    who.questTitles = who.questTitles or {}
    pf:StartRoute("vot")
    who.logIds = { [4641] = true }
    who.questTitles[4641] = "Your Place In The World"
    who.questObjectives = { [4641] = { { text = "Talk to Gornek", finished = false } } }
    pf:Advance(1)
    local navFrame = env.CreateFrame("Frame")
    navFrame.GetCenter = function() return 400, 300 end
    navFrame.GetEffectiveScale = function() return 1 end
    who.navFrame = navFrame
    Server.fire(who, "NAVIGATION_FRAME_CREATED")
    Server:Advance(5); tr.nav._scripts.OnUpdate(tr.nav, 3.5)
    check(who.trackedQuest == 4641 and who.waypoint == nil, "the quest is tracked the game's way")
    local wpCalls, stCalls, pinLooks = 0, 0, 0
    local rW, rQ, rF = env.C_Map.SetUserWaypoint, env.C_SuperTrack.SetSuperTrackedQuestID, env.C_Navigation.GetFrame
    env.C_Map.SetUserWaypoint = function(...) if ns.loading then wpCalls = wpCalls + 1 end return rW(...) end
    env.C_SuperTrack.SetSuperTrackedQuestID = function(...) if ns.loading then stCalls = stCalls + 1 end return rQ(...) end
    Server.fire(who, "PLAYER_LEAVING_WORLD")
    Server.fire(who, "LOADING_SCREEN_ENABLED")
    -- the game takes its navigation frame away while the world reloads
    who.navFrame = nil
    Server.fire(who, "NAVIGATION_FRAME_DESTROYED")
    -- the waypoint pin doesn't look at the game's navigation while loading
    env.C_Navigation.GetFrame = function(...) pinLooks = pinLooks + 1; return rF(...) end
    local driver = pf.Pin and pf.Pin.Driver
    for _ = 1, 10 do driver._scripts.OnUpdate(driver, 0.2) end
    check(pinLooks == 0, "the waypoint pin waits out the loading screen")
    env.C_Navigation.GetFrame = rF
    for _ = 1, 10 do tick(0.5) end
    who.pos = { map = 1411, x = 0.41, y = 0.68 }
    Server.fire(who, "PLAYER_ENTERING_WORLD")
    Server.fire(who, "ZONE_CHANGED_NEW_AREA")
    Server.fire(who, "LOADING_SCREEN_DISABLED")
    for _ = 1, 3 do tick(0.5) end
    check(wpCalls == 0 and stCalls == 0, "no waypoint or tracking changes while loading")
    -- the game brings navigation back a moment after the world settles
    Server:Advance(1)
    check(ns.loading == false, "settled")
    tick(2)
    who.navFrame = navFrame
    Server.fire(who, "NAVIGATION_FRAME_CREATED")
    tick(3.5)
    check(who.trackedQuest == 4641 and who.waypoint == nil, "still tracked the game's way afterwards")
    env.C_Map.SetUserWaypoint, env.C_SuperTrack.SetSuperTrackedQuestID = rW, rQ
end

print("Core: the objective tracker isn't restyled during a loading screen")
do
    local env, ns = alice.env, alice.ns
    local OT = ns.Objectives
    local otf = env.CreateFrame("Frame")
    otf.Update = function() end
    local realTracker = env.ObjectiveTrackerFrame
    env.ObjectiveTrackerFrame = otf
    OT.Init(env.RUIN_CoreCharDB)            -- hooks this tracker's Update
    OT.SetStyle("pathfinder")
    -- the 1-second backstop's frame
    local ticker
    for _, f in ipairs(alice.frames) do
        local s = f._scripts.OnUpdate
        if s and debug.getinfo(s, "S").source:find("ObjectiveTracker.lua", 1, true) then ticker = f end
    end
    check(ticker ~= nil, "found the tracker's backstop")
    local calls, realRefresh = 0, OT.Refresh
    OT.Refresh = function() calls = calls + 1 end
    Server.fire(alice, "PLAYER_LEAVING_WORLD")
    otf:Update()
    for _ = 1, 5 do ticker._scripts.OnUpdate(ticker, 1.1) end
    check(calls == 0, "not restyled while loading")
    Server.fire(alice, "PLAYER_ENTERING_WORLD")
    Server:Advance(2.5)
    check(calls == 1, "restyled once when the world has settled (" .. calls .. ")")
    otf:Update()
    check(calls == 2, "and kept styled after that")
    OT.Refresh = realRefresh
    env.ObjectiveTrackerFrame = realTracker
end
