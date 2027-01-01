-- Builds the RUIN window outside the game with sample org data and writes a
-- layout dump (JSON) of every page and sub-page, for render.py to draw.
--   lua render/render.lua <outdir>
local here = arg[0]:match("^(.*)/") or "."
local OUT = arg[1] or (here .. "/out")
arg[1] = nil
package.path = here .. "/?.lua;" .. package.path
local F = dofile(here .. "/frames.lua")
RENDER_F = F   -- exposed for tests/qa/explore.lua
dofile(here .. "/../harness.lua")

local MODULES = { "RUIN_Finder", "RUIN_Pathfinder", "RUIN_Codex", "RUIN_Exchange", "RUIN_Muster", "RUIN_Warfront" }
if os.getenv("QA_NO_MUSTER") then MODULES = { "RUIN_Finder", "RUIN_Pathfinder", "RUIN_Codex", "RUIN_Exchange", "RUIN_Warfront" } end
Server.guilds["Ashen Order"] = {
    { name = "Alice Ash", rank = 0, rankName = "Guild Master", guid = "Player-1-00000001", level = 60, class = "WARLOCK",
      className = "Warlock", zone = "Stormwind City", note = "Raid lead", officerNote = "Org admin" },
    { name = "Grimlock", rank = 1, rankName = "Officer", guid = "Player-1-00000011", level = 58, class = "WARRIOR",
      className = "Warrior", zone = "Blackrock Mountain", note = "Main tank", officerNote = "Bank access" },
    { name = "Shade", rank = 3, rankName = "Member", guid = "Player-1-00000012", level = 52, class = "WARLOCK",
      className = "Warlock", zone = "Tanaris", note = "Alt of Umbra" },
    { name = "Bramblepaw", rank = 4, rankName = "Initiate", guid = "Player-1-00000013", level = 24, class = "DRUID",
      className = "Druid", zone = "Duskwood", online = false, lastOnline = { 0, 0, 2, 5 }, note = "Leveling", officerNote = "Trial ends Fri" },
}
Server.guilds["Briar Fang"] = {
    { name = "Cara Cole", rank = 0, guid = "Player-1-00000002" },
    { name = "Eve Ember", rank = 2, guid = "Player-1-00000004" },
}
-- RENDER_AS=eve draws the pages as a member (not an officer) sees them.
local AS = os.getenv("RENDER_AS") or "alice"
local alice = Server:NewClient({ name = "Alice Ash", guid = "Player-1-00000001", guild = "Ashen Order", rank = 0,
                                 modules = MODULES, ui = AS == "alice" and F or nil })
-- RENDER_STYLE=blizzard draws the window in its Blizzard style
if os.getenv("RENDER_STYLE") == "blizzard" then alice.ns.Widgets.ApplyAppStyle("blizzard") end
local cara = Server:NewClient({ name = "Cara Cole", guid = "Player-1-00000002", guild = "Briar Fang", rank = 0, modules = MODULES })
local eve = Server:NewClient({ name = "Eve Ember", guid = "Player-1-00000004", guild = "Briar Fang", rank = 2, modules = MODULES,
                               ui = AS == "eve" and F or nil })
Server:Advance(10)
Server:Slash(alice, "key create RUIN")
Server:Slash(alice, "key addguild Briar Fang, 1, Briar")
alice.ns.Org:SendFullKey("Cara Cole")
Server:Advance(20)
cara.env.RUIN_ConfirmDialog.onAccept()
Server:Advance(90)
alice.ns.Org:SetLinks({ { label = "Discord", url = "https://discord.gg/ruin" }, { label = "Website", url = "https://ruin.gg" },
                         { label = "Twitch", url = "https://twitch.tv/ruin" } })
Server:Advance(3)

-- Sample activity so pages have something in them
local function try(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("sample " .. label .. ": " .. tostring(err)) end
end
try("muster", function()
    local mu = alice.env.RUIN_API:GetModule("Muster")
    local ev = mu:Create("Molten Core", os.date("%Y-%m-%d %H:%M", os.time() + 3 * 3600),
        { kind = "Raid", desc = "Bring fire resist", size = "40", need = { 5, 10, 12, 13 }, weekly = true, rally = true })
    mu:Create("Scarlet run", os.date("%Y-%m-%d %H:%M", os.time() + 5 * 3600), { kind = "Dungeon", size = "5", need = { 1, 1, 3 } })
    mu:Create("Test Event Sign Up If You See It Leveling Groups Welcome", os.date("%Y-%m-%d %H:%M", os.time() + 30 * 3600), { kind = "Raid", size = "40", need = { 5, 10, 25 } })
    mu:Create("Tarren Mill push", os.date("%Y-%m-%d %H:%M", os.time() + 26 * 3600), { kind = "PvP" })
    Server:Advance(3)
    local full = mu:Create("Stratholme, need one healer", os.date("%Y-%m-%d %H:%M", os.time() + 28 * 3600), { kind = "Dungeon", size = "5", need = { 1, 1, 1, 2 } })
    mu:SignUp(full.id, "M")
    Server:Advance(3)
    cara.env.RUIN_API:GetModule("Muster"):SignUp(full.id, "T")
    eve.env.RUIN_API:GetModule("Muster"):SignUp(full.id, "R")
    Server:Advance(3)
    cara.env.RUIN_API:GetModule("Muster"):SignUp(ev.id, "T")
    eve.env.RUIN_API:GetModule("Muster"):SignUp(ev.id, "H")
    Server:Advance(3)
    cara.env.RUIN_API:GetModule("Muster"):Reserve(ev.id, "|cffa335ee|Hitem:17076::|h[Bonereaver's Edge]|h|r")
    Server:Advance(3)
    mu:AutoRoster(ev.id)
    if alice.mns.RUIN_Warfront then alice.mns.RUIN_Warfront.Bounties.Post("Grim Lords", "Guild", "50 gold") end
    Server:Advance(3)
    eve.env.SlashCmdList.RUINMUSTERINTEL("enemy 8 Horde heading north")
    Server:Advance(12)
    cara.env.SlashCmdList.RUINMUSTERINTEL("rare Mirelow")
    Server:Advance(12)
    cara.env.SlashCmdList.RUINMUSTERINTEL("timer songflower")
    Server:Advance(3)
end)
try("pathfinder", function()
    alice.env.RUIN_API:GetModule("Pathfinder"):PublishRoute("a_06_elwynn_forest")
    Server:Advance(20)
    -- quest logs shared across RUIN, and a stand-in quest database for the Quests page
    local function log(c, list) c.questLog = list; for _, q in ipairs(list) do c.questTitles[q.id] = q.title end end
    log(alice, { { title = "Westfall Stew", id = 38, complete = false }, { title = "The Killing Fields", id = 9, complete = true },
                 { title = "Goretusk Liver Pie", id = 22, complete = false } })
    log(eve, { { title = "Westfall Stew", id = 38, complete = true }, { title = "The Killing Fields", id = 9, complete = false } })
    log(cara, { { title = "Westfall Stew", id = 38, complete = false } })
    local quests = {
        [38] = { name = "Westfall Stew", level = 13, req = 9, starts = { 235 }, ends = { 235 }, text = "Bring stew ingredients to Salma Saldean." ,
                 obj = { { Type = "item", Id = 1, Text = "Stringy Vulture Meat: 0/6" }, { Type = "item", Id = 2, Text = "Murloc Eye: 0/6" } } },
        [9] = { name = "The Killing Fields", level = 15, req = 8, starts = { 233 }, ends = { 233 }, obj = { { Type = "monster", Id = 480, Text = "Harvest Watcher slain: 20/20" } } },
        [22] = { name = "Goretusk Liver Pie", level = 12, req = 9, starts = { 235 }, ends = { 235 }, obj = { { Type = "item", Id = 3, Text = "Goretusk Liver: 0/8" } } },
    }
    local npcs = { [235] = { name = "Salma Saldean", spawns = { [40] = { { 56.4, 30.5 } } } },
                   [233] = { name = "Farmer Saldean", spawns = { [40] = { { 56.0, 31.2 } } } },
                   [480] = { name = "Rusty Harvest Golem", spawns = { [40] = { { 50.0, 30.0 } } } } }
    for _, c in ipairs({ alice, eve }) do
        dofile(here .. "/../fake_quests.lua")(c, { quests = quests, npcs = npcs, area = { [40] = 1436 } })
    end
    for _, c in ipairs({ alice, eve, cara }) do c.env.RUIN_API:GetModule("Pathfinder"):ShareQuests(true) end
    Server:Advance(10)
    for _, c in ipairs({ alice, eve }) do c.env.RUIN_API:GetModule("Pathfinder"):StartRoute("a_06_elwynn_forest") end
    Server:Advance(5)
end)
try("finder", function()
    local cdb = cara.env.RUIN_FinderCharDB
    cdb.needT, cdb.needH, cdb.needD = 0, 1, 0
    cara.env.SlashCmdList.RUINFINDER("group dungeon")
    local edb = eve.env.RUIN_FinderCharDB
    edb.tank, edb.healer, edb.dps = false, true, false
    eve.env.SlashCmdList.RUINFINDER("on dungeon")
    Server:Advance(5)
end)
Server:Advance(5)

try("crafters", function()
    for _, c in ipairs({ eve, cara }) do Server.fire(c, "TRADE_SKILL_SHOW") end
    Server:Advance(8)
end)
try("chat", function()
    local g = Server.guilds["Ashen Order"]
    Server:GuildSay("Ashen Order", g[2], "Molten Core tonight, invites at 7:45")
    Server:GuildSay("Briar Fang", Server.guilds["Briar Fang"][1], "Anyone want to run Scholomance after?")
    Server:Advance(3)
    Server:GuildSay("Ashen Order", g[1], "Bring fire resistance gear please")
    Server:Advance(3)
end)
try("org rosters and key phrase", function()
    alice.ns.Org:ChooseNewKey("dragons eat at dawn")
    Server:Advance(60)
    local bf = Server.guilds["Briar Fang"]
    local names = { [0] = "Chieftain", [1] = "Warden", [2] = "Hunter", [3] = "Cub" }
    for _, m in ipairs(bf) do m.zone = m.zone or "Darnassus"; m.rankName = m.rankName or names[m.rank] end
    bf[#bf + 1] = { name = "Moss Vale", rank = 3, rankName = "Member", guid = "Player-1-00000031", level = 41, class = "DRUID",
                    zone = "Feralas", note = "Herbalist", online = false, lastOnline = { 0, 0, 1, 4 } }
    for _, c in ipairs({ cara, eve }) do c.ns:ScanRoster() end
    for _, c in ipairs({ cara, eve }) do c.ns.OrgRoster:Send(true) end
    Server:Advance(40)
    cara.ns.Guild:SetEventRank(2)
    alice.ns.Guild:SetEventRank(2)
    Server:Advance(5)
end)
try("0.4.3 samples", function()
    -- census history, offices, a report and a mute, join request, bank
    local C = alice.ns.Census
    local h = alice.ns.db.census or {}
    alice.ns.db.census = h
    h.days, h.hours = {}, {}
    local now = alice.env.GetServerTime()
    for i = 29, 0, -1 do h.days[os.date("%Y-%m-%d", now - i * 86400)] = { c = 5 + math.floor((29 - i) / 4), o = 2 + (i % 4) } end
    for i = 23, 0, -1 do local hr = now - now % 3600 - i * 3600; h.hours[hr] = ({ 1, 1, 0, 0, 1, 2, 3, 4, 4, 3, 2, 3, 4, 5, 5, 6, 7, 6, 5, 4, 3, 3, 2, 2 })[24 - i] end
    alice.ns.People:Appoint("Treasurer", "Grimlock")
    alice.ns.People:Appoint("Recruiter", "Shade")
    eve.ns.Watch:Report("Spammy McSpam", "Spam", "flooding org chat with gold ads")
    Server:Advance(10)
    alice.ns.Watch:Sanction("mute", "Spammy McSpam", 86400, "gold ads")
    cara.ns.Comms:Send("JOINASK", { m = "Hi! Could I join Ashen Order?", c = "WARRIOR", l = 34, gu = "Ashen Order" }, "PEER", "Alice Ash", cara.ns.Comms.PRIORITY.ALERT)
    alice.ns.db.bank = { ["Ashen Order"] = { t = now - 3 * 3600, by = "Grimlock", money = 48213377, tabs = {
        { n = "Raid mats", i = { { 2589, 120 }, { 3300, 4 } } }, { n = "Gear", i = { { 100, 1 }, { 5191, 2 } } } } } }
    Server:Advance(5)
    -- Finder: a member asks to join Alice
    alice.env.GetRealZoneText = function() return "Stormwind City" end
    cara.env.GetRealZoneText = function() return "Stormwind City" end
    for _, c in ipairs({ alice, cara }) do Server.fire(c, "ZONE_CHANGED_NEW_AREA") end
    Server:Advance(90)
    cara.env.IsInGroup = function() return false end
    cara.mns.RUIN_Finder.Join.Ask("Alice Ash")
    Server:Advance(5)
    -- Warfront: Most Wanted; Muster: loot
    local MW = alice.mns.RUIN_Warfront.Wanted
    for i, k in ipairs({ "Gankster", "Gankster", "Gankster", "Skullsplit", "Gankster", "Skullsplit", "Nightmaw" }) do
        MW.AddDeath({ k = k, kg = k == "Nightmaw" and "Blood Pact" or "Horde Raiders", v = ({ "Eve Ember", "Shade", "Cara Cole", "Grimlock" })[i % 4 + 1],
                      z = ({ "Tarren Mill", "Stranglethorn Vale", "Hillsbrad Foothills" })[i % 3 + 1], t = now - i * 3000 }, "Eve Ember")
    end
    MW.AddKill({ k = "Grimlock", v = "Gankster", z = "Tarren Mill", t = now - 600 }, "Grimlock")
    MW.AddKill({ k = "Alice Ash", v = "Skullsplit", z = "Tarren Mill", t = now - 900 }, "Alice Ash")
    local mev
    for _, ev in pairs(alice.env.RUIN_MusterDB.events) do if ev.title == "Molten Core" then mev = ev end end
    if mev then
        alice.mns.RUIN_Muster.Loot.Award(mev, "|cffa335ee|Hitem:17076::|h[Bonereaver's Edge]|h|r", "Cara Cole", "Main spec", 40, "first drop")
        alice.mns.RUIN_Muster.Loot.Award(mev, "|cff0070dd|Hitem:5191::|h[Cruel Barb]|h|r", "Eve Ember", "Off spec", 5, "")
    end
    Server.fire(alice, "CHAT_MSG_LOOT", "Grimlock receives loot: |cffa335ee|Hitem:17076::|h[Bonereaver's Edge]|h|r.")
    -- Exchange: treasury and history
    local T = alice.mns.RUIN_Exchange.Treasury
    T.Record(500000, "Grimlock", "trade")
    T.Record(250000, "Shade", "mail", "Guild dues")
    T.Record(-120000, "Repair bot", "hand", "raid repairs")
    cara.mns.RUIN_Exchange.History.Log("Robe of Power", "Alice Ash", "Tailoring")
    eve.mns.RUIN_Exchange.History.Log("Flask of the Titans", "Alice Ash", "Alchemy")
    Server:Advance(5)
    local p = alice.mns.RUIN_Exchange.History.Pending()
    if p[1] then alice.mns.RUIN_Exchange.History.Confirm(p[1].id, true) end
    Server:Advance(5)
end)

try("warfront", function()
    local WF = alice.mns.RUIN_Warfront
    local env = alice.env
    env.RUIN_WarfrontDB.practice = false
    -- Kill on Sight: player, guild, guild-only, long reason
    WF.KoS.Add("Throatslit", "P", "camps the Crossroads flight master every evening")
    WF.KoS.Add("Horde Raiders", "G", "the whole guild")
    WF.KoS.Add("Quietone-Firemaw", "P", "", true)
    cara.mns.RUIN_Warfront.KoS.Add("Bonecrusher", "P", "ganks lowbies in Redridge")
    -- bounties and a claim
    WF.Bounties.Post("Gankster", "Player", "50 gold")
    WF.Bounties.Post("Blood Pact", "Guild", "")
    Server:Advance(5)
    -- enemies around Alice for the radar
    local units = {
        nameplate1 = { name = "Gankster", guild = "Horde Raiders", class = "ROGUE", level = 60 },
        nameplate2 = { name = "Throatslit", guild = "Blood Pact", class = "WARRIOR", level = 58 },
        nameplate3 = { name = "Mendmaster", guild = "Horde Raiders", class = "PRIEST", level = 60 },
        nameplate4 = { name = "Averyveryverylongname-Firemaw", guild = "A Rather Long Horde Guild Name", class = "SHAMAN", level = 60, near = false },
    }
    local s = {}
    for _, k in ipairs({ "UnitExists", "UnitName", "GetGuildInfo", "UnitClass", "UnitLevel", "UnitIsDeadOrGhost", "UnitIsPlayer", "UnitIsEnemy", "UnitIsUnit", "UnitRace", "CheckInteractDistance" }) do s[k] = env[k] end
    env.UnitExists = function(u) if units[u] then return true end return s.UnitExists(u) end
    env.UnitIsPlayer = function(u) if units[u] then return true end return s.UnitIsPlayer and s.UnitIsPlayer(u) end
    env.UnitName = function(u) if units[u] then local n, r = units[u].name:match("^([^-]+)-?(.*)$"); return n, r ~= "" and r or nil end return s.UnitName(u) end
    env.GetGuildInfo = function(u) if units[u] then return units[u].guild end return s.GetGuildInfo(u) end
    env.UnitClass = function(u) if units[u] then return units[u].class, units[u].class end return s.UnitClass(u) end
    env.UnitLevel = function(u) if units[u] then return units[u].level end return s.UnitLevel(u) end
    env.UnitIsDeadOrGhost = function(u) if units[u] then return false end return s.UnitIsDeadOrGhost(u) end
    env.UnitIsEnemy = function(_, u) return units[u] ~= nil end
    env.UnitIsUnit = function(a, b) return a == b end
    env.UnitRace = function(u) if units[u] then return "Orc", "Orc" end end
    env.CheckInteractDistance = function(u) return units[u] ~= nil and units[u].near ~= false end
    for u in pairs(units) do Server.fire(alice, "NAME_PLATE_UNIT_ADDED", u) end
    WF.Radar.SetHealer("Mendmaster", "PRIEST", "Horde Raiders", "seen healing")
    -- record
    for _, v in ipairs({ "Gankster", "Throatslit", "Gankster", "Mendmaster", "Averyveryverylongname-Firemaw" }) do WF.Stats.OnKill(v, "Horde Raiders") end
    WF.Stats.OnDeath("Gankster", "Horde Raiders")
    -- sightings
    WF.Sightings.Report("enemy", "8 Horde heading north to the Crossroads with a long tail of text")
    Server:Advance(12)
    cara.mns.RUIN_Warfront.Sightings.Report("attack", "")
    Server:Advance(5)
    alice.cvars = alice.cvars or {}
    alice.cvars.nameplateMaxDistance = "60"
    -- RENDER_NO_RADAR_WINDOW=1: pictures without the small radar window (store pages)
    if os.getenv("RENDER_NO_RADAR_WINDOW") then
        env.RUIN_WarfrontDB.radar.window = false
        WF.Radar.RefreshWindow()
    end
    RENDER_WF_UNITS = units
end)
-- Ruinous Forever Planner, when a copy is given (RFP_DIR): the Planner page
try("planner", function()
    local RFP = os.getenv("RFP_DIR")
    if not (RFP and io.open(RFP .. "/RuinousForeverPlanner.toc")) then return end
    for _, c in ipairs({ alice, cara, eve }) do
        local P = {}
        for line in io.lines(RFP .. "/RuinousForeverPlanner.toc") do
            local f = line:match("^%s*([%w_]+%.lua)%s*$")
            if f then local chunk = assert(loadfile(RFP .. "/" .. f)); setfenv(chunk, c.env); pcall(chunk, "RuinousForeverPlanner", P) end
        end
        P.Init(); P.Scan()
        P.GroupGoals = function() return { { item = { id = 5191, name = c == eve and "Cruel Barb" or "Cape of the Brotherhood", activity = "The Deadmines" }, title = "x", why = "y" } } end
        c.ns.Planner:AddPage()
        c.ns.Planner:Share(true)
    end
    Server:Advance(5)
end)
-- the guild master's rights in the game's guild window
for _, fn in ipairs({ "CanGuildPromote", "CanGuildDemote", "CanGuildRemove", "CanGuildInvite", "CanEditPublicNote",
                      "CanEditOfficerNote", "CanViewOfficerNote", "CanEditMOTD" }) do
    alice.env[fn] = function() return true end
end
alice.env.GuildControlGetNumRanks = function() return 5 end
alice.env.GuildControlGetRankName = function(i) return ({ "Guild Master", "Officer", "Veteran", "Member", "Initiate" })[i] end

-- Overlord Forever "installed" (its /ov command exists), so the Guild page shows that state.
for _, c in ipairs({ alice, eve }) do
    c.env.SLASH_OVERLORD1 = "/ov"
    c.env.SlashCmdList.OVERLORD = function() end
end
local viewer = AS == "eve" and eve or alice
alice = viewer
-- Record every sub-tab row the pages build, so each sub-page can be opened.
local W = alice.ns.Widgets
local subtabs = {}
RENDER_SUBTABS = subtabs   -- exposed for tests/qa/explore.lua
local orig = W.SubTabs
W.SubTabs = function(parent, names, onSelect)
    local obj = orig(parent, names, onSelect)
    subtabs[#subtabs + 1] = { obj = obj, parent = parent }
    return obj
end

os.execute("mkdir -p '" .. OUT .. "'")
local index = {}
local function write(name)
    Server:Advance(1)
    local f = assert(io.open(OUT .. "/" .. name .. ".json", "w"))
    f:write(F.json({ w = F.SCREEN_W, h = F.SCREEN_H, regions = F.Dump() }))
    f:close()
    index[#index + 1] = name
end

local function slug(s) return (s:lower():gsub("[^%w]+", "-"):gsub("%-+$", "")) end

local API = alice.env.RUIN_API
for _, label in ipairs(alice.ns.UI:TabLabels()) do
    local before = #subtabs
    API:OpenTab(label)
    Server:Advance(1)
    local mine = {}
    for i = before + 1, #subtabs do mine[#mine + 1] = subtabs[i] end
    if #mine == 0 then
        write(slug(label))
    else
        for _, st in ipairs(mine) do
            -- a sub-tab row inside another tab's page: open that tab first
            for _, outer in ipairs(mine) do
                for k, pg in ipairs(outer.obj.pages) do if pg == st.parent then outer.obj:Select(k) end end
            end
            for i, name in ipairs(st.obj.names) do
                st.obj:Select(i)
                write(slug(label) .. "--" .. slug(name))
            end
            st.obj:Select(1)
        end
    end
end

-- A few views that need a click: forms and popovers.
local function click(text)
    for _, fr in ipairs(alice.frames) do
        if fr.GetText and fr:IsVisible() and (fr._type == "Button") and fr:GetText() == text and fr._scripts.OnClick then
            fr._scripts.OnClick(fr, "LeftButton")
            return true
        end
    end
    print("render: no visible button " .. text)
end
local function sub(label, name)
    for _, st in ipairs(subtabs) do
        for i, n in ipairs(st.obj.names) do
            if n == name and st.parent:IsVisible() then st.obj:Select(i); return end
        end
    end
end
if AS == "alice" then API:OpenTab("Muster"); sub("Muster", "Events"); click("New event"); write("muster--events-new"); click("Close") end
sub("Muster", "Sightings"); click("Alerts"); write("muster--sightings-alerts"); click("Alerts")
-- the day list open on the New event form
if AS == "alice" then API:OpenTab("Muster"); sub("Muster", "Events"); click("New event"); if alice.mns.RUIN_Muster then alice.mns.RUIN_Muster.MusterUI.when.day:Open() end; write("muster--events-new-day"); click("Close") end
API:OpenTab("Codex"); sub("Codex", "Macros"); click("Commands"); write("codex--macros-commands"); click("Class macros")
alice.env.SlashCmdList.RUINCODEX("deadmines"); write("codex--journal-deadmines")
do  -- some tracked runs, for the boss and General numbers
    local cdb = alice.env.RUIN_CodexDB
    cdb.kills["Hall of Thanes"] = { ["Faldrim Anvilmar"] = 12, ["Magmatus"] = 11, ["Durgen Dirgehammer"] = 9 }
    cdb.mobs["Hall of Thanes"] = { n = 214, items = { [5191] = 3, [100] = 7 } }
end
local undoQuests = dofile(here .. "/../fake_questdb.lua")(alice, { [9003] = true })
do local CX = alice.env.RUIN_API:GetModule("Codex"); CX.DungeonLoot.state = "idle"; alice.env.RUIN_CodexDB.qloot = nil; CX.DungeonLoot.Start() end
alice.env.SlashCmdList.RUINCODEX("hall of thanes"); write("codex--journal-hall-of-thanes")
do  -- the loot lists, scrolled into view
    local CX = alice.env.RUIN_API:GetModule("Codex")
    local lines = CX.JournalLines(CX:FindDungeon("Hall of Thanes"), false)
    local from = 1
    for i, l in ipairs(lines) do if l[1]:find("Bosses and loot", 1, true) then from = i end end
    -- two of them upgrades for the character (the arrow as it shows in game)
    for _, l in ipairs(lines) do
        if l[1]:find("Aetherwisp Bracers", 1, true) or l[1]:find("Flamefist Grips", 1, true) then
            l[1] = l[1]:gsub("%-|r ", "-|r " .. CX.UP_ARROW .. " ", 1)
        end
    end
    CX.UI.detail:SetItems({ unpack(lines, from) })
    write("codex--journal-loot")
end
do  -- the quest section, scrolled into view
    local CX = alice.env.RUIN_API:GetModule("Codex")
    local lines = CX.JournalLines(CX:FindDungeon("Hall of Thanes"), false)
    local from = 1
    for i, l in ipairs(lines) do if l[1]:find("Quests for", 1, true) then from = i end end
    CX.UI.detail:SetItems({ unpack(lines, from) })
    write("codex--journal-quests")
end
do  -- Finder: alice lists a group of 5 with a queue, and two players ask to join
    local adb = alice.env.RUIN_FinderCharDB
    adb.groupSize, adb.allowQueue, adb.detail = 5, true, "Gnomeregan"
    alice.env.SlashCmdList.RUINFINDER("group dungeon")
    for _, c in ipairs({ cara, eve }) do
        c.env.RUIN_API:GetModule("Finder"):Send("JOINREQ", { g = c.guid, c = c == cara and "WARRIOR" or "PRIEST", l = 22,
            sp = c == cara and "Protection" or "Holy", role = c == cara and "Tank" or "Healer", a = "Dungeon" }, "PEER", "Alice Ash")
    end
    Server:Advance(5)
    if alice.env.RUIN_ConfirmDialog then alice.env.RUIN_ConfirmDialog:Hide() end
    API:OpenTab("Finder"); sub("Finder", "Board"); write("finder--board-group")
    alice.env.SlashCmdList.RUINFINDER("off"); adb.listing = "Player"
end
API:OpenTab("Pathfinder"); sub("Pathfinder", "Routes"); write("pathfinder--routes-dungeons")
-- the Waypoint Editor on its own (the main window hidden so the shot crops to it)
do
    local mainFrame = alice.env.RUIN_MainFrame
    if mainFrame then mainFrame:Hide() end
    alice.env.RUIN_API:GetModule("Pathfinder").OpenWaypointEditor()
    write("pathfinder--waypoint-editor")
    local pdb = alice.env.RUIN_PathfinderCharDB
    pdb.pinShowMarker = false
    alice.env.RUIN_API:GetModule("Pathfinder").OpenWaypointEditor()
    write("pathfinder--waypoint-editor-nomarker")
    pdb.pinShowMarker = nil
    alice.env.RUIN_PathfinderWaypointEditor:Hide()
    local pfm = alice.env.RUIN_API:GetModule("Pathfinder")
    pfm.Alert("Level 40: new spells and ranks at your class trainer.")
    pfm.Alert("|cffffd100Up to Snuff|r's targets are here, but you don't have it: it's picked up from Deeg at 27, 77.", 587)
    write("pathfinder--alerts")
    alice.env.RUIN_PathfinderAlerts:Hide()
    -- the step tracker on its own
    local cdb = alice.env.RUIN_PathfinderCharDB
    cdb.tracker = true
    if not cdb.route then
        local ids = pfm.PickerRoutes and pfm.PickerRoutes() or {}
        for _, id in ipairs(ids) do if id ~= "log" then pfm:StartRoute(id); break end end
    end
    pfm.UpdateTracker()
    if alice.env.RUIN_PathfinderTracker then
        local t = alice.env.RUIN_PathfinderTracker
        for _, tab in ipairs(t.tabs or {}) do tab:SetAlpha(1) end
        write("pathfinder--tracker")
        t:Hide()
    end
    alice.env.RUIN_PathfinderWaypointEditor:Hide()
    if mainFrame then mainFrame:Show() end
end
undoQuests()
alice.env.SlashCmdList.RUINCODEX("city of dalaran"); write("codex--journal-dalaran")

API:OpenTab("Codex"); sub("Codex", "Journal"); click("Raids"); write("codex--journal-raids"); click("Dungeons")
-- Options: a tab picked in Tab order, and Muster moved first.
API:OpenTab("Options"); sub("Settings", "Options"); click("Muster"); click("Move up"); click("Move up"); write("options--tab-order")
alice.ns.UI:ResetTabOrder()
-- a member picked on the roster, and the pop-out chat
API:OpenTab("Guild"); sub("Guild", "Roster")
for _, fr in ipairs(alice.frames) do if fr.e and fr.e.name == "Shade" and fr._scripts.OnMouseUp then fr._scripts.OnMouseUp(fr) end end
write("guild--roster-selected")
-- Kick + letter's window on its own
do
    local mainFrame, e = alice.env.RUIN_MainFrame, nil
    for _, m in ipairs(alice.ns.OrgRoster:Members()) do if m.own and m.rank > 1 then e = m end end
    alice.env.CanGuildRemove = function() return true end
    alice.ns.GuildUI.RefreshRoster(); write("guild--roster-officer")
    if mainFrame then mainFrame:Hide() end
    if e and alice.ns.OffGuild.Open(e) then write("guild--kick-letter"); alice.ns.OffGuild.Close() end
    if mainFrame then mainFrame:Show() end
end
-- the What's new letter on its own (the main window hidden so the shot crops to it)
do
    local mainFrame = alice.env.RUIN_MainFrame
    if mainFrame then mainFrame:Hide() end
    alice.ns.Updates:ShowLetter("0.4.6"); write("whats-new"); alice.env.RUIN_WhatsNew:Hide()
    if mainFrame then mainFrame:Show() end
end
-- the party dungeon signal strip: five in the party, DM loud, SFK quiet (the main window hidden)
do
    local mainFrame = alice.env.RUIN_MainFrame
    if mainFrame then mainFrame:Hide() end
    -- other HUD frames off, so the shot crops to the strip
    local huds = {}
    for _, n in ipairs({ "RUIN_PathfinderTracker", "RUIN_PathfinderRecBadge", "RUIN_FinderBadge", "RUIN_GuildChatWindow" }) do
        local h = alice.env[n]
        if h and h:IsShown() then huds[#huds + 1] = h; h:Hide() end
    end
    local others = { "Brin", "Sela", "Tomas", "Kell" }
    alice.env.IsInGroup = function() return true end
    alice.env.IsInRaid = function() return false end
    alice.env.GetNumGroupMembers = function() return 5 end
    local realName = alice.env.UnitName
    alice.env.UnitName = function(u) local i = tonumber((u or ""):match("^party(%d)$")); if i then return others[i] end return realName(u) end
    local PP = alice.ns.PartyPlan
    PP.mineD = { { n = "DM", k = "N", q = 0, i = {} }, { n = "SFK", k = "C", q = 1, i = {} } }
    local now = alice.env.GetTime()
    PP.reports.brin = { name = "Brin", t = now, ap = true, d = { { n = "DM", k = "N", q = 0, i = {} } } }
    PP.reports.sela = { name = "Sela", t = now, ap = true, d = { { n = "DM", k = "N", q = 2, i = {} } } }
    PP.reports.tomas = { name = "Tomas", t = now, ap = true, d = { { n = "DM", k = "C", q = 0, i = {} } } }
    PP.reports.kell = { name = "Kell", t = now, ap = true, d = { { n = "WC", k = "C", q = 1, i = {} }, { n = "RFC", k = "C", q = 0, i = {} } } }
    alice.ns.db.settings.partyStripOpen = false
    PP:Evaluate()
    if PP.strip then PP.strip:ClearAllPoints(); PP.strip:SetPoint("CENTER"); write("party-strip") end
    -- opened: the other dungeons below the top one
    PP:ToggleStrip()
    write("party-strip-open")
    PP:ToggleStrip()
    -- and a full party
    PP.reports.tomas.d[1].k = "N"
    PP:Evaluate()
    if PP.strip then write("party-strip-full"); PP.strip:Hide() end
    alice.env.UnitName = realName
    alice.env.IsInGroup = function() return false end
    for k in pairs(PP.reports) do PP.reports[k] = nil end
    PP.mineD = nil
    for _, h in ipairs(huds) do h:Show() end
    if mainFrame then mainFrame:Show() end
end
alice.ns.GuildUI.ToggleChatWindow(true); alice.ns.GuildUI.window:ClearAllPoints(); alice.ns.GuildUI.window:SetPoint("CENTER"); alice.ns.GuildUI.RefreshChat(); write("guild--chat-popout"); alice.ns.GuildUI.ToggleChatWindow(false)

-- a Watch case picked (officers)
if AS == "alice" then
    API:OpenTab("Guild"); sub("Guild", "Watch")
    for _, fr in ipairs(alice.frames) do if fr.e and fr.e.case and fr._scripts.OnMouseUp then fr._scripts.OnMouseUp(fr); break end end
    write("guild--watch-case")
end

-- the Join card a player outside the org's guilds sees, after a /who
if AS == "alice" then
    local R = alice.ns.Recruit
    local needed = R.Needed
    R.Needed = function() return true end
    alice.env.C_FriendList = { SendWho = function() end, GetNumWhoResults = function() return 2 end,
        GetWhoInfo = function(i) return ({ { fullName = "Cara Cole", fullGuildName = "Briar Fang", level = 20, filename = "WARRIOR", area = "Darnassus" },
                                           { fullName = "Eve Ember", fullGuildName = "Briar Fang", level = 20, filename = "WARRIOR", area = "Teldrassil" } })[i] end }
    API:OpenTab("Guild"); sub("Guild", "Overview")
    alice.ns.UI:Refresh()
    R:FindMembers("Briar Fang")
    Server.fire(alice, "WHO_LIST_UPDATE")
    write("guild--join")
    R.Needed = needed
    alice.ns.UI:Refresh()
end

-- Exchange's "Add your recipes" window at login
if AS == "alice" then
    alice.env.GetProfessions = function() return 1, nil, nil, nil, 2 end
    alice.env.GetProfessionInfo = function(i) if i == 1 then return "Tailoring", 0, 75, 150 end return "Cooking", 0, 40, 75 end
    API:OpenTab("Exchange"); sub("Exchange", "Search")
    local X = API:GetModule("Exchange")
    X.RefreshScanPrompt(true)
    write("exchange--add-recipes")
    alice.env.RUIN_ExchangeScan:Hide()
    -- the recipe list: one crafter per recipe, the list of others on the name
    local db = alice.env.RUIN_ExchangeDB
    local savedCrafters, savedOnline = db.crafters, API.GetOnlineMembers
    local t = alice.env.GetServerTime()
    db.crafters = {
        ["Player-1-00000201"] = { name = "Brin Stone", guild = "Briar Fang", t = t, profs = { Tailoring = { "Linen Bandage", "Brown Linen Robe", "Heavy Linen Gloves" } }, skill = { Tailoring = 72 } },
        ["Player-1-00000202"] = { name = "Sela Moon", guild = "Ash Vale", t = t, profs = { Tailoring = { "Linen Bandage", "Brown Linen Robe" }, Alchemy = { "Minor Healing Potion" } }, skill = { Tailoring = 140, Alchemy = 60 } },
        ["Player-1-00000203"] = { name = "Kell Dawn", guild = "Ash Vale", t = t, profs = { Tailoring = { "Linen Bandage", "Red Linen Bag" } }, skill = { Tailoring = 35 } },
        ["Player-1-00000204"] = { name = "Tomas Reed", guild = "Briar Fang", t = t, profs = { Alchemy = { "Minor Healing Potion", "Elixir of Lion's Strength" } }, skill = { Alchemy = 25 } },
    }
    API.GetOnlineMembers = function() return { { guid = "Player-1-00000201" }, { guid = "Player-1-00000202" }, { guid = "Player-1-00000204" } } end
    db.showOffline = false
    API:OpenTab("Exchange"); sub("Exchange", "Search")
    write("exchange--recipes")
    for _, r in ipairs(X.UI.list.rows) do
        if r.pick and r.pick.rec and r.pick.rec.recipe == "Linen Bandage" then X.OpenCrafterList(r.pick, r.pick.rec) end
    end
    write("exchange--recipes-list")
    X.UI.crafterList:Hide()
    db.showOffline = true
    API:OpenTab("Exchange"); sub("Exchange", "Search")
    write("exchange--recipes-offline")
    db.showOffline = false
    db.crafters, API.GetOnlineMembers = savedCrafters, savedOnline
end

-- the Choose new key dialog: its text box sits under the hint, however long
if AS == "alice" then
    API:OpenTab("Settings"); sub("Settings", "Org")
    alice.ns.UI:PromptNewKey()
    write("settings--choose-new-key")
    alice.env.RUIN_TextDialog:Hide()
end

-- dialogs for the org setup guide
if AS == "alice" then
    API:OpenTab("Settings"); sub("Settings", "Org")
    alice.ns.UI:PromptCreate(); write("guide--create"); alice.env.RUIN_TextDialog:Hide()
    alice.ns.UI:PromptAddGuild(); alice.env.RUIN_TextDialog.edit:SetText("Briar Fang, 1, Briar"); write("guide--addguild"); alice.env.RUIN_TextDialog:Hide()
    alice.ns.UI:PromptImport(); alice.env.RUIN_TextDialog.edit:SetText("dragons eat at dawn"); write("guide--import"); alice.env.RUIN_TextDialog:Hide()
    alice.ns.UI:ShowConfirm("RUIN org key offered", "Alice Ash is offering you the RUIN org key for \"RUIN\".\n\nAccept it? Your guild's members will receive it from you automatically.", function() end)
    write("guide--offer"); alice.env.RUIN_ConfirmDialog:Hide()
end

local f = assert(io.open(OUT .. "/index.txt", "w"))
f:write(table.concat(index, "\n"), "\n")
f:close()
for _, e in ipairs(Server.errors) do print("error: " .. e) end
for _, e in ipairs(F.errors) do print("error: " .. e) end
print(("wrote %d pages to %s"):format(#index, OUT))
