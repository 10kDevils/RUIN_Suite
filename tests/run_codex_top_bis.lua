-- Codex: the top 1 to 5 best pieces for each slot at level 60
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar
print("Codex: the best through 5th best in slot at level 60")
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
    local r11, r12 = {}, {}
    for _, x in ipairs(out.choices[11]) do r11[#r11 + 1] = x.id end
    for _, x in ipairs(out.choices[12]) do r12[#r12 + 1] = x.id end
    check(table.concat(r11, ",") == "202,203,205" and table.concat(r12, ",") == "204,201", "rings are dealt in turn to the two slots, never the same ring twice (" .. table.concat(r11, ",") .. " / " .. table.concat(r12, ",") .. ")")
    check(out.choices[16][1].id == 301 and out.choices[16][2].id == 311, "a main hand is ranked with its best off hand against two-handers (55+30 beats 60)")
    -- the setting: Top BiS to Top 5 BiS
    check(G.TopN() == 1, "BiS by default")
    check(table.concat(G.TOP_LABELS, ",") == "BiS,2nd BiS,3rd BiS,4th BiS,5th BiS", "the choices: BiS, 2nd BiS... 5th BiS")
    local at3 = G.AtRank({ slots = out }, 3)
    check(at3.slots[1].id == 103 and at3.slots[11].id == 205 and at3.slots[12].id == 201 and at3.rank == 3, "3rd BiS: each slot's 3rd best (a slot with fewer keeps its last)")
    local at2 = G.AtRank({ slots = out }, 2)
    check(at2.slots[16].id == 311 and at2.slots[17] and at2.slots[17].id == 321 and not at2.slots.twoHand, "a one-hander picked behind a two-hander gets an off hand")
    check(G.AtRank({ slots = out }, 1).slots == out, "BiS is the best, unchanged")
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
        check(G.UI.topPick:IsShown() and (G.UI.topPick:GetText() or ""):find("3rd BiS", 1, true), "looking at level 60 shows the setting: 3rd BiS")
        check(b.entry and b.entry.id == 103, "and the slot shows the 3rd best piece")
        check(b.sub._text and b.sub._text:find("3rd best in slot at 60", 1, true), "worn, it says so: 3rd best in slot at 60")
        G.SetTopN(2)
        G.Paint()
        check(b.entry and b.entry.id == 105, "2nd BiS: the slot changes to the 2nd best")
        check(not b.crown:IsShown(), "a worn 3rd best isn't marked when looking at the 2nd")
        G.SetTopN(1)
        G.Paint()
        check(b.entry and b.entry.id == 102, "BiS: back to the best")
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
