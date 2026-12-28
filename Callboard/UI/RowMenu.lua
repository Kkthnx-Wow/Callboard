--[[
	Addon: Callboard
	File: UI/RowMenu.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The menu behind a right click on a row.
]]

local _, ns = ...
local L = ns.L
local Contacts, Messages, People, Prompt = ns.Contacts, ns.Messages, ns.People, ns.Prompt
local MOST_CHOICES = 8

local RowMenu = {}
ns.RowMenu = RowMenu

function RowMenu.Whisper(name)
	Prompt.Show(L.WHISPER_TO:format(name), "", L.WHISPER, function(text)
		return Contacts.Whisper(name, text)
	end)
end

local function EditNote(name)
	local person = People.Known(name)
	Prompt.Show(L.NOTE_ABOUT:format(name), person and person.note or "", L.SAVE, function(text)
		People.SetNote(name, text)
	end)
end

local function AddOtherWords(root, entry, canWhisper)
	local menu = root:CreateButton(L.OTHER_WORDS)
	menu:SetEnabled(canWhisper)
	if not canWhisper then
		return
	end
	local texts, lines = Messages.Choices(entry, MOST_CHOICES)
	for i, text in ipairs(texts) do
		menu:CreateButton(text, function()
			Contacts.Ask(entry, text, lines[i])
		end)
	end
end

local function AddQuickWhispers(root, entry, canWhisper)
	local menu = root:CreateButton(L.QUICK_WHISPER)
	menu:SetEnabled(canWhisper)
	for _, text in ipairs(canWhisper and ns.Phrases[entry.kind == "player" and "quickPlayer" or "quickGroup"] or {}) do
		menu:CreateButton(text, function()
			Contacts.Whisper(entry.name, text)
		end)
	end
end

function RowMenu.Hide(name)
	Contacts.Hide(name)
	ns.Window.QueueRefresh(true)
end

-- The game keeps a comment until its report window closes, even after sending, and thanks for any report while it is open.
-- A report without a comment can follow one that was sent.
local function IsReportOpen(hasNoComment)
	if ReportFrame:IsShown() and not (hasNoComment and ReportFrame.ThankYouText:IsShown()) then
		UIErrorsFrame:AddExternalErrorMessage(L.REPORT_OPEN)
		return true
	end
	return false
end

-- The game's report window, where the player picks the reason. A chat post is named by its line.
function RowMenu.Report(entry)
	if IsReportOpen() then
		return
	end
	if entry.resultID and not ns.Listings.IsStillThere(entry) or not entry.resultID and not C_ChatInfo.IsValidChatLine(entry.lineID) then
		UIErrorsFrame:AddExternalErrorMessage(L.GONE)
		return
	end
	local info, place
	if entry.resultID then
		info = ReportInfo:CreateReportInfoFromType(Enum.ReportType.GroupFinderPosting)
		info:SetGroupFinderSearchResultID(entry.resultID)
	else
		info = ReportInfo:CreateReportInfoFromType(Enum.ReportType.Chat)
		place = PlayerLocation:CreateFromChatLineID(entry.lineID)
	end
	ReportFrame:InitiateReport(info, entry.name, place)
end

-- One click, as in the game's own menu. Whoever is reported is hidden as well.
function RowMenu.ReportAdvert(entry)
	if IsReportOpen(true) then
		return
	end
	local answer = ns.Listings.ReportAdvert(entry)
	if answer == "gone" then
		UIErrorsFrame:AddExternalErrorMessage(L.GONE)
	elseif answer == "blocked" then
		RowMenu.Report(entry)
	elseif answer == "sent" then
		UIErrorsFrame:AddExternalWarningMessage(L.REPORTED:format(entry.name or L.UNKNOWN_LEADER))
		if entry.name then
			Contacts.Hide(entry.name) -- the rows keep their places, so a double click hits nobody else
		end
	end
end

local function AddReports(root, entry)
	if entry.resultID then
		root:CreateButton(L.REPORT_ADVERT, function()
			RowMenu.ReportAdvert(entry)
		end)
	end
	if entry.resultID or (entry.lineID and C_ChatInfo.IsValidChatLine(entry.lineID) and C_ReportSystem.CanReportPlayer(PlayerLocation:CreateFromChatLineID(entry.lineID))) then
		root:CreateButton(entry.resultID and L.REPORT_OTHER or L.REPORT, function()
			RowMenu.Report(entry)
		end)
	end
end

function RowMenu.Open(row, entry)
	local name = entry.name
	local hasName = name ~= nil
	MenuUtil.CreateContextMenu(row, function(_, root)
		root:CreateTitle(name or (entry.kind == "player" and L.UNKNOWN_PLAYER or L.UNKNOWN_LEADER))
		local canWhisper = hasName and not C_ChatInfo.InChatMessagingLockdown()
		if entry.kind == "group" then
			AddOtherWords(root, entry, canWhisper)
		end
		AddQuickWhispers(root, entry, canWhisper)
		root:CreateButton(L.WHISPER, function()
			RowMenu.Whisper(name)
		end):SetEnabled(canWhisper)
		-- Who whispers after their post may have left that group.
		local isGrouped = entry.kind == "group" and (entry.numMembers or 0) > 1 and not entry.whisper
		root:CreateButton(L.INVITE, function()
			Contacts.Invite(entry, true)
		end):SetEnabled(hasName and not isGrouped and Contacts.CanInvite())
		root:CreateButton(L.COPY_NAME, function()
			Prompt.Show(L.COPY_HINT, name)
		end):SetEnabled(hasName)
		root:CreateDivider()
		root:CreateCheckbox(L.GOOD_PLAYER, function()
			local person = People.Known(name)
			return person ~= nil and person.good == true
		end, function()
			People.ToggleGood(name)
		end):SetEnabled(hasName)
		root:CreateButton(L.WRITE_NOTE, function()
			EditNote(name)
		end):SetEnabled(hasName)
		root:CreateButton(L.HIDE_PLAYER, function()
			RowMenu.Hide(name)
		end):SetEnabled(hasName)
		AddReports(root, entry)
	end)
end
