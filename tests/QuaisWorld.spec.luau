--!strict
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")

type Pos = QuaisWorld.Pos

-- a Roblox character walks up this much without jumping
local MAX_RISE = 3
local EPS = 1e-6
-- the user's map, about 2048 studs wide around the origin (Studio place)
local MAP_SIZE = 2048
-- a character's root part stands this far above the surface it is on
local STAND = 3
-- the landing blocks of the tower are this wide (Studio place)
local LANDING_BLOCK = 11.385
-- top surface of each room's landing, measured in the Studio place
local LANDING_TOPS: { [string]: { number } } = {
	registre = { 5025.39, 188.33, -122.32 },
	cale = { 5025.39, 287.33, -122.32 },
	caisses = { 5025.39, 386.33, -122.32 },
	arbre = { 5025.39, 485.33, -122.32 },
	titres = { 4950.46, 534.83, -52.09 },
	boss = { 5025.39, 584.33, -122.32 },
}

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

	["the grey world is far from the user's map and from the tower"] = function()
		-- the user's map Map_desert-iles: about 2048 studs wide around the origin
		local map: Box = {
			center = { x = 0, y = 0, z = 0 },
			size = { x = MAP_SIZE, y = MAP_SIZE, z = MAP_SIZE },
		}
		local tower = QuaisWorld.tower()
		local boxes: { [string]: Box } = { ground = QuaisWorld.groundPart() }
		for _, room in QuaisWorld.rooms() do
			boxes[room.id] = room
			boxes[room.id .. " floor"] = floorSlab(room)
			boxes[room.id .. " exit"] = assert(QuaisWorld.exitPart(room.id))
		end
		boxes.boss = QuaisWorld.bossPart()
		for name, b in boxes do
			assert(not overlaps(b, map), `{name} is inside the user's map`)
			assert(not overlaps(b, tower), `{name} is inside the tower`)
		end
		-- the tower box is the measured room of the Studio place, verbatim
		assert(tower.center.x == 4983.93 and tower.center.y == 394.33 and tower.center.z == -87.33)
		assert(tower.size.x == 162.40 and tower.size.y == 462.17 and tower.size.z == 154.40)
	end,

	["landings: on the measured tops, inside the tower, in no room"] = function()
		local tower = QuaisWorld.tower()
		for _, id in QuaisRequests.ROOMS do
			local top = LANDING_TOPS[id]
			local p = assert(QuaisWorld.landing(id), id)
			assert(math.abs(p.x - top[1]) < EPS and math.abs(p.z - top[3]) < EPS, id)
			assert(math.abs(p.y - (top[2] + STAND)) < EPS, `{id}: standing 3 studs over the top`)
			assert(inside(tower, p, { "x", "y", "z" }), `{id} landing outside the tower`)
			assert(QuaisWorld.roomAt(p) == nil, `{id} landing counts as a room`)
			assert(QuaisWorld.inZone(p), `{id} landing out of the zone`)
			-- the prompt part sits on the landing, within the 11.385 block
			local part = assert(QuaisWorld.landingPart(id))
			assert(QuaisWorld.within(part.center, p, 0.5), `{id} prompt part off the landing`)
			assert(part.size.x <= LANDING_BLOCK and part.size.z <= LANDING_BLOCK)
		end
		for _, bad in { "grenier", 1, nil, {}, 0 / 0 } :: { any } do
			assert(QuaisWorld.landing(bad) == nil)
			assert(QuaisWorld.landingPart(bad) == nil)
			assert(QuaisWorld.roomEntry(bad) == nil)
			assert(QuaisWorld.exitPart(bad) == nil)
		end
	end,

	["roomEntry: inside its own room, next to its exit"] = function()
		local reach = QuaisWorldLayout.door.reach
		for _, room in QuaisWorld.rooms() do
			local p = assert(QuaisWorld.roomEntry(room.id))
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == room.id, `entry of {room.id} not in it`)
			assert(math.abs(p.y - (room.floorY + STAND)) < EPS, `{room.id}: standing on the floor`)
			local exit = assert(QuaisWorld.exitPart(room.id))
			assert(inside(room, exit.center, { "x", "y", "z" }), `exit of {room.id} outside it`)
			assert(QuaisWorld.within(p, exit.center, reach), `{room.id}: entry far from the exit`)
			-- an entering player does not stand on the boss dummy
			assert(not inside(QuaisWorld.bossPart(), p, { "x", "z" }), room.id)
		end
	end,

	["roomAt: each room's centre, nil on the tower and far away"] = function()
		for _, room in QuaisWorld.rooms() do
			local found = QuaisWorld.roomAt(room.center)
			assert(found and found.id == room.id, `centre of {room.id}`)
			-- a character standing on the floor (root part ~3 studs up)
			local standing = { x = room.center.x + 5, y = room.floorY + 3, z = room.center.z - 5 }
			local f2 = QuaisWorld.roomAt(standing)
			assert(f2 and f2.id == room.id, `standing in {room.id}`)
		end
		assert(QuaisWorld.roomAt(QuaisWorld.tower().center) == nil, "the tower is no grey room")
		assert(QuaisWorld.roomAt({ x = 0, y = 0, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0, y = -500, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0 / 0, y = 0 / 0, z = 0 / 0 }) == nil)
		assert(QuaisWorld.roomAt(nil :: any) == nil)
		assert(QuaisWorld.roomAt({ x = "0", y = 0, z = 0 } :: any) == nil)
	end,

	["inZone: the tower and every grey room, not the origin"] = function()
		for _, room in QuaisWorld.rooms() do
			assert(QuaisWorld.inZone(room.center), room.id)
			assert(QuaisWorld.inZone(assert(QuaisWorld.roomEntry(room.id))), room.id)
		end
		assert(QuaisWorld.inZone(QuaisWorld.tower().center))
		assert(not QuaisWorld.inZone({ x = 0, y = 0, z = 0 }), "the user's map is not the zone")
		assert(not QuaisWorld.inZone({ x = 0, y = 3, z = 0 }))
		assert(not QuaisWorld.inZone({ x = 0, y = -500, z = 0 }))
		assert(not QuaisWorld.inZone({ x = 0 / 0, y = 0, z = 0 }))
		assert(not QuaisWorld.inZone(nil :: any))
	end,

	["the grey ground is one floor slab below the registre, under every room"] = function()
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

	["no grey staircase and no grey spawn are left"] = function()
		local api = QuaisWorld :: any
		for _, gone in { "step", "STEP_COUNT", "spawn", "spawnPart" } do
			assert(api[gone] == nil, `QuaisWorld.{gone} is still there`)
		end
		local layout = QuaisWorldLayout :: any
		for _, gone in { "stepsPerFlight", "step", "laneOffset", "spawnOffset", "spawnSize" } do
			assert(layout[gone] == nil, `QuaisWorldLayout.{gone} is still there`)
		end
		assert(layout.origin.x == 12000 and layout.origin.y == 0 and layout.origin.z == 0)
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
