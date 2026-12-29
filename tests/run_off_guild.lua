-- Kick + letter (OffGuild.lua): the window, the kick, the letter at the mailbox,
-- and what a guild's officers share.   lua5.1 run_off_guild.lua
dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local passed, failed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1; print("  ok   " .. what) else failed = failed + 1; print("  FAIL " .. what) end
end
local main = { { name = "Sova Light", rank = 0, guid = "Player-1-00000001" }, { name = "Omar Vale", rank = 1, guid = "Player-1-00000002" },
    { name = "Mina Moss", rank = 4, guid = "Player-1-00000003" }, { name = "Kip Al", rank = 5, guid = "Player-1-00000004", online = false },
    { name = "Rob Roe", rank = 5, guid = "Player-1-00000005" } }
Server.guilds["Big Guild"] = main
Server.guilds["Small Guild"] = { { name = "Evan Ash", rank = 0, guid = "Player-1-0000F001" } }
local function client(name, i, guild, rank) return Server:NewClient({ name = name, guid = i, guild = guild, rank = rank }) end
local sova = client("Sova Light", "Player-1-00000001", "Big Guild", 0)
local omar = client("Omar Vale", "Player-1-00000002", "Big Guild", 1)
local mina = client("Mina Moss", "Player-1-00000003", "Big Guild", 4)
local evan = client("Evan Ash", "Player-1-0000F001", "Small Guild", 0)
Server:Advance(10)
Server:Slash(sova, "key create RUIN")
Server:Slash(sova, "key addguild Small Guild, 1, Small")
Server:Slash(sova, "key addguild Third Guild, 1, Third")
sova.ns.Org:SendFullKey("Evan Ash")
Server:Advance(20)
evan.env.RUIN_ConfirmDialog.onAccept()
Server:Advance(400)
for _, c in ipairs({ sova, omar }) do c.env.CanGuildRemove = function() return true end end

local mail = {}
sova.env.GetMoney = function() return 10000 end
sova.env.SendMail = function(to, s, b) mail[#mail + 1] = { to = to, s = s, b = b } end
local OG = sova.ns.OffGuild
local function entry(c, name) for _, e in ipairs(c.ns.OrgRoster:Members()) do if e.own and e.name == name then return e end end end
local function said(c, text) for _, l in ipairs(c.chat) do if tostring(l):find(text, 1, true) then return true end end return false end
local function leave(name) for i, m in ipairs(main) do if m.name == name then table.remove(main, i) end end; sova.env.C_GuildInfo.GuildRoster(); Server:Advance(10) end

print("The window")
sova.env.RUIN_API:OpenTab("Guild"); sova.ns.UI:SelectGuildTab("Roster")
local GUI, ro = sova.ns.GuildUI, sova.ns.GuildUI.roster
ro.sel = GUI.RosterKey(entry(sova, "Kip Al")); GUI.RefreshRoster()
check(ro.kickLetter:IsShown(), "Kick + letter is there for a member your rank may remove")
ro.kickLetter._scripts.OnClick(ro.kickLetter, "LeftButton")
local ui = OG.ui
check(ui and ui:IsShown() and ui.kick.secure.macro == "/gremove Kip Al", "it opens the window, aimed at them")
local body = ui.edit:GetText()
check(body:find("Hi Kip Al", 1, true) and body:find("- Small Guild (guild master: Evan Ash)", 1, true) and body:find("- Third Guild", 1, true)
    and body:find("Sova Light, Big Guild", 1, true) and #body <= 500 and not body:find("[{}]"), "the letter names them, the other guilds and you (" .. #body .. " letters)")
local function tick(name, on) for _, row in ipairs(ui.list.rows) do if row.g and row.g.name == name then row.check:SetChecked(on); row.check._scripts.OnClick(row.check) end end end
tick("Third Guild", false)
check(not ui.edit:GetText():find("Third Guild", 1, true), "unticking a guild takes it out of the letter")
tick("Small Guild", false)
check(ui.kick.secure.macro == nil, "with no guild ticked there's nothing to click")
tick("Small Guild", true)
sova.env.InCombatLockdown = function() return true end
Server.fire(sova, "PLAYER_REGEN_DISABLED")
sova.env.InCombatLockdown = function() return false end
check(not ui:IsShown() and #mail == 0, "combat closes it")

print("Standard letter")
OG.Open(entry(sova, "Kip Al"))
tick("Third Guild", false)
ui.edit:SetText("Kip Al, try:\n- Small Guild (guild master: Evan Ash)\nAlso ask Sova Light."); ui.edit._scripts.OnTextChanged(ui.edit, true)
ui.standard._scripts.OnClick(ui.standard, "LeftButton")
check(ui.edit:GetText() == "Kip Al, try:\n- Small Guild (guild master: Evan Ash)\nAlso ask Sova Light.", "saved, it still reads the same for them")
OG.Close()
Server:Advance(20)
local o, m = omar.ns.db.offGuilds and omar.ns.db.offGuilds["Big Guild"], mina.ns.db.offGuilds
check(o and o.letter == "{name}, try:\n{guilds}\nAlso ask {officer}." and #o.guilds == 1 and o.guilds[1] == "Small Guild", "the other officer has the letter and the guilds")
check(not (m and m["Big Guild"]), "members don't keep a copy")
mina.ns.Comms:Send("OFFG", { gu = "Big Guild", g = {}, m = "bad", t = mina.env.GetServerTime() + 5 }, "GUILD")
Server:Advance(10)
check(omar.ns.db.offGuilds["Big Guild"].letter ~= "bad", "a member can't change it")
omar.ns.db.offGuilds = nil
omar.ns.Presence:SendGuildHello(true)
Server:Advance(60)
o = omar.ns.db.offGuilds and omar.ns.db.offGuilds["Big Guild"]
check(o and o.letter, "an officer without it gets it from another when they connect")
OG.Open(entry(sova, "Rob Roe"))
check(ui.edit:GetText():find("Rob Roe, try:", 1, true), "and the next letter starts from it")
OG.Close()

print("The kick and the letter")
local function kick(name)
    OG.Open(entry(sova, name))
    ui.kick.secure._scripts.PostClick(ui.kick.secure, "LeftButton", true)
    local open = ui:IsShown()
    ui.kick.secure._scripts.PostClick(ui.kick.secure, "LeftButton", false)
    return open and not ui:IsShown()
end
check(kick("Rob Roe"), "the window waits for the release of the click, then closes")
Server:Advance(60)
check(#OG.Waiting() == 0 and said(sova, "Rob Roe is still in Big Guild"), "a kick the game refused leaves no letter")
kick("Kip Al"); leave("Kip Al")
check(#OG.Waiting() == 1 and said(sova, "Kip Al was removed from Big Guild"), "once they've left, the letter waits for a mailbox")
check(#mail == 0, "nothing is sent away from one")
local money = true
sova.env.HasSendMailItem = function(i) return money and i == 1 end
Server.fire(sova, "MAIL_SHOW"); Server:Advance(5)
check(#mail == 0, "something of yours on the send page: it waits")
money = false; Server:Advance(5)
check(#mail == 1 and mail[1].to == "Kip Al" and mail[1].s == "A place for you in RUIN" and mail[1].b:find("- Small Guild", 1, true), "at the mailbox it goes to them")
Server:Advance(3)
check(#mail == 1, "once")
Server.fire(sova, "MAIL_SEND_SUCCESS"); Server:Advance(3)
check(#OG.Waiting() == 0 and said(sova, "1 letter sent"), "and it's done when the game says so")
Server.fire(sova, "MAIL_SEND_SUCCESS"); Server:Advance(3)
Server.fire(sova, "MAIL_CLOSED")
kick("Rob Roe"); leave("Rob Roe")
main[#main + 1] = { name = "Rob Roe", rank = 5, guid = "Player-1-00000005" }
sova.env.C_GuildInfo.GuildRoster(); Server:Advance(10)
Server.fire(sova, "MAIL_SHOW"); Server:Advance(5); Server.fire(sova, "MAIL_CLOSED")
check(#mail == 1 and #OG.Waiting() == 0, "someone who's back in the guild gets no letter")
kick("Rob Roe"); leave("Rob Roe")
for _ = 1, 4 do Server.fire(sova, "MAIL_SHOW"); Server:Advance(3); Server.fire(sova, "MAIL_FAILED"); Server:Advance(3); Server.fire(sova, "MAIL_CLOSED") end
check(#mail == 4 and #OG.Waiting() == 0 and said(sova, "stopped trying"), "a letter the game won't deliver is given up after three visits (" .. #mail .. ")")
check(not mina.ns.Guild:Can("remove") and mina.ns.OffGuild.Open(entry(mina, "Sova Light")) == false, "members without the rank can't open it")

print("Many guilds")
for i = 1, 25 do sova.ns.db.orgKey.guilds[("A Rather Long Guild %02d"):format(i)] = { o = 1, tag = "L" .. i } end
sova.ns.db.offGuilds = nil
local names = {}; for _, g in ipairs(OG.Guilds()) do names[#names + 1] = g.name end
local _, long = OG.Compose({ name = "Mina Moss" }, names)
check(#names == 27 and #long <= 500 and long:find("Sova Light, Big Guild", 1, true), "a long list is cut to fit the game's 500 letters (" .. #long .. ")")
local errs = 0
for _, c in ipairs({ sova, omar, mina, evan }) do errs = errs + #(c.errors or {}); for _, l in ipairs(c.chat) do if tostring(l):lower():find("lua error") then errs = errs + 1 end end end
check(errs == 0, "no errors")
print(("\n%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
