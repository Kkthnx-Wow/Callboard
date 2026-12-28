--[[
	Addon: Callboard
	File: UI/SideTab.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Adds a tab at the side of Blizzard's group finder. The tab is Callboard's own
	frame and changes nothing of Blizzard's.
]]

local _, ns = ...
local L = ns.L

local GROUP_FINDER = "Blizzard_GroupFinder_VanillaStyle"
local CROP = 0.1 -- cuts off the dark edge of our icon, so it fills the tab
local tab

local function OnClick()
	if InCombatLockdown() then -- the game lets no addon close its windows now, so ours goes elsewhere
		ns.Window.Open()
		return
	end
	ns.Window.OpenAt(LFGParentFrame:GetLeft(), LFGParentFrame:GetTop())
	HideUIPanel(LFGParentFrame)
end

local function Build()
	local above = LFGParentFrame and LFGParentFrame.WhoListingTab
	if tab or not above then
		return
	end
	-- The template is a plain frame, but the game takes a search only from the click of a button.
	tab = CreateFrame("Button", "CallboardSideTab", LFGParentFrame, "LargeSideTabButtonTemplate")
	tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
	tab.tooltipText = L.TITLE
	tab.Icon:SetTexture(ns.ICON)
	tab.fillToInterior = true -- as large as the icons of its neighbors
	tab:SetChecked(false)
	tab.Icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	tab:SetScript("OnClick", OnClick)
end

-- Blizzard loads its window late, often only when it is first opened.
ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == GROUP_FINDER then
		Build()
	end
end)
ns.RegisterEvent("PLAYER_LOGIN", Build)
