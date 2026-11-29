-- RUIN Core: what the mail paid you, said in chat. Runs inside run_features.lua.
local alice, check = T.alice, T.check

print("Core: mail money in chat")
do
    local env, ns = alice.env, alice.ns
    local MM = ns.MailMoney
    check(MM ~= nil, "Core adds up mail money")
    local money = 10000
    local realMoney = env.GetMoney
    env.GetMoney = function() return money end
    local said = {}
    local realPrint = ns.Print
    ns.Print = function(_, m) said[#said + 1] = m end
    local W = env.RUIN_API.Widgets
    local function gain(c) money = money + c; Server.fire(alice, "PLAYER_MONEY") end

    -- one at a time: said when the mailbox closes
    Server.fire(alice, "MAIL_SHOW")
    gain(12345); gain(655); money = money - 30; Server.fire(alice, "PLAYER_MONEY")    -- postage doesn't count
    Server:Advance(10)
    check(#said == 0, "nothing is said while you take letters one at a time")
    Server.fire(alice, "MAIL_CLOSED")
    check(#said == 1 and W.PlainMoney(said[1]):find("1g 30s", 1, true) and said[1]:find("2 letters", 1, true),
        "closing the mailbox says the total (" .. W.PlainMoney(said[1] or "") .. ")")
    Server.fire(alice, "MAIL_CLOSED")
    check(#said == 1, "once")

    -- Open All: said when the opening stops
    said = {}
    local oa = env.CreateFrame("Button", "OpenAllMail", env.UIParent)
    env.OpenAllMail = oa
    local stop
    oa.StopOpening = function() end
    Server.fire(alice, "MAIL_SHOW")
    oa:GetScript("OnClick")(oa)
    for i = 1, 4 do Server:Advance(0.5); gain(2500); Server.fire(alice, "MAIL_INBOX_UPDATE") end
    check(#said == 0, "nothing while Open All is still going")
    Server:Advance(3.5)
    check(#said == 1 and W.PlainMoney(said[1]):find("1g", 1, true) and said[1]:find("4 letters", 1, true),
        "after Open All finishes, the total (" .. W.PlainMoney(said[1] or "") .. ")")
    Server.fire(alice, "MAIL_CLOSED")
    check(#said == 1, "closing after it says nothing more")

    -- no money: nothing said; turned off: nothing said
    said = {}
    Server.fire(alice, "MAIL_SHOW"); Server.fire(alice, "MAIL_CLOSED")
    check(#said == 0, "letters without money: nothing said")
    ns.db.settings.mailMoney = false
    Server.fire(alice, "MAIL_SHOW"); gain(500); Server.fire(alice, "MAIL_CLOSED")
    check(#said == 0, "off in Settings: nothing said")
    ns.db.settings.mailMoney = nil

    env.OpenAllMail = nil
    ns.Print = realPrint
    env.GetMoney = realMoney
end
