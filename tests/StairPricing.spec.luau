--!strict
local BigNum = require("../src/shared/Core/BigNum")
local StairPricing = require("../src/shared/Core/StairPricing")

return {
	["stair cost grows with index"] = function()
		local a = StairPricing.cost(1, BigNum.new(10), 1.15)
		local b = StairPricing.cost(2, BigNum.new(10), 1.15)
		assert(BigNum.gte(b, a) and not BigNum.gte(a, b), "price must grow")
	end,

	["first stair costs the base"] = function()
		local c = StairPricing.cost(1, BigNum.new(10), 1.15)
		assert(BigNum.cmp(c, BigNum.new(10)) == 0, "cost(1) must equal base")
	end,

	["affordableCount adds each stair's price in turn"] = function()
		local base = BigNum.new(10)
		local exact = BigNum.add(StairPricing.cost(2, base, 1.15), StairPricing.cost(3, base, 1.15))
		assert(
			StairPricing.affordableCount(exact, 1, base, 1.15) == 2,
			"exact money pays two stairs"
		)
		local short = BigNum.sub(exact, BigNum.new(1))
		assert(
			StairPricing.affordableCount(short, 1, base, 1.15) == 1,
			"one unit less pays one stair"
		)
	end,

	["affordableCount is zero with no money"] = function()
		assert(StairPricing.affordableCount(BigNum.new(0), 1, BigNum.new(10), 1.15) == 0)
	end,

	["affordableCount is zero when nothing is affordable"] = function()
		assert(StairPricing.affordableCount(BigNum.new(1), 1, BigNum.new(10), 1.15) == 0)
	end,

	["affordableCount is bounded"] = function()
		local n =
			StairPricing.affordableCount(BigNum.fromParts(1, 100000), 1, BigNum.new(10), 1.0001)
		assert(n <= 10000, "must stop at the upper bound")
	end,
}
