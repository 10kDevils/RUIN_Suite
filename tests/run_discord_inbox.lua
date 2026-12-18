-- Muster and Discord: events their creators deleted in Discord (/event
-- delete) reach the game through the Scribe's DiscordInbox.lua; an officer's
-- Muster deletes each for the org, but only if that creator's character
-- posted it. And /event in game: the Discord commands, as in Discord.
local alice, cara, eve, check = T.alice, T.cara, T.eve, T.check

print("Muster: deletions from Discord, and /event in game")
do
    local AM = alice.env.RUIN_API:GetModule("Muster")
    alice.env.RUIN_MusterDB.practice = false
    local function post(title, by, bg)
        local ev = AM:Create(title, os.date("%Y-%m-%d %H:%M", alice.env.GetServerTime() + 4 * 86400), { kind = "Raid" })
        Server:Advance(10)
        -- as if Eve had posted it (she can't on her rank here): every copy says so
        for _, c in ipairs({ alice, cara, eve }) do
            local e = c.env.RUIN_MusterDB.events[ev.id]
            if e then e.by, e.bg = by, bg end
        end
        return ev.id
    end
    local EVE_GUID = "Player-1-00000004"
    local mine = post("Eve's Onyxia", "Eve Ember", EVE_GUID)
    local named = post("Eve's older run", "Eve", nil)              -- posted before RUIN knew her full name
    local notHers = post("Alice's Molten Core", "Alice Ash", "Player-1-00000001")
    check(cara.env.RUIN_MusterDB.events[mine] and eve.env.RUIN_MusterDB.events[mine], "everyone has Eve's events")

    local inbox = { t = 0, s = {}, ev = {}, del = {
        { e = mine, g = EVE_GUID, n = "Eve Ember", t = os.time() },
        { e = named, g = EVE_GUID, n = "Eve Ember", t = os.time() },
        { e = notHers, g = EVE_GUID, n = "Eve Ember", t = os.time() },      -- not hers: Discord got it wrong, or someone tried
        { e = "nosuchevent", g = EVE_GUID, n = "Eve Ember", t = os.time() },
    } }
    -- a member who isn't an officer doesn't act on them
    eve.env.RUIN_DiscordInbox = inbox
    check(eve.mns.RUIN_Muster.Sync.ApplyInboxDeletes() == 0 and eve.env.RUIN_MusterDB.events[mine], "a member's Muster leaves them to the officers")
    -- an officer running the Scribe does
    cara.env.RUIN_DiscordInbox = inbox
    local n = cara.mns.RUIN_Muster.Sync.ApplyInboxDeletes()
    check(n == 2, "an officer's Muster deletes the two that are Eve's (" .. tostring(n) .. ")")
    check(not cara.env.RUIN_MusterDB.events[mine] and not cara.env.RUIN_MusterDB.events[named], "by her character, and by her name for one saved under her first name")
    check(cara.env.RUIN_MusterDB.events[notHers] ~= nil, "but not someone else's event")
    -- (other modules' catch-up traffic can be ahead of it in the queue)
    for _ = 1, 90 do
        Server:Advance(1)
        if not alice.env.RUIN_MusterDB.events[mine] and not eve.env.RUIN_MusterDB.events[mine] and not alice.env.RUIN_MusterDB.events[named] then break end
    end
    check(not alice.env.RUIN_MusterDB.events[mine] and not eve.env.RUIN_MusterDB.events[mine] and not alice.env.RUIN_MusterDB.events[named],
        "and the org deletes them too (an officer's deletion)")
    check(alice.env.RUIN_MusterDB.events[notHers] ~= nil, "Alice's event stays for everyone")
    check(cara.mns.RUIN_Muster.Sync.ApplyInboxDeletes() == 0, "a reload with the same inbox does nothing more")
    AM:Delete(notHers)
    Server:Advance(5)
    cara.env.RUIN_DiscordInbox, eve.env.RUIN_DiscordInbox = nil, nil

    -- /event in game: the Discord commands
    local before = #eve.chat
    eve.env.SlashCmdList.RUINEVENT("")
    local said = table.concat(eve.chat, "\n", before + 1)
    check(said:find("/event link", 1, true) and said:find("/event discord", 1, true) and said:find("/herald", 1, true), "/event alone lists the commands")
    eve.env.SlashCmdList.RUINEVENT("link K7P2QX")
    check(T.chatHas(eve, "Linking your Discord account"), "/event link <code> links your character")
    check(eve.env.RUIN_MusterDB.linkClaims and eve.env.RUIN_MusterDB.linkClaims["K7P2QX"], "and keeps the claim for the Scribe")
    before = #eve.chat
    eve.env.SlashCmdList.RUINMUSTER("link Q2W3E4")
    check(T.chatHas(eve, "Linking your Discord account") and eve.env.RUIN_MusterDB.linkClaims["Q2W3E4"], "/muster link still works")
end
