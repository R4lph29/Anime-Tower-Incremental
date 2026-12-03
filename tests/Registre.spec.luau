--!strict
local BigNum = require("../src/shared/Core/BigNum")
local Registre = require("../src/shared/Core/Registre")

return {
	["interval floors at 0.2 s"] = function()
		assert(Registre.interval(99) == 0.2)
	end,

	["interval starts at 1 s"] = function()
		assert(Registre.interval(0) == 1)
	end,

	["interval reaches 0.2 s exactly at its last level, by steps of 0.02 s"] = function()
		assert(Registre.interval(40) == 0.2)
		assert(Registre.interval(39) == 0.22)
		assert(Registre.interval(3) == 0.94)
		assert(Registre.interval(25) == 0.5)
	end,

	["speed multiplier caps at 2"] = function()
		assert(Registre.speedMultiplier(999) == 2)
		assert(Registre.speedMultiplier(0) == 1)
	end,

	["negative or fractional levels clamp safely"] = function()
		assert(Registre.interval(-5) == 1)
		assert(Registre.speedMultiplier(-5) == 1)
		assert(Registre.interval(2.9) == Registre.interval(2))
		local base = BigNum.new(10)
		assert(BigNum.cmp(Registre.payoutPerTick(-3, base), base) == 0)
	end,

	["payout at level 0 is the base"] = function()
		local base = BigNum.new(10)
		assert(BigNum.cmp(Registre.payoutPerTick(0, base), base) == 0)
	end,

	["payout grows with level"] = function()
		local base = BigNum.new(10)
		local a = Registre.payoutPerTick(1, base)
		local b = Registre.payoutPerTick(2, base)
		assert(BigNum.gte(a, base) and not BigNum.gte(base, a), "level 1 beats base")
		assert(BigNum.gte(b, a) and not BigNum.gte(a, b), "level 2 beats level 1")
	end,

	["max levels come from the tuning"] = function()
		assert(Registre.maxLevel("rendement") == 109)
		assert(Registre.maxLevel("frequence") == 40)
		assert(Registre.maxLevel("vitesse") == 10)
	end,
}
