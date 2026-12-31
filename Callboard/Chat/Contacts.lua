--[[
	Addon: Callboard
	File: Chat/Contacts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Asks groups, invites players and remembers what came of it. Only a click sends
	anything.
]]

local _, ns = ...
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

-- States, saved for two hours

local function SetState(name, state)
	ns.Character("contacts")[name] = { state = state, at = time() }
	ns.Fire("CONTACTS_CHANGED")
end

-- Returns the state and how many seconds it has stood.
function Contacts.State(name, now)
	local contact = name and ns.Character("contacts")[name]
	if contact and now - contact.at < KEEP then
		return contact.state, now - contact.at
	end
end

local function Prune()
	local contacts, now = ns.Character("contacts"), time()
	for name, contact in pairs(contacts) do
		if type(contact) ~= "table" or type(contact.at) ~= "number" or now - contact.at >= KEEP then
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

function Contacts.Whisper(name, text)
	text = Messages.Cut(strtrim(text))
	if not name or text == "" or not MayTalk() then
		return false
	end
	C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)
	return true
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
	postedAt = GetTime()
	C_ChatInfo.SendChatMessage(text, "CHANNEL", nil, channelID)
	return true
end

local function IsConfirming(name)
	return confirmName == name and GetTime() < confirmUntil
end

-- Someone already asked or invited needs a second click. Within the pause nothing is sent.
local function MaySend(name, isSure)
	local now = GetTime()
	if not name then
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
	if not MayTalk() or not MaySend(entry.name, words ~= nil)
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
	if not Contacts.CanInvite() or not MaySend(entry.name, isSure) then
		return false
	end
	local isAsked = IsAskedAboutRaid()
	C_PartyInfo.InviteUnit(entry.name)
	if isAsked then
		return true
	end
	if Contacts.WhispersToo(entry) then
		Contacts.Whisper(entry.name, Messages.Message(entry))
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
	elseif not entry.name then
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
	return (Contacts.State(Readable(name), time()))
end

ns.RegisterEvent("CHAT_MSG_WHISPER", function(_, name)
	if CurrentState(name) == "asked" then
		SetState(name, "replied")
	end
end)

ns.RegisterEvent("PARTY_INVITE_REQUEST", function(name)
	local state = CurrentState(name)
	if state == "asked" or state == "replied" or state == "invitedyou" then
		SetState(name, "invitedyou")
	end
end)

-- Names can come as links, in color or in brackets.
local function Plain(text)
	return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%[%]]", ""))
end

ns.RegisterEvent("CHAT_MSG_SYSTEM", function(text)
	text = Readable(text)
	if not text then
		return
	end
	text = Plain(text)
	for name in pairs(ns.Character("contacts")) do
		local state = CurrentState(name)
		for _, answer in ipairs(ANSWERS) do
			if state and answer[state] and text == Plain(answer[1]:format(name)) then
				SetState(name, answer[2])
				return
			end
		end
	end
end)

local function NoticeJoined()
	local prefix = IsInRaid() and "raid" or "party"
	for i = 1, GetNumGroupMembers() do
		local name = ns.People.FullName(prefix .. i)
		if CurrentState(name) == "invitesent" then
			SetState(name, "joined")
		end
	end
end

ns.RegisterEvent("GROUP_ROSTER_UPDATE", NoticeJoined)
ns.RegisterEvent("UNIT_NAME_UPDATE", function(unit) -- names can load after their owners join
	if unit:find("^party%d") or unit:find("^raid%d") then
		NoticeJoined()
	end
end)

ns.RegisterEvent("PLAYER_LOGIN", Prune)
