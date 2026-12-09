-- Core: no org key at login: a chat line, and the Import window unless "Do not ask again".
local check, chatHas = T.check, T.chatHas

print("Core: no org key reminder")
do
    Server.guilds["Lone Wolves"] = { { name = "Lou Lane", rank = 0, guid = "Player-1-00000031" } }
    local lou = Server:NewClient({ name = "Lou Lane", guid = "Player-1-00000031", guild = "Lone Wolves", rank = 0, modules = { "RUIN_Muster" } })
    Server:Advance(5)
    local d = lou.env.RUIN_TextDialog
    check(not chatHas(lou, "No Active Org Key") and not (d and d:IsShown()), "nothing in the first seconds (a guildmate may still send the key)")
    Server:Advance(20)
    d = lou.env.RUIN_TextDialog
    check(chatHas(lou, "No Active Org Key"), "chat says there's no active org key")
    check(d and d:IsShown() and d.dontAsk:IsShown() and not d.dontAsk:GetChecked(), "the Import org key window opens with Do not ask again")
    d.dontAsk:SetChecked(true); d.dontAsk:GetScript("OnClick")(d.dontAsk)
    check(lou.env.RUIN_DB.settings.noKeyPrompt == true, "ticking it is remembered")
    d:Hide()
    lou.ns.UI:PromptImport()
    check(d:IsShown() and not d.dontAsk:IsShown(), "the Import key button's window has no check box")
    d:Hide()
    local before = #lou.chat
    lou.ns:Fire("LOGIN")
    Server:Advance(25)
    local again = false
    for i = before + 1, #lou.chat do if lou.chat[i]:find("No Active Org Key", 1, true) then again = true end end
    check(again and not d:IsShown(), "next login: the chat line still shows, the window doesn't")
    check(not chatHas(T.alice, "No Active Org Key"), "players with a key aren't told")
end
