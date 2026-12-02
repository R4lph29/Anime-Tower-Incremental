--!strict
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")

type Pos = QuaisWorld.Pos

local PER_ROOM = QuaisWorldLayout.stepsPerFlight
local TOTAL = PER_ROOM * (#QuaisRequests.ROOMS - 1)
-- a Roblox character walks up this much without jumping; runs shorter than
-- this make a staircase a ladder
local MAX_RISE = 3
local MIN_RUN = 4
local EPS = 1e-6

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local function constRng(value: number)
	return {
		NextNumber = function(_self: any): number
			return value
		end,
	}
end

type Box = { center: Pos, size: Pos }

local function minMax(box: Box, axis: string): (number, number)
	local c = (box.center :: any)[axis]
	local h = (box.size :: any)[axis] / 2
	return c - h, c + h
end

-- Strict overlap: boxes that only touch do not overlap.
local function overlaps(a: Box, b: Box): boolean
	for _, axis in { "x", "y", "z" } do
		local aMin, aMax = minMax(a, axis)
		local bMin, bMax = minMax(b, axis)
		if aMax <= bMin + EPS or bMax <= aMin + EPS then
			return false
		end
	end
	return true
end

local function inside(box: Box, p: Pos, axes: { string }): boolean
	for _, axis in axes do
		local lo, hi = minMax(box, axis)
		local v = (p :: any)[axis]
		if v < lo - EPS or v > hi + EPS then
			return false
		end
	end
	return true
end

local function topOf(box: Box): number
	return box.center.y + box.size.y / 2
end

local function floorSlab(room: QuaisWorld.Room): Box
	local slab = QuaisWorld.floorPart(room.id)
	assert(slab, "floor of " .. room.id)
	return slab
end

return {
	["six rooms, bottom to top, in the session's order"] = function()
		local rooms = QuaisWorld.rooms()
		assert(#rooms == 6)
		for i, room in rooms do
			assert(room.id == QuaisRequests.ROOMS[i], `room {i} is {room.id}`)
			assert(type(room.name) == "string" and room.name ~= "")
			if i > 1 then
				assert(room.floorY > rooms[i - 1].floorY, "floors go up")
			end
			-- the volume starts at the floor surface
			assert(math.abs(room.center.y - room.size.y / 2 - room.floorY) < EPS)
		end
		assert(rooms[1].name == "Le Registre" and rooms[4].name == "L'Arbre")
		assert(rooms[6].name == "Le Boss")
	end,

	["rooms and floors do not overlap"] = function()
		local rooms = QuaisWorld.rooms()
		for i, a in rooms do
			for j, b in rooms do
				if i ~= j then
					assert(not overlaps(a, b), `{a.id} overlaps {b.id}`)
					assert(not overlaps(a, floorSlab(b)), `{a.id} overlaps the floor of {b.id}`)
				end
			end
			-- the floor slab sits right under the room
			local slab = floorSlab(a)
			assert(math.abs(topOf(slab) - a.floorY) < EPS)
			assert(inside(slab, a.center, { "x", "z" }))
		end
	end,

	["25 steps, nothing outside 1..25"] = function()
		assert(QuaisWorld.STEP_COUNT == TOTAL and TOTAL == 25)
		for i = 1, TOTAL do
			assert(QuaisWorld.step(i), `step {i}`)
		end
		for _, bad in { 0, 26, -1, 1.5, 0 / 0, math.huge, "1", {}, nil } :: { any } do
			assert(QuaisWorld.step(bad) == nil, `step {tostring(bad)} must be nil`)
		end
	end,

	["steps climb: rise <= 3, run >= 4, monotonic"] = function()
		local rooms = QuaisWorld.rooms()
		for i = 1, TOTAL do
			local s = assert(QuaisWorld.step(i))
			local roomIndex = (i - 1) // PER_ROOM + 1
			local from = rooms[roomIndex]
			local prevTop = if (i - 1) % PER_ROOM == 0
				then from.floorY
				else topOf(assert(QuaisWorld.step(i - 1)))
			local rise = topOf(s) - prevTop
			assert(rise > 0 and rise <= MAX_RISE + EPS, `step {i} rise {rise}`)
			-- the tread is at least MIN_RUN long in the walking direction
			assert(s.size.x >= MIN_RUN - EPS, `step {i} run {s.size.x}`)
			assert(s.size.z >= MIN_RUN - EPS, `step {i} is too narrow`)
			if (i - 1) % PER_ROOM ~= 0 then
				-- consecutive treads of a flight follow each other along x
				local prev = assert(QuaisWorld.step(i - 1))
				local dx = math.abs(s.center.x - prev.center.x)
				assert(dx >= MIN_RUN - EPS, `step {i} too close to {i - 1}`)
				assert(math.abs(s.center.z - prev.center.z) < EPS, "a flight is straight")
			end
		end
	end,

	["every fifth step lands on the next room's floor"] = function()
		local rooms = QuaisWorld.rooms()
		for k = 1, #rooms - 1 do
			local first = assert(QuaisWorld.step((k - 1) * PER_ROOM + 1))
			local last = assert(QuaisWorld.step(k * PER_ROOM))
			local from, to = rooms[k], rooms[k + 1]
			assert(math.abs(topOf(last) - to.floorY) <= MAX_RISE, `flight {k} lands off level`)
			-- the first tread touches the edge of the room it leaves; the last one
			-- touches the edge of the room it reaches
			local function touches(stepBox: Box, room: QuaisWorld.Room): boolean
				local sMin, sMax = minMax(stepBox, "x")
				local rMin, rMax = minMax(room, "x")
				local zOk = inside(room, stepBox.center, { "z" })
				return zOk and (math.abs(sMin - rMax) < EPS or math.abs(sMax - rMin) < EPS)
			end
			assert(touches(first, from), `flight {k} does not start on {from.id}`)
			assert(touches(last, to), `flight {k} does not end on {to.id}`)
		end
	end,

	["steps hit no floor, no room, no other step, and leave headroom"] = function()
		local rooms = QuaisWorld.rooms()
		for i = 1, TOTAL do
			local s = assert(QuaisWorld.step(i))
			for _, room in rooms do
				assert(not overlaps(s, room), `step {i} inside {room.id}`)
				assert(not overlaps(s, floorSlab(room)), `step {i} in the floor of {room.id}`)
			end
			for j = i + 1, TOTAL do
				local o = assert(QuaisWorld.step(j))
				assert(not overlaps(s, o), `steps {i} and {j} overlap`)
				-- a tread with another one above it keeps room for a character
				local sx1, sx2 = minMax(s, "x")
				local ox1, ox2 = minMax(o, "x")
				local sz1, sz2 = minMax(s, "z")
				local oz1, oz2 = minMax(o, "z")
				if sx2 > ox1 + EPS and ox2 > sx1 + EPS and sz2 > oz1 + EPS and oz2 > sz1 + EPS then
					local gap = math.abs(topOf(o) - topOf(s))
					assert(gap >= 8, `steps {i} and {j} leave {gap} studs of headroom`)
				end
			end
		end
	end,

	["roomAt: each room's centre, nil on the stairs and far away"] = function()
		for _, room in QuaisWorld.rooms() do
			local found = QuaisWorld.roomAt(room.center)
			assert(found and found.id == room.id, `centre of {room.id}`)
			-- a character standing on the floor (root part ~3 studs up)
			local standing = { x = room.center.x + 5, y = room.floorY + 3, z = room.center.z - 5 }
			local f2 = QuaisWorld.roomAt(standing)
			assert(f2 and f2.id == room.id, `standing in {room.id}`)
		end
		for i = 1, TOTAL do
			local s = assert(QuaisWorld.step(i))
			assert(QuaisWorld.roomAt(s.center) == nil, `step {i} centre`)
			local onTop = { x = s.center.x, y = topOf(s) + 3, z = s.center.z }
			assert(QuaisWorld.roomAt(onTop) == nil, `standing on step {i}`)
		end
		assert(QuaisWorld.roomAt({ x = 10000, y = 0, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0, y = -500, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0 / 0, y = 0 / 0, z = 0 / 0 }) == nil)
		assert(QuaisWorld.roomAt(nil :: any) == nil)
		assert(QuaisWorld.roomAt({ x = "0", y = 0, z = 0 } :: any) == nil)
	end,

	["inZone: every room and step, not far away"] = function()
		for _, room in QuaisWorld.rooms() do
			assert(QuaisWorld.inZone(room.center), room.id)
		end
		for i = 1, TOTAL do
			local s = assert(QuaisWorld.step(i))
			assert(QuaisWorld.inZone(s.center), `step {i}`)
			assert(QuaisWorld.inZone({ x = s.center.x, y = topOf(s) + 3, z = s.center.z }))
		end
		assert(QuaisWorld.inZone(QuaisWorld.spawn()))
		assert(not QuaisWorld.inZone({ x = 10000, y = 0, z = 0 }))
		assert(not QuaisWorld.inZone({ x = 0, y = -500, z = 0 }))
		assert(not QuaisWorld.inZone({ x = 0 / 0, y = 0, z = 0 }))
		assert(not QuaisWorld.inZone(nil :: any))
	end,

	["the ground is one floor slab below the registre, under every room"] = function()
		local ground = QuaisWorld.groundPart()
		local registre = QuaisWorld.rooms()[1]
		assert(math.abs(topOf(ground) - minMax(floorSlab(registre), "y")) < EPS)
		-- from the ground the registre floor is one walkable step up
		assert(registre.floorY - topOf(ground) <= MAX_RISE)
		for i, room in QuaisWorld.rooms() do
			assert(inside(ground, room.center, { "x", "z" }), room.id)
			if i > 1 then
				-- standing on the ground under a higher room is not being in it
				-- (under the left column it is the registre, elsewhere nothing)
				local under = { x = room.center.x, y = topOf(ground) + 3, z = room.center.z }
				local found = QuaisWorld.roomAt(under)
				assert(found == nil or found.id == "registre", room.id)
			end
		end
	end,

	["spawn is on the registre floor"] = function()
		local spawn = QuaisWorld.spawn()
		local registre = QuaisWorld.rooms()[1]
		assert(math.abs(spawn.y - registre.floorY) < EPS)
		local found = QuaisWorld.roomAt({ x = spawn.x, y = spawn.y + 3, z = spawn.z })
		assert(found and found.id == "registre")
	end,

	["tree tiles: one per node, in the arbre, apart"] = function()
		local arbre = QuaisWorld.rooms()[4]
		assert(arbre.id == "arbre")
		local tiles: { Box } = {}
		for _, node in ArbreLayout do
			local tile = QuaisWorld.treeTile(node.id)
			assert(tile, "tile of " .. node.id)
			assert(inside(arbre, tile.center, { "x", "z" }), node.id .. " outside the arbre")
			local x1, x2 = minMax(tile, "x")
			local z1, z2 = minMax(tile, "z")
			assert(inside(arbre, { x = x1, y = 0, z = z1 }, { "x", "z" }))
			assert(inside(arbre, { x = x2, y = 0, z = z2 }, { "x", "z" }))
			-- the tile lies on the floor
			assert(math.abs(tile.center.y - tile.size.y / 2 - arbre.floorY) < EPS)
			for _, other in tiles do
				assert(not overlaps(tile, other), node.id .. " overlaps another tile")
			end
			table.insert(tiles, tile)
		end
		-- a prompt that shows (measured on the floor plane) is never refused by
		-- the server's 3D reach check from a root part ~3 studs up
		local layout = require("../src/shared/Config/QuaisWorldLayout")
		local reach = math.sqrt(layout.look.promptDistance ^ 2 + 3 ^ 2)
		assert(layout.tree.buyRange >= reach, "buyRange below the prompt's reach")
		assert(QuaisWorld.treeTile("nope") == nil)
		assert(QuaisWorld.treeTile(1 :: any) == nil)
	end,

	["crate positions: in the caisses, away from the edges, deterministic"] = function()
		local caisses = QuaisWorld.rooms()[3]
		assert(caisses.id == "caisses")
		local margin = QuaisWorld.CRATE_MARGIN
		assert(margin > 0)
		local shrunk = {
			center = caisses.center,
			size = {
				x = caisses.size.x - 2 * margin,
				y = caisses.size.y,
				z = caisses.size.z - 2 * margin,
			},
		}
		local rng = newRng(7)
		for i = 1, 300 do
			local p = QuaisWorld.cratePosition(rng, i)
			assert(inside(shrunk, p, { "x", "z" }), `crate {i} too close to an edge`)
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == "caisses", `crate {i} not in the caisses`)
		end
		local a = QuaisWorld.cratePosition(newRng(3), 1)
		local b = QuaisWorld.cratePosition(newRng(3), 1)
		assert(a.x == b.x and a.y == b.y and a.z == b.z)
		-- extreme and broken rngs still give a point in the room
		for _, v in { 0, 0.999999, 1, -5, 0 / 0 } do
			local p = QuaisWorld.cratePosition(constRng(v), 1)
			assert(inside(shrunk, p, { "x", "z" }), `rng {v}`)
		end
	end,

	["boss centre is in the boss room"] = function()
		local found = QuaisWorld.roomAt(QuaisWorld.bossCenter())
		assert(found and found.id == "boss")
	end,

	["within: 3D distance, false on broken input"] = function()
		local o = { x = 0, y = 0, z = 0 }
		assert(QuaisWorld.within(o, { x = 3, y = 4, z = 0 }, 5))
		assert(not QuaisWorld.within(o, { x = 3, y = 4, z = 0 }, 4.99))
		assert(QuaisWorld.within(o, { x = 0, y = 0, z = 0 }, 0))
		assert(QuaisWorld.within({ x = 1, y = 2, z = 3 }, { x = 1, y = 2, z = 9 }, 6))
		assert(not QuaisWorld.within(o, { x = 0 / 0, y = 0, z = 0 }, 100))
		assert(not QuaisWorld.within(o, { x = math.huge, y = 0, z = 0 }, math.huge))
		assert(not QuaisWorld.within(o, o, 0 / 0))
		assert(not QuaisWorld.within(o, o, -1))
		assert(not QuaisWorld.within(o, o, math.huge))
		assert(not QuaisWorld.within(nil :: any, o, 5))
		assert(not QuaisWorld.within(o, { x = 0, y = 0 } :: any, 5))
		assert(not QuaisWorld.within(o, { x = "0", y = 0, z = 0 } :: any, 5))
	end,
}
