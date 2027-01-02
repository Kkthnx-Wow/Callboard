--[[
	Addon: Callboard
	File: UI/Minimap.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The button at the edge of the minimap.
]]

local _, ns = ...
local L = ns.L

local EDGE = 5
local button

local function Place()
	local angle = math.rad(ns.Account("minimapAngle"))
	local radius = Minimap:GetWidth() / 2 + EDGE
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowPointer()
	local scale = Minimap:GetEffectiveScale()
	local x, y = GetCursorPosition()
	local centerX, centerY = Minimap:GetCenter()
	ns.SetAccount("minimapAngle", math.deg(math.atan2(y / scale - centerY, x / scale - centerX)))
	Place()
end

-- Counted only when the pointer rests on the button.
local function AddCount()
	local now = GetTime()
	ns.Board.Expire(now)
	local result = ns.Board.Build(ns.Context.Build(now), ns.Character("filters"), now, true)
	if #result.groups + #result.players > 0 then
		GameTooltip_AddHighlightLine(GameTooltip, L.MINIMAP_COUNT:format(#result.groups, #result.players))
	end
end

local function Build()
	button = CreateFrame("Button", "CallboardMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture(ns.ICON)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouseButton)
		ns.Window.OnIconClick(mouseButton)
	end)
	button:SetScript("OnDragStart", function()
		GameTooltip:Hide()
		button:SetScript("OnUpdate", FollowPointer)
	end)
	button:SetScript("OnDragStop", function()
		button:SetScript("OnUpdate", nil)
	end)
	button:SetScript("OnEnter", function()
		GameTooltip:SetOwner(button, "ANCHOR_LEFT")
		GameTooltip_SetTitle(GameTooltip, L.TITLE)
		GameTooltip_AddNormalLine(GameTooltip, L.SLOGAN)
		AddCount()
		GameTooltip_AddNormalLine(GameTooltip, L.MINIMAP_TIP)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	Place()
end

local function Update()
	local isWanted = ns.Account("showMinimap")
	if isWanted and not button then
		Build()
	end
	if button then
		button:SetShown(isWanted)
	end
end

ns.RegisterEvent("PLAYER_LOGIN", Update)
ns.On("SETTING_CHANGED", function(key)
	if key == "showMinimap" then
		Update()
	end
end)
