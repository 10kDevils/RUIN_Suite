-- RUIN Muster: Sync from Discord (AppData.lua). A code signed by RUIN Herald,
-- pasted by any member, reaches every guild of the org; a changed or forged one
-- counts for nobody, whoever passes it on. Runs inside run_features.lua.
local alice, cara, eve, check = T.alice, T.cara, T.eve, T.check

-- made by the bot's own code (worker/src/sign.js, appdata.js), with a test key
local FX = { pk = "645de5c599e23c771d409896d2eb7faf00086220c20737ce86bb2e179f5a2f46", sig = "d276d5e33ba5c4c3dd2234fca82e2ff81881d751932117ea54fd5c47ce12c59f99244253f4ec1cdc1087f6462485e06c29f27400a2b3577b07899261c0d5ac0d",
    item = "e+bI0JGGzBwaOoiEETNmTgwdaxrqKGJQh5syZcjscRNjhxsZHT+6mdFxpJsaO/pEnAMwBgwdUNiEyVNGTosYLWCwrDinhg4nYdqUgRFRTkQqEelsvJEDRw4YT5+ibOgSpkyaNm3qdMPTJ9AyN4hGRIJUKVOnT2OMTBnDYdWZNW+21DrHRtegN4Y6LOrwqMOkMZY2RTsDhlS2L2O+xcp2bt2fd8HqFUsWsFm0NNQ2bJv4alwZje2WwUEjLF/Kgc/GqGHD8GarcG3OAP24TI4YpXWM9VtWMIwYNnK0Rvx6MY3ZXpni7qvjL2q0OD6uda04bo25N0K3rIFbN3PeqXOclD6cuk0b17PHkKH8tGUYMmDgEO62s80b6GmzzcG9fW8ZZOBoPPpgiwEH/LxSzwb2dqvMvxlomI8zAnM4MKi0ZuCPQefeo+EGw6iSEKvPItrKMQRJk8w0Dd17jzUBQ7wJvgrLiIGGvHTYS4flmnNPBhsKe5G4GGOYscbIcJxsRf9uyOywAUUc0aGtsMuvBhSRVNG7Bs+SAQcXNSOvPhlkI3EOKhG04bYUc+uPyxyCC7I8GYwr80wLbcBhQS03nEG9CIVsQQbr6szuhu3W7I7H3mYQ9E85zyM0P+j0VPSsGWaQL04x74sUwaYy3NO9GWoIEMwnYzSwUwtzUHDNHb97agYbINQUNhkoVLUM+DBEtM1Yb/BwLRABJVNKukIDENRKoZoBTlNhbIGwGQG8McdXt4zVKUfr63NawJSFFQYbm5yO2yh3slPXOSkNl4bftoXt0mn7BBdbcW+FF6sH583TVV/FpSG6Z4kd1Nh05zwUSzaVPIuGGsQbuDxZp61hPX8ZfooGPPO9aQZODUa2hv16xVhcHEp1ElpMp7WhVYWv3ZCGHGiNmFtcQaZNBibr3bAGGIKdKkzY6DTWxKC6ZNdeGCrmuAUbp8WhWqP+rRjImocmMtcuj8wx0XBruLTpgKedOemeNRa7WHRDI0xNhb2292FnUwaUBqLXpo2wfl+m+gaB6S7P4Rn7TLhrqnGAGPD6NB78P7PdEznTq7HqsPGR3/43TZTLHTpVnL261GVrM59T7JvxBh0znt2zweMPhcaq4J2MLmPU1XuDwYbEOY89p1xHlTrLZXP3uWlSB6+B6yRD7a1lcmG/qeLBZ328+Ru+VBw2sAe/wW3DS8Zzbt6jv3tKtm/Ye/SS8fp7/BYeHhzx28/qfnfo34f086CatZjv9XXJeB9D3f7eNL+n3MBdxvPcAMtgI9FNbX1WMt7pzEcbd/EKc+uzAdBacr/8zS40AaveWX4muQ6eqgUCLFEIL/c95pHQNq9D4QJXSJvVjBAt4pIhtCh4LNq0zoC+AQxKUtITOqSBDmwoQ0BmoAMt1IENJzhCHeRQBzGAQByAmAQIzDAMXsgBBGFggxL7AA==" }

print("Muster: Sync from Discord")
do
    local C, U = alice.ns.Crypto, alice.env.RUIN_API.Util
    check(U.VerifySignature(FX.pk, "RUIN-APP1", C.Unhex(FX.sig)) and not U.VerifySignature(FX.pk, "RUIN-APP2", C.Unhex(FX.sig)), "Core checks the bot's signatures")
    local AA = alice.mns.RUIN_Muster.AppData
    local got = U.Unpack(AA.unlzw(U.FromBase64(FX.item)) or "")
    check(type(got) == "table" and got.title == "Zul'Gurub – für alle" and got.need[3] == 5 and got.s["Player-1-59"].n == "Name413", "and Muster unpacks what the bot packs")

    local seed = C.SHA256("a herald for this test")
    local pk = C.Hex(C.SignKeyPair(seed))
    local all = { alice, cara, eve }
    for _, c in ipairs(all) do c.mns.RUIN_Muster.AppData.KEYS = { pk }; c.env.RUIN_MusterDB.practice = false end
    local now = alice.env.GetServerTime
    local function ev(c, id) return c.env.RUIN_MusterDB.events[id] end
    local function code(t, items, by)
        local packed, hashes = {}, {}
        for i, it in ipairs(items) do
            packed[i] = alice.ns.Base64Encode(alice.mns.RUIN_Muster.Sync.lzw(alice.ns.Serialize(it)))
            hashes[i] = C.SHA256(packed[i]):sub(1, 16)
        end
        local h = alice.ns.Base64Encode(table.concat(hashes))
        return ("RUIN-APP1:%d.%s.%s.%s"):format(t, h, alice.ns.Base64Encode(C.Sign(by or seed, ("RUIN-APP1\n%d\n%s"):format(t, h))), table.concat(packed, "."))
    end
    local function wait(max, fn) for _ = 1, max do if fn() then return true end; Server:Advance(1) end; return fn() end
    local t0 = now() - 1000
    local function item(id, title, more)
        local e = { k = "E", id = id, title = title, kind = "Raid", at = now() + 2 * 86400, t = t0, by = "Dana Dusk", gu = "Briar Fang", s = {}, x = {} }
        for k, v in pairs(more or {}) do e[k] = v end
        return e
    end
    local D1 = "D0123456789abcde"
    local one = item(D1, "From Discord", { s = { ["Player-1-0000AA01"] = { n = "Zed Zephyr", c = "MAGE", r = "R", t = t0, d = 1 } } })
    local two = item("x1", "Second Raid", { need = { 2, 3, 5 }, needDps = { 2, 3 } })

    local EA = eve.mns.RUIN_Muster.AppData
    -- what must not count
    local good = code(t0, { one, two })
    local function refused(text, why) local done, said = EA.Import(text); return done == nil and said:find(why, 1, true) ~= nil and not ev(eve, D1) end
    check(refused("hello", "isn't a code"), "other text is refused")
    check(refused("RUIN-DISCORD1:abc.123", "Sync to App"), "the code for Discord too, with what to do instead")
    check(refused(good:sub(1, -9), "incomplete"), "a code cut short")
    check(refused(code(t0, { one }, C.SHA256("someone else")), "signature"), "one signed by anyone else")
    check(refused((good:gsub("^RUIN%-APP1:%d+", "RUIN-APP1:" .. (t0 + 5))), "signature"), "one with its time changed")
    check(refused(code(now() - 8 * 86400, { one }), "week"), "one more than a week old")

    -- a member who isn't an officer pastes it; her guild and the other get it
    check(not eve.env.RUIN_API:IsModeratorName("Eve Ember"), "(Eve isn't an officer)")
    EA.Paste()
    check(eve.env.RUIN_TextDialog and eve.env.RUIN_TextDialog:IsShown(), "the button opens a box to paste into")
    eve.env.RUIN_TextDialog:Hide()
    local done = EA.Import("```\n" .. good .. "\n```")
    check(done and #done.new == 2 and done.shared and ev(eve, D1).signups["Player-1-0000AA01"].role == "R" and ev(eve, "x1").needDps[2] == 3, "a member's paste adds the events and sign-ups")
    check(eve.mns.RUIN_Muster.Sync.Pending() == 0 or not eve.mns.RUIN_Muster.Sync.saved[D1] == false, "and they don't ask to be sent back to Discord")
    check(wait(240, function() return ev(alice, D1) and ev(alice, "x1") and ev(cara, D1) and ev(cara, "x1") end), "both guilds have them, officers included")
    check(ev(alice, D1).title == "From Discord" and ev(alice, D1).by == "Dana Dusk" and ev(cara, D1).signups["Player-1-0000AA01"].n == "Zed Zephyr", "as in Discord")
    check(EA.Import(good).any == nil and not EA.Import(good).shared, "the same code again changes and sends nothing")

    -- only what changed is sent
    local sent = {}
    local send = eve.ns.Comms.Send
    eve.ns.Comms.Send = function(self, kind, data, ...) if kind:find("^Muster:D") then sent[#sent + 1] = kind end; return send(self, kind, data, ...) end
    local two2 = item("x1", "Second Raid, later", { t = t0 + 60, at = now() + 3 * 86400, s = { [eve.guid] = { n = "Eve Ember", c = "MAGE", r = "H", t = t0, d = 1 } } })
    EA.Import(code(t0 + 100, { one, two2 }))
    check(wait(240, function() return ev(alice, "x1").title == "Second Raid, later" and ev(cara, "x1").signups[eve.guid] ~= nil end), "a changed event changes for everyone")
    check(table.concat(sent, " ") == "Muster:DHEAD Muster:DITEM", "and only that event was sent (" .. table.concat(sent, " ") .. ")")
    eve.ns.Comms.Send = send

    -- in-game changes that are newer stay; withdrawals come through
    eve.env.RUIN_API:GetModule("Muster"):SignUp("x1", "T")
    Server:Advance(5)
    local one2 = item(D1, "From Discord", { x = { ["Player-1-0000AA01"] = t0 + 200 } })
    EA.Import(code(t0 + 300, { one2, two2 }))
    check(wait(240, function() return ev(alice, D1).signups["Player-1-0000AA01"] == nil end), "a withdrawal in Discord reaches the org")
    check(ev(eve, "x1").signups[eve.guid].role == "T" and ev(alice, "x1").signups[eve.guid].role == "T", "a newer sign-up made in game stays")

    -- deleted in game: it doesn't come back with the next paste
    alice.env.RUIN_API:GetModule("Muster"):Delete("x1")
    check(wait(60, function() return not ev(eve, "x1") and not ev(cara, "x1") end), "(an officer deletes one in game)")
    local three = item("x3", "Third Raid", { bg = eve.guid, by = "Eve Ember" })
    EA.Import(code(t0 + 400, { one2, two2, three }))
    wait(240, function() return ev(alice, "x3") and ev(cara, "x3") end)
    check(ev(alice, "x3") and ev(cara, "x3") and not ev(alice, "x1") and not ev(eve, "x1") and not ev(cara, "x1"), "an event deleted in game stays deleted")
    -- deleted in Discord, by its creator and by someone else
    EA.Import(code(t0 + 500, { one2, three, { k = "X", d = { { e = "x3", g = eve.guid, n = "Eve Ember" }, { e = D1, g = eve.guid, n = "Eve Ember" } } } }))
    check(wait(240, function() return not ev(alice, "x3") and not ev(cara, "x3") and not ev(eve, "x3") end), "one deleted in Discord is deleted for the org")
    check(ev(alice, D1) ~= nil and ev(eve, D1) ~= nil, "but not someone else's")

    -- forged on the way: a header and an item that the bot didn't sign
    local M = eve.env.RUIN_API:GetModule("Muster")
    local bad = code(t0 + 900, { item("evil", "Evil Raid") }, C.SHA256("someone else"))
    local bt, bh, bs, bi = bad:match("^RUIN%-APP1:(%d+)%.([^%.]+)%.([^%.]+)%.(.+)$")
    M:Send("DHEAD", { t = tonumber(bt), h = bh, s = bs, c = { 1 } }, "ORG")
    M:Send("DITEM", { t = tonumber(bt), i = 1, d = bi }, "ORG")
    M:Send("DITEM", { t = t0 + 500, i = 1, d = bi }, "ORG")
    Server:Advance(40)
    check(not ev(alice, "evil") and not ev(cara, "evil") and alice.env.RUIN_MusterDB.app.t == t0 + 500, "a forged snapshot passed on in game counts for nobody")
    check(alice.env.RUIN_MusterDB.app.items[1] and not C.Equal(alice.env.RUIN_MusterDB.app.items[1], bi), "nor does a forged item under a real one")

    -- someone who was offline for it catches up from a guild other than the one that pasted
    Server.guilds["Briar Fang"][#Server.guilds["Briar Fang"] + 1] = { name = "Finn Frost", rank = 3, guid = "Player-1-00000077" }
    local finn = Server:NewClient({ name = "Finn Frost", guid = "Player-1-00000077", guild = "Briar Fang", rank = 3, modules = { "RUIN_Muster" } })    -- (his guild master gives him the org key)
    finn.mns.RUIN_Muster.AppData.KEYS = { pk }
    check(wait(400, function() return finn.env.RUIN_MusterDB.app and #finn.env.RUIN_MusterDB.app.items == 3 and ev(finn, D1) end), "whoever connects later catches up")
    Server:Logout(finn)

    -- older Muster versions take it from an officer's paste
    local four = item("x4", "Fourth Raid")
    for _, c in ipairs({ cara, eve }) do c.mns.RUIN_Muster.AppData.KEYS = {} end
    local out = alice.mns.RUIN_Muster.AppData.Import(code(t0 + 600, { one2, three, four }))
    check(out and wait(240, function() return ev(cara, "x4") and ev(eve, "x4") end), "an officer's paste also reaches those who can't check it")
    for _, c in ipairs(all) do
        for _, id in ipairs({ D1, "x1", "x3", "x4" }) do c.env.RUIN_MusterDB.events[id] = nil end
        c.env.RUIN_MusterDB.app, c.env.RUIN_MusterDB.discordSeen = nil, nil
    end
    eve.env.SlashCmdList.RUINEVENT("paste")
    check(eve.env.RUIN_TextDialog:IsShown(), "/event paste opens the box")
    eve.env.RUIN_TextDialog:Hide()
    T.errorsSoFar("app data")
end
