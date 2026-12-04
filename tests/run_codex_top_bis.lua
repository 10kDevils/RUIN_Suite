-- Codex: the top 1 to 5 best pieces for each slot at level 60
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar
print("Codex: top 5 best in slot at level 60")
do
    local env = alice.env
    local G = alice.mns.RUIN_Codex.Gear
    local realLevel, realWorn = env.UnitLevel, env.GetInventoryItemLink
    local function e(id, group, score) return { id = id, link = "item:" .. id, name = "Item " .. id, quality = 4, group = group, score = score, src = { "Drop" } } end
    local byGroup = {
        [1] = { e(101, 1, 50), e(102, 1, 90), e(103, 1, 70), e(104, 1, 60), e(105, 1, 80), e(106, 1, 40) },
        ring = { e(201, "ring", 10), e(202, "ring", 30), e(203, "ring", 20), e(204, "ring", 25), e(205, "ring", 5) },
        ["2h"] = { e(301, "2h", 100), e(302, "2h", 60) },
        mh = { e(311, "mh", 55) },
        oh = { e(321, "oh", 30) },
    }
    local out = G.Pick(byGroup)
    local ids = {}
    for i, x in ipairs(out.choices[1]) do ids[i] = x.id end
    check(table.concat(ids, ",") == "102,105,103,104,101", "each slot keeps its five best, best first (" .. table.concat(ids, ",") .. ")")
    check(out.choices[11][1].id == 202 and out.choices[12][1].id == 204, "the two ring slots start with their own picks")
    local r12 = {}
    for _, x in ipairs(out.choices[12]) do r12[#r12 + 1] = x.id end
    check(not table.concat(r12, ","):find("202"), "and a ring slot's list never holds the other slot's pick")
    check(out.choices[16][1].id == 301 and out.choices[16][2].id == 311, "a main hand is ranked with its best off hand against two-handers (55+30 beats 60)")
    -- the setting: Top BiS to Top 5 BiS
    check(G.TopN() == 1, "Top BiS by default")
    G.SetTopN(3)
    check(G.TopN() == 3 and alice.env.RUIN_CodexDB.bisTop == 3, "the choice is kept")
    G.SetTopN(9)
    check(G.TopN() == 5, "at most the top 5")
    -- a worn piece ranked within the chosen top is marked, with its rank
    env.UnitLevel = function() return 42 end
    local realResult60 = G.Result60
    G.state60.result = { key = "k", level = 60, slots = out, choices = out.choices }
    G.Result60 = function() return G.state60.result end
    G.SetTopN(3)
    check(G.RankAt60(1, 103) == 3 and G.RankAt60(1, 104) == nil, "a worn piece 3rd best counts in the top 3, the 4th doesn't")
    G.SetTopN(5)
    check(G.RankAt60(1, 104) == 4 and G.BestAt60(1, 101), "and both count in the top 5")
    check(G.RankText(1, true) == "Best in slot" and G.RankText(2) == "2nd best in slot", "ranks read as best, 2nd best...")
    -- the page: the setting shows when looking at level 60, the next best beside each slot
    alice.env.RUIN_API:OpenTab("Codex")
    local b = G.UI.slots and G.UI.slots[1]
    if b then
        env.GetInventoryItemLink = function(_, slot) return slot == 1 and "|cffa335ee|Hitem:103::|h[Item 103]|h|r" or nil end
        G.UI.previewLevel = nil
        G.Paint()
        check(not G.UI.topPick:IsShown(), "the Top BiS setting is hidden at your own level")
        G.UI.previewLevel = 60
        G.UI.preview = "Wearing best in slot"
        G.SetTopN(3)
        G.Paint()
        check(G.UI.topPick:IsShown() and (G.UI.topPick:GetText() or ""):find("Top 3 BiS", 1, true), "looking at level 60 shows the setting: Top 3 BiS")
        check(b.altCount == 2 and b.alts[1].entry.id == 105 and b.alts[2].entry.id == 103 and b.alts[2].rank == 3, "the 2nd and 3rd best sit beside the slot")
        G.UI.preview = "Your gear"
        G.Paint()
        check(b.sub._text and b.sub._text:find("3rd best in slot at 60", 1, true), "your worn piece says it's 3rd best in slot at 60")
        check(b.altCount == 2 and b.alts[1].entry.id == 102 and b.alts[2].entry.id == 105, "and the best two you don't wear sit beside it")
        G.SetTopN(1)
        G.Paint()
        check(b.altCount == 0 and not b.crown:IsShown(), "Top BiS: no row, and a 3rd best piece isn't marked")
        G.UI.preview = "Wearing best in slot"
        G.UI.previewLevel = nil
    end
    G.Result60 = realResult60
    env.UnitLevel, env.GetInventoryItemLink = realLevel, realWorn
    G.SetTopN(1)
    G.state60.result = nil
    G.Forget()
    errorsSoFar("top best in slot")
end
