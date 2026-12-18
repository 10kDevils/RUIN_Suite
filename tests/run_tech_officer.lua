-- The Technical Officer: the admin names one (they accept), they run the org
-- with nearly the admin's tools, members reject what only the admin decides,
-- and after 30 days without the admin they can take the admin over.
-- Moves the server clock on a month, and hands the admin back to Alice at the end.
local alice, cara, eve, check, errorsSoFar = T.alice, T.cara, T.eve, T.check, T.errorsSoFar

print("Core: the Technical Officer")
do
    local A, C, E = alice.ns.Org, cara.ns.Org, eve.ns.Org
    check(A:IsAdmin() and not C:IsTech() and E:Get().tc == nil, "before: Alice is the admin and there's no Technical Officer")
    local ok, err = C:OfferTech("Eve Ember")
    check(not ok and err:find("Only the org admin", 1, true), "only the admin names the Technical Officer")

    -- Alice names Cara; Cara accepts
    check(A:OfferTech("Cara Cole"), "Alice asks Cara")
    Server:Advance(5)
    local dlg = cara.env.RUIN_ConfirmDialog
    local title = dlg and dlg.title and dlg.title.GetText and dlg.title:GetText()
    check(dlg and dlg.onAccept and title == "Become the RUIN Technical Officer?", "Cara is asked to accept (" .. tostring(title) .. ")")
    dlg.onAccept()
    Server:Advance(30)
    check(C:IsTech() and not C:IsAdmin() and C:CanManage(), "Cara is the Technical Officer")
    check(A:IsAdmin() and not A:IsTech(), "and Alice is still the admin")
    check(E:Get().tc ~= nil and E:IsTechName("Cara Cole") and not E:IsAdminName("Cara Cole"), "Eve knows Cara as the Technical Officer")
    check(C:Get().oc ~= nil, "Cara has the officer channel")
    local adlg = alice.env.RUIN_ConfirmDialog
    check(adlg and adlg.title:GetText() == "Require this RUIN version?" or A:MinVersion() == alice.ns.VERSION,
        "Alice is offered to require this version (older ones ignore the officer's changes)")

    -- what the Technical Officer can do
    local rev = E:Rev()
    check(C:AddGuild("Tech Guild", 2, "TG"), "Cara adds a guild")
    Server:Advance(30)
    check(E:GuildInfo("Tech Guild") and A:GuildInfo("Tech Guild") and E:Rev() > rev, "it reaches Alice and Eve")
    check(C:EditGuild("Tech Guild", "Tech Guild", 3, "TG"), "Cara changes its officer rank")
    Server:Advance(30)
    check(E:GuildInfo("Tech Guild").o == 3, "and that reaches Eve")
    local dkr = E:Get().dkr
    check(C:RotateDataKey(), "Cara changes the data key")
    Server:Advance(30)
    check(E:Get().dkr == dkr + 1 and eve.ns.Org:DataKey() ~= nil, "Eve gets the new data key")
    check(C:SetLinks({ { label = "Discord", url = "https://discord.gg/tech" } }), "Cara sets the community links")
    Server:Advance(30)
    check(E:Get().links and E:Get().links[1] and E:Get().links[1].u == "https://discord.gg/tech", "and they reach Eve")

    -- the admin and the officer edit at the same moment: one key wins everywhere
    local r0 = A:Get().rev
    check(A:AddGuild("Tie Admin", 1, "TA") and C:AddGuild("Tie Tech", 1, "TT"), "Alice and Cara both add a guild at once")
    check(A:Get().rev == C:Get().rev and A:Get().rev == r0 + 1, "both edits have the same rev")
    Server:Advance(30)
    local ka, kc, ke = A:Get(), C:Get(), E:Get()
    check(ka.sig == kc.sig and kc.sig == ke.sig, "everyone ends up with the same key (the org doesn't split)")
    check(ke.guilds["Tie Admin"] and not ke.guilds["Tie Tech"], "the admin's edit is the one kept")
    check(T.chatHas(cara, "crossed with another"), "Cara is told hers was overtaken, to make it again")
    check(not T.chatHas(alice, "crossed with another"), "Alice isn't")
    check(C:AddGuild("Tie Tech", 1, "TT"), "Cara makes it again")
    Server:Advance(30)
    check(E:GuildInfo("Tie Tech") and A:GuildInfo("Tie Tech") and E:GuildInfo("Tie Admin"), "and both guilds are in everyone's key")

    -- what only the admin can do
    local ok2, err2 = C:RemoveGuild("Tech Guild")
    check(not ok2 and err2:find("Only the org admin", 1, true), "Cara can't remove a guild")
    local ok3, err3 = C:EditGuild("Tech Guild", "Renamed Guild", 3, "TG")
    check(not ok3 and err3:find("Only the org admin", 1, true), "or rename one")
    local ok4, err4 = C:Disband()
    check(not ok4 and err4:find("Only the org admin", 1, true), "or disband the org")
    local ok5 = C:OfferAdmin("Eve Ember")
    check(not ok5, "or hand the admin over")
    local ok6 = C:OfferTech("Eve Ember")
    check(not ok6, "or name another Technical Officer")
    local ok7, err7 = C:ClaimAdmin()
    check(not ok7 and err7:find("30", 1, true), "or take the admin over while the admin is active")

    -- members check what a key the officer signed changes
    local seed = C.MyTechSeed(C:Get())
    local function forge(change)
        local k = cara.ns.DeepCopy(C:Get())
        change(k)
        k.rev = k.rev + 1
        C.SignKey(k, seed)
        cara.ns.Comms:Send("MKEY", { k = C.MemberCopy(k) }, "ORG", nil, cara.ns.Comms.PRIORITY.ALERT)
        Server:Advance(10)
        return k.rev
    end
    local before = E:Rev()
    local r1 = forge(function(k) k.guilds["Tech Guild"] = nil end)
    check(E:Rev() == before and E:GuildInfo("Tech Guild"), "a key from the officer that drops a guild is refused (rev " .. r1 .. ")")
    forge(function(k) k.an = { "Cara Cole" } end)
    check(E:Rev() == before and E:IsAdminName("Alice Ash"), "and one naming another admin")
    forge(function(k) k.tc = nil end)
    check(E:Rev() == before and E:Get().tc ~= nil, "and one dropping the appointment")
    forge(function(k) k.at = (k.at or 0) - 40 * 86400 end)
    check(E:Rev() == before, "and one backdating the admin's activity")

    -- the admin removes a guild: the officer's later keys may leave it out
    check(A:RemoveGuild("Tech Guild"), "Alice removes the guild")
    -- (other modules' catch-up traffic can be ahead of it in the queue)
    for _ = 1, 90 do
        Server:Advance(1)
        if not E:GuildInfo("Tech Guild") and not C:GuildInfo("Tech Guild") then break end
    end
    check(not E:GuildInfo("Tech Guild") and not C:GuildInfo("Tech Guild"), "it's gone for Eve and Cara")
    check(type(E:Get().rg) == "table" and #E:Get().rg == 1, "with the admin's signed record")
    check(C:SetBlockWords({ "techword" }), "Cara edits again")
    Server:Advance(30)
    check(E:Get().bw and E:Get().bw[1] == "techword", "and Eve takes it")

    -- moderation: officers can't sanction the Technical Officer; the officer can sanction officers, not the admin
    local W = eve.ns.Watch
    check(W.ProtectedTarget("Cara Cole", "Eve Ember"), "officers can't sanction the Technical Officer")
    check(W.ProtectedTarget("Alice Ash", "Cara Cole"), "the Technical Officer can't sanction the admin")
    check(not W.ProtectedTarget("Cara Cole", "Alice Ash"), "the admin can sanction the Technical Officer")

    -- Settings > Org: the officer gets the org tools, not the admin's own
    cara.env.RUIN_API:OpenTab("Settings")
    local S = cara.ns.UI.settings
    if S and S.addGuild and S.page and S.page:IsVisible() then
        check(S.addGuild:IsShown() and not S.transfer:IsShown() and not S.disband:IsShown() and not S.tech:IsShown(),
            "Cara's Settings show the org tools but not Transfer admin, Technical Officer or Disband")
    end

    -- the recovery code is the officer's own
    local code = C:RecoveryCode()
    check(code and code:find("^RUIN%-"), "Cara has a recovery code")
    local saved = cara.ns.db.techSeeds[C:Get().org]
    cara.ns.db.techSeeds[C:Get().org] = nil
    check(not C:IsTech(), "without the seed (a new PC) Cara isn't the officer")
    local okR, kind = C:Recover(code)
    check(okR and kind == "tech" and C:IsTech() and cara.ns.db.techSeeds[C:Get().org] == saved, "the code makes her the officer again")

    -- 30 days without the admin: the officer takes over. Alice stays away:
    -- her client here can't act as the admin (an admin who plays keeps the
    -- key saying so, and nobody can take over).
    local org = A:Get().org
    local aliceSeed = alice.ns.db.adminSeeds[org]
    alice.ns.db.adminSeeds[org] = nil
    Server.epoch = Server.epoch + 31 * 86400
    check(C:CanClaimAdmin() and C:AdminAwayDays() >= 30, "a month on, Cara may take the admin over")
    check(C:ClaimAdmin(), "Cara takes over")
    Server:Advance(90)
    check(C:IsAdmin() and C:Get().admin == cara.guid and C:Get().tc == nil, "Cara is the admin, and there's no Technical Officer")
    check(E:Get().admin == cara.guid and E:IsAdminName("Cara Cole") and not E:IsAdminName("Alice Ash"), "Eve follows Cara")
    alice.ns.db.adminSeeds[org] = aliceSeed       -- back on her PC: no longer the admin's seed
    check(not A:IsAdmin() and A:Get().admin == cara.guid, "and so does Alice's RUIN")
    check(T.chatHas(eve, "took over the"), "Eve is told the Technical Officer took over")
    check(C:AddGuild("After Guild", 1, "AG"), "Cara runs the org now")
    Server:Advance(30)
    check(E:GuildInfo("After Guild") and A:GuildInfo("After Guild"), "and her edits reach everyone")
    -- back as it was: Cara hands the admin to Alice (Cara becomes the officer), Alice removes her
    Server:Advance(10)
    if alice.env.RUIN_ConfirmDialog then alice.env.RUIN_ConfirmDialog:Hide() end
    C:OfferAdmin("Alice Ash")
    Server:Advance(5)
    alice.env.RUIN_ConfirmDialog.onAccept()
    Server:Advance(30)
    check(A:IsAdmin() and C:IsTech(), "Cara hands the admin back to Alice and is the officer again")
    A:RemoveTech()
    Server:Advance(30)
    check(not C:IsTech() and E:Get().tc == nil, "and Alice removes her")
    errorsSoFar("technical officer")
end
