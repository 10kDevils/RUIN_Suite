-- RUIN 0.3.1 tests: the RUIN Companion brief's look and features
-- (tabs, Guild page, community links, Overlord, Gear Path, leveling checklist,
-- class track, recorder). Runs after run_features_more.lua and shares T.
local alice, cara, eve, check, chatHas, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.chatHas, T.errorsSoFar

print("RUIN window and tabs (brief layout)")
do
    local labels = alice.ns.UI:TabLabels()
    check(table.concat(labels, ",") == "Guild,Finder,Warfront,Muster,Exchange,Pathfinder,Codex,Settings",
        "tabs in order: Guild, Finder, Warfront, Muster, Exchange, Pathfinder, Codex, Settings (" .. table.concat(labels, ",") .. ")")
    local R = alice.env.RUIN_API
    check(R:OpenTab("Codex") and R:OpenTab("Pathfinder") and R:OpenTab("Muster"), "module pages open by name")
    check(R.appName == "RUIN Gaming Companion App" and alice.ns.APP_NAME == "RUIN Gaming Companion App", "the app is named RUIN Gaming Companion App")
    check(R:OpenTab("Guild") and R:OpenTab("Org") and R:OpenTab("Settings") and R:OpenTab("Options") and R:OpenTab("Finder") and R:OpenTab("Muster"), "Guild (alias Org), Settings/Options, and modules open by name")
    alice.env.SlashCmdList.RUIN("settings")
    alice.env.SlashCmdList.RUIN("guild")
    check(R.apiLevel >= 4 and R:GetClient() == "forever", "API level 4 and the client is detected as WoW Forever")
    local found = false
    for _, line in ipairs(alice.chat) do if line:find("[RUIN]", 1, true) then found = true end end
    check(found, "chat lines use the [RUIN] tag")
    errorsSoFar("window and tabs")
end

print("Widgets from the brief")
do
    local W = alice.env.RUIN_API.Widgets
    local p = W.Pill(alice.env.UIParent, 60)
    p:SetTag("Quick")
    check(p.text:GetText() == "Quick", "a pill shows its tag")
    check(W.TagText("Long"):find("Long"), "tag text for list lines")
    local bar = W.Progress(alice.env.UIParent, 200, 8)
    bar:SetValue(4 / 6)
    check(math.abs(bar.value - 4 / 6) < 0.001, "progress bar keeps its value")
    local b = W.Button(alice.env.UIParent, "Solo", 70)
    b:LockHighlight()
    check(b.locked == true and b:GetText() == "Solo", "buttons lock as selected and keep their text")
    check(W.MARKERS.quest and W.MARKERS.turnin and W.MARKERS.class, "one marker color set for the whole suite")
    -- the redesigned kit: every state of a button paints, a check shows its mark, menu rows are flat
    local env = alice.env
    for _, state in ipairs({ "hover", "locked", "disabled", "plain" }) do
        local bb = W.Button(env.UIParent, state, 80)
        bb.IsEnabled = function() return state ~= "disabled" end
        if state == "hover" then bb._scripts.OnEnter(bb); bb._scripts.OnLeave(bb); bb._scripts.OnEnter(bb)
        elseif state == "locked" then bb:LockHighlight(); bb:UnlockHighlight(); bb:LockHighlight()
        elseif state == "disabled" then bb:Disable(); W.PaintButton(bb) end
    end
    local on = false
    local chk = W.Check(env.UIParent, "Switch", function() return on end, function(v) on = v end)
    local markShown, fillShown
    chk.mark.SetShown = function(_, v) markShown = v end
    chk.fill.SetShown = function(_, v) fillShown = v end
    chk:Refresh()
    check(markShown == false and fillShown == false, "an unticked check box is empty")
    on = true; chk:Refresh()
    check(markShown == true and fillShown == true, "a ticked one fills and shows the check mark")
    chk._scripts.OnEnter(chk); chk._scripts.OnLeave(chk)
    local row = W.MenuRow(env.UIParent, 120)
    local barShown
    row.pickBar.SetShown = function(_, v) barShown = v end
    row.IsEnabled = function() return true end
    row:LockHighlight()
    check(row.flat and barShown == true, "a menu row is flat, with a bar beside the current choice")
    row:UnlockHighlight()
    check(barShown == false, "and no bar when it isn't")
    local dd = W.Dropdown(env.UIParent, 120, { "One", "Two" }, function() return "One" end, function() end)
    check(dd.chevron ~= nil and dd.menu ~= nil, "a dropdown carries the chevron and its list")
    -- the game's scroll bar slimmed down: arrows gone, a thumb in the page's color sized to the content
    local sf = env.CreateFrame("ScrollFrame", nil, env.UIParent)
    sf:SetSize(200, 100)
    local sb = env.CreateFrame("Frame", nil, sf)
    sb.ScrollUpButton, sb.ScrollDownButton = env.CreateFrame("Button", nil, sb), env.CreateFrame("Button", nil, sb)
    sb.ThumbTexture = sb:CreateTexture()
    sf.ScrollBar = sb
    local range = 300
    sf.GetVerticalScrollRange = function() return range end
    sf.GetHeight = function() return 100 end
    local thumbH
    local realSetHeight = sb.ThumbTexture.SetHeight
    sb.ThumbTexture.SetHeight = function(self, h) thumbH = h; if realSetHeight then realSetHeight(self, h) end end
    W.StyleScrollBar(sf)
    check(sb.ruinStyled and sb.ruinTrack ~= nil, "a scroll bar is restyled once")
    check(thumbH == 25, "its thumb is as long as the share of the list in view (" .. tostring(thumbH) .. ")")
    range = 0
    if sf._hooks and sf._hooks.OnScrollRangeChanged then for _, fn in ipairs(sf._hooks.OnScrollRangeChanged) do fn(sf) end end
    W.StyleScrollBar(sf)        -- a second call changes nothing
    check(sb.ruinStyled, "and styling it again is harmless")
    W.StyleScrollBar({})        -- no bar: nothing happens
    -- a module's own window in its colors
    local win = env.CreateFrame("Frame", nil, env.UIParent)
    W.Themed(win, "Pathfinder")
    check(win.band and win.ruinTheme == alice.ns.THEMES.Pathfinder and W.SchemeOf(win) == W.SchemeFor(alice.ns.THEMES.Pathfinder),
        "a module's own window takes that module's colors")
    local ps = W.SchemeFor(alice.ns.THEMES.Pathfinder)
    check(ps.accent[2] > alice.ns.THEMES.Pathfinder.color[2] and not ps.core and W.SchemeFor(alice.ns.THEMES.Guild).accent[1] > 0.9,
        "a page's accent is its color, lightened to read on navy; Guild's is gold")
    check(W.SchemeOf(W.Button(env.UIParent, "Out", 60)).accent == W.PALETTE.gold, "outside any page the accent is RUIN's gold")
    errorsSoFar("widgets")
end

print("Guild page: links, roster, Overlord")
do
    local Org = alice.ns.Org
    local list = Org.ParseLinks("Discord = https://discord.gg/ruin\nWebsite = https://ruin.example\nnot a link line")
    check(#list == 2 and list[1].label == "Discord", "links parse from Name = address lines")
    local revBefore = Org:Get().rev
    local ok = Org:SetLinks(list)
    Server:Advance(20)
    check(ok and alice.ns.Org:Get().rev == revBefore + 1, "the admin's links bump the key")
    local cl = cara.ns.Org:GetLinks()
    check(#cl == 2 and cl[2].url == "https://ruin.example", "links reached Cara with the key")
    local el = eve.ns.Org:GetLinks()
    check(#el == 2, "and Eve, a member of another guild")
    -- links written however people write them
    local parsed, bad = Org.ParseLinks("Discord: https://discord.gg/abc\nStream - https://twitch.tv/ruin\nhttps://www.youtube.com/@ruin\nruin.gg\njust words")
    check(#parsed == 4 and parsed[1].label == "Discord" and parsed[2].label == "Stream" and parsed[3].label == "YouTube"
        and parsed[4].url == "ruin.gg" and #bad == 1 and bad[1] == "just words",
        "links are read with =, :, - or just the address (the name comes from the site) (" .. #parsed .. ", " .. tostring(parsed[3] and parsed[3].label) .. ")")
    -- the Guild page's links card shows them, and follows a change
    for _, c in ipairs({ alice, eve }) do
        c.env.RUIN_API:OpenTab("Guild")
        c.ns.UI:SelectGuildTab("Overview")
        local g = c.ns.UI.Widgets_()
        check(g.linkRows[1]:IsShown() and g.linkRows[1].label:GetText() == "Discord" and g.linkRows[2].url:GetText() == "https://ruin.example",
            c.name .. "'s links card lists the links (" .. tostring(g.linkRows[1].label:GetText()) .. ")")
    end
    Org:SetLinks({ { label = "Stream", url = "https://twitch.tv/ruin" } })
    Server:Advance(20)
    for _, c in ipairs({ alice, eve }) do
        local g = c.ns.UI.Widgets_()
        check(g.linkRows[1].label:GetText() == "Stream" and not g.linkRows[2]:IsShown(), c.name .. "'s card updates when the admin changes them (" .. tostring(g.linkRows[1].label:GetText()) .. ")")
    end
    Org:SetLinks(list)
    Server:Advance(20)
    local ok2, err = cara.ns.Org:SetLinks({ { label = "Spam", url = "x" } })
    check(not ok2 and err, "only the org admin sets links")
    check(alice.ns.Escape("a|cffff0000b") == "a||cffff0000b", "player text is escaped before display")

    local rows, counts = alice.ns.UI:GuildRows()
    local sawCara = false
    for _, r in ipairs(rows) do if r.name and r.name:find("Cara") and r.tag == "Briar" then sawCara = true end end
    check(sawCara and counts.ruin >= 3, "roster lists RUIN members of other guilds with their tag")

    check(alice.ns.UI:FindOverlord() == nil, "no Overlord installed")
    local opened = false
    alice.env.SLASH_OVERLORD1 = "/ov"
    alice.env.SlashCmdList.OVERLORD = function(msg) opened = msg end
    Server:Advance(31)
    check(alice.ns.UI:FindOverlord() ~= nil, "Overlord found by its /ov command")
    alice.ns.UI:OpenOverlord()
    check(opened == "show", "Open runs /ov show")
    check(alice.env.RUIN_API:HasOverlord(), "modules can ask whether Overlord is installed")
    -- found through the AddOns list even when no /ov command can be seen (0.3.8)
    local addons = { { "Overlord", "|cffff4040Overlord|r Forever", true, nil } }
    local function stubAddOns(env)
        env.C_AddOns = {
            GetNumAddOns = function() return #addons end,
            GetAddOnInfo = function(i) local a = addons[i]; return a[1], a[2], "", true, a[4] end,
            IsAddOnLoaded = function(i) return addons[i][3] end,
            GetAddOnMetadata = env.GetAddOnMetadata,
        }
    end
    stubAddOns(cara.env)
    check(cara.ns.UI:OverlordState() == "loaded" and cara.env.RUIN_API:HasOverlord(), "Overlord in the AddOns list and loaded counts as installed without /ov")
    stubAddOns(eve.env)
    addons[1][3], addons[1][4] = false, "DISABLED"
    check(eve.ns.UI:OverlordState() == "off" and not eve.env.RUIN_API:HasOverlord(), "switched off in the AddOns list: installed, not loaded")
    eve.chat = {}
    eve.ns.UI:OpenOverlord()
    check(chatHas(eve, "not loaded"), "Open explains it is switched off")
    eve.env.SlashCmdList.RUIN("overlord")
    check(chatHas(eve, "AddOns list entry") and chatHas(eve, "installed, not loaded"), "/ruin overlord reports what RUIN sees")
    addons[1][3], addons[1][4] = true, nil
    check(eve.ns.UI:OverlordState() == "loaded", "turned on: loaded")
    alice.env.RUIN_API:OpenTab("Guild")
    alice.ns.UI:Refresh()
    errorsSoFar("guild page")
end

print("Codex 0.3.10: gear tracking left for a gear addon")
do
    local cx = cara.env.RUIN_API:GetModule("Codex")
    check(cx.GearPath == nil and cx.SetBis == nil, "Gear Path and best-in-slot lists are gone")
    cara.env.SlashCmdList.RUINCODEX("path")
    -- Codex 0.8.1: Best in Slot came back as its own tab, and /codex path opens it
    check(not chatHas(cara, "have left Codex"), "/codex path opens the Best in Slot tab")
    cara.env.SlashCmdList.RUINCODEX("journal")
    T.openAllSubTabs(cara, "Codex")
    errorsSoFar("gear path")
end

print("Leveling (Pathfinder)")
do
    local pf = alice.env.RUIN_API:GetModule("Pathfinder")
    alice.chat = {}
    pf:StartRoute("vot")
    check(chatHas(alice, "Waypoint set:") and chatHas(alice, "yards"), "starting a route announces the waypoint in yards")
    -- recorder: badge, mark, level-ups and gear
    pf:SetRecording(true)
    check(alice.env.RUIN_PathfinderRecBadge and alice.env.RUIN_PathfinderRecBadge:IsShown(), "Recording: ON badge shows")
    alice.env.SlashCmdList.RUINPATH("mark Kill Gorlash at the shore")
    local steps = alice.env.RUIN_PathfinderDB.rec.steps
    local last = steps[#steps]
    check(last and last.act == "note" and last.text == "Kill Gorlash at the shore" and last.t, "/path mark keeps the note's case and a timestamp")
    Server.fire(alice, "PLAYER_LEVEL_UP", 12)
    last = steps[#steps]
    check(last and last.text == "Reached level 12" and last.level == 12, "level-ups are recorded")
    check(chatHas(alice, "Level 12: new spells"), "trainer reminder on an even level")
    Server.fire(alice, "CHAT_MSG_LOOT", "You receive item: |cff0070dd|Hitem:100::|h[New Helm]|h|r.", "Alice Ash")
    last = steps[#steps]
    check(last and last.item == 100 and last.text:find("New Helm"), "gear received while recording becomes a step with its item")
    alice.env.SlashCmdList.RUINPATH("rec")
    check(chatHas(alice, "Recorder ") , "/path rec prints the recorder status")
    -- class and trainer steps survive sharing
    local s = alice.env.RUIN_API.Util.Encode("ROUTE", { title = "Warlock 1-10 (test)", steps = {
        { act = "class", quest = "Class test quest" }, { act = "trainer", text = "Train at level 4" } } })
    local r = cara.env.RUIN_API:GetModule("Pathfinder"):ImportRoute(s)
    check(r and #r.steps == 2 and r.steps[1].act == "class" and r.steps[2].act == "trainer", "class quest and trainer steps import")
    -- quest IDs are recorded, and the quest database places accept and turn-in steps
    alice.questTitles[176] = "Wanted: Hogger"
    Server.fire(alice, "QUEST_ACCEPTED", 176)
    last = steps[#steps]
    check(last and last.act == "accept" and last.qid == 176, "accepting a quest records its ID")
    T.fakeQuests(alice, { quests = { [176] = { name = "Wanted: Hogger", level = 11, starts = { 68 }, ends = { 69 } } },
        npcs = { [68] = { name = "Wanted poster", spawns = { [12] = { { 42.1, 65.5 } } } },
                 [69] = { name = "Marshal Dughan", spawns = { [12] = { { 45.0, 65.5 } } } } }, area = { [12] = 1429 } })
    local QB = alice.mns.RUIN_Pathfinder.QB
    local spot = QB.Spot(176, "start")
    check(spot and spot.map == 1429 and math.abs(spot.x - 0.421) < 0.001, "the quest database gives the quest giver's spot")
    local fin = QB.Spot(176, "finish")
    check(fin and math.abs(fin.x - 0.45) < 0.001, "and where it's handed in")
    alice.env.RUIN_QuestData = nil
    QB.Forget()
    local shared = alice.env.RUIN_API.Util.Decode("ROUTE", alice.env.RUIN_API.Util.Encode("ROUTE", { title = "t", steps = { last } }))
    local back = cara.env.RUIN_API:GetModule("Pathfinder"):ImportRoute(alice.env.RUIN_API.Util.Encode("ROUTE", shared))
    check(back and back.steps[1].qid == 176 and back.steps[1].t == nil, "shared routes keep quest IDs but not recorded times")
    pf:SetRecording(false)
    check(not alice.env.RUIN_PathfinderRecBadge:IsShown(), "badge hides when recording stops")
    T.openAllSubTabs(alice, "Pathfinder")
    errorsSoFar("leveling")
end

print("Page colors and controls (Core 0.3.12)")
do
    local W = alice.env.RUIN_API.Widgets
    local themes = alice.ns.THEMES
    check(W.SchemeFor(themes.Guild).core and W.SchemeFor(themes.Settings).core, "Guild and Options keep RUIN's own colors")
    local fs = W.SchemeFor(themes.Finder)
    check(not fs.core and fs.accent[1] > fs.accent[3], "a module page takes its addon's color (Finder is pink)")
    check(W.SchemeFor(themes.Muster) ~= W.SchemeFor(themes.Codex), "each module has its own scheme")
    -- a widget finds its page's colors through its parents
    local page = alice.env.CreateFrame("Frame")
    page.ruinTheme = themes.Muster
    local child = alice.env.CreateFrame("Frame")
    child.GetParent = function() return page end
    check(W.ThemeOf(child) == themes.Muster, "widgets find their page's theme")
    -- check box label hides with the box; placeholder text
    local c = W.Check(page, "Test", function() return true end, function() end)
    check(c.label and c.mark, "RUIN-style check box with a label")
    local e = W.EditBox(page, 100, nil, "Type here")
    check(e.hint and e.hint:GetText() == "Type here", "text boxes carry a hint")
    local b = W.Cycle(page, 100, { "A", "B" }, function() return "A" end, function() end, "Pick: ")
    b.format = function(v) return v .. "!" end
    b:Refresh()
    check(b:GetText() == "Pick: A!", "choice buttons can format their value")
    local btn = W.Button(page, "Alerts", 80)
    local pop = W.Popover(btn, 200, 100, "Alert me for")
    check(pop and not pop:IsShown(), "popover starts closed")
    btn._scripts.OnClick(btn)
    check(pop:IsShown(), "its button opens it")
    -- Options shows members only what they can use
    eve.env.RUIN_API:OpenTab("Options")
    alice.env.RUIN_API:OpenTab("Options")
    errorsSoFar("page colors")
end

print("Tab order (Options) and the Codex journal (Core 0.3.13, Codex 0.3.9)")
do
    local UI = alice.ns.UI
    check(table.concat(UI:TabLabels(), ",") == "Guild,Finder,Warfront,Muster,Exchange,Pathfinder,Codex,Settings", "usual tab order")
    check(UI:MoveTab("Muster", -1) and UI:MoveTab("Muster", -1) and UI:MoveTab("Muster", -1), "Muster moved to the front")
    check(table.concat(UI:TabLabels(), ",") == "Muster,Guild,Finder,Warfront,Exchange,Pathfinder,Codex,Settings", "tab strip follows your order")
    check(alice.env.RUIN_DB.settings.tabOrder[1] == "Muster", "order saved in RUIN Core's settings")
    check(not UI:MoveTab("Muster", -1), "can't move past the first place")
    check(not UI:MoveTab("Settings", -1), "Options stays last")
    alice.env.SlashCmdList.RUIN("tabs reset")
    check(table.concat(UI:TabLabels(), ",") == "Guild,Finder,Warfront,Muster,Exchange,Pathfinder,Codex,Settings" and alice.env.RUIN_DB.settings.tabOrder == nil, "/ruin tabs reset restores it")
    -- Codex: Journal last, dungeons and raids both plan runs in Muster
    local cx = alice.env.RUIN_API:GetModule("Codex")
    local dg = alice.mns.RUIN_Codex.Dungeons[1]
    local ev = cx:PlanRun(dg, os.date("%Y-%m-%d %H:%M", os.time() + 2 * 86400), nil, false)
    check(ev and ev.kind == "Dungeon" and ev.size == 5 and ev.need[1] == 1 and ev.need[3] == 3, "a dungeon run posts to Muster as a 5-player event")
    local raid = alice.mns.RUIN_Codex.Raids[1]
    local rv = cx:PlanRun(raid, os.date("%Y-%m-%d %H:%M", os.time() + 3 * 86400), 40, true)
    check(rv and rv.kind == "Raid" and rv.size == 40, "a raid run keeps its size")
    alice.env.SlashCmdList.RUINCODEX("raids")
    alice.env.SlashCmdList.RUINCODEX("deadmines")
    T.openAllSubTabs(alice, "Codex")
    errorsSoFar("tab order and journal")
end

print("Pathfinder: officer routes (Pathfinder 0.3.12)")
do
    local pa, pc, pe = alice.env.RUIN_API:GetModule("Pathfinder"), cara.env.RUIN_API:GetModule("Pathfinder"), eve.env.RUIN_API:GetModule("Pathfinder")
    check(alice.env.RUIN_API:IsOfficerName("Cara Cole") and not alice.env.RUIN_API:IsOfficerName("Nobody Here"), "Core tells officers apart")
    check(#alice.mns.RUIN_Pathfinder.Routes >= 14, "the new Alliance routes are built in (" .. #alice.mns.RUIN_Pathfinder.Routes .. ")")

    -- only routes made by officers can be published (not built-in ones, not members')
    check(pa:PublishRoute("a_01_northshire_valley") == nil, "a built-in route can't be published")
    alice.env.RUIN_PathfinderDB.custom.cmember = { id = "cmember", title = "Member's", author = "Eve Ember", steps = { { act = "note", text = "x" } } }
    check(pa:PublishRoute("cmember") == nil, "nor one a member made")
    alice.env.RUIN_PathfinderDB.custom.cmember = nil
    check(pa.OfficerMade({ id = "cx", author = "Cara Cole" }) and not pa.OfficerMade({ id = "cy", author = "Eve Ember" }),
          "Publish shows only on routes an officer made")
    alice.env.RUIN_PathfinderDB.custom.cmine = { id = "cmine", title = "Alice's Elwynn", author = "Alice Ash",
        steps = { { act = "note", text = "go" }, { act = "go", text = "there" } } }
    local r = pa:PublishRoute("cmine")
    Server:Advance(40)
    check(r and r.official and not r.official.approved, "an officer publishes a route an officer made")

    local got = eve.env.RUIN_PathfinderDB.official[r.id]
    check(got and got.official and got.official.by == "Alice Ash" and #got.steps == #r.steps, "it reaches a member with the officer mark")
    -- a member can't publish, and a member's message is ignored
    check(pe:PublishRoute("a_06_elwynn_forest") == nil, "members can't publish")
    eve.env.RUIN_API:GetModule("Pathfinder"):Send("OFFICIAL", { id = "ofake", title = "Fake", steps = { { act = "note", text = "x" } }, ot = os.time() }, "ORG")
    Server:Advance(40)
    check(cara.env.RUIN_PathfinderDB.official.ofake == nil, "a non-officer's route push is ignored")
    -- approving a shared route
    eve.env.RUIN_PathfinderDB.custom.cme = { id = "cme", title = "Eve's Duskwood", author = "Eve Ember", steps = { { act = "note", text = "go" } } }
    pe:ShareRoute("cme")
    Server:Advance(40)
    local inbox = alice.env.RUIN_PathfinderDB.inbox[1]
    check(inbox and inbox.route.title == "Eve's Duskwood", "Alice got Eve's shared route")
    local copyId
    for id in pairs(alice.env.RUIN_PathfinderDB.custom) do copyId = id end
    local tmp = alice.mns.RUIN_Pathfinder
    local added = { title = inbox.route.title, author = "Eve Ember", steps = inbox.route.steps }
    alice.env.RUIN_PathfinderDB.custom.capprove = added; added.id = "capprove"
    local ap = pa:PublishRoute("capprove", "Eve Ember")
    Server:Advance(40)
    check(ap and ap.official.approved, "publishing a member's route marks it officer-approved")
    check(cara.env.RUIN_PathfinderDB.official[ap.id] and cara.env.RUIN_PathfinderDB.official[ap.id].official.approved, "approved route reaches everyone")
    -- withdraw
    pa:WithdrawRoute(r.id)
    Server:Advance(40)
    check(eve.env.RUIN_PathfinderDB.official[r.id] == nil, "withdrawn from everyone")
    T.openAllSubTabs(alice, "Pathfinder")
    T.openAllSubTabs(eve, "Pathfinder")
    errorsSoFar("officer routes")
end

print("Pathfinder: quest IDs, the quest database and shared quests (Pathfinder 0.3.13)")
do
    local P = alice.mns.RUIN_Pathfinder
    local pa, pe = alice.env.RUIN_API:GetModule("Pathfinder"), eve.env.RUIN_API:GetModule("Pathfinder")
    -- every quest step of the Alliance routes carries its quest ID
    local missing = 0
    for _, r in ipairs(P.Routes) do
        if r.faction == "Alliance" then
            for _, s in ipairs(r.steps) do
                if (s.act == "accept" or s.act == "complete" or s.act == "turnin") and not s.qid then missing = missing + 1 end
            end
        end
    end
    check(missing == 0, "Alliance route quest steps all have quest IDs (" .. missing .. " without)")
    local function routeOf(id) for _, r in ipairs(P.Routes) do if r.id == id then return r end end end
    -- quests you've done tick themselves off
    local done = { [783] = true }
    alice.env.C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] or false end
    alice.questLog = { { title = "Kobold Camp Cleanup", id = 7, complete = false } }
    pa:StartRoute("a_01_northshire_valley")
    local step = alice.env.RUIN_PathfinderCharDB.step
    check(step == 4, "a finished quest and one already in the log are skipped (step " .. step .. ")")
    pa:Advance(-1)
    Server.fire(alice, "QUEST_LOG_UPDATE")
    check(alice.env.RUIN_PathfinderCharDB.step == 3, "stepping back by hand isn't undone by the skipping")
    pa:Advance(1)
    check(alice.env.RUIN_PathfinderCharDB.step == 4, "and forward again works")
    -- shared quest status
    eve.questLog = { { title = "Kobold Camp Cleanup", id = 7, complete = true }, { title = "Brotherhood of Thieves", id = 18, complete = false } }
    pe:ShareQuests(true)
    pa:ShareQuests(true)
    Server:Advance(10)
    local have, ready = pa:WhoHas(7)
    check(#have == 1 and have[1] == "Eve Ember" and #ready == 1, "Alice sees Eve has Kobold Camp Cleanup, ready to hand in")
    local h2 = pe:WhoHas(7)
    check(#h2 == 1 and h2[1] == "Alice Ash", "and Eve sees Alice has it")
    -- Quest database: a step without a place gets one, and a draft route for the zone
    T.fakeQuests(alice, {
        quests = { [7] = { name = "Kobold Camp Cleanup", level = 2, starts = { 197 }, ends = { 197 }, zone = 12,
                           obj = { { Type = "monster", Id = 6, Text = "Kobold Vermin slain" } } },
                   [33] = { name = "Wolves Across the Border", level = 2, starts = { 196 }, ends = { 196 }, zone = 12,
                            obj = { { Type = "monster", Id = 299, Text = "Young Wolf" } } } },
        npcs = { [197] = { name = "Marshal McBride", spawns = { [12] = { { 48.9, 41.6 } } } },
                 [196] = { name = "Eagan Peltskinner", spawns = { [12] = { { 48.9, 40.2 } } } },
                 [6] = { name = "Kobold Vermin", spawns = { [12] = { { 48.9, 36.4 }, { 49.5, 36.1 } } } },
                 [299] = { name = "Young Wolf", spawns = { [12] = { { 46.4, 38.7 } } } } },
        area = { [12] = 1429 } })
    local QB = P.QB
    check(QB.Has() and QB.Quest(7).starts[1] == "Marshal McBride" and QB.Quest(7).objectives[1] == "Kobold Vermin slain", "the database's quest details are read")
    alice.pos = { map = 1429, x = 0.48, y = 0.40 }
    local o = QB.Spot(7, "objective", 1429, 0.48, 0.40)
    check(o and math.abs(o.y - 0.361) < 0.01, "the nearest target spawn is found")
    alice.env.UnitLevel = function() return 2 end
    local draft = pa:DraftFromData()
    check(draft and #draft.steps >= 5 and draft.steps[1].act == "accept" and draft.steps[#draft.steps].act == "turnin"
          and draft.steps[1].qid and alice.env.RUIN_PathfinderDB.custom[draft.id], "a route is drafted from the database for the zone")
    -- the Quests page and tooltips
    alice.env.RUIN_API:OpenTab("Pathfinder")
    T.openAllSubTabs(alice, "Pathfinder")
    local tipLines = {}
    local tip = { AddLine = function(_, l) tipLines[#tipLines + 1] = l end }
    alice.mns.RUIN_Pathfinder.QB.Forget()
    errorsSoFar("pathfinder quest database")
    alice.env.RUIN_QuestData = nil
    QB.Forget()
    alice.env.C_QuestLog.IsQuestFlaggedCompleted = nil
    alice.questLog = {}
    eve.questLog = {}
end

print("Muster: day list and hour / minute / AM-PM boxes (Core 0.3.15, Muster 0.3.8)")
do
    local W = alice.env.RUIN_API.Widgets
    local p = W.WhenPicker(alice.env.UIParent)
    local t = p:GetTime()
    local d = os.date("*t", t)
    local tm = os.date("*t", os.time() + 86400)
    check(d.hour == 20 and d.min == 0 and d.day == tm.day, "starts as tomorrow, 8:00 PM")
    check(p.day:GetText():match("^%a%a%a %d+/%d+$") and p.ampm:GetText() == "PM" and p.hour:GetText() == "8" and p.min:GetText() == "00",
        "the day reads like Wed 10/21 (" .. p.day:GetText() .. "), with hour, minute and PM")
    p.day:Open()
    check(p.day.menu:IsShown() and p.day.items[1]:GetText():find("^Today"), "the day list opens with Today first")
    p.day.items[3]._scripts.OnClick(p.day.items[3])
    p.hour:SetText("9"); p.min:SetText("30")
    p.ampm:Open(); p.ampm.items[1]._scripts.OnClick(p.ampm.items[1])
    local t2 = os.date("*t", p:GetTime())
    local in2 = os.date("*t", os.time() + 2 * 86400)
    check(t2.day == in2.day and t2.hour == 9 and t2.min == 30 and not p.day.menu:IsShown(), "picking a day and 9:30 AM gives that time")
    p.hour:SetText("13")
    check(os.date("*t", p:GetTime()).hour == 13, "13 in the hour box is 1 PM (a 24-hour time typed there)")
    p.hour:SetText("25")
    check(p:GetTime() == nil, "an hour past 23 is refused")
    p.ampm:Open(); p.ampm.items[2]._scripts.OnClick(p.ampm.items[2]); p.hour:SetText("12"); p.min:SetText("00")
    check(os.date("*t", p:GetTime()).hour == 12, "12 PM is noon")
    -- the New event form posts at the picked time
    local mu = alice.mns.RUIN_Muster.MusterUI
    alice.env.RUIN_API:OpenTab("Muster")
    mu.formOpen = true
    mu.when.day.items = mu.when.day.items or {}
    mu.when:SetTime(os.time() + 3 * 86400)
    local before = 0
    for _ in pairs(alice.env.RUIN_MusterDB.events) do before = before + 1 end
    local post = mu.postBtn
    mu.titleBox:SetText("Picker test")
    post._scripts.OnClick(post)
    local ev
    for _, e in pairs(alice.env.RUIN_MusterDB.events) do if e.title == "Picker test" then ev = e end end
    check(ev and math.abs(ev.at - mu.when:GetTime()) < 1, "the form posts the event at the picked time")
    mu.when:SetTime(os.time() - 86400 * 0 - 3600)
    errorsSoFar("when picker")
end

print("Core 0.3.16: item names, crafters, channel numbers, org admin, guild roster and chat")
do
    local RI = alice.env.RUIN_API.Items
    -- item names: never a bare ID
    check(RI.Text(99999) == "|cff888888Loading item...|r", "an item the game hasn't sent yet reads Loading item...")
    check(RI.Text(99999, "Cruel Barb", 3):find("%[Cruel Barb%]"), "a data file's name stands in until then")
    RI.RememberLinks("You receive loot: |cff0070dd|Hitem:5191::::|h[Cruel Barb]|h|r.")
    check(RI.Text(5191):find("Cruel Barb") and select(3, RI.Info(5191)) == 3, "names seen in links are remembered with their quality")
    check(RI.Text(100):find("New Helm"), "items the game knows show as links")
    local journal = alice.mns.RUIN_Codex.Loot.For(alice.mns.RUIN_Codex.Dungeons[3])
    check(journal and journal.bosses[1].items[1].name == "Rhahk'Zor's Hammer", "the sample loot list carries item names")

    -- crafters: recipe, crafter, quality, by profession
    Server.fire(eve, "TRADE_SKILL_SHOW")
    Server:Advance(10)
    local e = alice.env.RUIN_ExchangeDB.crafters[eve.guid]
    check(e and e.made and e.made.Alchemy and e.made.Alchemy.i[1] == 13510 and e.made.Alchemy.q[1] == 1,
        "a crafter's recipes carry the item made and its quality")
    alice.env.RUIN_API:OpenTab("Exchange")
    local found
    for _, f in ipairs(alice.frames) do
        if f.quality and f.quality.GetText and tostring(f.quality:GetText()):find("Common") then found = true end
    end
    check(found, "the Crafters list shows each recipe's quality")

    -- channel numbers: RUIN's channels move behind the game's, never /1
    local Comms = alice.ns.Comms
    local ours = {}
    for _, ch in ipairs(Comms.ChannelList()) do if Comms.IsOurChannel(ch.name) then ours[#ours + 1] = ch.name end end
    alice.joined, alice.joinedById = {}, {}
    for i, n in ipairs(ours) do alice.joined[n] = i; alice.joinedById[i] = n end
    alice.defaultChannels = { [#ours + 1] = "General", [#ours + 2] = "Trade", [#ours + 3] = "LocalDefense" }
    Comms:SortChannels()
    Server:Advance(15)
    local list = Comms.ChannelList()
    check(list[1].name == "General" and list[2].name == "Trade" and list[3].name == "LocalDefense" and Comms.IsOurChannel(list[#list].name)
        and Comms.IsOurChannel(list[#list - 1].name), "RUIN's channels end up after General, Trade and LocalDefense")
    check(Comms:IsJoined("ORG"), "and stay connected")
    check(Comms:CanSortChannels(), "WoW Forever sorts channels")
    -- if the game ever blocks the swap (Retail does), RUIN stops trying for the session
    Server.fire(alice, "ADDON_ACTION_BLOCKED", "RUIN_Core", "C_ChatInfo.SwapChatChannelsByChannelIndex()")
    check(not Comms:CanSortChannels() and Comms:SortChannels() == false, "a blocked channel swap is never tried again")
    -- Retail keeps the combat log (and pings) for Blizzard's UI: RUIN never registers them there
    check(alice.ns:CanRegisterEvent("COMBAT_LOG_EVENT_UNFILTERED"), "WoW Forever may listen to the combat log")
    alice.ns.CLIENT = "retail"
    check(not alice.ns:CanRegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") and not alice.ns:CanRegisterEvent("MINIMAP_PING")
        and alice.ns:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", function() end) == false
        and alice.ns:CanRegisterEvent("PLAYER_DEAD"), "Retail: restricted events are skipped, others still register")
    alice.ns.CLIENT = "forever"

    -- the RUIN emblem: shipped textures, drawn to the art's shape, used for the brand
    local B = alice.ns.Brand
    local rec = {}
    local parent = { CreateTexture = function()
        local t = {}
        function t:SetTexture(p) rec.path = p end
        function t:SetTexCoord(...) rec.coords = { ... } end
        function t:SetSize(w, h) rec.w, rec.h = w, h end
        return t
    end }
    B.Draw(parent, 34)
    check(rec.path == B.EMBLEM and rec.path:find("RUIN_Core\\Media\\Emblem", 1, true) and rec.h == 34 and rec.w == 90
        and #rec.coords == 4, "the wide emblem draws at the art's width for its height")
    B.Draw(parent, 18, "tall")
    check(rec.path == B.TALL and rec.w == 19 and rec.h == 18, "the tall emblem too")
    local gt = alice.ns.THEMES.Guild
    check(gt.tabIcon == B.ICON and gt.icon:find("RUIN_Core\\Media\\BadgeGuild", 1, true) and alice.env.RUIN_API.Brand == B and alice.env.RUIN_API.apiLevel >= 13,
        "the Guild page and modules use the emblem (its tab the emblem, its header the emblem's badge)")
    -- every page of the suite has RUIN's own badge, tab glyph and header drawing, and the files are there
    local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
    local missing = {}
    for _, name in ipairs({ "Guild", "Finder", "Muster", "Pathfinder", "Codex", "Exchange", "Settings", "Planner" }) do
        local t = alice.ns.THEMES[name]
        for _, key in ipairs({ "icon", "glyph", "art" }) do
            local path = t[key]
            if key == "glyph" and name == "Guild" then path = nil end
            if path then
                local file = path:match("Media\\(%w+)$")
                local f = file and io.open(here .. "/../RUIN_Core/Media/" .. file .. ".tga", "rb")
                if f then f:close() else missing[#missing + 1] = name .. "." .. key end
            elseif not (key == "glyph" and name == "Guild") then
                missing[#missing + 1] = name .. "." .. key
            end
        end
    end
    check(#missing == 0, "each page has its badge, tab glyph and header drawing in Media (" .. table.concat(missing, ", ") .. ")")
    for _, file in ipairs({ "Check", "Chevron" }) do
        local f = io.open(here .. "/../RUIN_Core/Media/" .. file .. ".tga", "rb")
        check(f ~= nil, "the " .. file:lower() .. " glyph ships too")
        if f then f:close() end
    end
    local function tga(name)
        local f = io.open((arg[0]:match("^(.*)/") or ".") .. "/../RUIN_Core/Media/" .. name .. ".tga", "rb")
        if not f then return nil end
        local h = f:read(18); f:close()
        local w, ht = h:byte(13) + h:byte(14) * 256, h:byte(15) + h:byte(16) * 256
        local pot = function(n) return n > 0 and math.floor(2 ^ math.floor(math.log(n) / math.log(2) + 0.5)) == n end
        return h:byte(3) == 2 and h:byte(17) == 32 and pot(w) and pot(ht)
    end
    check(tga("Emblem") and tga("EmblemTall") and tga("EmblemIcon"), "the emblem textures are 32-bit TGAs with power-of-two sizes")
    local toc = io.open((arg[0]:match("^(.*)/") or ".") .. "/../RUIN_Core/RUIN_Core.toc"):read("*a")
    check(toc:find("IconTexture: Interface\\AddOns\\RUIN_Core\\Media\\BadgeGuild", 1, true), "the addon list shows the emblem's badge")
    -- the new art: every texture a 32-bit TGA with power-of-two sides, and each addon's list icon is its badge
    local art = { "Check", "Chevron" }
    for _, n in ipairs({ "Guild", "Finder", "Muster", "Pathfinder", "Codex", "Exchange", "Settings", "Planner" }) do
        art[#art + 1] = "Badge" .. n
        if n ~= "Guild" then art[#art + 1] = "Icon" .. n end
        if n ~= "Planner" then art[#art + 1] = "Art" .. n end
    end
    local bad = {}
    for _, n in ipairs(art) do
        local okFile, good = pcall(tga, n)
        if not (okFile and good) then bad[#bad + 1] = n end
    end
    check(#bad == 0, "badges, glyphs and header drawings are 32-bit TGAs with power-of-two sizes (" .. table.concat(bad, ", ") .. ")")
    local base = (arg[0]:match("^(.*)/") or ".") .. "/../"
    local off = {}
    for _, a in ipairs({ "Finder", "Muster", "Pathfinder", "Codex", "Exchange" }) do
        local t = io.open(base .. "RUIN_" .. a .. "/RUIN_" .. a .. ".toc"):read("*a")
        if not t:find("IconTexture: Interface\\AddOns\\RUIN_Core\\Media\\Badge" .. a, 1, true) then off[#off + 1] = a end
    end
    check(#off == 0, "each module's addon-list icon is its badge (" .. table.concat(off, ", ") .. ")")

    -- org admin: every character on the admin's account, export for the admin only
    local Org = alice.ns.Org
    check(Org:IsAdmin() and alice.env.RUIN_DB.adminSeeds and alice.env.RUIN_DB.adminSeeds.RUIN ~= nil, "the admin's account holds the signing seed")
    local realGUID = alice.ns.playerGUID
    alice.ns.playerGUID = "Player-1-0000ALT1"
    check(Org:IsAdmin() and not Org:IsAdminCharacter(), "another character on the same account is admin too")
    alice.ns.playerGUID = realGUID
    check(not cara.ns.Org:IsAdmin(), "a guild leader with the key is not")
    cara.ns.UI:ShowExport()
    check(chatHas(cara, "Only the org admin can export"), "only the admin can export the key")
    -- edit and remove guilds
    local rev = Org:Rev()
    check(Org:AddGuild("Test Guild", 1, "TG") and Org:EditGuild("Test Guild", "Test Guild Two", 3, "T2"), "the admin renames a guild and sets its officer rank")
    local g = Org:Get().guilds["Test Guild Two"]
    check(g and g.o == 3 and g.tag == "T2" and Org:Get().guilds["Test Guild"] == nil and Org:Rev() > rev, "the key has the new entry")
    check(not cara.ns.Org:EditGuild("Briar Fang", "X", 1), "nobody else can edit guilds")
    Server:Advance(20)
    check(cara.ns.Org:Get().guilds["Test Guild Two"] ~= nil, "the change reaches the other guilds' officers")
    check(Org:RemoveGuild("Test Guild Two"), "and the admin removes it")
    Server:Advance(60)
    alice.env.RUIN_API:OpenTab("Options")
    T.openAllSubTabs(alice, "Options")

    -- guild roster and moderation
    Server.guilds["Ashen Order"][2] = { name = "Grimlock", rank = 3, rankName = "Member", guid = "Player-1-00000011", level = 58,
                                         zone = "Tanaris", note = "Main tank", officerNote = "Bank access", online = false, lastOnline = { 0, 0, 3, 0 } }
    alice.ns:ScanRoster()
    local grim = alice.ns.roster[alice.ns.NormalizeName("Grimlock")]
    check(grim and grim.zone == "Tanaris" and grim.rankName == "Member" and grim.note == "Main tank" and grim.officerNote == "Bank access"
        and grim.lastOnline == 3 * 86400, "the roster reads zone, rank, notes and last online like the guild window")
    local G = alice.ns.Guild
    check(not G:CanOn("promote", grim), "without the guild rank's rights nothing is offered")
    local did = {}
    for _, fn in ipairs({ "CanGuildPromote", "CanGuildDemote", "CanGuildRemove", "CanEditOfficerNote", "CanEditPublicNote", "CanViewOfficerNote" }) do
        alice.env[fn] = function() return true end
    end
    alice.env.GuildPromote = function(n) did.promote = n end
    alice.env.GuildDemote = function(n) did.demote = n end
    alice.env.GuildUninvite = function(n) did.remove = n end
    alice.env.GuildRosterSetOfficerNote = function(i, note) did.onote = { i, note } end
    alice.env.GuildControlGetNumRanks = function() return 5 end
    check(G:CanOn("promote", grim) and G:CanOn("demote", grim) and G:CanOn("remove", grim), "a guild master may promote, demote and remove a member")
    check(not G:CanOn("remove", alice.ns.roster[alice.ns.NormalizeName("Alice Ash")]), "but not themselves")
    G:Promote("Grimlock"); G:Demote("Grimlock"); G:Remove("Grimlock"); G:SetNote("Grimlock", "Raid tank", true)
    check(did.promote == "Grimlock" and did.demote == "Grimlock" and did.remove == "Grimlock" and did.onote[1] == 2 and did.onote[2] == "Raid tank",
        "promote, demote, remove and officer notes go to the game")
    alice.env.RUIN_API:OpenTab("Guild")
    alice.ns.UI:SelectGuildTab("Roster")
    local rows = alice.ns.GuildUI.RosterRows()
    local own = 0
    for _, r in ipairs(rows) do if r.own then own = own + 1 end end
    check(own == 2, "the Roster tab lists online and offline members")
    -- promoting, demoting and removing are protected in the game: secure
    -- buttons over RUIN's run its own /gpromote, /gdemote and /gremove
    do
        local GUI, ro = alice.ns.GuildUI, alice.ns.GuildUI.roster
        local g
        for _, r in ipairs(rows) do if r.own and r.name:find("Grimlock", 1, true) then g = r end end
        ro.sel = g and GUI.RosterKey(g)
        GUI.RefreshRoster()
        local sp, sd, sr = ro.promote.secure, ro.demote.secure, ro.remove.secure
        check(sp and sd and sr, "Promote, Demote and Remove have secure buttons over them")
        check(sp and sp.macro == "/gpromote " .. g.name and sd.macro == "/gdemote " .. g.name, "aimed at the member picked: /gpromote and /gdemote")
        check(sr and sr.macro == nil and ro.remove:GetText() == "Remove", "Remove isn't armed until you've asked")
        ro.remove._scripts.OnClick(ro.remove, "LeftButton")
        check(ro.remove:GetText() == "Confirm" and sr.macro == "/gremove " .. g.name, "the first click turns it to Confirm, aimed at them")
        Server:Advance(6)
        check(ro.remove:GetText() == "Remove" and sr.macro == nil, "and it lets go after five seconds")
        ro.sel = nil
        GUI.RefreshRoster()
        check(sp.macro == nil, "with nobody picked, nothing is aimed")
    end
    -- how many characters a search shows
    do
        local GUI, ro = alice.ns.GuildUI, alice.ns.GuildUI.roster
        ro.query = "grim"
        GUI.RefreshRoster()
        check(ro.count:GetText():find("1 shown", 1, true), "a Roster search says how many characters it shows (" .. ro.count:GetText() .. ")")
        ro.query = ""
        GUI.RefreshRoster()
        check(not ro.count:GetText():find("shown", 1, true), "with no search or filter, just who's online")
        local P = alice.ns.People
        alice.ns.UI:SelectGuildTab("People")
        P.ui.mode, P.ui.query = "By class", "warrior"
        P:Refresh()
        local t = P.ui.info:GetText() or ""
        check(t:find('match "warrior"', 1, true) and t:find("%d+ characters? match"), "a People search says how many characters match (" .. t .. ")")
        P.ui.mode, P.ui.query = "Hierarchy", ""
        P:Refresh()
        check((P.ui.info:GetText() or ""):find("%d+ characters? shown"), "and every view says how many it shows")
        alice.ns.UI:SelectGuildTab("Roster")
    end

    -- chat: your guild's lines and the org's, in the Chat tab and the pop-out
    alice.ns.Chat.history = {}
    alice.ns.Chat:SendGuild("Hello from the Chat tab")
    Server:GuildSay("Briar Fang", Server.guilds["Briar Fang"][1], "Hello from Briar Fang")
    Server:Advance(5)
    local h = alice.ns.Chat.history
    check(#h == 2 and h[1].own and h[1].text == "Hello from the Chat tab" and not h[2].own and h[2].gu == "Briar Fang",
        "the chat log has your guild's and the other guilds' lines")
    alice.ns.UI:SelectGuildTab("Chat")
    alice.env.RUIN_DB.settings.chatScope = "guild"
    alice.ns.GuildUI.ToggleChatWindow(true)
    check(alice.env.RUIN_GuildChatWindow and alice.env.RUIN_GuildChatWindow:IsShown(), "guild chat pops out into its own window")
    -- resizable, lockable, with an opacity setting
    do
        local GUI, w = alice.ns.GuildUI, alice.env.RUIN_GuildChatWindow
        local st = alice.env.RUIN_DB.settings
        check(w.grip and w.grip:IsShown() and w.lockBtn and w.opacity, "the pop-out has a resize corner, Lock and Opacity")
        local size = { 700, 450 }
        w.GetWidth, w.GetHeight = function() return size[1] end, function() return size[2] end
        w.SetSize = function(_, x, y) size[1], size[2] = x, y end
        w.grip:GetScript("OnMouseDown")(w.grip, "LeftButton")
        w.grip:GetScript("OnMouseUp")(w.grip, "LeftButton")
        check(st.chatSize and st.chatSize.w == 700 and st.chatSize.h == 450, "its size is remembered")
        size[1], size[2] = 100, 50
        w.grip:GetScript("OnMouseDown")(w.grip, "LeftButton")
        w.grip:GetScript("OnMouseUp")(w.grip, "LeftButton")
        check(st.chatSize.w == GUI.CHAT_MIN_W and st.chatSize.h == GUI.CHAT_MIN_H, "never smaller than it can show")
        GUI.SetChatLocked(true)
        local moved = false
        local was = w.StartMove
        w.StartMove = function() moved = true end
        w:GetScript("OnMouseDown")(w, "LeftButton")
        check(not moved and not w.grip:IsShown() and st.chatLocked, "locked: it can't be moved or resized")
        GUI.SetChatLocked(false)
        w:GetScript("OnMouseDown")(w, "LeftButton")
        check(moved and w.grip:IsShown(), "unlocked: it moves again")
        w.StartMove = was
        st.chatAlpha = 0.3
        GUI.ApplyChatOpacity()
        check(w.skinBg:GetAlpha() == 0.3 and w.view.box.skinBg:GetAlpha() == 0.3, "the opacity setting fades its background")
        w.GetWidth, w.GetHeight, w.SetSize = nil, nil, nil
        st.chatAlpha, st.chatLocked, st.chatSize = nil, nil, nil
        GUI.ApplyChatOpacity()
    end
    alice.ns.GuildUI.ToggleChatWindow(false)
    alice.env.RUIN_DB.settings.chatScope = "org"
    T.openAllSubTabs(alice, "Guild")
    errorsSoFar("core 0.3.16")
end

---------------------------------------------------------------------------
print("Core 0.3.17: every guild's roster, own notes, key phrases, event creators; Exchange login check")
do
    -- every guild's roster on the org channel (officer notes stay home)
    Server.guilds["Briar Fang"][1].officerNote = "Secret officer stuff"
    Server.guilds["Briar Fang"][1].zone = "Darnassus"
    Server.guilds["Briar Fang"][1].note = "Guild leader"
    cara.ns:ScanRoster(); eve.ns:ScanRoster()
    Server:Advance(400)
    local OR = alice.ns.OrgRoster
    OR:AskMissing()
    Server:Advance(60)
    local seen = {}
    for _, e in ipairs(OR:Members()) do seen[e.name] = e end
    check(seen["Cara Cole"] and seen["Cara Cole"].guild == "Briar Fang" and seen["Eve Ember"], "the Roster lists the other guild's members")
    check(seen["Cara Cole"].zone == "Darnassus" and seen["Cara Cole"].note == "Guild leader" and seen["Cara Cole"].officerNote == nil,
        "with zone and public note, but never their officer notes")
    check(seen["Grimlock"] and seen["Grimlock"].own, "and your own guild, offline members included")
    local onlyBriar = 0
    alice.env.RUIN_API:OpenTab("Guild")
    alice.ns.UI:SelectGuildTab("Roster")
    alice.ns.GuildUI.SetRosterGuild("Briar Fang")
    for _, r in ipairs((alice.ns.GuildUI.RosterRows())) do if r.guild ~= "Briar Fang" then onlyBriar = -99 else onlyBriar = onlyBriar + 1 end end
    check(onlyBriar == 2, "the guild filter shows one guild")
    alice.ns.GuildUI.SetRosterGuild("*")
    check(not alice.ns.Guild:CanOn("promote", seen["Eve Ember"]), "moderation is only for your own guild")

    -- Overview: only players connected through RUIN
    local rows = alice.ns.UI:GuildRows()
    local names = {}
    for _, r in ipairs(rows) do names[r.name] = true end
    check(names["Alice Ash"] and names["Cara Cole"] and names["Eve Ember"] and not names["Grimlock"], "the Overview lists only players connected with RUIN")

    -- your own note, even when the rank can't edit others' notes
    local G = alice.ns.Guild
    alice.env.CanEditPublicNote = function() return false end
    local me = alice.ns.roster[alice.ns.NormalizeName("Alice Ash")]
    local meRow = {}
    for k, v in pairs(me) do meRow[k] = v end
    meRow.guild = "Ashen Order"
    check(G:CanOn("publicNote", meRow) and not G:CanOn("publicNote", seen["Grimlock"]), "everyone can try their own note; others' notes need the rank")
    local wrote
    alice.env.GuildRosterSetPublicNote = function(i, note) wrote = { i, note } end
    G:SetNote("Alice Ash", "Raid leader", false)
    Server:Advance(6)
    check(wrote and wrote[2] == "Raid leader", "your note goes to the game")
    check(chatHas(alice, "didn't change the note"), "and if the game refuses, RUIN says why")

    -- key phrases
    local Org = alice.ns.Org
    check(not Org.CheckPhrase("abc") and Org.CheckPhrase("  Dragons   EAT at dawn ") == "dragons eat at dawn", "phrases are checked and normalized")
    local ch = Org.PhraseChannel("Dragons eat at DAWN")
    check(ch.n == Org.PhraseChannel("dragons eat at dawn").n and ch.n:match("^ruin%x+$") and #ch.p >= 16, "a phrase always leads to the same channel")
    check(Org:AddGuild("Copper Crown", 1, "Copper"), "a new guild is added to the org")
    check(Org:ChooseNewKey("dragons eat at dawn") and Org:Get().ph == "dragons eat at dawn" and Org:Get().c.n == ch.n, "the admin chooses a key phrase")
    check(not cara.ns.Org:ChooseNewKey("nope nope nope"), "nobody else can")
    Server:Advance(120)
    check(cara.ns.Org:Get().c.n == ch.n and eve.ns.Org:Get().c.n == ch.n and eve.ns.Comms:IsJoined("ORG"), "every guild follows to the phrase's channel")
    check(cara.ns.Org:Get().ph == "dragons eat at dawn" and eve.ns.Org:Get().ph == nil, "officers see the phrase; members' keys don't carry it")
    Server.guilds["Copper Crown"] = { { name = "Gus Gale", rank = 3, guid = "Player-1-00000021" } }
    local gus = Server:NewClient({ name = "Gus Gale", guid = "Player-1-00000021", guild = "Copper Crown", rank = 3, modules = { "RUIN_Muster", "RUIN_Exchange" } })
    Server:Advance(10)
    check(not gus.ns.Org:Get(), "a new player starts without a key")
    gus.env.RUIN_TextDialog = nil
    gus.ns.UI:PromptImport()
    gus.env.RUIN_TextDialog.onAccept("Dragons eat at dawn")
    Server:Advance(60)
    check(gus.ns.Org:Get() and gus.ns.Org:Get().org == "RUIN" and gus.ns.Comms:IsJoined("ORG") and gus.ns.Comms:IsJoined("ORG"), "typing the phrase under Import key joins the org")
    check(gus.ns.Org:Get().oc == nil and gus.ns.Org:Get().ph == nil, "with the member key only")
    Server.guilds["Iron Hand"] = { { name = "Hal Hart", rank = 0, guid = "Player-1-00000022" } }
    local hal = Server:NewClient({ name = "Hal Hart", guid = "Player-1-00000022", guild = "Iron Hand", rank = 0, modules = {} })
    Server:Advance(10)
    hal.ns.Org:JoinWithPhrase("dragons eat at dawn")
    Server:Advance(60)
    check(chatHas(hal, "is not in the org yet") and not hal.ns.Comms:IsJoined("ORG"), "a guild outside the org gets the key but is told to ask the admin")
    local before = #gus.chat
    gus.ns.Org:Forget()
    gus.ns.Org:JoinWithPhrase("dragons eat at dusk")
    Server:Advance(120)
    check(chatHas(gus, "No RUIN member answered") and not gus.ns.Org:Get(), "a wrong phrase times out with a hint")
    gus.ns.Org:JoinWithPhrase("dragons eat at dawn")
    Server:Advance(60)
    check(gus.ns.Comms:IsJoined("ORG"), "and the right one works")

    -- who can create events: officers choose for their guild
    local M = eve.env.RUIN_API:GetModule("Muster")
    eve.env.RUIN_MusterDB.practice = false
    check(eve.ns.Guild:EventRank() == 1 and not M:CanPost(), "by default only officers create events")
    check(not eve.ns.Guild:SetEventRank(3), "a member can't change it")
    check(cara.ns.Guild:SetEventRank(2), "an officer lets rank 2 create events")
    Server:Advance(10)
    check(eve.ns.Guild:EventRank() == 2 and M:CanPost(), "the guild gets the setting and Muster follows it")
    check(alice.ns.Guild:EventRank() == 1, "other guilds keep their own")
    eve.ns.Comms:Send("GSET", { gu = "Briar Fang", er = 9, t = 1e10, by = "Eve Ember" }, "GUILD")
    Server:Advance(10)
    check(cara.ns.Guild:EventRank() == 2, "a non-officer can't change it by sending")
    Server.guilds["Briar Fang"][3] = { name = "Fay Fern", rank = 3, guid = "Player-1-00000023" }
    local fay = Server:NewClient({ name = "Fay Fern", guid = "Player-1-00000023", guild = "Briar Fang", rank = 3, modules = { "RUIN_Muster" } })
    Server:Advance(90)
    check(fay.ns.Guild:EventRank() == 2, "a guildmate who logs in later gets it too")
    local mine = M:Create("Eve's dungeon run", "2027-01-10 20:00", { kind = "Dungeon" })
    local CM = cara.env.RUIN_API:GetModule("Muster")
    local theirs = CM:Create("Cara's raid", "2027-01-11 20:00", { kind = "Raid" })
    Server:Advance(10)
    check(mine and theirs and eve.env.RUIN_MusterDB.events[theirs.id], "an allowed member posts an event")
    M:Delete(theirs.id)
    check(eve.env.RUIN_MusterDB.events[theirs.id] ~= nil, "but can't delete an officer's event")
    M:Delete(mine.id)
    check(eve.env.RUIN_MusterDB.events[mine.id] == nil, "and can delete their own")
    -- one posted before RUIN knew the full name (by "Eve" for "Eve Ember"), and without the poster's GUID
    local old = M:Create("Eve's older run", "2027-01-12 20:00", { kind = "Dungeon" })
    old.by, old.bg = "Eve", nil
    check(M.CanManage(old), "an event saved under the first name only is still theirs to manage")
    M:Delete(old.id)
    check(eve.env.RUIN_MusterDB.events[old.id] == nil, "and they can delete it")
    CM:Delete(theirs.id)
    Server:Advance(5)
    cara.env.RUIN_API:OpenTab("Options")
    T.openAllSubTabs(cara, "Options")

    -- the org admin creates events and sets who can, whatever their guild rank
    local keepRank = alice.ns.guildRank
    alice.ns.guildRank = 6
    check(not alice.ns.Org:AmOfficer() and alice.ns.Org:IsAdmin(), "the admin on a low-rank character")
    check(alice.ns.Guild:CanCreateEvents() and alice.env.RUIN_API:CanCreateEvents(), "can still create events")
    check(alice.ns.Guild:SetEventRank(4) and alice.ns.Guild:EventRank() == 4, "and choose which ranks can")
    alice.ns.Guild:SetEventRank(1)
    alice.ns.guildRank = keepRank

    -- Exchange: professions at login
    local X = eve.env.RUIN_API:GetModule("Exchange")
    eve.env.GetProfessions = function() return 1, nil, nil, nil, 2 end
    eve.env.GetProfessionInfo = function(i)
        if i == 1 then return "Alchemy", 0, 120, 150 end
        return "Cooking", 0, 50, 75
    end
    local need = X.NeedsScan()
    check(#need == 1 and need[1].name == "Cooking", "Exchange knows which professions it hasn't read yet")
    eve.env.GetProfessionInfo = function(i)
        if i == 1 then return "Alchemy", 0, 130, 150 end
        return "Cooking", 0, 50, 75
    end
    check(#X.NeedsScan() == 2, "and which have gone up since")
    X.RefreshScanPrompt(true)
    check(eve.env.RUIN_ExchangeScan and eve.env.RUIN_ExchangeScan:IsShown() and eve.env.RUIN_ExchangeScan1:IsShown(), "the Add your recipes window offers one click each")
    alice.env.RUIN_ExchangeDB.crafters[eve.guid] = nil
    X.ShareMine(true)
    Server:Advance(60)
    check(alice.env.RUIN_ExchangeDB.crafters[eve.guid] and alice.env.RUIN_ExchangeDB.crafters[eve.guid].profs.Alchemy,
        "recipes on record are shared again without opening the window")
    -- classic clients: Enchanting has its own window
    eve.env.GetNumCrafts = function() return 1 end
    eve.env.GetCraftInfo = function() return "Enchant Bracer - Minor Health", "", "easy" end
    eve.env.GetCraftDisplaySkillLine = function() return "Enchanting", 40, 75 end
    Server.fire(eve, "CRAFT_SHOW")
    Server:Advance(10)
    check(eve.env.RUIN_ExchangeDB.crafters[eve.guid].profs.Enchanting, "Enchanting's window is read too")
    errorsSoFar("core 0.3.17")
end

---------------------------------------------------------------------------
print("Core 0.3.19, Finder 0.3.6, Codex 0.3.12: Settings and Feedback, Finder invites and join requests, scroll bars")
do
    -- Settings: renamed, with Org / Options / Feedback
    local UI = alice.ns.UI
    check(table.concat(UI:TabLabels(), ",") == "Guild,Finder,Warfront,Muster,Exchange,Pathfinder,Codex,Settings", "the Options tab is now Settings")
    check(alice.env.RUIN_API:OpenTab("Options") and alice.env.RUIN_API:OpenTab("Settings"), "and still opens by its old name")
    local names
    for _, st in ipairs(alice.subtabs) do
        if st.names and st.names[3] == "Org" then names = table.concat(st.names, ",") end
    end
    check(names == "Options,Customization,Org,Feedback", "its sub-tabs are Options, Customization, Org and Feedback")

    -- Feedback: a GitHub link with the text filled in; nothing goes to anyone in-game
    local FB = cara.ns.Feedback
    check(FB.Send == nil and FB.Inbox == nil, "feedback isn't sent inside the game")
    local link = FB.IssueLink("Idea", "Add a dark mode & more")
    check(link:find("^https://github.com/10kDevils/RUIN_Suite/issues/new%?labels=feedback&title=%%5BIdea%%5D%%20Add%%20a%%20dark%%20mode%%20%%26%%20more"),
        "the GitHub link opens a new issue with the text filled in")
    alice.env.RUIN_API:OpenTab("Settings")
    T.openAllSubTabs(alice, "Settings")

    -- Finder: Invite for players, Request to join for groups, counts that follow the group
    local edb = eve.env.RUIN_FinderCharDB
    eve.env.SlashCmdList.RUINFINDER("group dungeon")
    edb.needT, edb.needH, edb.needD = 1, 0, 2
    local cf = cara.env.RUIN_API:GetModule("Finder")
    cf:Send("JOINREQ", { g = cara.guid, c = "WARRIOR", l = 20, role = "Tank", a = "Dungeon" }, "PEER", "Eve Ember")
    Server:Advance(5)
    local invited
    eve.env.C_PartyInfo = { InviteUnit = function(n) invited = n end }
    check(chatHas(eve, "asks to join your group") and eve.env.RUIN_ConfirmDialog and eve.env.RUIN_ConfirmDialog.onAccept, "the group leader gets the request")
    eve.env.RUIN_ConfirmDialog.onAccept()
    check(invited == "Cara Cole", "and invites with one click")
    local party = {}
    local realGUID = eve.env.UnitGUID
    eve.env.GetNumGroupMembers = function() return #party end
    eve.env.IsInRaid = function() return false end
    eve.env.UnitGUID = function(u) local i = tonumber((u or ""):match("^party(%d)$")); if i then return party[i] and party[i].guid end return realGUID(u) end
    eve.env.UnitName = (function(old) return function(u) local i = tonumber((u or ""):match("^party(%d)$")); if i then return party[i] and party[i].name end return old(u) end end)(eve.env.UnitName)
    eve.env.UnitGroupRolesAssigned = function() return "NONE" end
    local F = eve.env.RUIN_API:GetModule("Finder")
    F.OnGroupChanged()
    party[1] = { guid = cara.guid, name = "Cara Cole" }
    F.OnGroupChanged()
    check(edb.needT == 0 and edb.needD == 2, "a tank joining takes the tank off what the group needs")
    party[2] = { guid = "Player-1-00000099", name = "Rando" }
    F.OnGroupChanged()
    check(edb.needD == 1, "someone unknown counts as DPS")
    party[1] = nil; party[1] = party[2]; party[2] = nil
    F.OnGroupChanged()
    check(edb.needT == 1, "and when the tank leaves, the group needs one again")
    eve.env.UnitGUID = realGUID
    errorsSoFar("core 0.3.18")
end
