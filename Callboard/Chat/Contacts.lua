--[[
	Addon: Callboard
	File: Chat/Contacts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Asks groups, invites players and remembers what came of it. Only a click sends
	anything.
]]

local ADDON_NAME, ns = ...
local L, Readable, Messages = ns.L, ns.Readable, ns.Messages

local Contacts = {}
ns.Contacts = Contacts

local PAUSE, CONFIRM_WITHIN = 2, 4
local KEEP = 7200
local POST_PAUSE = 30
local INVITE_OPEN = 60 -- seconds the game's invite window may wait for an answer

-- What the game says about someone, and the state it can end.
local ANSWERS = {
	{ ERR_DECLINE_GROUP_S, "declined", invitesent = true },
	{ ERR_ALREADY_IN_GROUP_S, "ingroup", invitesent = true },
	{ ERR_CHAT_PLAYER_NOT_FOUND_S, "offline", invitesent = true, asked = true },
	{ ERR_BAD_PLAYER_NAME_S, "offline", invitesent = true },
}

local sentAt, sentTo = -PAUSE, nil
local confirmName, confirmUntil
local postedAt = -POST_PAUSE
local invitedBy -- accepting can close the invite before the roster names them
local incoming -- an open invite covers the saved state until the game closes it

-- States, saved for two hours

local function SetState(name, state)
	if confirmName == name then
		confirmName = nil
	end
	if incoming and incoming.name == name then
		incoming = nil
	end
	ns.Character("contacts")[name] = { state = state, at = time() }
	ns.Fire("CONTACTS_CHANGED")
end

-- Returns the state and how many seconds it has stood.
function Contacts.State(name, now)
	if incoming and incoming.name == name and now - incoming.at < INVITE_OPEN then
		return "invitedyou", now - incoming.at
	end
	local contact = name and ns.Character("contacts")[name]
	if contact and now - contact.at < KEEP then
		return contact.state, now - contact.at
	end
end

local function Prune()
	local contacts, now = ns.Character("contacts"), time()
	for name, contact in pairs(contacts) do
		if type(contact) ~= "table" or type(contact.at) ~= "number" or not L.STATES[contact.state]
			or now - contact.at >= KEEP then
			contacts[name] = nil
		end
	end
end

-- Sending whispers, posts and invites

local function CanWhisper()
	return not C_ChatInfo.InChatMessagingLockdown()
end

function Contacts.CanInvite()
	return not IsInGroup() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

-- For what the player sends: says why nothing goes out.
local function MayTalk()
	if not CanWhisper() then
		UIErrorsFrame:AddExternalErrorMessage(L.NO_MESSAGES_NOW)
		return false
	end
	return true
end

-- The game reports a blocked call from inside the call, and nothing else about what became of it.
local sending, blocked
local function OnBlock(addon)
	if sending and addon == ADDON_NAME then
		blocked = true
	end
end
ns.RegisterEvent("ADDON_ACTION_BLOCKED", OnBlock)
ns.RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlock)

local function Send(kind, text, target)
	sending, blocked = true, false
	C_ChatInfo.SendChatMessage(text, kind, nil, target)
	sending = false
	if blocked then
		UIErrorsFrame:AddExternalErrorMessage(L.ACTION_BLOCKED)
		return false
	end
	return true
end

function Contacts.Whisper(name, text)
	text = Messages.Cut(strtrim(text))
	if not ns.People.ContactName(name) or text == "" or not MayTalk() then
		return false
	end
	return Send("WHISPER", text, name)
end

-- Seconds until the next post, 0 when it can go now.
function Contacts.PostWait()
	return math.max(0, math.ceil(postedAt + POST_PAUSE - GetTime()))
end

function Contacts.CanPost()
	return CanWhisper() and Contacts.PostWait() == 0
end

-- The game takes this only from a click or key press. A lone "|" would break the line.
function Contacts.Post(channelID, text)
	text = Messages.Cut(strtrim((text:gsub("|", ""))))
	if text == "" or not MayTalk() or not Contacts.CanPost() then
		return false
	end
	if not Send("CHANNEL", text, channelID) then
		return false
	end
	postedAt = GetTime()
	return true
end

local function IsConfirming(name)
	return confirmName == name and GetTime() < confirmUntil
end

-- Someone already asked or invited needs a second click. Within the pause nothing is sent.
local function MaySend(entry, isSure)
	local name, now = entry.name, GetTime()
	if not ns.People.ContactName(name) or ns.People.InGroup(name) then
		return false
	elseif entry.resultID and not ns.Listings.IsStillThere(entry, true) then
		UIErrorsFrame:AddExternalErrorMessage(L.GONE)
		return false
	elseif now - sentAt < PAUSE then
		if name ~= sentTo then
			UIErrorsFrame:AddExternalErrorMessage(L.TOO_SOON)
		end
		return false
	end
	if isSure or not Contacts.State(name, time()) or IsConfirming(name) then
		return true
	end
	confirmName, confirmUntil = name, now + CONFIRM_WITHIN
	C_Timer.After(CONFIRM_WITHIN, function()
		ns.Fire("CONTACTS_CHANGED")
	end)
	ns.Fire("CONTACTS_CHANGED")
	return false
end

local function Sent(name, state)
	sentAt, sentTo, confirmName = GetTime(), name, nil
	SetState(name, state)
end

-- words: what the player chose to say, which needs no second click. line: the entry of Phrases it came from.
function Contacts.Ask(entry, words, line)
	if not MayTalk() or not MaySend(entry, words ~= nil)
		or not Contacts.Whisper(entry.name, words or Messages.Message(entry)) then
		return false
	end
	Messages.Used(entry, line)
	Sent(entry.name, "asked")
	return true
end

-- With a full party the game asks whether to make a raid, and nothing is sent before the answer.
local function IsAskedAboutRaid()
	return not IsInRaid() and C_PartyInfo.IsPartyFull()
end

-- Whether an invite takes a whisper along.
function Contacts.WhispersToo(entry)
	return entry.kind == "player" and ns.Account("inviteWhisper") and CanWhisper() and not IsAskedAboutRaid()
end

function Contacts.Invite(entry, isSure)
	if not Contacts.CanInvite() or not MaySend(entry, isSure) then
		return false
	end
	local isAsked = IsAskedAboutRaid()
	sending, blocked = true, false
	C_PartyInfo.InviteUnit(entry.name)
	sending = false
	if blocked then
		UIErrorsFrame:AddExternalErrorMessage(L.ACTION_BLOCKED)
		return false
	end
	if isAsked then
		return true
	end
	if Contacts.WhispersToo(entry) and Contacts.Whisper(entry.name, Messages.Message(entry)) then
		Messages.Used(entry)
	end
	Sent(entry.name, "invitesent")
	return true
end

function Contacts.Hide(name)
	ns.Account("hiddenPlayers")[name] = true
	ns.Fire("BOARD_CHANGED")
end

-- The button on a row

-- With answers, a click should open a whisper of the player's own.
function Contacts.Action(entry, now)
	if entry.seller then
		return { text = L.REPORT, enabled = true, reports = true }
	end
	local isPlayer = entry.kind == "player"
	local text = isPlayer and L.INVITE or L.ASK
	local state, since = Contacts.State(entry.name, now)
	if state then
		text = L.STATES[state]
		if state == "asked" or state == "invitesent" then
			text = text .. " " .. ns.Rows.Age(since)
		end
		if IsConfirming(entry.name) then
			text = isPlayer and L.INVITE_AGAIN or L.ASK_AGAIN
		end
	end
	local problem
	if entry.name and ns.People.InGroup(entry.name) then
		text, problem = L.IN_MY_GROUP, L.ALREADY_IN_MY_GROUP
	elseif not ns.People.ContactName(entry.name) then
		problem = L.NO_NAME_YET
	elseif isPlayer and not Contacts.CanInvite() then
		problem = L.ONLY_LEADERS_INVITE
	elseif not isPlayer and not CanWhisper() then
		problem = L.NO_MESSAGES_NOW
	elseif state == "invitedyou" and since < INVITE_OPEN then
		problem = L.ACCEPT_INVITE
	end
	return { text = text, enabled = problem == nil, problem = problem, answers = state == "replied",
		isNews = text == L.STATES.replied or text == L.STATES.invitedyou }
end

-- Answers from people and the game

local function CurrentState(name)
	return (Contacts.State(ns.People.ContactName(name), time()))
end

ns.RegisterEvent("CHAT_MSG_WHISPER", function(_, name)
	if CurrentState(name) == "asked" then
		SetState(name, "replied")
	end
end)

local function CloseInvite()
	if incoming then
		incoming = nil
		ns.Fire("CONTACTS_CHANGED")
	end
end

ns.RegisterEvent("PARTY_INVITE_REQUEST", function(name)
	name = Readable(name)
	local state = CurrentState(name)
	if state ~= "asked" and state ~= "replied" and state ~= "invitedyou" then
		CloseInvite()
		return
	end
	local invite = { name = name, at = time() }
	confirmName = nil
	incoming, invitedBy = invite, name
	C_Timer.After(INVITE_OPEN, function()
		if incoming == invite then
			CloseInvite()
		end
	end)
	ns.Fire("CONTACTS_CHANGED")
end)
ns.RegisterEvent("PARTY_INVITE_CANCEL", CloseInvite)

-- A label can show just "Ann". Only the player link itself identifies which Ann.
local function Plain(text)
	return (text:gsub("|Hplayer:([^:|]+)[^|]*|h.-|h", "%1"):gsub("|H.-|h(.-)|h", "%1")
		:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""):gsub("[%[%]]", ""))
end

local function Escape(text)
	return (text:gsub("(%W)", "%%%1"))
end

-- Turned around once, so a system message tells whose name is in it.
for _, answer in ipairs(ANSWERS) do
	local before, after = Plain(answer[1] or ""):match("^(.-)%%1?%$?s(.-)$")
	if before then
		answer.pattern = "^" .. Escape(before) .. "(.+)" .. Escape(after) .. "$"
	end
end

ns.RegisterEvent("CHAT_MSG_SYSTEM", function(text)
	text = Readable(text)
	if not text then
		return
	end
	text = Plain(text)
	for _, answer in ipairs(ANSWERS) do
		local name = answer.pattern and text:match(answer.pattern)
		if name and answer[CurrentState(name)] then
			SetState(name, answer[2])
			return
		end
	end
end)

-- People has already read these unit names, including names that loaded late.
ns.On("MEMBERS_READ", function(members)
	for name in pairs(members) do
		local state = CurrentState(name)
		if state == "invitesent" or (state and name == invitedBy) then
			invitedBy = nil
			SetState(name, "joined")
		end
	end
end)

ns.RegisterEvent("PLAYER_LOGIN", Prune)
