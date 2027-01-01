-- Finder: Muster events of the activity you picked show on the board.
local alice, eve, check = T.alice, T.eve, T.check

print("Finder: Muster events of your activity")
do
    local amu = alice.env.RUIN_API:GetModule("Muster")
    alice.env.RUIN_MusterDB.practice = false
    -- (times by the game's clock: the tests before may have moved it hours ahead of this computer's)
    local now = alice.env.GetServerTime()
    local when = os.date("%Y-%m-%d %H:%M", now + 5 * 86400)
    local dun = amu:Create("Deadmines run", when, { kind = "Dungeon" })
    Server:Advance(1)       -- Muster ids hold the second plus two random digits: two in one second can clash
    local soon = os.date("%Y-%m-%d %H:%M", now + 3600 * 5)
    local lvl = amu:Create("Questing night", soon, { kind = "Leveling" })
    -- (wait for both to reach Eve: other traffic can hold them up a while)
    for _ = 1, 40 do
        Server:Advance(1)
        local ev = eve.env.RUIN_MusterDB.events
        if dun and lvl and ev[dun.id] and ev[lvl.id] then break end
    end
    local F = eve.env.RUIN_API:GetModule("Finder")
    local db = eve.env.RUIN_FinderCharDB
    local function shows(id)
        for _, r in ipairs(F.MusterRows()) do if r.muster.id == id then return r end end
    end
    db.activity = "Dungeon"
    local r = dun and shows(dun.id)
    check(r ~= nil, "a Dungeon event five days out shows for a player looking for Dungeon")
    check(r and r.match, "marked as a match")
    check(lvl and not shows(lvl.id), "a Leveling event tonight that needs players doesn't show for Dungeon")
    for _, act in ipairs({ "Raid", "PvP", "Rares", "Professions", "Social" }) do
        db.activity = act
        check(lvl and dun and not shows(lvl.id) and not shows(dun.id), "neither shows for " .. act)
    end
    db.activity = "Dungeon"
    db.activity = "Questing"
    check(lvl and shows(lvl.id) and not shows(dun.id), "Leveling events show for Questing; the Dungeon one doesn't")
    db.activity = "Dungeon"
    eve.env.RUIN_API:OpenTab("Finder")
    Server:Advance(1)
    check(#Server.errors == 0, "the board draws the event rows without errors")
    if dun then amu:Delete(dun.id) end
    if lvl then amu:Delete(lvl.id) end
    Server:Advance(5)
end
