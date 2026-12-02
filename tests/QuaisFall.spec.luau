--!strict
local QuaisFall = require("../src/shared/Core/QuaisFall")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

type Support = QuaisFall.Support

local F = QuaisTuning.Stairs.fall

-- a step 11.4 wide (x) and 6.1 deep, 2.5 high, top at y 10, not turned
local function step(need: number, x: number, y: number, z: number): Support
	return { x = x, y = y, z = z, ux = 1, uz = 0, hx = 5.7, hy = 1.25, hz = 3.05, need = need }
end

local function stairs(): { Support }
	return { step(1, 0, 8.75, 0), step(2, 0, 11, -6), step(3, 0, 13.25, -12) }
end

local function standOn(s: Support)
	return { x = s.x, y = s.y + s.hy + F.stand, z = s.z }
end

return {
	["standing on an owned step records it as the safe spot"] = function()
		local st, sup = QuaisFall.new(), stairs()
		local back = QuaisFall.step(st, standOn(sup[1]), sup, 3, true)
		assert(back == nil)
		assert(st.safe and st.safe.x == 0 and st.safe.z == 0)
		assert(math.abs((st.safe :: any).y - (10 + F.stand)) < 1e-9)
	end,

	["falling below the step puts the player back on it"] = function()
		local st, sup = QuaisFall.new(), stairs()
		QuaisFall.step(st, standOn(sup[2]), sup, 3, true)
		-- off the side of the step, far below
		local back = QuaisFall.step(st, { x = 20, y = 0, z = -6 }, sup, 3, true)
		assert(back, "no teleport")
		assert(back.x == 0 and back.z == -6)
		assert(math.abs(back.y - (sup[2].y + sup[2].hy + F.stand)) < 1e-9)
	end,

	["a small hop down is not a fall"] = function()
		local st, sup = QuaisFall.new(), stairs()
		QuaisFall.step(st, standOn(sup[2]), sup, 3, true)
		local near = { x = 20, y = standOn(sup[2]).y - (F.drop - 1), z = -6 }
		assert(QuaisFall.step(st, near, sup, 3, true) == nil)
	end,

	["walking down the stairs moves the safe spot down"] = function()
		local st, sup = QuaisFall.new(), stairs()
		QuaisFall.step(st, standOn(sup[3]), sup, 3, true)
		QuaisFall.step(st, standOn(sup[2]), sup, 3, true)
		QuaisFall.step(st, standOn(sup[1]), sup, 3, true)
		assert(st.safe and (st.safe :: any).z == 0)
		-- a fall now comes back to step 1, not to the top
		local back = QuaisFall.step(st, { x = 20, y = -10, z = 0 }, sup, 3, true)
		assert(back and back.z == 0)
	end,

	["a step not owned yet holds nobody"] = function()
		local st, sup = QuaisFall.new(), stairs()
		-- stands where step 3 would be, but owns only 2
		assert(QuaisFall.supportAt(sup, 2, standOn(sup[3])) == nil)
		QuaisFall.step(st, standOn(sup[3]), sup, 2, true)
		assert(st.safe == nil)
	end,

	["the turned step: its own axes, not the world's"] = function()
		-- a step turned a quarter turn: wide along the world z axis
		local turned: Support =
			{ x = 0, y = 0, z = 0, ux = 0, uz = 1, hx = 5.7, hy = 1.25, hz = 3.05, need = 1 }
		assert(QuaisFall.supportAt({ turned }, 1, { x = 0, y = 4.25, z = 5 }))
		assert(QuaisFall.supportAt({ turned }, 1, { x = 0, y = 4.25, z = 8 }) == nil)
		assert(QuaisFall.supportAt({ turned }, 1, { x = 6, y = 4.25, z = 0 }) == nil)
	end,

	["in a room, or far from the stairs, nothing is put back"] = function()
		local st, sup = QuaisFall.new(), stairs()
		QuaisFall.step(st, standOn(sup[1]), sup, 3, true)
		assert(QuaisFall.step(st, { x = 0, y = -50, z = 0 }, sup, 3, false) == nil)
		assert(st.safe == nil, "a room must wipe the memory")
		QuaisFall.step(st, standOn(sup[1]), sup, 3, true)
		assert(QuaisFall.step(st, { x = 500, y = -50, z = 0 }, sup, 3, true) == nil)
		assert(st.safe == nil, "far away: the memory is dropped")
	end,

	["broken positions and no character never throw nor teleport"] = function()
		local st, sup = QuaisFall.new(), stairs()
		for _, bad in
			{ {}, { x = 0 / 0, y = 1, z = 1 }, { x = 1, y = math.huge, z = 1 } } :: { any }
		do
			assert(QuaisFall.step(st, bad, sup, 3, true) == nil)
			assert(QuaisFall.supportAt(sup, 3, bad) == nil)
		end
		assert(QuaisFall.step(st, nil, sup, 3, true) == nil)
	end,

	["nothing to stand on: never a teleport"] = function()
		local st = QuaisFall.new()
		assert(QuaisFall.step(st, { x = 0, y = -100, z = 0 }, {}, 0, true) == nil)
	end,
}
