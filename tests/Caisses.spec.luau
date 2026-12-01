--!strict
local Caisses = require("../src/shared/Core/Caisses")

return {
	["money boost caps at 7"] = function()
		assert(Caisses.moneyBoost(999) == 7)
	end,

	["money boost starts at 1 and reaches 7 at level 30"] = function()
		assert(Caisses.moneyBoost(0) == 1)
		assert(Caisses.moneyBoost(30) == 7)
	end,

	["spawn interval floors at 0.3 s"] = function()
		assert(Caisses.spawnInterval(999) == 0.3)
	end,

	["spawn interval is exact at both ends"] = function()
		assert(Caisses.spawnInterval(0) == 1.5)
		assert(Caisses.spawnInterval(12) == 0.3)
	end,

	["jetons per crate grows with level"] = function()
		assert(Caisses.jetonsPerCrate(5) > Caisses.jetonsPerCrate(0))
		assert(Caisses.jetonsPerCrate(0) == 1)
	end,

	["negative, NaN and fractional levels clamp safely"] = function()
		local nan = 0 / 0
		assert(Caisses.jetonsPerCrate(-3) == Caisses.jetonsPerCrate(0))
		assert(Caisses.jetonsPerCrate(nan) == Caisses.jetonsPerCrate(0))
		assert(Caisses.jetonsPerCrate(2.9) == Caisses.jetonsPerCrate(2))
		assert(Caisses.jetonsPerCrate(999) == Caisses.jetonsPerCrate(30))
		assert(Caisses.spawnInterval(-5) == 1.5)
		assert(Caisses.spawnInterval(nan) == 1.5)
		assert(Caisses.spawnInterval(2.9) == Caisses.spawnInterval(2))
		assert(Caisses.moneyBoost(-5) == 1)
		assert(Caisses.moneyBoost(nan) == 1)
		assert(Caisses.moneyBoost(2.9) == Caisses.moneyBoost(2))
	end,

	["max alive adds the tree bonus to the base"] = function()
		assert(Caisses.maxAlive(0) >= 1)
		assert(Caisses.maxAlive(0) == 5)
		assert(Caisses.maxAlive(3) == 8)
		assert(Caisses.maxAlive(2.9) == 7)
		assert(Caisses.maxAlive(-4) == 5)
		assert(Caisses.maxAlive(0 / 0) == 5)
	end,

	["max level per button"] = function()
		assert(Caisses.maxLevel("valeur") == 30)
		assert(Caisses.maxLevel("apparition") == 12)
		assert(Caisses.maxLevel("boost") == 30)
	end,
}
