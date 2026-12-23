-- The minimap icon: click it, or drag it around the minimap's edge.
local addon, ns = ...

ns.ICON_ANGLE = 200 -- default place, in degrees counterclockwise from the right

local GAP = 10 -- from the minimap's edge to the icon's centre

-- owner needs: OnLeftClick() and OnRightClick()
function ns.NewMinimapIcon(owner)
	local button = CreateFrame("Button", "LitanyStreakMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8) -- above the minimap's own decoration
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

	local picture = button:CreateTexture(nil, "ARTWORK")
	picture:SetTexture(C_AddOns.GetAddOnMetadata(addon, "IconTexture")) -- the .toc file says which
	picture:SetSize(21, 21) -- just under the ring, so no gap shows and nothing is cut off
	picture:SetPoint("CENTER")

	local round = button:CreateMaskTexture()
	round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(picture)
	picture:AddMaskTexture(round)

	-- The ring sits in the upper left of its file, so it hangs from that corner.
	-- At 50 its opening is centred on the button.
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(50, 50)
	ring:SetPoint("TOPLEFT")

	local function place()
		local angle, radius = math.rad(ns.db.iconAngle), Minimap:GetWidth() / 2 + GAP
		button:ClearAllPoints()
		button:SetPoint("CENTER", Minimap, "CENTER", radius * math.cos(angle), radius * math.sin(angle))
	end

	local function follow()
		local x, y = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		local mx, my = Minimap:GetCenter()
		ns.db.iconAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
		place()
	end

	local dragging = false

	local function showTooltip()
		if dragging then
			return
		end
		GameTooltip:SetOwner(button, "ANCHOR_LEFT")
		GameTooltip:SetText("Litany Streak", 1, 1, 1)
		GameTooltip:AddLine("Left-click to show your highest streak")
		GameTooltip:AddLine("Right-click to unlock or lock the counter")
		GameTooltip:AddLine("Drag to move this icon")
		GameTooltip:Show()
	end

	local function hideTooltip()
		if GameTooltip:IsOwned(button) then -- it is shared with the whole game
			GameTooltip:Hide()
		end
	end

	local function letGo()
		dragging = false
		button:SetScript("OnUpdate", nil)
	end

	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			owner.OnRightClick()
		else
			owner.OnLeftClick()
		end
	end)
	button:SetScript("OnEnter", showTooltip)
	button:SetScript("OnLeave", hideTooltip)
	button:SetScript("OnDragStart", function()
		dragging = true
		hideTooltip()
		button:SetScript("OnUpdate", follow)
	end)
	button:SetScript("OnDragStop", letGo)
	button:SetScript("OnHide", function()
		letGo()
		hideTooltip()
	end)
	place()
	return button
end
