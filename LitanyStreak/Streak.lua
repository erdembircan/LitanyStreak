-- Streak rules. No drawing here.
--   * Only heals cast in combat count.
--@do-not-package@
--     Debug mode also counts them out of combat, as practice: those streaks are
--     never checked against the highest one.
--@end-do-not-package@
--   * The first heal starts at 0; each heal that differs from the last adds 1.
--   * The same heal twice breaks the streak.
--   * A broken streak, or one still alive when combat ends, is checked against
--     the highest one.
local _, ns = ...

local Streak = { count = 0, last = nil, active = false, practice = false }
ns.Streak = Streak

local ECHO = 0.5 -- seconds; the shortest global cooldown is longer
local TIER_START = { [0] = 0, 3, 6, 10, 15 }

function ns.TierOf(count)
	for tier = 4, 1, -1 do
		if count >= TIER_START[tier] then
			return tier
		end
	end
	return 0
end

local function checkRecord(count)
	local db = ns.db
	if not Streak.practice and count > db.best then
		local previous = db.best
		db.best = count
		db.bestDate = date("%d.%m.%Y")
		ns.OnNewRecord(count, previous)
	end
end

function Streak:EnterCombat(practice)
	self.active, self.count, self.last, self.practice = true, 0, nil, practice or false
end

function Streak:LeaveCombat()
	if not self.active then
		return
	end
	local count = self.count
	self.active, self.count, self.last = false, 0, nil
	checkRecord(count)
	ns.OnCombatEnd()
end

function Streak:Heal(name)
	if not self.active then
		return
	end
	-- One cast can report twice, once for a hidden follow-up spell of the same
	-- name. No real second cast fits inside this window.
	local now = GetTime()
	local echo = self.last == name and now - self.lastAt < ECHO
	self.lastAt = now
	if echo then
		return
	end
	if self.last ~= name then
		self.count = self.last and self.count + 1 or 0
		self.last = name
		ns.OnStreak(self.count)
	elseif self.count > 0 then
		local lost = self.count
		self.count = 0
		ns.OnBreak(lost)
		checkRecord(lost)
	end
end
