-- Core: the Planner page draws Ruinous Forever Planner's lines in the RUIN
-- style (and the game's, in the Blizzard style): headings with the accent
-- rule, labels, warnings on a strip, the candidate you're on marked.
local alice, check, errorsSoFar = T.alice, T.check, T.errorsSoFar
local Server = Server

print("Core: Planner page in the RUIN and Blizzard styles")
do
    local env = alice.env
    local PL = alice.ns.Planner
    local W = alice.ns.Widgets
    local cl = PL.Classify
    check(cl("NEXT ACTION | current character, current gear") == "head", "a planner heading in capitals reads as a heading")
    local _, h, note = cl("PROFESSIONS + XP | levels 20-30")
    check(h == "Professions + XP" and note == "levels 20-30", "headings read in sentence case, short forms kept: " .. tostring(h))
    check(select(2, cl("|cffe6b862Slot breakdown|r")) == "Slot breakdown", "a gold line is a heading")
    local k, key, text = cl("SUGGESTED: Refresh gear and bags")
    check(k == "key" and key == "Suggested" and text == "Refresh gear and bags", "a label and its text")
    check(cl("|cfff2bf3fSome gear could not be read.|r") == "warn", "a warning")
    check(cl("|cffe6b862> |r|cffffffffVeteran's Helm|r") == "pick", "the candidate you're on")
    check(cl("Tailoring | PREVIEW: not detected") ~= "head", "a line that only has a bar in it stays text")
    check(cl(" ") == "gap", "a blank line is space")

    -- a stand-in planner, ready, with a page of lines
    local saved = env.RuinousForeverPlanner
    env.RuinousForeverPlanner = {
        Render = function() end, char = { class = "WARRIOR", spec = "Arms", context = "PvE", mode = "solo" }, profile = {}, actualClass = "WARRIOR",
        Data = { profiles = { WARRIOR = { "Arms", "Fury" } } }, Safe = function(f, ...) return f(...) end,
        snapshot = { errors = { "x" } },
        NextActionLines = function() return { "NEXT ACTION | current character", " ", "SUGGESTED: Refresh gear and bags", "Use Scan gear." } end,
    }
    local added = PL.Enabled and PL:Enabled()
    PL:AddPage()
    env.RUIN_API:OpenTab("Planner")
    Server:Advance(0.5)
    local ui = PL.UI
    local function shownRows()
        local out = {}
        for _, r in ipairs(ui.view.rows or {}) do if r.fs:IsShown() then out[#out + 1] = r end end
        return out
    end
    if ui.view then
        PL:Refresh()
        local rows = shownRows()
        check(#rows == 4, "the Now page draws four lines (" .. #rows .. ")")
        check(rows[1] and rows[1].bar:IsShown() and (rows[1].fs:GetText() or ""):find("could not be read", 1, true), "the warning sits on its strip")
        check(rows[2] and rows[2].rule:IsShown() and (rows[2].fs:GetText() or ""):find("Next action", 1, true) and rows[2].note:IsShown(), "the heading has the accent rule and its note")
        check(rows[3] and (rows[3].fs:GetText() or ""):find("Suggested:", 1, true), "the label leads its text")
        check(ui.view.card ~= nil and ui.view.card:IsShown(), "the lines sit on a card")
        -- the Blizzard style: the game's look, no accent rule
        W.ApplyAppStyle("blizzard")
        PL:Refresh()
        rows = shownRows()
        check(rows[2] and not rows[2].rule:IsShown() and (rows[2].fs:GetText() or ""):find("Next action", 1, true), "in the Blizzard style headings are gold text alone")
        W.ApplyAppStyle("ruin")
        PL:Refresh()
    else
        check(false, "the Planner page opens")
    end
    env.RuinousForeverPlanner = saved
    errorsSoFar("Planner page styles")
end
