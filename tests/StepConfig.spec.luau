--!strict
-- StepConfig is what the Studio stair script reads; DoorConfig the door of the
-- first landing. The price a step shows must be the price the Quais charge.
local StepConfig = require("../src/shared/Config/StepConfig")
local DoorConfig = require("../src/shared/Config/DoorConfig")
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local HelionSands = require("../src/shared/Core/HelionSands")

local Stairs = QuaisTuning.Stairs

-- the price the Quais charge, as the whole number it is (BigNum keeps m x 10^e,
-- which can sit a float epsilon away from the integer)
local function charged(n: number): number
	return math.floor(BigNum.toNumber(Pricing.stairCost(n, Stairs.flights)) + 0.5)
end

return {
	["price(n) is exactly the stair price the Quais charge"] = function()
		for _, n in { 1, 10, 11, 88 } do
			assert(
				StepConfig.price(n) == charged(n),
				`step {n}: {StepConfig.price(n)} vs {charged(n)}`
			)
		end
		-- zone 2's steps: its own flights (HelionSands.stairCost)
		for _, n in { 89, 99, 100, 170, 176 } do
			local zone2 = math.floor(BigNum.toNumber(HelionSands.stairCost(n)) + 0.5)
			assert(StepConfig.price(n) == zone2, `step {n}: {StepConfig.price(n)} vs {zone2}`)
		end
	end,

	["price(n) gives 125, 127, 129 on the first stairs above the registre landing"] = function()
		assert(StepConfig.price(12) == 125 and StepConfig.price(13) == 127)
		assert(StepConfig.price(14) == 129, tostring(StepConfig.price(14)))
		-- and 1..11 cost what they cost before the flights
		local before = { 10, 11, 12, 13, 14, 15, 16, 17, 19, 21, 22 }
		for n, price in before do
			assert(StepConfig.price(n) == price, `step {n}: {StepConfig.price(n)} not {price}`)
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

	["price(n) is a whole number >= 1, exactly what buyStair removes"] = function()
		for n = 1, Stairs.total do
			local p = StepConfig.price(n)
			assert(p >= 1 and p == math.floor(p), `step {n}: {p}`)
			-- an exact balance of p buys step n and leaves nothing...
			local s = QuaisSession.new()
			s.stairs = n - 1
			s.money = BigNum.new(p)
			local ok, reason = QuaisSession.buyStair(s)
			assert(ok, `step {n}: {reason}`)
			assert(
				s.stairs == n and BigNum.isZero(s.money),
				`step {n}: {BigNum.format(s.money)} left`
			)
			-- ...and p + 7 leaves exactly 7
			s.stairs = n - 1
			s.money = BigNum.new(p + 7)
			assert(QuaisSession.buyStair(s))
			assert(math.abs(BigNum.toNumber(s.money) - 7) < 1e-6 * p, `step {n}: removed not {p}`)
			-- one less than p is not enough
			s.stairs = n - 1
			s.money = BigNum.new(p - 0.5)
			assert(not QuaisSession.buyStair(s), `step {n}: bought with less than {p}`)
		end
	end,

	["format(price(n)) shows exactly the price charged"] = function()
		local mult = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
		for n = 1, Stairs.total do
			local p = StepConfig.price(n)
			local text = StepConfig.format(p)
			local digits, suffix = text:match("^%$([%d%.]+)(%a*)$")
			assert(digits, text)
			local shown = (tonumber(digits) :: number) * (if suffix == "" then 1 else mult[suffix])
			assert(math.floor(shown + 0.5) == p, `step {n}: {text} for {p}`)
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
		-- three significant digits, no useless zero
		assert(StepConfig.format(1520) == "$1.52K")
		assert(StepConfig.format(15200) == "$15.2K")
		assert(StepConfig.format(10000) == "$10K")
		assert(StepConfig.format(7270000) == "$7.27M")
	end,

	["DoorConfig is the Studio copy"] = function()
		assert(DoorConfig.Price == 100)
		assert(DoorConfig.StepsNeeded == 11)
	end,

	["every stair costs strictly more than the one before, and the first costs 10"] = function()
		assert(Stairs.total == 88)
		assert(charged(1) == 10 and StepConfig.price(1) == 10, `stair 1: {charged(1)}`)
		for n = 1, Stairs.total - 1 do
			local a, b = charged(n), charged(n + 1)
			assert(b > a, `stair {n + 1} costs {b}, not more than stair {n} ({a})`)
		end
		-- 1..total-1 is every n whose successor exists
		assert(charged(Stairs.total) > charged(Stairs.total - 1))
	end,

	["format reads stair prices past Dc, to 1e120, then the power of ten"] = function()
		assert(StepConfig.format(1e33) == "$1Dc", StepConfig.format(1e33))
		assert(StepConfig.format(1.52e36) == "$1.52Ud", StepConfig.format(1.52e36))
		assert(StepConfig.format(1e63) == "$1Vg", StepConfig.format(1e63))
		assert(StepConfig.format(1e100) == "$10Dtg", StepConfig.format(1e100))
		assert(StepConfig.format(1e120) == "$1Notg", StepConfig.format(1e120))
		assert(StepConfig.format(1.23e123) == "$1.23e123", StepConfig.format(1.23e123))
		assert(StepConfig.format(math.huge) == "$inf")
	end,
}
