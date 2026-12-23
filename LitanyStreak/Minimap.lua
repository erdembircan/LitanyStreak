-- The minimap icon: click it, or drag it around the minimap's edge.
local _, ns = ...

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
	picture:SetTexture("Interface\\Icons\\Spell_Holy_FlashHeal")
	picture:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the square frame
	picture:SetSize(18, 18)
	picture:SetPoint("CENTER")

	-- The ring sits in the upper left of its file, so it hangs from that corner
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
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

	local function letGo()
		button:SetScript("OnUpdate", nil)
	end

	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			owner.OnRightClick()
		else
			owner.OnLeftClick()
		end
	end)
	button:SetScript("OnDragStart", function()
		button:SetScript("OnUpdate", follow)
	end)
	button:SetScript("OnDragStop", letGo)
	button:SetScript("OnHide", letGo)
	place()
	return button
end
