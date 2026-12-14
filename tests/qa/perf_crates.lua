-- QA: what the Fill crates button costs when bags open and close (texlua qa/run51.lua qa/perf_crates.lua)
-- bag open/close cost of the crate button: a big bag, two crates you can't fill, many prices
local here = (arg[0]:match("^(.*)/") or ".") .. "/.."
arg = arg or {}; arg[0] = here .. "/x.lua"
-- the game's bag functions and windows exist before addons load
dofile(here .. "/harness.lua")
Server.guilds["G"] = { { name = "Pl Wo", rank = 0, guid = "Player-1-00000001" } }
local a = Server:NewClient({ name = "Pl Wo", guid = "Player-1-00000001", guild = "G", rank = 0, modules = { "RUIN_Exchange" } })
local env = a.env
-- lots of other addons' globals
env.C_AddOns = env.C_AddOns or {}; env.C_AddOns.IsAddOnLoaded = function(n) return false end
for i = 1, 150000 do env["SomeAddon_Global" .. i] = i end
for i = 1, 6 do env["ContainerFrame" .. i] = env.CreateFrame("Frame", "ContainerFrame" .. i, env.UIParent); env["ContainerFrame" .. i]:Hide() end
Server:Advance(5)
local db = env.RUIN_ExchangeDB
for i = 1, 6000 do db.prices[100000 + i] = { p = 100 + i, t = 1 } end
-- bags: 6 bags x 24 slots of junk, two crates
local bag = {}
for i = 1, 140 do bag[i] = { itemID = 2589, stackCount = 1 } end
a.items = a.items or {}
a.items[990001] = { name = "Waylaid Crate: Artisan Ore", link = "|cffffffff|Hitem:990001::|h[Waylaid Crate: Artisan Ore]|h|r" }
a.items[990002] = { name = "Waylaid Crate: Earthly Artisan Herbs", link = "|cffffffff|Hitem:990002::|h[Waylaid Crate: Earthly Artisan Herbs]|h|r" }
bag[30] = { itemID = 990001, stackCount = 1, hyperlink = a.items[990001].link }
bag[31] = { itemID = 990002, stackCount = 1, hyperlink = a.items[990002].link }
env.RUIN_ExchangeDB.crates = env.RUIN_ExchangeDB.crates or {}
env.RUIN_ExchangeDB.crates["Earthly Artisan Herbs"] = { { 10, "Golden Sansam" }, { 20, "Sungrass" }, { 10, "Blindweed" }, { 10, "Ghost Mushroom" }, { 10, "Gromsblood" } }
local CC = env.C_Container
CC.GetContainerNumSlots = function(b) return (b >= 0 and b <= 5) and 24 or 0 end
CC.GetContainerItemInfo = function(b, s) return bag[b * 24 + s] end
env.GetItemInfo = function(x) local e = a.items[tonumber(x) or -1]; if e then return e.name, e.link end; if x == 2589 then return "Linen Cloth" end end
local CR = env.RUIN_API:GetModule("Exchange").Crates or a.ns and nil
local ns = a.mns.RUIN_Exchange
CR = ns.Crates
if CR.Dirty then CR.Dirty() end
CR.HookBags()
Server:Advance(1)
local clock = os.clock
local spent, calls = {}, {}
for _, k in ipairs({ "RefreshFill", "PlaceBagButton", "Fillable" }) do
    local f = CR[k]
    CR[k] = function(...)
        local t0 = clock()
        local r = { f(...) }
        spent[k] = (spent[k] or 0) + (clock() - t0) * 1000
        calls[k] = (calls[k] or 0) + 1
        return unpack(r)
    end
end
local function step(label, fn)
    local t0 = clock()
    fn()
    for i = 1, 10 do Server:Advance(0.05) end
    return (clock() - t0) * 1000
end
local open, close = 0, 0
for r = 1, 5 do
    open = open + step("open", function()
        env.ToggleAllBags()
        for i = 1, 6 do env["ContainerFrame" .. i]:Show() end
        for i = 1, 6 do env.ToggleBag(i - 1) end
    end)
    close = close + step("close", function()
        env.CloseAllBags()
        for i = 1, 6 do env["ContainerFrame" .. i]:Hide() end
    end)
end
for _, k in ipairs({ "RefreshFill", "PlaceBagButton", "Fillable" }) do print(("  %s: %d calls, %.1f ms (total, inclusive)"):format(k, calls[k] or 0, spent[k] or 0)) end
print(("open %.0f ms, close %.0f ms (average of 5, includes the simulator's own work)"):format(open / 5, close / 5))
for _, e in ipairs(Server.errors) do print("ERR", e) end
