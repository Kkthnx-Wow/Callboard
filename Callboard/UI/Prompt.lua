--[[
	Addon: Callboard
	File: UI/Prompt.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: A small box with one line of text. Callboard has its own because Blizzard's chat
	box must stay untouched.
]]

local _, ns = ...
local L = ns.L

local Prompt = {}
ns.Prompt = Prompt

local WIDTH, HEIGHT, NOTE_HEIGHT = 380, 116, 124
local MAX_BYTES = 256 -- the game counts the invisible end of the text too
local box

local function UpdateNote()
	local isValid = true
	if box.describe then
		local note
		note, isValid = box.describe(box.Edit:GetText())
		box.Note:SetText(note)
	end
	box.Accept:SetEnabled(isValid)
end

local function Accept()
	if not box.Accept:IsEnabled() then
		return
	end
	local text = box.Edit:GetText()
	local isRefused = box.accept and box.accept(text) == false
	if not isRefused or strtrim(text) == "" then
		box:Hide()
	end
end

local function Close()
	box:Hide()
end

local function BuildButton(text, point, x, onClick)
	local button = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
	button:SetSize(110, 22)
	button:SetPoint(point, box, "BOTTOM", x, 16)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

local function Build()
	box = CreateFrame("Frame", "CallboardPrompt", UIParent)
	box:Hide()
	box:SetSize(WIDTH, HEIGHT)
	box:SetPoint("CENTER", 0, 120)
	box:SetFrameStrata("DIALOG")
	box:EnableMouse(true)
	CreateFrame("Frame", nil, box, "DialogBorderTemplate")
	box.Title = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	box.Title:SetPoint("TOP", 0, -20)

	box.Edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
	box.Edit:SetSize(WIDTH - 52, 22)
	box.Edit:SetPoint("TOP", 2, -42)
	box.Edit:SetAutoFocus(false)
	box.Edit:SetMaxBytes(MAX_BYTES)
	box.Edit:SetScript("OnEnterPressed", Accept)
	box.Edit:SetScript("OnEscapePressed", Close)
	box.Edit:SetScript("OnTextChanged", UpdateNote)

	box.Note = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	box.Note:SetPoint("TOPLEFT", box.Edit, "BOTTOMLEFT", -4, -8)
	box.Note:SetSize(WIDTH - 48, NOTE_HEIGHT - 8)
	box.Note:SetJustifyH("LEFT")
	box.Note:SetJustifyV("TOP")

	box.Accept = BuildButton("", "BOTTOMRIGHT", -4, Accept)
	box.Cancel = BuildButton(L.CANCEL, "BOTTOMLEFT", 4, Close)
	table.insert(UISpecialFrames, "CallboardPrompt") -- closes with Escape
end

-- Without onAccept the text is only there to be copied. The box stays open when onAccept returns false.
-- describe(text) returns a note to show below the text and whether it can be accepted.
function Prompt.Show(title, text, acceptText, onAccept, describe, noteHeight)
	if not box then
		Build()
	end
	box.accept, box.describe = onAccept, describe
	box:SetHeight(describe and HEIGHT + (noteHeight or NOTE_HEIGHT) or HEIGHT)
	box.Note:SetShown(describe ~= nil)
	box.Title:SetText(title)
	box.Accept:SetText(acceptText or L.CLOSE)
	box.Cancel:SetShown(onAccept ~= nil)
	box.Accept:ClearAllPoints()
	if onAccept then
		box.Accept:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
	else
		box.Accept:SetPoint("BOTTOM", 0, 16)
	end
	box.Edit:SetText(text)
	UpdateNote()
	box:Show()
	box.Edit:SetFocus()
	box.Edit:HighlightText()
end
