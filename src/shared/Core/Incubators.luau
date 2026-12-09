--!strict
-- Zone 2, the incubators (docs/reference/zone2-incubators, owner 2026-12-08):
-- six incubators in one room. The first is unlocked by the room's door, the
-- next five are bought one by one with relics. An incubator spins a sand
-- tornado for SPIN_TIME seconds, then reveals one item worth 1, 2 or 5
-- relics. The player walks onto its round red plate to collect the relics,
-- which starts the incubator again. Three upgrades, paid in relics, raise the
-- value of a relic, the spin speed and the money multiplier.
--
-- Pure rules, no Roblox service. Every number is Zone2Tuning.Incubators (a
-- draft of the Economy session, docs/economy-loops.md section 6). The room's
-- theme and name are not fixed yet: nothing here names the room.
-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../Config/Zone2Tuning")

local Tuning = Zone2Tuning.Incubators

-- Anything with NextNumber(): a Roblox `Random`, or a seeded stub in tests.
export type Rng = { NextNumber: (self: any) -> number }

export type Machine = {
	phase: "spinning" | "ready",
	clock: number, -- seconds spun so far
	result: number, -- relics the machine holds, drawn when it starts
}

export type State = {
	unlocked: number, -- incubators owned, 0..COUNT
	relics: number,
	machines: { Machine }, -- index = incubator number, 1..COUNT
	levels: { value: number, speed: number, money: number },
}

export type Reason =
	"not_unlocked"
	| "all_owned"
	| "not_enough_relics"
	| "max_level"
	| "not_ready"
	| "bad_index"

local Incubators = {}

Incubators.COUNT = Tuning.count
Incubators.SPIN_TIME = Tuning.spinTime -- seconds of tornado at speed level 0
Incubators.ITEMS = Tuning.items -- { relics, weight } of the reveal
Incubators.BUY_COST = Tuning.buyCost -- incubators 2..COUNT, in relics
Incubators.UPGRADES =
	table.freeze({ value = Tuning.value, speed = Tuning.speed, money = Tuning.money })

export type Key = "value" | "speed" | "money"

-- Multipliers that come from elsewhere (the second tree, the merchant, the
-- chest items): relics (x the relics a reveal gives) and spin (x the speed).
-- Missing or broken reads as 1.
export type Extra = { relics: number?, spin: number? }

local function factor(value: any): number
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 1
	end
	return value
end

local function clampInt(n: any, low: number, high: number): number
	if type(n) ~= "number" or n ~= n then
		return low
	end
	return math.clamp(math.floor(n), low, high)
end

local function machine(): Machine
	return { phase = "spinning", clock = 0, result = 0 }
end

--- A new room: nothing owned, no relics, every upgrade at 0. The incubators
--- not yet unlocked hold no machine.
function Incubators.new(): State
	return {
		unlocked = 0,
		relics = 0,
		machines = {},
		levels = { value = 0, speed = 0, money = 0 },
	}
end

--- Relics one reveal gives, before the multipliers.
function Incubators.roll(rng: Rng): number
	local total = 0
	for _, item in Incubators.ITEMS do
		total += item.weight
	end
	local roll = rng:NextNumber() * total
	for _, item in Incubators.ITEMS do
		roll -= item.weight
		if roll < 0 then
			return item.relics
		end
	end
	return Incubators.ITEMS[#Incubators.ITEMS].relics
end

--- Called when the room's door is bought: the first incubator comes with it,
--- and with Tuning.firstReady it already holds its item, so the first plate
--- pays at once (rules 23 and 35). Idempotent: a second call changes nothing.
function Incubators.openRoom(s: State, rng: Rng)
	if s.unlocked == 0 then
		s.unlocked = 1
		local m = machine()
		if Tuning.firstReady then
			m.phase = "ready"
			m.result = Incubators.roll(rng)
		end
		s.machines[1] = m
	end
end

--- Price of the next incubator (the (unlocked)th purchase), or nil when all
--- are owned.
function Incubators.buyCost(s: State): number?
	if s.unlocked >= Incubators.COUNT then
		return nil
	end
	-- the first comes with the door; purchases 2.. use BUY_COST[1..]
	return Incubators.BUY_COST[s.unlocked]
end

--- Buys the next incubator with relics. It starts spinning at once.
function Incubators.buy(s: State): (boolean, Reason?)
	if s.unlocked == 0 then
		return false, "not_unlocked"
	end
	local cost = Incubators.buyCost(s)
	if cost == nil then
		return false, "all_owned"
	end
	if s.relics < cost then
		return false, "not_enough_relics"
	end
	s.relics -= cost
	s.unlocked += 1
	s.machines[s.unlocked] = machine()
	return true
end

--- Cost of the next level of an upgrade, baseCost x costGrowth^level (the
--- first level costs baseCost); nil at its cap.
function Incubators.upgradeCost(s: State, key: Key): number?
	local cfg = Incubators.UPGRADES[key]
	local level = s.levels[key]
	if level >= cfg.maxLevel then
		return nil
	end
	return math.floor(cfg.baseCost * cfg.costGrowth ^ level + 0.5)
end

--- Buys one level of an upgrade with relics.
function Incubators.upgrade(s: State, key: Key): (boolean, Reason?)
	local cost = Incubators.upgradeCost(s, key)
	if cost == nil then
		return false, "max_level"
	end
	if s.relics < cost then
		return false, "not_enough_relics"
	end
	s.relics -= cost
	s.levels[key] += 1
	return true
end

--- Spin time of one reveal: SPIN_TIME / (1 + step x speed level), divided by
--- any extra spin multiplier.
function Incubators.spinTime(s: State, extra: Extra?): number
	local cfg = Incubators.UPGRADES.speed
	local spin = if extra then factor(extra.spin) else 1
	return Incubators.SPIN_TIME / ((1 + cfg.step * s.levels.speed) * spin)
end

--- What each relic of a reveal is worth: growth^level of the value upgrade,
--- times any extra relics multiplier (second tree, merchant, chest items).
function Incubators.relicValue(s: State, extra: Extra?): number
	local more = if extra then factor(extra.relics) else 1
	return Incubators.UPGRADES.value.growth ^ s.levels.value * more
end

--- Money multiplier the money upgrade gives: growth^level (applies to money,
--- not to relics).
function Incubators.moneyMultiplier(s: State): number
	return Incubators.UPGRADES.money.growth ^ s.levels.money
end

--- Advances every owned incubator by dt seconds (clamped to 0..1, NaN = 0).
--- A spinning incubator that reaches its spin time holds its result. Ready
--- ones wait for the plate: nothing ticks them.
function Incubators.tick(s: State, dt: number, rng: Rng, extra: Extra?)
	local step = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, 1) else 0
	if step <= 0 then
		return
	end
	local spin = Incubators.spinTime(s, extra)
	for i = 1, s.unlocked do
		local m = s.machines[i]
		if m.phase == "spinning" then
			m.clock += step
			if m.clock >= spin then
				m.phase = "ready"
				m.result = Incubators.roll(rng)
			end
		end
	end
end

--- The player steps on the plate of incubator `index`. A ready one pays its
--- relics (x relicValue) and starts spinning again. Returns the relics paid.
function Incubators.collect(s: State, index: any, extra: Extra?): (boolean, Reason?, number?)
	local i = clampInt(index, 0, Incubators.COUNT)
	if i < 1 or i > s.unlocked then
		return false, "bad_index"
	end
	local m = s.machines[i]
	if m.phase ~= "ready" then
		return false, "not_ready"
	end
	local paid = m.result * Incubators.relicValue(s, extra)
	s.relics += paid
	s.machines[i] = machine()
	return true, nil, paid
end

return Incubators
