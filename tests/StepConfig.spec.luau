--!strict
-- StepConfig is what the Studio stair script reads; DoorConfig the door of the
-- first landing. The price a step shows must be the price the Quais charge.
local StepConfig = require("../src/shared/Config/StepConfig")
local DoorConfig = require("../src/shared/Config/DoorConfig")
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local Stairs = QuaisTuning.Stairs

local function charged(n: number): number
	return BigNum.toNumber(Pricing.stairCost(n, Stairs.base, Stairs.growth))
end

return {
	["price(n) is exactly the stair price the Quais charge"] = function()
		for _, n in { 1, 10, 11, 170 } do
			assert(
				StepConfig.price(n) == charged(n),
				`step {n}: {StepConfig.price(n)} vs {charged(n)}`
			)
		end
	end,

	["price(n) is a finite positive number for every step of the tower"] = function()
		for n = 1, Stairs.total do
			local p = StepConfig.price(n)
			assert(type(p) == "number", `step {n}`)
			assert(p == p and p > 0 and p < math.huge, `step {n}: {p}`)
		end
	end,

	["price(n) never decreases from one step to the next"] = function()
		for n = 2, Stairs.total do
			assert(StepConfig.price(n) >= StepConfig.price(n - 1), `step {n}`)
		end
	end,

	["format keeps the Studio behaviour"] = function()
		assert(StepConfig.format(0) == "$0")
		assert(StepConfig.format(999) == "$999")
		assert(StepConfig.format(14.7) == "$14")
		assert(StepConfig.format(1000) == "$1K")
		assert(StepConfig.format(1500) == "$1.5K")
		assert(StepConfig.format(123456) == "$123K")
		assert(StepConfig.format(2.5e6) == "$2.5M")
		assert(StepConfig.format(1e9) == "$1B")
	end,

	["DoorConfig is the Studio copy"] = function()
		assert(DoorConfig.Price == 100)
		assert(DoorConfig.StepsNeeded == 10)
	end,
}
