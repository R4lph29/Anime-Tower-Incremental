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

	["stair prices are StairPricing.cost rounded"] = function()
		local Stairs = QuaisTuning.Stairs
		for index = 1, Stairs.total do
			local exact = StairPricing.cost(index, BigNum.new(Stairs.base), Stairs.growth)
			local cost = Pricing.stairCost(index, Stairs.base, Stairs.growth)
			assert(cost.e == exact.e and math.abs(cost.m - exact.m) <= 6e-12, `stair {index}`)
		end
		assert(BigNum.toNumber(Pricing.stairCost(1, Stairs.base, Stairs.growth)) == Stairs.base)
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
