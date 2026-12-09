--!strict
-- The zone 2 simulator (tools/sim_zone2) on the numbers of Zone2Tuning: the
-- pacing of docs/economy-loops.md (section 5.3) holds on every seed.
local Zone2Sim = require("../tools/sim_zone2/simulate")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local BigNum = require("../src/shared/Core/BigNum")
local Pricing = require("../src/shared/Core/Pricing")

local SEEDS = 10
local ROOMS = { "sables", "incubateurs", "marchand", "profonds", "speciales", "boss" }
-- planned arrival of each room, minutes (docs/economy-loops.md, 5.3)
local PLAN =
	{ sables = 6, incubateurs = 14, marchand = 28, profonds = 44, speciales = 55, boss = 66 }

local cached: { any }? = nil
local function runs(): { any }
	if cached == nil then
		local out = {}
		for seed = 0, SEEDS - 1 do
			table.insert(out, Zone2Sim.run({ seed = seed }))
		end
		cached = out
	end
	return cached :: { any }
end

local function median(xs: { number }): number
	local sorted = table.clone(xs)
	table.sort(sorted)
	return sorted[math.ceil(#sorted / 2)]
end

local function flightOf(index: number): (number, number)
	-- first and last stair of flight `index`
	local flights = Zone2Tuning.Stairs.flights
	local first = if index == 1 then Zone2Tuning.Stairs.first else flights[index - 1].to + 1
	return first, flights[index].to
end

return {
	["the boss 2 hp in the config matches the simulator (rule 18b)"] = function()
		local r = Zone2Sim.run({ seed = 1 })
		local hp = Zone2Tuning.Boss.hp
		assert(math.abs(hp - r.bossHp) / r.bossHp < 0.01, `config {hp}, sim {r.bossHp}`)
	end,

	["the same seed plays the same run"] = function()
		local a = Zone2Sim.run({ seed = 3 })
		local b = Zone2Sim.run({ seed = 3 })
		assert(a.minutes == b.minutes, `{a.minutes} ~= {b.minutes}`)
		assert(#a.purchases == #b.purchases, "purchases differ")
		assert(a.moneyAtEnd == b.moneyAtEnd, "money differs")
	end,

	["every seed beats the boss on its first fight, in 50 to 80 minutes"] = function()
		for seed, r in runs() do
			assert(r.bossWon, `seed {seed - 1}: boss not beaten`)
			assert(r.bossAttempts == 1, `seed {seed - 1}: {r.bossAttempts} fights`)
			assert(r.minutes >= 50 and r.minutes <= 80, `seed {seed - 1}: {r.minutes} min`)
		end
	end,

	["the rooms open in order, each within 3 minutes of the plan (median)"] = function()
		for seed, r in runs() do
			local last = 0
			for _, room in ROOMS do
				local at = r.timeline[room]
				assert(at ~= nil and at >= last, `seed {seed - 1}: {room} out of order`)
				last = at
			end
		end
		for _, room in ROOMS do
			local at = {}
			for _, r in runs() do
				table.insert(at, r.timeline[room])
			end
			local m = median(at)
			assert(math.abs(m - PLAN[room]) <= 3, `{room}: median {m} min, plan {PLAN[room]}`)
		end
	end,

	["the boss takes 10 to 30 hits of the income at its door"] = function()
		for seed, r in runs() do
			local hits = r.bossHp / r.bossIncome
			assert(hits >= 10 and hits <= 30, `seed {seed - 1}: {hits} hits`)
		end
	end,

	["the first stair is zone 1's last x 10"] = function()
		local last = BigNum.toNumber(Pricing.stairCost(88, QuaisTuning.Stairs.flights))
		local first = Zone2Tuning.Stairs.flights[1].start
		assert(math.abs(first - last * 10) <= last * 10 * 0.01, `{first} vs {last * 10}`)
	end,

	["each flight starts above the last stair and the door before it"] = function()
		local flights = Zone2Tuning.Stairs.flights
		for i = 2, #flights do
			local first, last = flightOf(i - 1)
			local before = flights[i - 1]
			local lastStair = BigNum.toNumber(
				Pricing.flightStairCost(last - first + 1, before.start, before.growth)
			)
			local door = (Zone2Tuning.Doors :: any)[ROOMS[i - 1]]
			assert(
				flights[i].start >= lastStair,
				`flight {i}: start {flights[i].start} < last stair {lastStair}`
			)
			assert(flights[i].start >= door, `flight {i}: start {flights[i].start} < door {door}`)
		end
	end,

	["rebirth 2 costs stair 177 and is paid within 15 s of the boss"] = function()
		local price = Zone2Sim.nextStairPrice()
		assert(
			Zone2Tuning.Rebirth.price == price,
			`Rebirth.price {Zone2Tuning.Rebirth.price} ~= stair 177 {price}`
		)
		for seed, r in runs() do
			local wait = math.max(0, (price - r.moneyAtEnd) / r.bossIncome)
			assert(wait <= 15, `seed {seed - 1}: {wait} s after the boss`)
		end
	end,

	["a chest hit pays 5 % to 15 % of the income when its room opens (rule 83)"] = function()
		for _, room in { "sables", "profonds" } do
			local def = if room == "sables" then Zone2Tuning.Sables else Zone2Tuning.Profonds
			local at = {}
			for _, r in runs() do
				table.insert(at, r.incomeAt[room])
			end
			local share = def.moneyPerStrike / def.strikeInterval / median(at)
			assert(share >= 0.05 and share <= 0.15, `{room}: {share}`)
		end
	end,

	["the incubators keep levels for the returns: nothing at MAX in the first pass"] = function()
		local inc = Zone2Tuning.Incubators
		for seed, r in runs() do
			local levels = r.state.incub
			assert(levels.value < inc.value.maxLevel, `seed {seed - 1}: value at MAX`)
			assert(levels.speed < inc.speed.maxLevel, `seed {seed - 1}: speed at MAX`)
			assert(levels.money < inc.money.maxLevel, `seed {seed - 1}: money at MAX`)
		end
	end,

	["the first incubator pays at once: relics before the first minute in the room"] = function()
		local r = runs()[1]
		local opened = r.timeline.incubateurs * 60
		local first = math.huge
		for _, p in r.purchases do
			if p.currency == "reliques" then
				first = math.min(first, p.t)
			end
		end
		assert(
			first - opened <= 60,
			`first relics purchase {first - opened} s after the room opened`
		)
	end,

	["without the rebirth the first room is at least 5 times later"] = function()
		local without = Zone2Sim.run({ seed = 0, rebirths = 0 })
		local with = runs()[1]
		local ratio = without.timeline.sables / with.timeline.sables
		assert(ratio >= 5, `ratio {ratio}`)
	end,
}
