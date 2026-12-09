--!strict
local ChestBoard = require("../src/shared/Core/ChestBoard")

return {
	["lootState: a count under its cap reads n/cap, at its cap MAX"] = function()
		local s = ChestBoard.lootState(7, 30)
		assert(not s.maxed and s.count == 7 and s.cap == 30)
		s = ChestBoard.lootState(30, 30)
		assert(s.maxed and s.count == 30)
		s = ChestBoard.lootState(99, 30)
		assert(s.maxed and s.count == 30, "clamped to its cap")
	end,

	["lootState: broken values count as nothing, no cap is never MAX"] = function()
		local s = ChestBoard.lootState(0 / 0, 10)
		assert(s.count == 0 and not s.maxed)
		s = ChestBoard.lootState(-4, 10)
		assert(s.count == 0)
		s = ChestBoard.lootState(5, nil)
		assert(s.cap == 0 and s.count == 0 and not s.maxed)
		s = ChestBoard.lootState(2.9999999999, 3)
		assert(s.count == 3 and s.maxed, "whole numbers")
	end,

	["lootRows: the page's ten rows at most, in order"] = function()
		local rows = {}
		for i = 1, 14 do
			rows[i] = i
		end
		local shown = ChestBoard.lootRows(rows)
		assert(#shown == ChestBoard.MAX_LOOT_ROWS and ChestBoard.MAX_LOOT_ROWS == 10)
		assert(shown[1] == 1 and shown[10] == 10)
		assert(#ChestBoard.lootRows({ "a", "b" }) == 2)
	end,

	["bonusLines: always Money/s, Luck, Jetons, in that order (rule 117)"] = function()
		local lines = ChestBoard.bonusLines({ money = 1.3, luck = 1.25, jetons = 2, speed = 9 })
		assert(#lines == 3, "only the three totals")
		assert(lines[1].key == "money" and lines[2].key == "luck" and lines[3].key == "jetons")
		assert(lines[1].text == "1.3" and lines[2].text == "1.25" and lines[3].text == "2")
		for _, line in lines do
			assert(line.active, line.key)
		end
	end,

	["bonusLines: missing or broken multipliers read x1, never below"] = function()
		for _, mult in { nil :: any, 5, {}, { money = 0 / 0, luck = 0.5, jetons = "x" } } do
			local lines = ChestBoard.bonusLines(mult)
			assert(#lines == 3)
			for _, line in lines do
				assert(line.value == 1 and line.text == "1" and not line.active, line.key)
			end
		end
	end,

	["multText: two decimals at most, no trailing zero"] = function()
		assert(ChestBoard.multText(1.5) == "1.5")
		assert(ChestBoard.multText(2) == "2")
		assert(ChestBoard.multText(1.256) == "1.26")
		assert(ChestBoard.multText(1.0001) == "1")
	end,
}
