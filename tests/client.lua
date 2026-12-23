-- A small stand-in for the game client: enough to run the addon's real files,
-- drive its events and clock, and list every picture it puts on screen.
-- It is strict: calling a method that is not listed here is an error.
local C = { chat = {}, casts = {}, now = 100, timers = {}, combat = false, class = "PRIEST", known = {}, group = 1, points = { 1, 0 }, treeReady = true, inBook = false, toc = {} }
local H = 1440 / 1.3125 -- UIParent height with a UI scale of 0.7 on a 1440 screen
local W = H * 16 / 9
local all = {}
C.methods = {}

local function object(kind, parent)
	local o = { kind = kind, parent = parent, shown = true, alpha = 1, scale = 1, w = 0, h = 0, points = {}, scripts = {}, kids = {}, order = #all + 1, layer = "ARTWORK", sub = 0, level = parent and parent.level and parent.level + 1 or 0 }
	all[#all + 1] = o
	return setmetatable(o, { __index = function(_, k)
		local m = C.methods[k]
		if m then C.used = C.used or {}; C.used[kind .. ":" .. k] = true end
		return m
	end })
end
local M = C.methods
function M:SetSize(w, h) self.w, self.h = w, h end
function M:SetWidth(w) self.w = w end
function M:SetHeight(h) self.h = h end
function M:GetWidth() return self.w end
function M:GetHeight() return self.h end
function M:GetScale() return self.scale end
function M:SetScale(s) assert(s > 0); self.scale = s end
function M:ClearAllPoints() self.points = {} end
function M:SetAllPoints() self.points = { { "ALL" } } end
function M:SetPoint(p, rel, relp, x, y)
	if type(rel) ~= "table" then rel, relp, x, y = self.parent, p, 0, 0 end
	for _, q in ipairs(self.points) do if q[1] == p then q[2], q[3], q[4], q[5] = rel, relp, x, y return end end
	self.points[#self.points + 1] = { p, rel, relp, x, y }
end
function M:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function M:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function M:SetShown(v) self.shown = v and true or false end
function M:IsShown() return self.shown end
function M:SetAlpha(a) self.alpha = a end
function M:SetScript(n, f) self.scripts[n] = f end
function M:EnableMouse(v) self.mouse = v end
function M:EnableKeyboard(v) self.keyboard = v end
function M:SetPropagateKeyboardInput(v) assert(not C.combat, "forbidden in combat"); self.propagate = v end
function M:SetMovable() end
function M:SetClampedToScreen() end
function M:RegisterForDrag(...) self.drags = { ... } end
function M:RegisterForClicks(...) self.clicks = { ... } end
function M:StartMoving() self.moving = true end
function M:StopMovingOrSizing() self.moving = false end
function M:SetFrameStrata(s) self.strata = s end
function M:SetFrameLevel(l) self.level = l end
function M:GetFrameLevel() return self.level end
function M:CreateTexture(_, layer) local t = object("Texture", self); t.layer = layer or "ARTWORK"; return t end
function M:CreateMaskTexture() return object("MaskTexture", self) end
function M:AddMaskTexture(m) assert(m.kind == "MaskTexture"); self.mask = m end
function M:CreateFontString(_, layer) local t = object("FontString", self); t.layer = layer or "ARTWORK"; return t end
function M:SetTexture(f) self.file = f end
function M:SetHighlightTexture(f) self.highlight = f end
function M:SetColorTexture(...) self.color = { ... } end
function M:SetTexCoord(...) self.uv = { ... } end
function M:SetVertexColor(...) self.vertex = { ... } end
function M:SetRotation(r) self.turn = r end
function M:SetDrawLayer(l, s) assert(s >= -8 and s <= 7, "sublevel"); self.layer, self.sub = l, s end
function M:SetSnapToPixelGrid() end
function M:SetTexelSnappingBias() end
function M:SetFont(f, s) self.font, self.size = f, s end
function M:SetText(t) self.text = t end
function M:SetTextColor(...) self.vertex = { ... } end
function M:SetJustifyH() end
function M:SetShadowOffset() end
function M:SetShadowColor() end
function M:RegisterEvent(e) C.events[e] = self end
function M:RegisterUnitEvent(e, unit) C.events[e] = self; C.unit = unit end
function M:UnregisterEvent(e) C.events[e] = nil end

local ANCHOR = { CENTER = { 0.5, 0.5 }, TOP = { 0.5, 1 }, BOTTOM = { 0.5, 0 }, TOPLEFT = { 0, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { 0, 0 }, BOTTOMRIGHT = { 1, 0 } }
local function effective(o) return o == nil and 1 or o.scale * effective(o.parent) end
C.effective = effective
-- left, bottom, width, height on screen, y up
local function rect(o)
	if o == UIParent then return 0, 0, W, H end
	local s = effective(o)
	if o.points[1] and o.points[1][1] == "ALL" then return rect(o.parent) end
	local function at(q) local l, b, w, h = rect(q[2]); local a = ANCHOR[q[3]]; return l + a[1] * w + q[4] * s, b + a[2] * h + q[5] * s end
	local p = assert(o.points[1], "no anchor on " .. o.kind)
	local x, y = at(p)
	local w, h, a = o.w * s, o.h * s, ANCHOR[p[1]]
	if o.points[2] then
		local x2, y2 = at(o.points[2])
		if x2 ~= x then w = math.abs(x2 - x) else h = math.abs(y2 - y) end
	end
	return x - a[1] * w, y - a[2] * h, w, h
end
C.rect = rect
function M:GetEffectiveScale() return effective(self) end
function M:GetCenter() local l, b, w, h = rect(self); local s = effective(self); return (l + w / 2) / s, (b + h / 2) / s end

local function visible(o) while o do if not o.shown then return false end o = o.parent end return true end
C.visible = visible
local function alpha(o) local a = 1; while o do a = a * o.alpha; o = o.parent end return a end

-- Every visible picture, back to front
local RANK = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { MEDIUM = 1, HIGH = 2, DIALOG = 3 }
local function strata(o) while o do if o.strata then return STRATA[o.strata] end o = o.parent end return 1 end
function C.pictures()
	local list = {}
	for _, o in ipairs(all) do
		if o.kind ~= "Frame" and o.kind ~= "Button" and o.kind ~= "MaskTexture" and o.layer ~= "HIGHLIGHT" and visible(o) and alpha(o) > 0 and (o.file or o.color or (o.text or "") ~= "") then
			local l, b, w, h = rect(o)
			local k = 1440 / H
			list[#list + 1] = { o = o, x = (l + w / 2) * k, y = (H - b - h / 2) * k, w = w * k, h = h * k, turn = -(o.turn or 0), alpha = alpha(o) * (o.vertex and o.vertex[4] or 1), k = effective(o) * k,
				rank = strata(o) * 1e9 + o.parent.level * 1e7 + RANK[o.layer] * 1e6 + (o.sub + 8) * 1e4 + o.order }
		end
	end
	table.sort(list, function(p, q) return p.rank < q.rank end)
	return list
end

-- The parts of the game's templates the addon relies on
local function plain() end
C.templates = {
	DialogBorderTranslucentTemplate = plain, UIPanelButtonTemplate = plain,
	UIPanelCloseButton = function(f) f.scripts.OnClick = function() f.parent:Hide() end end,
	EditModeSystemSelectionTemplate = function(f)
		f.mouse = true
		function f.SetSystem(self, system) self.system = system end
		function f.ShowHighlighted(self) assert(self.system:GetSystemName()); self.look = "highlighted"; self:Show() end
		function f.ShowSelected(self) assert(self.system:GetSystemName()); self.look = "selected"; self:Show() end
	end,
	-- as in MinimalSlider.lua: values snap to steps and stay in range, Init fires nothing on first use
	MinimalSliderWithSteppersTemplate = function(f)
		function f.RegisterCallback(self, event, func, owner) assert(event == "OnValueChanged"); self.hook = function(v) func(owner, v) end end
		function f.SetValue(self, v)
			v = math.min(math.max(v, self.min), self.max); v = self.min + math.floor((v - self.min) / self.step + 0.5) * self.step
			if v ~= self.value then self.value = v; self.right = self.formatters[2](v); if self.ready then self.hook(v) end end
		end
		function f.Init(self, v, min, max, steps, formatters) self.min, self.max, self.step, self.formatters = min, max, (max - min) / steps, formatters; self:SetValue(v); self.right = formatters[2](v); self.ready = true end
	end,
}

function C.tick(seconds)
	local stop = C.now + seconds
	while C.now < stop - 1e-9 do
		C.now = math.min(C.now + 0.05, stop)
		local due = C.timers; C.timers = {}
		for _, t in ipairs(due) do if t[1] <= C.now then t[2]() else C.timers[#C.timers + 1] = t end end
		for _, o in ipairs(all) do if o.scripts.OnUpdate and visible(o) then o.scripts.OnUpdate(o, 0.05) end end
	end
end
function C.fire(event, ...) local f = C.events[event]; if f then f.scripts.OnEvent(f, event, ...) end end
function C.fight(on) C.combat = on; C.fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") end
function C.cast(id, at) C.now = C.now + (at or 1); C.fire("UNIT_SPELLCAST_SENT", "player", C.aim, "guid", id); C.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id) end

function C.start(saved)
	all, C.events, C.chat, C.timers, C.callbacks = {}, {}, {}, {}, {}
	UIParent = object("Frame"); UIParent.w, UIParent.h = W, H
	Minimap = object("Frame", UIParent); Minimap:SetSize(140, 140); Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)
	C.cursor = { 0, 0 }; GetCursorPosition = function() return C.cursor[1], C.cursor[2] end
	CreateFrame = function(kind, name, parent, template)
		local f = object(kind, parent or UIParent); if name then _G[name] = f end
		if template then assert(C.templates[template], "unknown template " .. template)(f) end
		return f
	end
	-- the one tooltip the whole game shares: setting its text starts it anew
	GameTooltip = {
		SetOwner = function(self, owner, anchor) assert(anchor); self.owner, self.lines, self.shown = owner, {}, false end,
		SetText = function(self, text) self.lines = { text } end,
		AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
		IsOwned = function(self, frame) return self.owner == frame end,
		Show = function(self) assert(self.owner, "no owner"); self.shown = true end,
		Hide = function(self) self.owner, self.shown = nil, false end,
	}
	-- the game's Edit Mode window: one selected element at a time
	EditModeManagerFrame = { SelectSystem = function(self, system) self.selected = system end, ClearSelectedSystem = function(self) self.selected = nil end }
	hooksecurefunc = function(t, name, hook) local was = t[name]; t[name] = function(...) was(...); hook(...) end end
	MinimalSliderWithSteppersMixin = { Event = { OnValueChanged = "OnValueChanged" }, Label = { Right = 2 } }
	RESET_TO_DEFAULT = "Reset To Default"
	UISpecialFrames, SlashCmdList, LitanyStreakDB = {}, {}, saved
	tinsert, strtrim, date = table.insert, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end, os.date
	GetTime = function() return C.now end
	InCombatLockdown = function() return C.combat end
	UnitClass = function() return C.class, C.class end
	UnitName = function() return C.target end
	UnitCanAttack = function() return C.hostile or false end
	-- two talent setups; node 20 holds Litany of Light. C.points = saved, C.trying = unsaved
	C_SpecializationInfo = { GetActiveSpecGroup = function() return C.group end, GetCombatConfigIDForSpecGroup = function(g) return C.treeReady and 100 + g or nil end }
	C_Traits = {
		GetConfigInfo = function() return { treeIDs = { 7 } } end,
		GetTreeNodes = function() return { 10, 20, 30 } end,
		GetNodeInfo = function(config, node)
			local taken = node ~= 20 or C.points[config - 100] > 0
			return { entryIDs = { node + 1 }, entryIDsWithCommittedRanks = taken and { node + 1 } or {}, currentRank = taken and 1 or C.trying or 0 }
		end,
		GetEntryInfo = function(_, entry) return { definitionID = entry + 1 } end,
		GetDefinitionInfo = function(def) return { spellID = def == 22 and 1317006 or def } end,
	}
	C_SpellBook = { IsSpellKnown = function(id) return id == 1317006 and C.inBook or false end }
	C_Timer = { After = function(t, f) C.timers[#C.timers + 1] = { C.now + t, f } end }
	-- what the .toc file says; C.toc = lines to pretend it has instead
	C_AddOns = { GetAddOnMetadata = function(addon, field)
		assert(addon == "LitanyStreak", "Invalid AddOn name")
		if C.toc[field] then return C.toc[field] end
		for line in io.lines("LitanyStreak/LitanyStreak.toc") do
			local key, value = line:match("^## ([^:]+): (.-)%s*$")
			if key == field then return value end
		end
	end }
	C_Spell = { GetSpellName = function(id) return C.known[id] end }
	DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) C.chat[#C.chat + 1] = m end }
	EventRegistry = { RegisterCallback = function(_, e, f, owner) C.callbacks[e] = function() f(owner) end end }
	issecretvalue = function(v) return type(v) == "table" end
	local ns = {}
	for line in io.lines("LitanyStreak/LitanyStreak.toc") do
		if line:match("%.lua%s*$") then assert(loadfile("LitanyStreak/" .. line:match("%S+")))("LitanyStreak", ns) end
	end
	C.fire("ADDON_LOADED", "LitanyStreak"); C.fire("PLAYER_LOGIN")
	return ns
end
return C
