-- RUIN Muster: the event list's two-line rows (the title and every role's count
-- over the sign-up buttons) and the role counts in the tooltips. Runs inside run_features.lua.
local alice, cara, check = T.alice, T.cara, T.check

print("Muster: event rows")
do
    local env = alice.env
    local M, UI = env.RUIN_API:GetModule("Muster"), alice.mns.RUIN_Muster.MusterUI
    local title = "Test Event Sign Up If You See It Leveling"
    local ev = M:Create(title, os.date("%Y-%m-%d %H:%M", env.GetServerTime() + 30 * 3600), { kind = "Raid", size = "40", need = { 5, 10, 12, 13 } })
    Server:Advance(3)
    cara.env.RUIN_API:GetModule("Muster"):SignUp(ev.id, "T")
    M:SignUp(ev.id, "H")
    Server:Advance(3)
    env.RUIN_API:OpenTab("Muster")
    local row
    for _, r in ipairs(UI.list.rows) do if r:IsShown() and r.ev and r.ev.id == ev.id then row = r end end
    check(row ~= nil, "the event has a row")
    check(row.text:GetText():find(title:sub(1, 40), 1, true) and not row.text:GetText():find("1/5", 1, true), "its first line has the title")
    local S = row.slots
    check(S.T.count:GetText():find("1/5", 1, true) and S.H.count:GetText():find("1/10", 1, true) and S.M.count:GetText():find("0/12", 1, true)
        and S.R.count:GetText():find("0/13", 1, true), "each role's button shows its own count")
    check(S.H.mine and not S.T.mine and S.H.name:GetText():find("ReadyCheck", 1, true), "the role you signed up as is marked")
    S.H._scripts.OnClick(S.H)
    check(ev.signups[env.RUIN_API:GetPlayerGUID()].role == "H", "pressing your own role again changes nothing")
    S.M._scripts.OnClick(S.M)
    Server:Advance(3)
    UI.list:SetItems(UI.list.items)
    check(S.M.mine and not S.H.mine and S.M.count:GetText():find("1/12", 1, true) and S.H.count:GetText():find("0/10", 1, true), "another role moves you there")
    M:SignUp(ev.id, "H")
    Server:Advance(3)
    local lines = {}
    row.tip({ AddLine = function(_, t) lines[#lines + 1] = tostring(t) end })
    local all = table.concat(lines, "\n")
    check(all:find("Tank  [^\n]*1/5") and all:find("Healer  [^\n]*1/10") and all:find("Melee") and all:find("Ranged"), "the tooltip lists every role's count")
    M:SignUp(ev.id, nil)
    Server:Advance(3)
    UI.list:SetItems(UI.list.items)
    check(not S.H.mine and S.H.count:GetText():find("0/10", 1, true), "withdrawing clears it")
    M:Delete(ev.id)
    -- posted before melee and ranged were split: damage counts as one
    local old = M:Create("Old style", os.date("%Y-%m-%d %H:%M", env.GetServerTime() + 30 * 3600), { kind = "Raid", need = { 2, 3, 10 } })
    M:SignUp(old.id, "M")
    Server:Advance(3)
    for _, r in ipairs(UI.list.rows) do if r.ev and r.ev.id == old.id then row = r end end
    check(row.ev.id == old.id and row.info:GetText():find("Damage [^ ]*1/10") and row.slots.M.count:GetText():find("1", 1, true), "an older event shows its damage count beside the title")
    M:Delete(old.id)
    Server:Advance(3)
end
