--!strict
local BigNum = require("../src/shared/Core/BigNum")
local GainPop = require("../src/shared/Core/GainPop")

local function n(x: number)
	return BigNum.new(x)
end

return {
	["the first value is only the reference"] = function()
		local s = GainPop.new()
		assert(not GainPop.feed(s, n(500), 0))
		assert(GainPop.take(s, 10, 0.5) == nil)
	end,

	["gains pile up and come out as one text after the window"] = function()
		local s = GainPop.new()
		GainPop.feed(s, n(100), 0)
		assert(GainPop.feed(s, n(110), 1))
		assert(GainPop.feed(s, n(125), 1.2))
		assert(GainPop.take(s, 1.4, 0.5) == nil, "younger than the window")
		assert(math.abs(GainPop.due(s, 1.4, 0.5) - 0.1) < 1e-9)
		assert(GainPop.take(s, 1.5, 0.5) == "+25")
		assert(GainPop.take(s, 9, 0.5) == nil, "the pile is empty")
		assert(not GainPop.waiting(s))
	end,

	["a spend is never a gain and the reference follows it"] = function()
		local s = GainPop.new()
		GainPop.feed(s, n(1000), 0)
		assert(not GainPop.feed(s, n(400), 1))
		assert(GainPop.take(s, 5, 0.5) == nil)
		assert(GainPop.feed(s, n(450), 6))
		assert(GainPop.take(s, 7, 0.5) == "+50")
	end,

	["big numbers read with their suffix"] = function()
		local s = GainPop.new()
		GainPop.feed(s, n(0), 0)
		GainPop.feed(s, n(1500), 0.1)
		assert(GainPop.take(s, 1, 0.5) == "+1.50K", tostring(GainPop.take(s, 1, 0.5)))
	end,
}
