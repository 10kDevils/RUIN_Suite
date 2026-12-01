-- RUIN Finder: flags (Ninja, Quitter, Scrub, Toxic) for the whole org. Runs inside run_features.lua.
local alice, cara, check, chatHas = T.alice, T.cara, T.check, T.chatHas

print("Finder: flagging players for the org")
do
    local fa = alice.env.RUIN_API:GetModule("Finder")
    local fc = cara.env.RUIN_API:GetModule("Finder")
    local FA, FC = fa.Flags, fc.Flags
    check(FA ~= nil and FC ~= nil, "Finder has flags")
    -- the tab sits between Board and Where
    alice.env.RUIN_API:GetModule("Finder"):OpenTab()
    local names = {}
    for _, n in ipairs(alice.env.RUIN_FinderDB and {} or {}) do names[#names + 1] = n end
    check(FA.TAGS[1].label == "Ninja" and FA.TAGS[2].label == "Quitter" and FA.TAGS[3].label == "Scrub" and FA.TAGS[4].label == "Toxic", "four tags: Ninja, Quitter, Scrub, Toxic")
    -- colours and sounds
    local c = {}
    for _, t in ipairs(FA.TAGS) do c[t.key] = t end
    check(c.ninja.rgb[1] > 0.9 and c.ninja.rgb[2] > 0.7 and c.ninja.rgb[3] < 0.3, "Ninja glows yellow")
    check(c.quitter.rgb[3] > 0.9 and c.quitter.rgb[1] > 0.5 and c.quitter.rgb[2] < 0.5, "Quitter purple")
    check(c.scrub.rgb[1] > 0.9 and c.scrub.rgb[2] < 0.4, "Scrub red")
    check(c.toxic.rgb[2] > 0.9 and c.toxic.rgb[1] < 0.4, "Toxic green")
    local s = FA.Settings()
    check(s.sounds.ninja == "ninja" and s.sounds.quitter == "quitter" and s.sounds.scrub == "scrub" and s.sounds.toxic == "toxic",
        "each tag has its own sound (swipe, bell toll, confusion, bubbling)")
    check(s.chat and s.popup and s.sound and s.glow, "chat, window, sound and glow all on at first")

    -- Alice flags someone; Cara hears it
    local ok, err = FA.Add("Ned Grabbs", "ninja", "needed on every blue")
    check(ok, "Alice flags Ned Grabbs as a Ninja (" .. tostring(err) .. ")")
    check(not FA.Add("Alice Ash", "toxic"), "not yourself")
    check(not FA.Add("Ned Grabbs", "rude"), "only the four tags")
    Server:Advance(5)
    local tag, counts = FC.TopTag("Ned Grabbs")
    check(tag and tag.key == "ninja" and counts.ninja == 1, "every RUIN member has the flag (Cara sees Ninja)")
    check(FC.TopTag("ned grabbs") and FC.TopTag("NedGrabbs"), "however the name is spelt")
    FC.Add("Ned Grabbs", "toxic", "")
    Server:Advance(5)
    local _, counts2 = FA.TopTag("Ned Grabbs")
    check(counts2.ninja == 1 and counts2.toxic == 1, "two members, two tags")

    -- Cara joins a group with him
    local env = cara.env
    local played, realPSF = {}, env.PlaySoundFile
    env.PlaySoundFile = function(f) played[#played + 1] = f; return true end
    local inGroup = true
    env.IsInGroup = function() return inGroup end
    env.IsInRaid = function() return false end
    env.UnitExists = function(u) return u == "party1" and inGroup or u == "player" end
    env.UnitIsUnit = function(a, b) return a == b end
    env.GetUnitName = function(u) if u == "party1" then return "Ned Grabbs" end return "Cara Cole" end
    local frame = env.CreateFrame("Button", "CompactPartyFrameMember2", env.UIParent)
    env.CompactPartyFrameMember2 = frame
    frame.unit = "party1"
    frame:Show()
    local before = #cara.chat
    FC.events:GetScript("OnEvent")(FC.events, "GROUP_ROSTER_UPDATE")
    Server:Advance(0.7)
    local said = false
    for i = before + 1, #cara.chat do if tostring(cara.chat[i]):find("Ned Grabbs in your group is flagged", 1, true) then said = true end end
    check(said, "Cara is told in chat")
    check(FC.Popup and env.RUIN_FinderFlagAlert and env.RUIN_FinderFlagAlert:IsShown(), "a window pops up")
    check(played[1] and played[1]:find("FlagNinja", 1, true), "the Ninja sound plays (the worse tag on a tie: " .. tostring(played[1]) .. ")")
    local g = FC.Glows[frame]
    check(g and g:IsShown() and g.tag == "ninja", "a yellow glow around his party frame")
    -- once per group
    played = {}
    FC.events:GetScript("OnEvent")(FC.events, "GROUP_ROSTER_UPDATE"); Server:Advance(0.7)
    check(#played == 0, "told once, not on every roster change")
    -- the settings decide
    inGroup = false
    FC.events:GetScript("OnEvent")(FC.events, "GROUP_ROSTER_UPDATE"); Server:Advance(0.7)
    check(not g:IsShown(), "the glow goes when he leaves")
    local st = FC.Settings()
    st.chat, st.popup, st.glow = false, false, false
    st.sounds.ninja = "quitter"
    env.RUIN_FinderFlagAlert:Hide()
    inGroup = true
    before = #cara.chat
    FC.events:GetScript("OnEvent")(FC.events, "GROUP_ROSTER_UPDATE"); Server:Advance(0.7)
    said = false
    for i = before + 1, #cara.chat do if tostring(cara.chat[i]):find("in your group is flagged", 1, true) then said = true end end
    check(not said and not env.RUIN_FinderFlagAlert:IsShown() and not g:IsShown(), "chat, window and glow each turn off")
    check(played[1] and played[1]:find("FlagQuitter", 1, true), "and the sound is the one picked for the tag")
    st.chat, st.popup, st.glow, st.sounds.ninja = true, true, true, "ninja"
    st.sounds.ninja = "none"
    played = {}
    check(FC.PlaySound("ninja") == false and #played == 0, "or no sound")
    st.sounds.ninja = "ninja"

    inGroup = false
    env.IsInGroup = function() return false end
    -- taking flags back
    local FE = T.eve.env.RUIN_API:GetModule("Finder").Flags
    if not T.eve.env.RUIN_API:IsOfficer() then check(not FE.Remove("Ned Grabbs", "Alice Ash"), "a member can't remove someone else's flag") end
    check(FA.Remove("Ned Grabbs"), "Alice takes hers back")
    Server:Advance(5)
    local t3, c3 = FC.TopTag("Ned Grabbs")
    check(t3 and t3.key == "toxic" and not c3.ninja, "everyone sees it gone; Cara's Toxic stays")
    check(FC.Remove("Ned Grabbs"), "Cara takes hers back")
    Server:Advance(5)
    check(FA.TopTag("Ned Grabbs") == nil, "no flags left")

    -- a member who connects later gets the flags
    FA.Add("Quinn Quits", "quitter", "left at the last boss")
    Server:Advance(3)
    local cdb = cara.env.RUIN_FinderDB
    cdb.flags[FC.Key("Quinn Quits")] = nil
    check(FC.TopTag("Quinn Quits") == nil, "(Cara forgets it)")
    fa:OnAsk({}, "Cara Cole")         -- Cara connecting asks; Alice answers
    Server:Advance(30)
    check(FC.TopTag("Quinn Quits") ~= nil, "a member's ask brings the org's flags back")

    -- the Flags tab
    T.openAllSubTabs(cara)
    env.PlaySoundFile = realPSF
    env.CompactPartyFrameMember2 = nil
    env.IsInGroup = function() return false end
    T.errorsSoFar("flags")
end
