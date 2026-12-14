-- QA probe: does the Fill crates button stay right after the bag-lag optimization?
-- texlua qa/run51.lua /tmp/ruin-qa/crates-qa/probe_crates.lua   (cwd: tests/, RUIN_CORE_DIR set)
local here = "/home/claude/stage/tests"
arg = arg or {}; arg[0] = here .. "/x.lua"
dofile(here .. "/harness.lua")
local pass, fail = 0, 0
local function check(ok, msg) if ok then pass = pass + 1; print("  ok   " .. msg) else fail = fail + 1; print("  FAIL " .. msg) end end

local function client(name, guid, bagAddon)
    Server.guilds["G" .. name] = { { name = name, rank = 0, guid = guid } }
    local a = Server:NewClient({ name = name, guid = guid, guild = "G" .. name, rank = 0, modules = { "RUIN_Exchange" } })
    local env = a.env
    env.C_AddOns = { IsAddOnLoaded = function(n) return n == bagAddon end }
    for i = 1, 6 do env["ContainerFrame" .. i] = env.CreateFrame("Frame", "ContainerFrame" .. i, env.UIParent); env["ContainerFrame" .. i]:Hide() end
    Server:Advance(5)
    local CR = a.mns.RUIN_Exchange.Crates
    CR.HookBags()
    a.counts = {}
    env.GetItemCount = function(x) return a.counts[x] or 0 end
    a.items[990001] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990001::|h[Waylaid Crate: Artisan Ore]|h|r" }
    a.items[10620] = { name = "Thorium Ore", link = "|cffffffff|Hitem:10620::|h[Thorium Ore]|h|r" }
    return a, env, CR
end
local function crate() return { itemID = 990001, stackCount = 1, hyperlink = "|cffffffff|Hitem:990001::|h[Waylaid Crate: Artisan Ore]|h|r" } end
local function ore(n) return { itemID = 10620, stackCount = n, hyperlink = "|cffffffff|Hitem:10620::|h[Thorium Ore]|h|r" } end
local function adv(s) for _ = 1, math.floor(s / 0.05 + 0.5) do Server:Advance(0.05) end end

print("default bags")
local a, env, CR = client("Pa Wo", "Player-1-00000011")
local btn = CR.ui.bagButton
a.bag = { crate(), ore(20) }
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(1)
env.ToggleAllBags(); env.ContainerFrame1:Show(); adv(0.3)
check(btn:IsShown() and btn.count:GetText() == "1", "bags opened: button beside them, count 1 (" .. tostring(btn.count:GetText()) .. ", shown " .. tostring(btn:IsShown()) .. ")")
-- loot: another crate and more ore
a.bag[3] = crate(); a.bag[4] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.7)
check(btn.count:GetText() == "2", "after looting a crate and ore the count is 2 (" .. tostring(btn.count:GetText()) .. ")")
-- loot ore only (crate positions unchanged)
a.bag[4] = ore(5)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.7)
check(btn.count:GetText() == "1", "after losing ore the count drops to 1 (" .. tostring(btn.count:GetText()) .. ")")
a.bag[4] = ore(20); Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.7)
-- click: aims at slot 1
local attrs = {}
btn.secure.SetAttribute = function(_, k, v) attrs[k] = v end
btn.secure:GetScript("PreClick")(btn.secure)
check(attrs.macrotext == "/use 0 1\n/use 0 2" or attrs.item == "0 1", "click aims at crate in slot 1 (" .. tostring(attrs.macrotext or attrs.item) .. ")")
btn.secure:GetScript("PostClick")(btn.secure)
-- the crate is filled: slot 1 now holds a sealed crate, ore 2 used
a.items[990002] = { name = "Sealed Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990002::|h[Sealed Waylaid Crate: Artisan Ore]|h|r" }
a.bag[1] = { itemID = 990002, stackCount = 1, hyperlink = a.items[990002].link }; a.bag[2] = nil
a.bag[2] = { itemID = 2589, stackCount = 1 }
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(1.2)
check(btn.count:GetText() == "1", "after filling one the count is 1 (" .. tostring(btn.count:GetText()) .. ")")
adv(1)
attrs = {}
btn.secure:GetScript("PreClick")(btn.secure)
check((attrs.macrotext or ""):find("^/use 0 3") or attrs.item == "0 3", "the next click aims at the crate in slot 3 (" .. tostring(attrs.macrotext or attrs.item) .. ")")
CR.filling = nil
-- crates moved in the bag without the event yet: the click still looks fresh
a.bag[3], a.bag[5] = { itemID = 2589, stackCount = 1 }, crate()
adv(1)
attrs = {}
btn.secure:GetScript("PreClick")(btn.secure)
check((attrs.macrotext or ""):find("^/use 0 5") or attrs.item == "0 5", "a crate moved before the bag event: the click goes to its new slot (" .. tostring(attrs.macrotext or attrs.item) .. ")")
CR.filling = nil
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(1)

-- an uncached crate: link with [] until its name arrives
print("item names arriving")
a.bag[7] = { itemID = 990003, stackCount = 1, hyperlink = "|cffffffff|Hitem:990003::|h[]|h|r" }
a.bag[8] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(1)
local before = btn.count:GetText()
a.items[990003] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990003::|h[Waylaid Crate: Artisan Ore]|h|r" }
Server.fire(a, "GET_ITEM_INFO_RECEIVED", 990003, true); adv(1.5)
check(btn.count:GetText() == "2", "a crate whose name arrives later is counted (" .. tostring(before) .. " -> " .. tostring(btn.count:GetText()) .. ")")
-- a GET_ITEM_INFO_RECEIVED that arrives between a bag event and its refresh
a.bag[9] = { itemID = 990004, stackCount = 1, hyperlink = "|cffffffff|Hitem:990004::|h[]|h|r" }
a.bag[10] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.6)
a.items[990004] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990004::|h[Waylaid Crate: Artisan Ore]|h|r" }
Server.fire(a, "GET_ITEM_INFO_RECEIVED", 990004, true); adv(1.5)
check(btn.count:GetText() == "3", "a crate name arriving right after the bag look is counted (" .. tostring(btn.count:GetText()) .. ")")
-- name arrives in the same frame as the bag event (before the delayed look)
a.bag[11] = { itemID = 990005, stackCount = 1, hyperlink = "|cffffffff|Hitem:990005::|h[]|h|r" }
a.bag[12] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED")
a.items[990005] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990005::|h[Waylaid Crate: Artisan Ore]|h|r" }
Server.fire(a, "GET_ITEM_INFO_RECEIVED", 990005, true); adv(1.5)
check(btn.count:GetText() == "4", "a crate name arriving before the delayed look is counted (" .. tostring(btn.count:GetText()) .. ")")

print("combat")
env.InCombatLockdown = function() return true end
env.CloseAllBags(); env.ContainerFrame1:Hide(); adv(0.3)
check(btn:IsShown(), "in combat the button stays (it can't hide)")
a.bag[12] = nil
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.7)
env.InCombatLockdown = function() return false end
Server.fire(a, "PLAYER_REGEN_ENABLED"); adv(0.1)
check(not btn:IsShown(), "after combat it goes with the closed bags")
env.ToggleAllBags(); env.ContainerFrame1:Show(); adv(0.3)
check(btn:IsShown() and btn.count:GetText() == "3", "bags reopened after combat: count 3 (" .. tostring(btn.count:GetText()) .. ")")

print("opening right after a bag change")
a.bag[12] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED")
env.CloseAllBags(); env.ContainerFrame1:Hide(); adv(0.05)
env.ToggleAllBags(); env.ContainerFrame1:Show(); adv(0.15)
check(btn:IsShown(), "bags opened 0.05 s after a bag change: the button is there within 0.2 s")
adv(1)

print("bag change, then bags opened / closed at once")
env.CloseAllBags(); env.ContainerFrame1:Hide(); adv(1)
check(not btn:IsShown(), "closed: hidden")
a.bag[12] = ore(19)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.05)
env.ToggleAllBags(); env.ContainerFrame1:Show()
local t = 0
while not btn:IsShown() and t < 2 do adv(0.05); t = t + 0.05 end
check(t <= 0.15, ("opened 0.05 s after a bag change: button shows after %.2f s"):format(t))
adv(1)
a.bag[12] = ore(20)
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(0.05)
env.CloseAllBags(); env.ContainerFrame1:Hide()
t = 0
while btn:IsShown() and t < 2 do adv(0.05); t = t + 0.05 end
check(t <= 0.15, ("closed 0.05 s after a bag change: button goes after %.2f s"):format(t))
adv(1)
print("learning a crate from a tooltip")
env.CloseAllBags(); env.ContainerFrame1:Hide(); adv(0.2)
a.bag = { { itemID = 990010, stackCount = 1, hyperlink = "|cffffffff|Hitem:990010::|h[Waylaid Crate: Rugged Odds]|h|r" }, ore(20) }
a.items[990010] = { name = "Waylaid Crate: Rugged Odds", link = a.bag[1].hyperlink }
Server.fire(a, "BAG_UPDATE_DELAYED"); adv(1)
env.ToggleAllBags(); env.ContainerFrame1:Show(); adv(0.3)
check(btn:IsShown() and btn.count:GetText() == "", "an unknown crate: button shown with no count")
CR.Learn("Waylaid Crate: Rugged Odds", { { n = 20, name = "Thorium Ore" } })
adv(2)
check(btn.count:GetText() == "1", "after hovering it (learned) the count shows 1 without a bag change (" .. tostring(btn.count:GetText()) .. ")")

print("Baganator (loaded)")
local b, envb, CRb = client("Pb Wo", "Player-1-00000012", "Baganator")
local btnb = CRb.ui.bagButton
b.bag = { crate(), ore(20) }
Server.fire(b, "BAG_UPDATE_DELAYED"); adv(3)
local bg = envb.CreateFrame("Frame", "Baganator_SingleViewBackpackViewFramedark", envb.UIParent)
envb.Baganator_SingleViewBackpackViewFramedark = bg; bg:Hide()
envb.ToggleAllBags(); bg:Show(); adv(0.3)
check(btnb:IsShown(), "opened by the bag key: button beside Baganator's window")
envb.CloseAllBags(); bg:Hide(); adv(0.3)
check(not btnb:IsShown(), "closed: button goes")
envb.ToggleAllBags(); bg:Show(); adv(0.3)
check(btnb:IsShown(), "reopened: back")
bg:Hide(); adv(0.7)
check(not btnb:IsShown(), "closed by its own X: goes")
bg:Show(); adv(0.7)
check(btnb:IsShown(), "opened its own way: follows")
-- a second Baganator view made later (switching view)
bg:Hide(); adv(3)
local bg2 = envb.CreateFrame("Frame", "Baganator_CategoryViewBackpackViewFramedark", envb.UIParent)
envb.Baganator_CategoryViewBackpackViewFramedark = bg2; bg2:Hide()
envb.ToggleAllBags(); bg2:Show(); adv(0.3)
check(btnb:IsShown() and CRb.ui.lastBags == bg2, "a new Baganator view opened by key: button beside it")

print("first crate ever, name not cached yet, bags open")
local d, envd, CRd = client("Pd Wo", "Player-1-00000014")
local btnd = CRd.ui.bagButton
d.bag = { ore(20) }
Server.fire(d, "BAG_UPDATE_DELAYED"); adv(1)
envd.ToggleAllBags(); envd.ContainerFrame1:Show(); adv(0.3)
check(not btnd:IsShown(), "no crate: no button")
d.bag[2] = { itemID = 990020, stackCount = 1, hyperlink = "|cffffffff|Hitem:990020::|h[]|h|r" }
Server.fire(d, "BAG_UPDATE_DELAYED"); adv(1)
d.items[990020] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990020::|h[Waylaid Crate: Artisan Ore]|h|r" }
Server.fire(d, "GET_ITEM_INFO_RECEIVED", 990020, true); adv(1.5)
check(btnd:IsShown() and btnd.count:GetText() == "1", "the only crate's name arrives: button shows, count 1 (shown " .. tostring(btnd:IsShown()) .. ", " .. tostring(btnd.count:GetText()) .. ")")
print("busy bag events: one refresh per burst")
local n0 = 0
local rf = CRd.RefreshFill
CRd.RefreshFill = function(...) n0 = n0 + 1; return rf(...) end
for i = 1, 8 do Server.fire(d, "BAG_UPDATE_DELAYED"); adv(0.1) end
adv(1)
check(n0 <= 3, "8 bag events 0.1 s apart cause at most 3 refreshes (" .. n0 .. ")")
n0 = 0
envd.CloseAllBags(); envd.ContainerFrame1:Hide(); adv(0.2)
for i = 1, 6 do envd["ContainerFrame" .. i]:Show() end; envd.ToggleAllBags(); adv(0.5)
check(n0 <= 2, "opening six bag windows: at most 2 refreshes (" .. n0 .. ")")
CRd.RefreshFill = rf
print("Baganator loaded but the first look runs early (anyBagAddon cached)")
local c, envc, CRc = client("Pc Wo", "Player-1-00000013", nil)
local btnc = CRc.ui.bagButton
c.bag = { crate(), ore(20) }
Server.fire(c, "BAG_UPDATE_DELAYED"); adv(1)


for _, e in ipairs(Server.errors or {}) do print("ERR", e) end
print(("%d passed, %d failed"):format(pass, fail))
