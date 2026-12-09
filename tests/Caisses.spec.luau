--!strict
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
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
		assert(Caisses.jetonsPerCrate(0) == 3)
	end,

	["rule 89: every Crate Value level shows a bigger whole number, ~10 at 5, thousands at 30"] = function()
		for level = 1, Caisses.maxLevel("valeur") do
			local now, before = Caisses.jetonsPerCrate(level), Caisses.jetonsPerCrate(level - 1)
			assert(now == math.floor(now), `{level}: {now}`)
			assert(now > before, `{level}: {before} -> {now}`)
		end
		local five = Caisses.jetonsPerCrate(5)
		assert(five >= 8 and five <= 15, tostring(five))
		local max = Caisses.jetonsPerCrate(30)
		assert(max >= 1000 and max < 100000, tostring(max))
		-- the prices climb harder than the value: each level dearer in jetons
		local c = QuaisTuning.Caisses.valeur
		assert(c.costGrowth > c.growth * 1.1)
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

	["rule 88: a rebirth's crate bonus is all on the value, x3 then x9"] = function()
		assert(Caisses.crateWorth(0) == 1)
		assert(Caisses.crateWorth(nil) == 1)
		assert(Caisses.crateWorth(1) == 3)
		assert(Caisses.crateWorth(2) == 9)
		for _, bad in { -1, 0 / 0, math.huge } do
			assert(Caisses.crateWorth(bad) == 1, tostring(bad))
		end
	end,
}
