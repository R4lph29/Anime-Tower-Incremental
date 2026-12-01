--!strict
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")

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

	["the formula is the BigNum one the simulator always used"] = function()
		for level = 0, 30 do
			local expected = BigNum.pow(BigNum.new(3200), 1.48, level)
			local cost = Pricing.upgradeCost(3200, 1.48, level)
			assert(cost.m == expected.m and cost.e == expected.e, `level {level}`)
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
