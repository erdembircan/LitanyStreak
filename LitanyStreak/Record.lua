-- The highest streak screen: a comic panel with the record drawn by the same
-- counter, in the tier it reached.
local _, ns = ...

local FONT = "Interface\\AddOns\\LitanyStreak\\Fonts\\Bangers-Regular.ttf"
local MEDIA = "Interface\\AddOns\\LitanyStreak\\Art\\"
local WIDTH, HEIGHT = 500, 446

local frame

local function picture(parent, name, layer)
	local art = ns.sprites[name]
	local tex = parent:CreateTexture(nil, layer)
	tex:SetTexture(MEDIA .. art[1] .. ".tga")
	tex:SetTexCoord(art[2], art[3], art[4], art[5])
	tex:SetSize(art[6], art[7])
	return tex, art
end

local function text(size, y, r, g, b)
	local line = frame.words:CreateFontString(nil, "OVERLAY")
	line:SetFont(FONT, size, "OUTLINE")
	line:SetTextColor(r, g, b)
	line:SetShadowOffset(2, -2)
	line:SetShadowColor(0, 0, 0, 1)
	line:SetPoint("CENTER", frame, "TOP", 0, -y)
	return line
end

local function build()
	frame = CreateFrame("Frame", "LitanyStreakRecordFrame", UIParent)
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	tinsert(UISpecialFrames, "LitanyStreakRecordFrame") -- Esc closes it

	local panel, art = picture(frame, "panel", "BACKGROUND")
	panel:SetPoint("CENTER", frame, "TOPLEFT", art[8], -art[9])

	frame.counter = ns.NewCounter(frame)
	frame.counter.frame:SetPoint("TOP", frame, "TOP", 0, -112)
	frame.counter.frame:SetFrameLevel(frame:GetFrameLevel() + 2)

	-- Words sit above the counter's burst
	frame.words = CreateFrame("Frame", nil, frame)
	frame.words:SetAllPoints()
	frame.words:SetFrameLevel(frame:GetFrameLevel() + 4)
	local title, titleArt = picture(frame.words, "title", "ARTWORK")
	title:SetPoint("CENTER", frame, "TOPLEFT", titleArt[8] - 46, -titleArt[9])

	frame.date = text(24, 398, 1, 1, 1)
	frame.empty = text(40, 215, 1, 1, 1)
	frame.empty:SetText("No streak yet!")
	frame.hint = text(22, 262, 1, 0.91, 0.22)
	frame.hint:SetText("Mix your heals in combat to start one.")

	local close = CreateFrame("Button", nil, frame.words)
	close:SetSize(52, 52)
	close:SetPoint("CENTER", frame, "TOPLEFT", 462, -40)
	picture(close, "close", "ARTWORK"):SetPoint("CENTER")
	picture(close, "closeOver", "HIGHLIGHT"):SetPoint("CENTER")
	close:SetScript("OnClick", function()
		frame:Hide()
	end)
	ns.recordFrame = frame
end

function ns.RefreshRecord()
	if not (frame and frame:IsShown()) then
		return
	end
	local db = ns.db
	local has = db.best > 0
	frame.empty:SetShown(not has)
	frame.hint:SetShown(not has)
	frame.date:SetText(has and db.bestDate or "")
	if has then
		frame.counter:Show(db.best)
	else
		frame.counter:Hide()
	end
end

function ns.ShowRecord()
	if not frame then
		build()
	end
	frame:SetScale(ns.ScreenScale() * 1.25)
	frame.counter:Hide() -- replay the entrance each time
	frame:Show()
	ns.RefreshRecord()
end

function ns.HideRecord()
	if frame then
		frame:Hide()
	end
end

function ns.ToggleRecord()
	if frame and frame:IsShown() then
		ns.HideRecord()
	else
		ns.ShowRecord()
	end
end
