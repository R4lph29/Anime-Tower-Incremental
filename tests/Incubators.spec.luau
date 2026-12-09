--!strict
local Incubators = require("../src/shared/Core/Incubators")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")

local Tuning = Zone2Tuning.Incubators

-- A seeded stub: NextNumber returns the given values in turn, then the last.
local function rng(values: { number }): any
	local i = 0
	return {
		NextNumber = function()
			i += 1
			return values[math.min(i, #values)]
		end,
	}
end

-- tick takes at most 1 s a call (the game ticks every frame): spin in steps
local function spin(s: Incubators.State, seconds: number, r: any, extra: Incubators.Extra?)
	for _ = 1, seconds do
		Incubators.tick(s, 1, r, extra)
	end
end

-- a room whose first machine has been collected once, so it spins like the rest
local function opened(): Incubators.State
	local s = Incubators.new()
	Incubators.openRoom(s, rng({ 0 }))
	Incubators.collect(s, 1)
	s.relics = 0
	return s
end

return {
	["the numbers are the economy session's: 6 incubators, 15 s, five prices"] = function()
		assert(Incubators.COUNT == 6 and Incubators.SPIN_TIME == 15)
		assert(#Incubators.BUY_COST == Incubators.COUNT - 1)
		assert(Incubators.BUY_COST[1] == 6 and Incubators.BUY_COST[5] == 350000)
	end,

	["the door opens the first incubator, ready at once, and only once"] = function()
		local s = Incubators.new()
		assert(s.unlocked == 0)
		Incubators.openRoom(s, rng({ 0.99 }))
		Incubators.openRoom(s, rng({ 0 }))
		assert(s.unlocked == 1 and s.machines[1].phase == "ready")
		assert(s.machines[1].result == 5, "the first draw stays")
	end,

	["the first plate pays at the second the room opens"] = function()
		local s = Incubators.new()
		Incubators.openRoom(s, rng({ 0 }))
		local ok, _, paid = Incubators.collect(s, 1)
		assert(ok and paid == 1 and s.relics == 1)
		assert(s.machines[1].phase == "spinning")
	end,

	["nothing can be bought before the door"] = function()
		local ok, why = Incubators.buy(Incubators.new())
		assert(not ok and why == "not_unlocked")
	end,

	["buying refuses without the relics and keeps them"] = function()
		local s = opened()
		s.relics = Incubators.BUY_COST[1] - 1
		local ok, why = Incubators.buy(s)
		assert(not ok and why == "not_enough_relics")
		assert(s.unlocked == 1 and s.relics == Incubators.BUY_COST[1] - 1)
	end,

	["six incubators in order, each at its price, then all owned"] = function()
		local s = opened()
		s.relics = 1e9
		for n = 2, Incubators.COUNT do
			local before = s.relics
			assert(Incubators.buy(s), "buy " .. n)
			assert(s.unlocked == n)
			assert(before - s.relics == Incubators.BUY_COST[n - 1])
			assert(s.machines[n].phase == "spinning")
		end
		local ok, why = Incubators.buy(s)
		assert(not ok and why == "all_owned")
	end,

	["each price is clearly more than the last"] = function()
		for i = 2, #Incubators.BUY_COST do
			assert(Incubators.BUY_COST[i] >= Incubators.BUY_COST[i - 1] * 5)
		end
	end,

	["the tornado lasts 15 seconds, then reveals a ready machine"] = function()
		local s = opened()
		local r = rng({ 0.1 })
		spin(s, 14, r)
		assert(s.machines[1].phase == "spinning")
		spin(s, 1, r)
		assert(s.machines[1].phase == "ready")
	end,

	["the reveal is 1, 2 or 5 relics by the odds (70, 25, 5)"] = function()
		assert(Incubators.roll(rng({ 0 })) == 1)
		assert(Incubators.roll(rng({ 0.69 })) == 1)
		assert(Incubators.roll(rng({ 0.70 })) == 2)
		assert(Incubators.roll(rng({ 0.94 })) == 2)
		assert(Incubators.roll(rng({ 0.95 })) == 5)
		assert(Incubators.roll(rng({ 0.999 })) == 5)
	end,

	["a ready machine waits: its result does not change while it waits"] = function()
		local s = opened()
		spin(s, 15, rng({ 0.99 }))
		assert(s.machines[1].result == 5)
		spin(s, 100, rng({ 0 }))
		assert(s.machines[1].result == 5 and s.machines[1].phase == "ready")
	end,

	["collecting pays the relics and starts the machine again"] = function()
		local s = opened()
		spin(s, 15, rng({ 0.8 }))
		local ok, _, paid = Incubators.collect(s, 1)
		assert(ok and paid == 2)
		assert(s.relics == 2)
		assert(s.machines[1].phase == "spinning" and s.machines[1].clock == 0)
	end,

	["collecting a machine that is still spinning is refused"] = function()
		local s = opened()
		local ok, why = Incubators.collect(s, 1)
		assert(not ok and why == "not_ready")
		assert(s.relics == 0)
	end,

	["an incubator not owned, or a broken index, is refused"] = function()
		local s = opened()
		assert(select(2, Incubators.collect(s, 2)) == "bad_index")
		assert(select(2, Incubators.collect(s, 0 / 0)) == "bad_index")
		assert(select(2, Incubators.collect(s, -1)) == "bad_index")
	end,

	["value upgrade multiplies: x1.25 a level, x800 at 30"] = function()
		local s = opened()
		s.relics = 1e9
		assert(Incubators.relicValue(s) == 1)
		assert(Incubators.upgrade(s, "value"))
		assert(math.abs(Incubators.relicValue(s) - 1.25) < 1e-12)
		s.levels.value = 30
		assert(math.abs(Incubators.relicValue(s) - 1.25 ^ 30) < 1e-6)
		assert(Incubators.relicValue(s) > 800)
		spin(s, 15, rng({ 0.99 }))
		local _, _, paid = Incubators.collect(s, 1)
		assert(paid == 5 * Incubators.relicValue(s))
	end,

	["speed upgrade: +15% a level, 15 s down to 6 s at level 10"] = function()
		local s = opened()
		assert(Incubators.spinTime(s) == 15)
		s.levels.speed = 1
		assert(math.abs(Incubators.spinTime(s) - 15 / 1.15) < 1e-12)
		s.levels.speed = 10
		assert(math.abs(Incubators.spinTime(s) - 6) < 1e-12)
	end,

	["money upgrade multiplies: x1.26 a level, about x1000 at 30"] = function()
		local s = opened()
		assert(Incubators.moneyMultiplier(s) == 1)
		s.relics = 1e9
		Incubators.upgrade(s, "money")
		assert(math.abs(Incubators.moneyMultiplier(s) - 1.26) < 1e-12)
		s.levels.money = 30
		assert(Incubators.moneyMultiplier(s) > 1000)
	end,

	["first level prices are the base costs 3, 15 and 8"] = function()
		local s = opened()
		assert(Incubators.upgradeCost(s, "value") == 3)
		assert(Incubators.upgradeCost(s, "speed") == 15)
		assert(Incubators.upgradeCost(s, "money") == 8)
	end,

	["an upgrade stops at its cap, and refuses without relics"] = function()
		local s = opened()
		s.levels.value = Incubators.UPGRADES.value.maxLevel
		s.relics = 1e12
		local ok, why = Incubators.upgrade(s, "value")
		assert(not ok and why == "max_level")
		assert(Incubators.upgradeCost(s, "value") == nil)
		s.relics = 0
		ok, why = Incubators.upgrade(s, "speed")
		assert(not ok and why == "not_enough_relics")
	end,

	["every upgrade stops at its own number of levels"] = function()
		assert(
			Tuning.value.maxLevel == 30
				and Tuning.money.maxLevel == 30
				and Tuning.speed.maxLevel == 10
		)
	end,

	["upgrade prices grow with the level"] = function()
		local s = opened()
		s.relics = 1e12
		for _, key in { "value", "speed", "money" } :: { any } do
			local first = Incubators.upgradeCost(s, key) :: number
			Incubators.upgrade(s, key)
			local second = Incubators.upgradeCost(s, key) :: number
			assert(second > first, key)
		end
	end,

	["extra multipliers (tree, merchant, chests) scale relics and speed"] = function()
		local s = opened()
		local extra: Incubators.Extra = { relics = 3, spin = 2 }
		assert(Incubators.relicValue(s, extra) == 3)
		assert(Incubators.spinTime(s, extra) == 7.5)
		local r = rng({ 0 })
		spin(s, 7, r, extra)
		assert(s.machines[1].phase == "spinning")
		spin(s, 1, r, extra)
		assert(s.machines[1].phase == "ready")
		local _, _, paid = Incubators.collect(s, 1, extra)
		assert(paid == 3)
	end,

	["a broken extra reads as 1"] = function()
		local s = opened()
		for _, bad in { 0 / 0, 0, -2, math.huge } do
			local extra: any = { relics = bad, spin = bad }
			assert(Incubators.relicValue(s, extra) == 1 and Incubators.spinTime(s, extra) == 15)
		end
	end,

	["a bad time step is ignored"] = function()
		local s = opened()
		Incubators.tick(s, 0 / 0, rng({ 0 }))
		Incubators.tick(s, -5, rng({ 0 }))
		assert(s.machines[1].clock == 0)
	end,
}
