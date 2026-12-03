--!strict
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")
local StairPricing = require("../src/shared/Core/StairPricing")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local function close(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

return {
	["level 0 costs the base cost"] = function()
		local cost = Pricing.upgradeCost(10, 1.63, 0)
		assert(close(BigNum.toNumber(cost), 10), BigNum.format(cost))
	end,

	["level n costs base x growth^n"] = function()
		for level = 0, 20 do
			local cost = BigNum.toNumber(Pricing.upgradeCost(40, 6.5, level))
			assert(close(cost, 40 * 6.5 ^ level), `level {level}: {cost}`)
		end
	end,

	["the formula is BigNum.pow rounded to 12 significant digits"] = function()
		for level = 0, 30 do
			local exact = BigNum.pow(BigNum.new(3200), 1.48, level)
			local cost = Pricing.upgradeCost(3200, 1.48, level)
			assert(cost.e == exact.e and math.abs(cost.m - exact.m) <= 6e-12, `level {level}`)
			local scaled = cost.m * 1e11
			assert(math.abs(scaled - math.floor(scaled + 0.5)) < 1e-3, `level {level}: {cost.m}`)
		end
	end,

	["a whole base comes back exactly"] = function()
		-- BigNum.pow alone gives 5.0000000000000009 for a base of 5
		for _, base in { 5, 10, 14, 18, 20, 40, 950, 3200, 3900 } do
			local cost = Pricing.upgradeCost(base, 1.35, 0)
			assert(BigNum.toNumber(cost) == base, `{base}: {cost.m}e{cost.e}`)
			assert(BigNum.cmp(cost, BigNum.new(base)) == 0, tostring(base))
		end
	end,

	["jetons prices are whole numbers, rounded up"] = function()
		for level = 0, 30 do
			local exact = 5 * 1.35 ^ level
			local price = Pricing.jetonsCost(5, 1.35, level)
			assert(price == math.floor(price), `level {level}: {price}`)
			assert(price >= exact - 1e-6 and price < exact + 1, `level {level}: {price}`)
		end
		assert(Pricing.jetonsCost(5, 1.35, 0) == 5)
		assert(Pricing.jetonsCost(5, 1.35, 1) == 7) -- 6.75
	end,

	["stair prices are StairPricing.cost of their flight rounded to a whole number, 3 digits"] = function()
		local Stairs = QuaisTuning.Stairs
		local first = 1
		for _, flight in Stairs.flights do
			for index = first, flight.to do
				-- the exact price: start x growth^(stairs since the flight's first)
				local exact = BigNum.toNumber(
					StairPricing.cost(index - first + 1, BigNum.new(flight.start), flight.growth)
				)
				local price = BigNum.toNumber(Pricing.stairCost(index, Stairs.flights))
				local whole = math.floor(price + 0.5)
				assert(
					math.abs(price - whole) < 1e-6 * whole and whole >= 1,
					`stair {index}: {price}`
				)
				-- at most 3 significant digits
				local unit = 10 ^ math.max(0, math.floor(math.log10(whole)) - 2)
				assert(whole % unit == 0, `stair {index}: {whole}`)
				-- the nearest such number to the exact price (or 1)
				assert(
					whole == 1 or math.abs(whole - exact) <= unit / 2 + 1e-6 * exact,
					`stair {index}`
				)
			end
			-- the first stair of a flight costs its start (rounded)
			local startPrice = BigNum.toNumber(Pricing.stairCost(first, Stairs.flights))
			assert(
				math.abs(startPrice - flight.start) <= 0.005 * flight.start + 1,
				`flight to {flight.to}: first stair {startPrice} for a start of {flight.start}`
			)
			first = flight.to + 1
		end
	end,

	["stair prices follow the flights of the user: 1..11 as before, 125 127 129 on the second"] = function()
		local flights = QuaisTuning.Stairs.flights
		local function at(n: number): number
			return BigNum.toNumber(Pricing.stairCost(n, flights))
		end
		-- the first flight is unchanged: start 10, growth 1.0832, up to 22
		assert(at(1) == 10 and at(2) == 11 and at(3) == 12, `{at(1)} {at(2)} {at(3)}`)
		assert(at(11) == 22, tostring(at(11)))
		-- the second flight starts at 125 and goes 127, 129... up to the den's
		-- landing, step 22 (the room E02 of the tower)
		assert(at(12) == 125 and at(13) == 127 and at(14) == 129, `{at(12)} {at(13)} {at(14)}`)
		assert(math.abs(at(22) - 147) <= 1, tostring(at(22)))
	end,

	["each flight's first stair costs more than the last of the flight before"] = function()
		local flights = QuaisTuning.Stairs.flights
		local previous = 0
		for _, flight in flights do
			if previous > 0 then
				local firstPrice = BigNum.toNumber(Pricing.stairCost(previous + 1, flights))
				local lastBefore = BigNum.toNumber(Pricing.stairCost(previous, flights))
				assert(
					firstPrice > lastBefore,
					`stair {previous + 1} ({firstPrice}) is not dearer than stair {previous} ({lastBefore})`
				)
			end
			previous = flight.to
		end
	end,

	["each flight's first stair costs more than the door of the room it leaves"] = function()
		local flights = QuaisTuning.Stairs.flights
		local leaves = { "registre", "den", "caisses", "arbre", "titres" }
		for i, room in leaves do
			local door = (QuaisTuning.Doors :: any)[room] :: number
			local first = flights[i].to + 1
			local price = BigNum.toNumber(Pricing.stairCost(first, flights))
			assert(
				price > door,
				`stair {first} ({price}) is not dearer than the {room} door ({door})`
			)
		end
	end,

	["the flights end on the landings of the rooms, in order, the last on the total"] = function()
		local Stairs = QuaisTuning.Stairs
		local order = { "registre", "den", "caisses", "arbre", "titres", "boss" }
		assert(#Stairs.flights == #order)
		for i, room in order do
			assert(
				Stairs.flights[i].to == (Stairs.roomSteps :: any)[room],
				`flight {i} ends at {Stairs.flights[i].to}, not at the {room} landing`
			)
			assert(Stairs.flights[i].start > 0 and Stairs.flights[i].growth >= 1, `flight {i}`)
		end
		assert(Stairs.flights[#Stairs.flights].to == Stairs.total)
	end,

	["stair prices round half up to 3 digits and never fall below 1"] = function()
		local function at(base: number): number
			return BigNum.toNumber(Pricing.flightStairCost(1, base, 2))
		end
		assert(at(0.2) == 1 and at(1.4) == 1 and at(1.5) == 2)
		assert(at(23.4) == 23 and at(123.4) == 123 and at(1234) == 1230 and at(1235) == 1240)
		assert(math.abs(at(98765) - 98800) < 1e-6)
		for _, base in { 0, -5, 0 / 0 } do
			local cost = Pricing.flightStairCost(3, base, 2)
			assert(BigNum.toNumber(cost) == 1, tostring(base))
		end
	end,

	["negative, NaN and infinite levels count as level 0"] = function()
		for _, level in { -1, -1e9, 0 / 0, math.huge, -math.huge } do
			local cost = Pricing.upgradeCost(20, 3.1, level)
			assert(close(BigNum.toNumber(cost), 20), tostring(level))
		end
	end,

	["fractional levels are floored"] = function()
		local cost = Pricing.upgradeCost(20, 3.1, 2.9)
		assert(close(BigNum.toNumber(cost), 20 * 3.1 ^ 2))
	end,

	["a price is never negative"] = function()
		for _, base in { 0, -5, 0 / 0 } do
			local cost = Pricing.upgradeCost(base, 2, 3)
			assert(cost.m >= 0 and cost.m == cost.m, tostring(base))
		end
	end,

	["huge levels stay finite BigNums"] = function()
		local cost = Pricing.upgradeCost(10, 1.63, 5000)
		assert(cost.m >= 1 and cost.m < 10 and cost.e > 300)
	end,
}
