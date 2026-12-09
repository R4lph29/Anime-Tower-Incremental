--!strict
local BossAttacks = require("../src/shared/Core/BossAttacks")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local Boss = QuaisTuning.Boss
local NAN = 0 / 0

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local function circle(x: number, z: number, r: number): BossAttacks.Attack
	return {
		id = 1,
		shape = "circle",
		center = { x = x, y = 0, z = z },
		radius = r,
		telegraph = 1,
	}
end

local function rect(x: number, z: number, sx: number, sz: number, yaw: number): BossAttacks.Attack
	return {
		id = 1,
		shape = "rect",
		center = { x = x, y = 0, z = z },
		size = { x = sx, z = sz },
		yaw = yaw,
		telegraph = 1,
	}
end

local function p(x: number, z: number, y: number?)
	return { x = x, y = y or 0, z = z }
end

local CENTER = { x = 100, y = 50, z = 0 }
local ROOM = { x = 60, y = 16, z = 60 }

return {
	["circle: inside, on the edge, outside, height ignored"] = function()
		local a = circle(10, 10, 5)
		assert(BossAttacks.hits(a, p(10, 10)))
		assert(BossAttacks.hits(a, p(13, 14)), "distance 5 is on the edge")
		assert(not BossAttacks.hits(a, p(13.1, 14)))
		assert(BossAttacks.hits(a, p(10, 10, 1000)), "height is ignored")
	end,

	["rect without yaw: long along x"] = function()
		local a = rect(0, 0, 40, 8, 0)
		assert(BossAttacks.hits(a, p(19.9, 3.9)))
		assert(BossAttacks.hits(a, p(20, 4)), "the corner counts")
		assert(not BossAttacks.hits(a, p(20.1, 0)))
		assert(not BossAttacks.hits(a, p(0, 4.1)))
		assert(not BossAttacks.hits(a, p(0, -4.1)))
	end,

	["rect turned a quarter: long along z (CFrame.Angles(0, yaw, 0))"] = function()
		local a = rect(0, 0, 40, 8, math.pi / 2)
		assert(BossAttacks.hits(a, p(0, 19.9)))
		assert(BossAttacks.hits(a, p(0, -19.9)))
		assert(BossAttacks.hits(a, p(3.9, 0)))
		assert(not BossAttacks.hits(a, p(4.1, 0)))
		assert(not BossAttacks.hits(a, p(19, 0)))
	end,

	["rect at 45 degrees: edges along the diagonal"] = function()
		local a = rect(0, 0, 40, 8, math.pi / 4)
		local c, s = math.cos(math.pi / 4), math.sin(math.pi / 4)
		-- local x axis in world (x, z) is (cos, -sin), local z is (sin, cos)
		local function world(lx: number, lz: number)
			return p(c * lx + s * lz, -s * lx + c * lz)
		end
		assert(BossAttacks.hits(a, world(19.9, 3.9)))
		assert(BossAttacks.hits(a, world(-19.9, -3.9)))
		assert(not BossAttacks.hits(a, world(20.2, 0)))
		assert(not BossAttacks.hits(a, world(0, 4.2)))
		assert(not BossAttacks.hits(a, world(0, -4.2)))
		-- an axis-aligned point that a non-rotated rect would contain
		assert(not BossAttacks.hits(a, p(15, 0)))
		assert(not BossAttacks.hits(a, p(0, 15)))
	end,

	["NaN, infinities and broken attacks never hit"] = function()
		local a = circle(0, 0, 5)
		assert(not BossAttacks.hits(a, p(NAN, 0)))
		assert(not BossAttacks.hits(a, p(0, NAN)))
		assert(not BossAttacks.hits(a, p(math.huge, 0)))
		assert(not BossAttacks.hits(a, nil :: any))
		assert(not BossAttacks.hits(circle(0, 0, NAN), p(0, 0)))
		assert(not BossAttacks.hits(circle(NAN, 0, 5), p(0, 0)))
		assert(not BossAttacks.hits(circle(0, 0, math.huge), p(0, 0)))
		assert(not BossAttacks.hits(rect(0, 0, 40, 8, NAN), p(0, 0)))
		assert(not BossAttacks.hits(rect(0, 0, NAN, 8, 0), p(0, 0)))
		assert(not BossAttacks.hits(rect(0, 0, 40, 8, math.huge), p(0, 0)))
		assert(not BossAttacks.hits({ shape = "triangle" } :: any, p(0, 0)))
		assert(not BossAttacks.hits(nil :: any, p(0, 0)))
	end,

	["next: both shapes, tuned sizes, inside the room, aimed near the player"] = function()
		local rng = newRng(11)
		local player = p(110, 10, 53)
		local circles, rects = 0, 0
		for i = 1, 400 do
			local a = BossAttacks.next(rng, CENTER, ROOM, player, i)
			assert(a.id == i)
			assert(a.telegraph == Boss.telegraph)
			assert(math.abs(a.center.x - CENTER.x) <= ROOM.x / 2)
			assert(math.abs(a.center.z - CENTER.z) <= ROOM.z / 2)
			if a.shape == "circle" then
				circles += 1
				assert(a.radius == Boss.circleRadius)
				local d = math.sqrt((a.center.x - player.x) ^ 2 + (a.center.z - player.z) ^ 2)
				assert(d <= Boss.aimJitter + 1e-9, "circle aimed near the player")
			else
				assert(a.shape == "rect")
				rects += 1
				local size = assert(a.size)
				assert(size.x == Boss.rectSize.x and size.z == Boss.rectSize.z)
				local yaw = assert(a.yaw)
				assert(yaw == yaw and yaw >= 0 and yaw <= math.pi)
			end
		end
		assert(circles > 100 and rects > 100, `{circles} circles, {rects} rects`)
	end,

	["next: no player or a broken position aims at the boss"] = function()
		local rng = newRng(5)
		for _, player in { nil, p(NAN, NAN), p(math.huge, 0) } :: { any } do
			for _ = 1, 20 do
				local a = BossAttacks.next(rng, CENTER, ROOM, player)
				assert(a.center.x == a.center.x and a.center.z == a.center.z)
				assert(math.abs(a.center.x - CENTER.x) <= ROOM.x / 2)
				assert(math.abs(a.center.z - CENTER.z) <= ROOM.z / 2)
			end
		end
	end,

	["next: a player at the wall still gets an attack inside the room"] = function()
		local rng = newRng(9)
		local player = p(CENTER.x + ROOM.x / 2, CENTER.z - ROOM.z / 2)
		for _ = 1, 50 do
			local a = BossAttacks.next(rng, CENTER, ROOM, player)
			assert(a.center.x <= CENTER.x + ROOM.x / 2 and a.center.z >= CENTER.z - ROOM.z / 2)
		end
	end,
}
