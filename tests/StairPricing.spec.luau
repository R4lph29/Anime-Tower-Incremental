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

	["affordableCount stops exactly at the money"] = function()
		local base = BigNum.new(10)
		local money = BigNum.new(100)
		local n = StairPricing.affordableCount(money, 1, base, 1.15)
		assert(n >= 0)
		assert(
			BigNum.gte(money, StairPricing.cost(1 + n, base, 1.15)),
			"stair 1+n must be affordable"
		)
		assert(
			not BigNum.gte(money, StairPricing.cost(2 + n, base, 1.15)),
			"stair 2+n must not be affordable"
		)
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
