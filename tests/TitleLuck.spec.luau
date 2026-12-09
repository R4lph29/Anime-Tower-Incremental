--!strict
local TitleLuck = require("../src/shared/Core/TitleLuck")

return {
	["the slider goes from x1 to the whole luck, in tenths"] = function()
		assert(TitleLuck.value(0, 4) == 1)
		assert(TitleLuck.value(1, 4) == 4)
		assert(TitleLuck.value(0.5, 4) == 2.5)
		assert(TitleLuck.value(0.33333, 4) == 2)
		assert(TitleLuck.value(0.5, 197) == 99)
	end,

	["a luck of x1 or a broken luck leaves no range"] = function()
		assert(TitleLuck.value(0.7, 1) == 1 and TitleLuck.value(0.7, 0) == 1)
		assert(TitleLuck.max(nil) == 1 and TitleLuck.max(-3) == 1 and TitleLuck.max(0 / 0) == 1)
		assert(TitleLuck.fraction(1, 1) == 1)
	end,

	["value and fraction agree, and a kept choice is clamped to a new maximum"] = function()
		assert(TitleLuck.fraction(2.5, 4) == 0.5 and TitleLuck.fraction(1, 4) == 0)
		assert(TitleLuck.fraction(9, 4) == 1)
		assert(TitleLuck.clamp(50, 4) == 4 and TitleLuck.clamp(0, 4) == 1)
		assert(TitleLuck.clamp(nil, 4) == 4)
	end,

	["the text is xN, with a tenth only when there is one"] = function()
		assert(TitleLuck.text(1) == "x1" and TitleLuck.text(197) == "x197")
		assert(TitleLuck.text(2.5) == "x2.5" and TitleLuck.text(3.97) == "x4")
	end,
}
