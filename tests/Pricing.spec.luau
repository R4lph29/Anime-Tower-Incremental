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

	["stair prices are StairPricing.cost rounded to a whole number, 3 digits"] = function()
		local Stairs = QuaisTuning.Stairs
		for index = 1, Stairs.total do
			local exact =
				BigNum.toNumber(StairPricing.cost(index, BigNum.new(Stairs.base), Stairs.growth))
			local price = BigNum.toNumber(Pricing.stairCost(index, Stairs.base, Stairs.growth))
			local whole = math.floor(price + 0.5)
			assert(math.abs(price - whole) < 1e-6 * whole and whole >= 1, `stair {index}: {price}`)
			-- at most 3 significant digits
			local unit = 10 ^ math.max(0, math.floor(math.log10(whole)) - 2)
			assert(whole % unit == 0, `stair {index}: {whole}`)
			-- the nearest such number to the exact price (or 1)
			assert(
				whole == 1 or math.abs(whole - exact) <= unit / 2 + 1e-6 * exact,
				`stair {index}`
			)
		end
		assert(
			BigNum.toNumber(Pricing.stairCost(1, Stairs.base, Stairs.growth))
				== math.max(1, math.floor(Stairs.base + 0.5))
		)
	end,

	["stair prices round half up to 3 digits and never fall below 1"] = function()
		local function at(base: number): number
			return BigNum.toNumber(Pricing.stairCost(1, base, 2))
		end
		assert(at(0.2) == 1 and at(1.4) == 1 and at(1.5) == 2)
		assert(at(23.4) == 23 and at(123.4) == 123 and at(1234) == 1230 and at(1235) == 1240)
		assert(math.abs(at(98765) - 98800) < 1e-6)
		for _, base in { 0, -5, 0 / 0 } do
			local cost = Pricing.stairCost(3, base, 2)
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
