-- Draws one Comic shout counter.
--
-- Every picture is placed from the time since the last heal and the time since
-- the tier began, so the counter keeps no animation state of its own.
-- Positions are in design units: a 420 x 260 box with y pointing down.
local _, ns = ...

local WIDTH, HEIGHT = 420, 260
local CX, CY = 210, 140 -- the point hits grow from
local FADE = 1
local MEDIA = "Interface\\AddOns\\LitanyStreak\\Art\\"
local LOST = 5

local sin, cos, rad, floor, min, max = math.sin, math.cos, math.rad, math.floor, math.min, math.max
local TWO_PI = 2 * math.pi

ns.COUNTER_WIDTH, ns.COUNTER_HEIGHT = WIDTH, HEIGHT

-- ---------------------------------------------------------------------------
-- Timing helpers
-- ---------------------------------------------------------------------------

local function easeOut(p)
	return 1 - (1 - p) ^ 1.7
end

-- Value at time t (seconds) along evenly spaced or given { offset, value } keys.
local function keys(t, length, list)
	if t <= 0 then
		return list[1][2]
	elseif t >= length then
		return list[#list][2]
	end
	local p = easeOut(t / length)
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if p <= b[1] then
			return a[2] + (b[2] - a[2]) * (p - a[1]) / (b[1] - a[1])
		end
	end
	return list[#list][2]
end

-- 0 to 1 and back, once per period
local function wave(t, period)
	return (1 - cos(TWO_PI * t / period)) / 2
end

local function shake(t, size, length)
	if t < 0 or t >= length then
		return 0, 0
	end
	local step = floor(t / length * 8)
	local left = 1 - t / length
	return (step % 2 == 1 and size or -size) * left, (step % 3 - 1) * size * 0.5 * left
end

-- ---------------------------------------------------------------------------
-- What each tier does on a hit, and on its first appearance
-- ---------------------------------------------------------------------------

local TIERS = {
	[0] = { slam = 1.1, slamTime = 0.14,
		enter = { time = 0.22, sx = { { 0, 0.3 }, { 1, 1 } }, alpha = { { 0, 0 }, { 1, 1 } } },
		word = { time = 0.22, delay = 0.06, scale = 1 } },
	[1] = { slam = 1.3, slamTime = 0.19,
		enter = { time = 0.28, scale = { { 0, 0.2 }, { 0.6, 1.1 }, { 1, 1 } } },
		word = { time = 0.26, delay = 0.12, scale = 0.6, y = 16 } },
	[2] = { slam = 1.65, slamTime = 0.23, kick = 1.05,
		enter = { time = 0.32, scale = { { 0, 0.1 }, { 0.6, 1.12 }, { 1, 1 } }, turn = { { 0, -50 }, { 0.6, 5 }, { 1, 0 } } },
		word = { time = 0.3, delay = 0.15, scale = 1.6, y = -30 },
		enterFx = { { "ring", 0.86, 0.38, 0, 0.85, 1, 0.35 } } },
	[3] = { slam = 2, slamTime = 0.25, kick = 1.09, shake = 5, shakeTime = 0.26,
		fx = { { "flash", 0.75, 0.17, 0, 1, 1, 1 } },
		enter = { time = 0.36, scale = { { 0, 0.05 }, { 0.55, 1.18 }, { 1, 1 } }, turn = { { 0, 70 }, { 0.55, -6 }, { 1, 0 } } },
		word = { time = 0.34, delay = 0.17, scale = 2, x = -60, y = -40 },
		enterFx = { { "flash", 1.15, 0.3, 0, 1, 0.91, 0.22 }, { "ring", 1, 0.46, 0, 1, 1, 1 } } },
	[4] = { slam = 2.4, slamTime = 0.27, kick = 1.14, shake = 9, shakeTime = 0.34, enterShake = 15, enterShakeTime = 0.62,
		fx = { { "flash", 1, 0.2, 0, 1, 1, 1 }, { "ring", 0.95, 0.36, 0, 0.22, 0.91, 1 } },
		enter = { time = 0.48, scale = { { 0, 0.02 }, { 0.5, 1.2 }, { 0.75, 0.96 }, { 1, 1 } }, turn = { { 0, -160 }, { 0.5, 8 }, { 1, 0 } } },
		word = { time = 0.42, delay = 0.22, scale = 3 },
		enterFx = { { "flash", 1.45, 0.42, 0, 1, 1, 1 }, { "ring", 1.05, 0.52, 0, 1, 1, 1 }, { "ring", 1.05, 0.62, 0.13, 1, 0.82, 0.1 } } },
	[LOST] = { shake = 8, shakeTime = 0.42,
		enter = { time = 0.42, sx = { { 0, 1.12 }, { 0.5, 1 }, { 1, 1 } }, sy = { { 0, 1.12 }, { 0.5, 0.86 }, { 1, 1 } } },
		word = { time = 0.42, delay = 0.16, scale = 1, y = -40, turn = -14 } },
}

local STARS = {
	[3] = { count = 7, reach = 165, time = 1.5 },
	[4] = { count = 14, reach = 215, time = 0.9 },
}
local BOLTS = { { 38, 66, 1, 0 }, { 382, 58, -1, 0.35 }, { 352, 214, -1, 0.7 } } -- x, y, facing, delay

-- ---------------------------------------------------------------------------
-- Counter
-- ---------------------------------------------------------------------------

local Counter = {}
Counter.__index = Counter

function ns.NewCounter(parent)
	local self = setmetatable({ pool = {}, used = 0 }, Counter)
	self.frame = CreateFrame("Frame", nil, parent)
	self.frame:SetSize(WIDTH, HEIGHT)
	self.frame:Hide()
	self.frame:SetScript("OnUpdate", function()
		self:Draw(GetTime())
	end)
	return self
end

-- Puts one picture on screen. Drawing happens in order, back to front; the
-- slot number fixes the order, eight pictures to a sublevel-ordered layer.
local LAYERS = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }
function Counter:Put(name, layer, sub, x, y, sx, sy, turn, alpha, r, g, b, flip)
	local art = ns.sprites[name]
	self.used = self.used + 1
	local tex = self.pool[self.used]
	if not tex then
		tex = self.frame:CreateTexture()
		tex:SetSnapToPixelGrid(false)
		tex:SetTexelSnappingBias(0)
		self.pool[self.used] = tex
	end
	if tex.sheet ~= art[1] then
		tex.sheet = art[1]
		tex:SetTexture(MEDIA .. art[1] .. ".tga")
	end
	if tex.sprite ~= name or tex.flip ~= flip then
		tex.sprite, tex.flip = name, flip
		if flip then
			tex:SetTexCoord(art[3], art[2], art[4], art[5])
		else
			tex:SetTexCoord(art[2], art[3], art[4], art[5])
		end
	end
	tex:SetDrawLayer(LAYERS[layer], sub)
	tex:SetSize(max(art[6] * sx, 0.01), max(art[7] * sy, 0.01))
	tex:ClearAllPoints()
	tex:SetPoint("CENTER", self.frame, "TOPLEFT", x, -y)
	tex:SetRotation(-rad(turn)) -- the design turns clockwise, the client the other way
	tex:SetVertexColor(r or 1, g or 1, b or 1, max(0, min(1, alpha)))
	tex:Show()
end

-- Starts showing a streak. lost = true draws the broken number.
function Counter:Show(count, lost, now)
	now = now or GetTime()
	local tier = lost and LOST or ns.TierOf(count)
	if tier ~= self.tier or (self.fadeAt and now >= self.fadeAt) or not self.frame:IsShown() then
		self.enteredAt = now
	end
	self.tier, self.count, self.hitAt, self.fadeAt = tier, count, now, nil
	self.frame:SetAlpha(1)
	self.frame:Show()
	self:Draw(now)
end

function Counter:FadeAt(time)
	self.fadeAt = time
end

function Counter:Hide()
	self.tier, self.fadeAt = nil, nil
	self.frame:Hide()
end

function Counter:Draw(now)
	local tier = self.tier
	if not tier then
		return
	end
	if self.fadeAt and now > self.fadeAt then
		local left = 1 - (now - self.fadeAt) / FADE
		if left <= 0 then
			self:Hide()
			return
		end
		self.frame:SetAlpha(left)
	end

	self.used = 0
	local rule = TIERS[tier]
	local hit, age = now - self.hitAt, now - self.enteredAt
	local entering = self.enteredAt == self.hitAt

	local ox, oy = 0, 0
	if entering and rule.enterShake then
		ox, oy = shake(hit, rule.enterShake, rule.enterShakeTime)
	elseif rule.shake then
		ox, oy = shake(hit, rule.shake, rule.shakeTime)
	end

	self:DrawBackground(tier, rule, hit, age, entering, ox, oy)
	self:DrawEffects(rule, hit, entering, ox, oy)
	if tier == LOST then
		self:DrawBrokenNumber(hit, ox, oy)
	else
		self:DrawNumber(tier, rule, hit, ox, oy)
	end
	self:DrawWord(tier, rule, age, ox, oy)

	for i = self.used + 1, #self.pool do
		self.pool[i]:Hide()
	end
end

function Counter:DrawBackground(tier, rule, hit, age, entering, ox, oy)
	local enter = rule.enter
	local sx, sy, turn, alpha = 1, 1, 0, 1
	if age < enter.time then
		local scale = enter.scale and keys(age, enter.time, enter.scale) or 1
		sx = enter.sx and keys(age, enter.time, enter.sx) or scale
		sy = enter.sy and keys(age, enter.time, enter.sy) or scale
		turn = enter.turn and keys(age, enter.time, enter.turn) or 0
		alpha = enter.alpha and keys(age, enter.time, enter.alpha) or 1
	elseif rule.kick and not entering then
		sx = keys(hit, 0.2, { { 0, rule.kick }, { 1, 1 } })
		sy = sx
	end
	if tier == 1 then
		local breath = 1 + 0.03 * wave(age, 2.4)
		sx, sy = sx * breath, sy * breath
	elseif tier == 2 then
		turn = turn - 3 * cos(TWO_PI * age / 1.8)
	end
	local throb = tier == 4 and 1 + 0.05 * wave(age, 0.5) or 1

	-- The picture's centre is not quite the point the burst grows from
	local function burst(name, sub, a)
		local art = ns.sprites[name]
		local dx, dy = (art[8] - CX) * sx * throb, (art[9] - CY) * sy * throb
		local c, s = cos(rad(turn)), sin(rad(turn))
		self:Put(name, 1, sub, CX + dx * c - dy * s + ox, CY + dx * s + dy * c + oy, sx * throb, sy * throb, turn, a)
	end
	burst("bg" .. tier, 0, alpha)
	if tier == 4 then
		burst("glow", 1, wave(age, 0.7))
	end
	if tier == 3 or tier == 4 then
		local loop = tier == 3 and 9 / 16 or 3.2 / 18 -- one ray's width of turning
		burst("rays" .. tier .. "_" .. floor(age % loop / loop * 12), 2, 1)
	end

	if tier == 4 then
		for _, bolt in ipairs(BOLTS) do
			local p = ((age + bolt[4]) % 1.05) / 1.05
			if (p > 0.39 and p < 0.5) or (p > 0.53 and p < 0.61) then
				self:Put("bolt", 1, 3, CX + (bolt[1] - CX) * sx + ox, CY + (bolt[2] - CY) * sy + oy, 1, 1, 0, 1, 1, 1, 1, bolt[3] < 0)
			end
		end
	end
	local stars = STARS[tier]
	if stars then
		for i = 0, stars.count - 1 do
			local p = (age / stars.time + i / stars.count) % 1
			local angle, reach = i * 2.4 + 0.5, stars.reach * (0.8 + (i * 37 % 10) / 25) * p
			local size = 0.3 + 0.9 * p
			local a = p < 0.15 and p / 0.15 or 1 - (p - 0.15) / 0.85
			self:Put("star" .. tier, 1, 4, CX + cos(angle) * reach * sx + ox, CY + sin(angle) * reach * 0.58 * sy + oy, size, size, 200 * p, a)
		end
	end
end

function Counter:DrawEffects(rule, hit, entering, ox, oy)
	local function play(list)
		for _, fx in ipairs(list or {}) do
			local t = hit - fx[4]
			if t >= 0 and t < fx[3] then
				local p = easeOut(t / fx[3])
				local scale, alpha
				if fx[1] == "ring" then
					scale, alpha = 0.35 + 0.65 * p, 1 - p
				elseif p < 0.5 then
					scale, alpha = 0.3 + 1.2 * p, 1
				else
					scale, alpha = 0.8 + 0.2 * p, 2 - 2 * p
				end
				self:Put(fx[1], 2, 0, CX + ox, CY + oy, scale * fx[2], scale * fx[2], 0, alpha, fx[5], fx[6], fx[7])
			end
		end
	end
	play(rule.fx)
	if entering then
		play(rule.enterFx)
	end
end

-- Lays out the digits and the label along the tilted line, then hands each
-- piece to draw(name, offset along the line, is it the label).
local function layout(tier, count, draw)
	local type = ns.lettering[tier]
	local one = count == 1 and type.one
	local text = tostring(count)
	local total = 5 + (one or type.label)
	for i = 1, #text do
		total = total + type.digits[tonumber(text:sub(i, i))]
	end
	local at = 212 - total / 2 - CX
	for i = 1, #text do
		local digit = tonumber(text:sub(i, i))
		draw("n" .. tier .. "_" .. digit, at)
		at = at + type.digits[digit]
	end
	draw("l" .. tier .. (one and "one" or ""), at + 5, true)
	return type
end

local PASSES = { "a", "b", "c" } -- shadow, white edge, colour

function Counter:DrawNumber(tier, rule, hit, ox, oy)
	local scale = keys(hit, rule.slamTime, { { 0, rule.slam }, { 0.5, 0.9 }, { 0.75, 1.05 }, { 1, 1 } })
	local alpha = rule.slam > 1.5 and keys(hit, rule.slamTime, { { 0, 0 }, { 0.5, 1 }, { 1, 1 } }) or 1
	if self.count > 99 then
		scale = scale * 0.8
	end
	local tilt = rad(ns.lettering[tier].tilt)
	layout(tier, self.count, function(name, along)
		for sub, pass in ipairs(PASSES) do
			local art = ns.sprites[name .. pass]
			if art then
				self:Put(name .. pass, 3, sub, CX + (art[8] - CX + along * cos(tilt)) * scale + ox,
					CY + (art[9] - CY + along * sin(tilt)) * scale + oy, scale, scale, 0, alpha)
			end
		end
	end)
end

-- The lost number starts whole, then cracks: the top half stays and the
-- bottom half drops away.
function Counter:DrawBrokenNumber(hit, ox, oy)
	local size = self.count > 99 and 0.8 or 1
	local tilt = rad(ns.lettering[LOST].tilt)
	local ux = keys(hit, 0.52, { { 0, 3 }, { 0.35, 3 }, { 1, -3 } })
	local uy = keys(hit, 0.52, { { 0, 2 }, { 0.35, 2 }, { 1, -3 } })
	local lx = keys(hit, 0.52, { { 0, -3 }, { 0.35, -3 }, { 0.75, 6 }, { 1, 4 } })
	local ly = keys(hit, 0.52, { { 0, -4 }, { 0.35, -4 }, { 0.75, 13 }, { 1, 4 } })
	layout(LOST, self.count, function(name, along, isLabel)
		local px, py = along * cos(tilt), along * sin(tilt)
		local function piece(full, sub, dx, dy)
			local art = ns.sprites[full]
			self:Put(full, 3, sub, CX + (art[8] - CX + px) * size + dx + ox, CY + (art[9] - CY + py) * size + dy + oy, size, size, 0, 1)
		end
		for sub, pass in ipairs(PASSES) do
			if isLabel then
				piece(name .. pass, sub + 3, lx, ly)
			else
				piece(name .. pass .. "_up", sub, ux, uy)
				piece(name .. pass .. "_lo", sub + 3, lx, ly)
			end
		end
	end)
end

function Counter:DrawWord(tier, rule, age, ox, oy)
	local word = rule.word
	local t = age - word.delay
	local p = t <= 0 and 0 or t >= word.time and 1 or easeOut(t / word.time)
	local alpha = min(1, p / 0.7)
	local scale, back = 1, 0
	if p < 0.7 then
		scale, back = word.scale + (0.9 - word.scale) * p / 0.7, 1 - p / 0.7
	elseif p < 1 then
		scale = 0.9 + 0.1 * (p - 0.7) / 0.3
	end
	local dx, dy, turn = (word.x or 0) * back, (word.y or 0) * back, (word.turn or 0) * back
	if tier ~= 4 then
		local art = ns.sprites["word" .. tier]
		self:Put("word" .. tier, 4, 0, art[8] + dx + ox, art[9] + dy + oy, scale, scale, turn, alpha)
		return
	end
	-- Litany!!: every letter jumps on its own, one after another
	local first, last = ns.sprites.word4_0, ns.sprites.word4_7
	local mx, my = (first[8] + last[8]) / 2, (first[9] + last[9]) / 2
	for i = 0, 7 do
		local art = ns.sprites["word4_" .. i]
		local hop = ((age - i * 0.07) % 0.8) / 0.8
		hop = hop < 0.25 and sin(hop / 0.25 * math.pi / 2) or hop < 0.55 and cos((hop - 0.25) / 0.3 * math.pi / 2) or 0
		self:Put("word4_" .. i, 4, i, mx + (art[8] - mx) * scale + dx + ox, my + (art[9] - my) * scale + dy - 13 * hop + oy, scale, scale, -5 * hop, alpha)
	end
end
