-- The counter's part in the game's Edit Mode: click its box for a settings
-- window with a size slider, drag it to move it.
--
-- The game does not let addons join its own settings window, so this one is
-- built from the same parts: its selection box, border, slider and button.
-- It never writes to the game's frames, which keeps Edit Mode itself safe.
local _, ns = ...

ns.MIN_SIZE, ns.MAX_SIZE, ns.SIZE_STEP = 50, 150, 5 -- percent

local NAME = "Litany Streak"
local WIDTH, HEIGHT = 383, 134

-- owner needs: anchor (the frame to move), GetSize(), SetSize(percent),
-- OnMoved() and InEditMode(), as the minimap icon opens the box without it
function ns.NewEditBox(owner)
	local anchor = owner.anchor
	local selected, dragging, filling = false, false, false

	local box = CreateFrame("Frame", nil, anchor, "EditModeSystemSelectionTemplate")
	box:SetAllPoints()
	box:SetSystem({ GetSystemName = function() return NAME end })
	box:Hide()

	local window = CreateFrame("Frame", nil, UIParent)
	window:SetSize(WIDTH, HEIGHT)
	window:SetFrameStrata("DIALOG")
	window:SetFrameLevel(200)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	window:Hide()
	-- Esc closes this window first and Edit Mode on the next press, as with the
	-- game's own. Every other key passes through. The game forbids changing this
	-- in combat, so there Esc closes Edit Mode straight away.
	window:SetScript("OnKeyDown", function(self, key)
		if not InCombatLockdown() then
			self:SetPropagateKeyboardInput(key ~= "ESCAPE")
			if key == "ESCAPE" then
				self:Hide()
			end
		end
	end)

	CreateFrame("Frame", nil, window, "DialogBorderTranslucentTemplate")
	CreateFrame("Button", nil, window, "UIPanelCloseButton"):SetPoint("TOPRIGHT")

	local title = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
	title:SetPoint("TOP", 0, -15)
	title:SetText(NAME)

	local label = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
	label:SetPoint("TOPLEFT", 20, -44)
	label:SetSize(100, 32)
	label:SetJustifyH("LEFT")
	label:SetText("Size")

	local slider = CreateFrame("Frame", nil, window, "MinimalSliderWithSteppersTemplate")
	slider:SetPoint("TOPLEFT", 125, -44)
	slider:SetSize(200, 32)
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if not filling then
			owner.SetSize(math.floor(value / ns.SIZE_STEP + 0.5) * ns.SIZE_STEP)
		end
	end, box)

	local function fill()
		filling = true
		slider:Init(owner.GetSize(), ns.MIN_SIZE, ns.MAX_SIZE, (ns.MAX_SIZE - ns.MIN_SIZE) / ns.SIZE_STEP, {
			[MinimalSliderWithSteppersMixin.Label.Right] = function(value)
				return ("%d%%"):format(value + 0.5)
			end,
		})
		filling = false
	end

	local reset = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	reset:SetPoint("BOTTOM", 0, 18)
	reset:SetSize(180, 28)
	reset:SetText(RESET_TO_DEFAULT)

	-- Above or below the counter, clear of it at its largest size, so the
	-- window neither covers it nor moves while the slider is dragged.
	local function placeWindow()
		local middle, height = UIParent:GetHeight() / 2, anchor:GetHeight()
		local toUI = anchor:GetScale()
		local x, y = anchor:GetCenter()
		local clear = height * toUI * ns.MAX_SIZE / owner.GetSize() / 2 + 20
		window:ClearAllPoints()
		if y * toUI < middle then
			window:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x * toUI, y * toUI + clear)
		else
			window:SetPoint("TOP", UIParent, "BOTTOMLEFT", x * toUI, y * toUI - clear)
		end
	end

	local function deselect()
		if selected then
			selected = false
			box:ShowHighlighted()
			window:Hide()
		end
	end

	local function select()
		if selected then
			return
		end
		local calm = not InCombatLockdown()
		if calm then
			if owner.InEditMode() then
				EditModeManagerFrame:ClearSelectedSystem() -- one selection at a time, as in the game
			end
			window:SetPropagateKeyboardInput(true)
		end
		window:EnableKeyboard(calm)
		selected = true
		box:ShowSelected()
		fill()
		placeWindow()
		window:Show()
	end

	local function stopDragging()
		if dragging then
			dragging = false
			anchor:StopMovingOrSizing()
			owner.OnMoved()
			placeWindow()
		end
	end

	box:SetScript("OnMouseDown", select)
	box:SetScript("OnDragStart", function()
		dragging = true
		anchor:StartMoving()
	end)
	box:SetScript("OnDragStop", stopDragging)
	window:SetScript("OnHide", deselect)
	reset:SetScript("OnClick", function()
		owner.SetSize(100)
		fill()
	end)
	-- Selecting one of the game's own elements lets go of this one
	hooksecurefunc(EditModeManagerFrame, "SelectSystem", deselect)
	hooksecurefunc(EditModeManagerFrame, "ClearSelectedSystem", deselect)

	local editBox = { box = box, window = window, slider = slider, reset = reset }

	function editBox.Open()
		box:ShowHighlighted()
	end

	-- After the place or size changed from outside the window
	function editBox.Refresh()
		if selected then
			fill()
			placeWindow()
		end
	end

	function editBox.Close()
		stopDragging()
		deselect()
		box:Hide()
	end

	return editBox
end
