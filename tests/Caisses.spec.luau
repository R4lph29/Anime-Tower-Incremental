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

	["rebirth: crates x3 per rebirth, a bad count gives 1"] = function()
		assert(Caisses.rebirthMultiplier(0) == 1)
		assert(Caisses.rebirthMultiplier(1) == 3)
		assert(Caisses.rebirthMultiplier(2) == 9)
		assert(Caisses.rebirthMultiplier(2.7) == 9)
		for _, bad in { -1, 0 / 0, math.huge, nil :: any } do
			assert(Caisses.rebirthMultiplier(bad) == 1, tostring(bad))
		end
	end,

	["rebirth: the crate area holds a 10 x 8 grid of crates, none overlapping"] = function()
		local columns, rows = Caisses.groundGrid()
		assert(columns == 10 and rows == 8, `{columns} x {rows}`)
		assert(Caisses.groundCapacity() == 80)
	end,

	["rebirth: crowd puts count x more crates down, the rest into their value"] = function()
		-- before any rebirth: nothing changes
		local count, value = Caisses.crowd(5, 0)
		assert(count == 1 and value == 1)
		-- one rebirth: x3 on the ground at every tree level (8 x 3 = 24 fit)
		for _, alive in { 5, 6, 7, 8 } do
			count, value = Caisses.crowd(alive, 1)
			assert(count == 3 and value == 1, `{alive}: {count} {value}`)
		end
		-- two: x9 (8 x 9 = 72 fit in 80)
		count, value = Caisses.crowd(8, 2)
		assert(count == 9 and value == 1, `{count} {value}`)
		-- three: 8 x 27 does not fit; the area is full (10 x 8 = 80) and each
		-- crate is worth 2.7 of them
		count, value = Caisses.crowd(8, 3)
		assert(count == 10 and math.abs(value - 2.7) < 1e-12, `{count} {value}`)
		count, value = Caisses.crowd(5, 3)
		assert(count == 16 and math.abs(value - 27 / 16) < 1e-12, `{count} {value}`)
		-- always: count x value is the rebirth multiplier, never more on the
		-- ground than the area holds, never less than one crate's worth
		for rebirths = 0, 12 do
			for alive = 1, 12 do
				count, value = Caisses.crowd(alive, rebirths)
				local factor = Caisses.rebirthMultiplier(rebirths)
				assert(math.abs(count * value / factor - 1) < 1e-12)
				assert(count >= 1 and value >= 1)
				assert(count == 1 or alive * count <= Caisses.groundCapacity())
			end
		end
	end,
}
