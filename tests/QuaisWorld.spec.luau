--!strict
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")

type Pos = QuaisWorld.Pos

local EPS = 1e-6
-- the user's map, about 2048 studs wide around the origin (Studio place)
local MAP_SIZE = 2048
-- a character's root part stands this far above the surface it is on
local STAND = 3
-- the landing blocks of the tower are this wide (Studio place, rebuilt by
-- tools/studio/stairs_187.luau)
local LANDING_BLOCK = 14
-- top surface of each room's landing, measured in the Studio place
local LANDING_TOPS: { [string]: { number } } = {
	registre = { 5024.04, 188.33, -121.05 },
	den = { 4954.08, 213.08, -123.32 }, -- step 22, in front of E02
	caisses = { 5021.76, 262.58, -51.10 }, -- step 44, in front of E04
	arbre = { 5024.03, 287.33, -121.04 }, -- step 55, in front of E05
	titres = { 4951.82, 336.83, -53.37 }, -- step 77, in front of E07
	boss = { 5021.76, 361.58, -51.10 }, -- step 88, in front of E06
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

-- the inner faces of the real registre room of the Studio place (the
-- workshop behind the grille), measured there by raycasts from its centre
local REAL_REGISTRE = {
	xMin = 5011.0,
	xMax = 5041.1,
	zMin = -162.3, -- the back wall
	zMax = -129.2, -- the grille, the door
	floor = 188.3,
	ceiling = 206.3,
}

-- the inner faces of the real den room of the Studio place (E02 "Galerie des
-- prises", behind the door of step 22), about 50 x 50 around its square (the
-- front wall and its doorway unchanged), measured there by raycasts from its
-- floor's centre. Its door is on its +x face.
local REAL_DEN = {
	xMin = 4894.43, -- the back wall
	xMax = 4945.73, -- the doorway (the middle of its threshold)
	zMin = -150.75,
	zMax = -100.72,
	floor = 213.08,
	ceiling = 231.08,
	-- centre of the floor (the Sol part), where the square goes
	floorX = 4919.19,
	floorZ = -125.76,
}
-- the strike square's side, the user's (was 12, then 24)
local DEN_SQUARE = 32

-- the inner faces of the real crates room of the Studio place (E04 "Quai de
-- pêche", behind the door of step 44), grown to about 44 x 44 around its crate
-- area (the front wall and its doorway unchanged), measured there by
-- raycasts from its floor's centre. Its door is on its -x face.
local REAL_CAISSES = {
	xMin = 5030.115, -- the doorway (the middle of its threshold)
	xMax = 5074.925, -- the back wall
	zMin = -69.765,
	zMax = -27.745,
	floor = 262.58,
	ceiling = 280.58,
}

-- the inner faces of the real skill tree room of the Studio place (E05
-- "Chambre des cartes", behind the door of step 55), shrunk to its plates
-- plus 8 studs (the front wall and its doorway unchanged), measured there by
-- raycasts from its floor's centre. Its door is on its +z face.
local REAL_ARBRE = {
	xMin = 5001.73,
	xMax = 5051.76,
	zMin = -196.70, -- the back wall
	zMax = -129.40, -- the doorway (the middle of its threshold)
	floor = 287.33,
	ceiling = 305.33,
}

-- the inner faces of the real titles room of the Studio place (E07 "Salle
-- des titres", behind the door of step 77, built for it from a copy of E06),
-- measured there by raycasts from its floor's centre. Its door is on its -z
-- face.
local REAL_TITRES = {
	xMin = 4929.53,
	xMax = 4967.55,
	zMin = -45.01, -- the doorway (the middle of its threshold)
	zMax = -4.236, -- the back wall
	floor = 336.83,
	ceiling = 358.83,
}

-- the inner faces of the real boss room of the Studio place (E06 "Arène de
-- Ronce", moved from step 66 to behind the door of step 88), measured there by
-- raycasts from its floor's centre. Its door is on its -x face. The fight's
-- reference: 42 x 40 outside.
local REAL_BOSS = {
	xMin = 5030.12, -- the doorway (the middle of its threshold)
	xMax = 5070.926, -- the back wall
	zMin = -68.829,
	zMax = -28.808,
	floor = 361.58,
	ceiling = 383.58,
}

-- the inner faces of the rebirth room of the Studio place ("E06b - Rebirth
-- Room", built behind E06's back wall), measured there by raycasts from its
-- floor's centre. Its door is on its -x face, in E06's back wall.
local REAL_REBIRTH = {
	xMin = 5071.52, -- the doorway (the rebirth room's side of E06's back wall)
	xMax = 5091.52, -- its back wall
	zMin = -47.83,
	zMax = -23.81,
	floor = 361.58,
	ceiling = 383.58,
}

-- the client's titles page (QuaisTitlesBoardController): mounted on the titres
-- sign, this far from its centre in world studs, this wide and high
local PAGE_OFFSET = { x = -15, y = 0, z = -1 }
local PAGE_STUDS = { x = 9, y = 13 }

-- a room is only a bit bigger than its game: the crates and the plates keep
-- at least this far from every wall
local WALL_MARGIN = 3.5
-- the user's rule for the tree's room: the plates plus about 8 studs
local TREE_MARGIN = 7.5

-- the way into the arbre (from its door to its back) and across it (column
-- +1 on the left of a player coming in)
local function arbreAxes(): (Pos, Pos)
	local face = QuaisWorldLayout.realRooms.arbre.doorFace
	local inward = { x = -face.x, y = 0, z = -face.z }
	return inward, { x = inward.z, y = 0, z = -inward.x }
end

local function dot(a: Pos, b: Pos): number
	return a.x * b.x + a.z * b.z
end

-- the measured faces of a real room, verbatim within a hundredth of a stud
local function measuredFaces(id: string, faces: any)
	local room = assert(QuaisWorld.room(id))
	assert(room.real, id)
	local x1, x2 = minMax(room, "x")
	local y1, y2 = minMax(room, "y")
	local z1, z2 = minMax(room, "z")
	assert(math.abs(x1 - faces.xMin) < 0.01 and math.abs(x2 - faces.xMax) < 0.01, `{id} x`)
	assert(math.abs(y1 - faces.floor) < 0.01 and math.abs(y2 - faces.ceiling) < 0.01, `{id} y`)
	assert(math.abs(z1 - faces.zMin) < 0.01 and math.abs(z2 - faces.zMax) < 0.01, `{id} z`)
	return room
end

return {
	["six rooms, in the session's order, every one a room of the tower, going up"] = function()
		local rooms = QuaisWorld.rooms()
		assert(#rooms == 6)
		for i, room in rooms do
			assert(room.id == QuaisRequests.ROOMS[i], `room {i} is {room.id}`)
			assert(type(room.name) == "string" and room.name ~= "")
			-- the volume starts at the floor surface
			assert(math.abs(room.center.y - room.size.y / 2 - room.floorY) < EPS)
			assert(room.real == true, `{room.id}: not a room of the tower`)
			if i > 1 then
				assert(room.floorY > rooms[i - 1].floorY, `{room.id}: under the room before`)
			end
		end
		assert(rooms[1].name == "The Ledger" and rooms[4].name == "Skill Tree")
		assert(rooms[6].name == "The Boss")
	end,

	["the registre is the real room of the tower, verbatim"] = function()
		local real = QuaisWorldLayout.realRooms.registre
		assert(real.center.x == 5026.05 and real.center.y == 197.3 and real.center.z == -145.75)
		assert(real.size.x == 30.1 and real.size.y == 18.0 and real.size.z == 33.1)
		local room = assert(QuaisWorld.room("registre"))
		assert(room.real)
		local x1, x2 = minMax(room, "x")
		local y1, y2 = minMax(room, "y")
		local z1, z2 = minMax(room, "z")
		assert(
			math.abs(x1 - REAL_REGISTRE.xMin) < 1e-3 and math.abs(x2 - REAL_REGISTRE.xMax) < 1e-3
		)
		assert(
			math.abs(y1 - REAL_REGISTRE.floor) < 1e-3
				and math.abs(y2 - REAL_REGISTRE.ceiling) < 1e-3
		)
		assert(
			math.abs(z1 - REAL_REGISTRE.zMin) < 1e-3 and math.abs(z2 - REAL_REGISTRE.zMax) < 1e-3
		)
		assert(math.abs(room.floorY - REAL_REGISTRE.floor) < 1e-3)
		-- a door like the others
		local door = assert(QuaisWorld.door("registre"), "no registre door")
		assert(not door.solid, "the registre's wall has a real opening")
		-- the door is the room's +z face, a stud and a bit in front of it
		assert(door.center.z > z2 and door.center.z - z2 < 1.5, tostring(door.center.z))
		assert(door.center.x > x1 + 7 and door.center.x < x2 - 7, "the doorway opens into the room")
		-- inside the tower room of the Studio place
		assert(inside(QuaisWorld.tower(), room.center, { "x", "y", "z" }))
		for _, corner in { { x1, y1, z1 }, { x2, y2, z2 } } do
			assert(
				inside(
					QuaisWorld.tower(),
					{ x = corner[1], y = corner[2], z = corner[3] },
					{ "x", "y", "z" }
				)
			)
		end
	end,

	["roomAt: the real registre room, not the landing in front of its grille"] = function()
		local found = QuaisWorld.roomAt({ x = 5024.5, y = 192.2, z = -142.8 })
		assert(found and found.id == "registre", "a player inside the workshop")
		assert(QuaisWorld.roomAt({ x = 5024.04, y = 191.3, z = -121.05 }) == nil, "the landing")
		local landing = assert(QuaisWorld.landing("registre"))
		assert(QuaisWorld.roomAt(landing) == nil, "standing on the registre landing")
		-- just outside each face of the box
		local c = { x = 5026.05, y = 197.3, z = -145.75 }
		local d = 0.05
		local outside = {
			{ x = REAL_REGISTRE.xMin - d, y = c.y, z = c.z },
			{ x = REAL_REGISTRE.xMax + d, y = c.y, z = c.z },
			{ x = c.x, y = REAL_REGISTRE.floor - d, z = c.z },
			{ x = c.x, y = REAL_REGISTRE.ceiling + d, z = c.z },
			{ x = c.x, y = c.y, z = REAL_REGISTRE.zMin - d },
			{ x = c.x, y = c.y, z = REAL_REGISTRE.zMax + d },
		}
		for i, p in outside do
			assert(QuaisWorld.roomAt(p) == nil, `just outside face {i}`)
			assert(QuaisWorld.inZone(p), `face {i}: still in the tower`)
		end
		-- and just inside each face
		local insideFaces = {
			{ x = REAL_REGISTRE.xMin + d, y = c.y, z = c.z },
			{ x = REAL_REGISTRE.xMax - d, y = c.y, z = c.z },
			{ x = c.x, y = REAL_REGISTRE.floor + d, z = c.z },
			{ x = c.x, y = REAL_REGISTRE.ceiling - d, z = c.z },
			{ x = c.x, y = c.y, z = REAL_REGISTRE.zMin + d },
			{ x = c.x, y = c.y, z = REAL_REGISTRE.zMax - d },
		}
		for i, p in insideFaces do
			local f = QuaisWorld.roomAt(p)
			assert(f and f.id == "registre", `just inside face {i}`)
		end
	end,

	["roomEntry registre: standing in the real room, by the grille"] = function()
		local p = assert(QuaisWorld.roomEntry("registre"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "registre", "the entry is in the registre")
		assert(math.abs(p.y - (REAL_REGISTRE.floor + STAND)) < 1e-3, "3 studs above the floor")
		assert(math.abs(p.z - (REAL_REGISTRE.zMax - 4)) < 1e-3, "4 studs inside the grille")
		assert(p.x > REAL_REGISTRE.xMin and p.x < REAL_REGISTRE.xMax)
		assert(QuaisWorld.inZone(p))
	end,

	["no grey world is left: no floor, no ground, no exit prompt, nothing far away"] = function()
		local api = QuaisWorld :: any
		for _, gone in { "floorPart", "groundPart", "exitPart", "doorRooms" } do
			assert(api[gone] == nil, `QuaisWorld.{gone} is still there`)
		end
		local layout = QuaisWorldLayout :: any
		for _, gone in { "origin", "room", "columnGap", "floorSpacing", "ground" } do
			assert(layout[gone] == nil, `QuaisWorldLayout.{gone} is still there`)
		end
		for _, gone in { "partSize", "promptDistance", "exitInset", "entryGap" } do
			assert(layout.door[gone] == nil, `QuaisWorldLayout.door.{gone} is still there`)
		end
		for _, gone in { "floorColor", "groundColor", "tileColor" } do
			assert(layout.look[gone] == nil, `QuaisWorldLayout.look.{gone} is still there`)
		end
		-- every room, sign and the boss by the tower: within 60 studs of its box
		local tower = QuaisWorld.tower()
		local near: Box = {
			center = tower.center,
			size = { x = tower.size.x + 120, y = tower.size.y + 120, z = tower.size.z + 120 },
		}
		for _, room in QuaisWorld.rooms() do
			assert(overlaps(room, near), `{room.id} is far from the tower`)
			assert(overlaps(assert(QuaisWorld.signBox(room.id)), near), `{room.id}: sign`)
		end
		assert(overlaps(QuaisWorld.bossPart(), near), "the boss is far from the tower")
		-- the old grey slots (x 12000 and 12090) are no zone any more
		assert(not QuaisWorld.inZone({ x = 12000, y = 3, z = 0 }))
		assert(not QuaisWorld.inZone({ x = 12090, y = 53, z = 0 }))
	end,

	["doors: one per room, 16 high, on the wall at the corner of its landing"] = function()
		local D = QuaisWorldLayout.doors
		assert(D.width == LANDING_BLOCK and D.height == 16, "as wide as a landing, 16 high")
		-- every door is a real 14 wide opening into its room
		for _, id in QuaisRequests.ROOMS do
			local door = assert(QuaisWorld.door(id), id)
			assert(table.isfrozen(door), id)
			assert(door.width == 14 and door.height == 16, id)
			local top = LANDING_TOPS[id]
			-- standing on the landing: the doorway's middle 8 studs over its top
			assert(math.abs(door.center.y - (top[2] + 8)) < 0.01, `{id}: {door.center.y}`)
			-- facing horizontally, a unit vector
			local f = door.facing
			assert(f.y == 0 and math.abs(f.x * f.x + f.z * f.z - 1) < 1e-3, id)
			-- the wall is 7 studs (half a landing) behind the landing's centre,
			-- give or take the plaster, along the facing
			local dx, dz = top[1] - door.center.x, top[3] - door.center.z
			local ahead = dx * f.x + dz * f.z
			assert(ahead > 6.5 and ahead < 7.2, `{id}: the landing's centre is {ahead} ahead`)
			-- across the facing (towards the corner: (f.z, -f.x)), the door's
			-- outer edge is the landing's; its corner edge in the landing, short
			-- of the 2-stud corner pillar where the wall is solid
			local across = -(dx * f.z - dz * f.x)
			local outer, corner = across - door.width / 2, across + door.width / 2
			assert(math.abs(outer + LANDING_BLOCK / 2) < 0.05, `{id}: outer edge at {outer}`)
			assert(corner < LANDING_BLOCK / 2 + 0.05, `{id}: corner edge at {corner}`)
			if door.solid then
				assert(corner < 5.34, `{id}: the door goes into the corner pillar ({corner})`)
			end
			-- the doorway is in the tower, on no room
			assert(inside(QuaisWorld.tower(), door.center, { "x", "y", "z" }), id)
		end
		-- real openings into the six rooms: no drawn door on a solid wall left
		for _, id in QuaisRequests.ROOMS do
			assert(not (QuaisWorld.door(id) :: QuaisWorld.Door).solid, id)
		end
		for _, bad in { "grenier", 1, nil, {}, 0 / 0 } :: { any } do
			assert(QuaisWorld.door(bad) == nil and QuaisWorld.doorTouch(bad) == nil)
		end
	end,

	["door touch parts: in front of each door, on its landing, reached from the landing"] = function()
		local D = QuaisWorldLayout.doors
		local reach = QuaisWorldLayout.door.reach
		for _, id in QuaisRequests.ROOMS do
			local door = assert(QuaisWorld.door(id))
			local touch = assert(QuaisWorld.doorTouch(id), id)
			assert(table.isfrozen(touch), id)
			assert(touch.size.x == door.width and touch.size.y == D.touchHeight, id)
			assert(touch.size.z == D.touchDepth, id)
			assert(touch.facing.x == door.facing.x and touch.facing.z == door.facing.z, id)
			-- half its depth in front of the wall, its foot on the landing's top
			local f = door.facing
			local ahead = (touch.center.x - door.center.x) * f.x
				+ (touch.center.z - door.center.z) * f.z
			-- (the measured facing is a unit vector to 1e-5)
			assert(math.abs(ahead - D.touchDepth / 2) < 1e-3, `{id}: {ahead}`)
			local foot = touch.center.y - touch.size.y / 2
			assert(math.abs(foot - LANDING_TOPS[id][2]) < 0.01, `{id}: foot at {foot}`)
			-- a player pressed against the door, at either jamb, is within reach
			local landing = assert(QuaisWorld.landing(id))
			for _, side in { 1, -1 } do
				local off = side * (door.width / 2 - 0.5)
				local leaning = {
					x = door.center.x + f.x * 1.2 + f.z * off,
					y = landing.y,
					z = door.center.z + f.z * 1.2 - f.x * off,
				}
				assert(QuaisWorld.within(leaning, touch.center, reach), id)
			end
			-- the landing's own middle is not in the touch part: standing on the
			-- landing (a teleport lands there) does not walk into the door
			local away = (landing.x - door.center.x) * f.x + (landing.z - door.center.z) * f.z
			assert(away > D.touchDepth + 2, `{id}: the landing's middle in the touch part`)
			-- in no room: walking into it is still on the landing
			assert(QuaisWorld.roomAt(touch.center) == nil, id)
		end
	end,

	["rooms do not overlap"] = function()
		local rooms = QuaisWorld.rooms()
		for i, a in rooms do
			for j, b in rooms do
				if i ~= j then
					assert(not overlaps(a, b), `{a.id} overlaps {b.id}`)
				end
			end
		end
	end,

	["the tower box is the measured room of the Studio place, verbatim"] = function()
		local tower = QuaisWorld.tower()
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
		end
		for _, bad in { "grenier", 1, nil, {}, 0 / 0 } :: { any } do
			assert(QuaisWorld.landing(bad) == nil)
			assert(QuaisWorld.roomEntry(bad) == nil)
		end
	end,

	["roomEntry den: standing in the real room, 4 studs inside the doorway, on foot"] = function()
		local p = assert(QuaisWorld.roomEntry("den"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "den", "the entry is in the den")
		assert(math.abs(p.y - (REAL_DEN.floor + STAND)) < 1e-3, "3 studs above the floor")
		-- the door is on the +x face: 4 studs west of it, across in the middle
		assert(math.abs(p.x - (REAL_DEN.xMax - 4)) < 1e-3, "4 studs inside the doorway")
		assert(math.abs(p.z - (REAL_DEN.zMin + REAL_DEN.zMax) / 2) < 1e-3)
		-- in line with the 14 stud doorway
		local door = assert(QuaisWorld.door("den"))
		assert(math.abs(p.z - door.center.z) < 7, `{p.z - door.center.z} studs off the doorway`)
		-- nothing grey is left of the old den (grey floor, slot x 12090)
		assert(p.x < 6000, "the entry is not in a grey room far away")
	end,

	["the den is the real room E02 of the tower (step 22), its measured faces"] = function()
		local room = assert(QuaisWorld.room("den"))
		assert(room.real and room.name == "Smugglers' Den")
		local x1, x2 = minMax(room, "x")
		local y1, y2 = minMax(room, "y")
		local z1, z2 = minMax(room, "z")
		assert(math.abs(x1 - REAL_DEN.xMin) < 0.01 and math.abs(x2 - REAL_DEN.xMax) < 0.01)
		assert(math.abs(y1 - REAL_DEN.floor) < 0.01 and math.abs(y2 - REAL_DEN.ceiling) < 0.01)
		assert(math.abs(z1 - REAL_DEN.zMin) < 0.01 and math.abs(z2 - REAL_DEN.zMax) < 0.01)
		-- the doorway is on the +x face (the tower's west wall), a stud and a
		-- bit in front of it, facing +x towards the landing
		local door = assert(QuaisWorld.door("den"))
		assert(door.center.x > x2 and door.center.x - x2 < 1.5, tostring(door.center.x))
		assert(door.facing.x > 0.99, "the door faces the landing, east")
		assert(not door.solid)
		-- the room lies west of the tower's measured box: its doorway face
		-- is in the tower, its doorway opens into it, and every corner of it
		-- is in the zone (it is a room)
		local tower = QuaisWorld.tower()
		assert(inside(tower, { x = x2, y = room.center.y, z = door.center.z }, { "x", "y", "z" }))
		assert(door.center.z > z1 + 7 and door.center.z < z2 - 7, "the doorway opens into the room")
		for _, cx in { x1 + 0.01, x2 - 0.01 } do
			for _, cy in { y1 + 0.01, y2 - 0.01 } do
				for _, cz in { z1 + 0.01, z2 - 0.01 } do
					local corner = { x = cx, y = cy, z = cz }
					local found = QuaisWorld.roomAt(corner)
					assert(found and found.id == "den", `corner {cx}, {cy}, {cz}`)
					assert(QuaisWorld.inZone(corner), `corner {cx}, {cy}, {cz} out of the zone`)
				end
			end
		end
		-- a player in it, not on the landing in front of the door
		local at = { x = 4930, y = REAL_DEN.floor + 3, z = -124 }
		local found = QuaisWorld.roomAt(at)
		assert(found and found.id == "den")
		local landing = assert(QuaisWorld.landing("den"))
		assert(QuaisWorld.roomAt(landing) == nil, "the landing is no room")
	end,

	["the strike square: 32 x 32 at the centre of the den's floor, clear of the walls"] = function()
		local square = assert(QuaisWorld.strikeSquare("den"))
		assert(square.size.x == DEN_SQUARE and square.size.z == DEN_SQUARE)
		assert(square.size.y == 8, "the zone is 8 studs high, a jump included")
		assert(math.abs(square.center.x - REAL_DEN.floorX) < 0.01)
		assert(math.abs(square.center.z - REAL_DEN.floorZ) < 0.01)
		-- its bottom face is the floor
		local y1 = minMax(square, "y")
		assert(math.abs(y1 - REAL_DEN.floor) < 0.01, `bottom {y1}`)
		local room = assert(QuaisWorld.room("den"))
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = {
						x = square.center.x + sx * square.size.x / 2,
						y = square.center.y + sy * square.size.y / 2,
						z = square.center.z + sz * square.size.z / 2,
					}
					assert(inside(room, corner, { "x", "y", "z" }), "the square leaves the room")
				end
			end
		end
		-- clear of the doorway, the walls and the entry spot
		local entry = assert(QuaisWorld.roomEntry("den"))
		assert(not inside(square, entry, { "x", "z" }), "the entry is on the square")
		local sx1, sx2 = minMax(square, "x")
		local sz1, sz2 = minMax(square, "z")
		assert(sx1 - REAL_DEN.xMin > 8 and REAL_DEN.xMax - sx2 > 8)
		assert(sz1 - REAL_DEN.zMin > 8 and REAL_DEN.zMax - sz2 > 8)
	end,

	["the den's square: 32 studs a side, inside the room's footprint, 6 studs or more from every wall"] = function()
		local square = assert(QuaisWorld.strikeSquare("den"))
		local layout = QuaisWorldLayout.strikeSquares.den
		assert(layout.size.x == 32 and layout.size.z == 32, "the layout's side is 32")
		assert(square.size.x == 32 and square.size.z == 32, "the square's side is 32")
		local room = assert(QuaisWorld.room("den"))
		local rx1, rx2 = minMax(room, "x")
		local rz1, rz2 = minMax(room, "z")
		local sx1, sx2 = minMax(square, "x")
		local sz1, sz2 = minMax(square, "z")
		-- the room box is the measured inner faces (REAL_DEN): its walls
		for _, gap in { sx1 - rx1, rx2 - sx2, sz1 - rz1, rz2 - sz2 } do
			assert(gap >= 6, `{gap} studs from a wall`)
		end
		local measured =
			{ sx1 - REAL_DEN.xMin, REAL_DEN.xMax - sx2, sz1 - REAL_DEN.zMin, REAL_DEN.zMax - sz2 }
		for _, gap in measured do
			assert(gap >= 6, `{gap} studs from a measured wall face`)
		end
	end,

	["the den's sign: 1.5 studs off the -z side wall, at the floor centre's x, facing +z"] = function()
		local sign = assert(QuaisWorld.sign("den"))
		assert(sign.facing.x == 0 and sign.facing.y == 0 and sign.facing.z == 1)
		local b = assert(QuaisWorld.signBox("den"))
		local back = minMax(b, "z")
		assert(math.abs(sign.center.z - (REAL_DEN.zMin + 1.5)) < 0.01, `sign z {sign.center.z}`)
		assert(back > REAL_DEN.zMin + 1, `the sign's back at z {back}, the wall at {REAL_DEN.zMin}`)
		assert(math.abs(sign.center.x - REAL_DEN.floorX) < 0.01, `sign x {sign.center.x}`)
		assert(math.abs(sign.center.y - (REAL_DEN.floor + 8.3)) < 0.01, `sign y {sign.center.y}`)
		-- clear of the strike square (and of the chest over it)
		local square = assert(QuaisWorld.strikeSquare("den"))
		assert(not overlaps(b, square))
		-- on the wall, across the 9 stud ring around the square
		local sz1 = minMax(square, "z")
		local _, bz2 = minMax(b, "z")
		assert(sz1 - bz2 > 6, "the sign stands off the square")
	end,

	["strikeSquareAt: true on the square, false 1 stud outside and in the rest of the room"] = function()
		local c = { x = REAL_DEN.floorX, y = REAL_DEN.floor + STAND, z = REAL_DEN.floorZ }
		assert(QuaisWorld.strikeSquareAt(c) == "den", "the centre")
		for _, d in { { 15.9, 15.9 }, { -15.9, -15.9 }, { 15.9, -15.9 }, { 0, 15.9 } } do
			assert(
				QuaisWorld.strikeSquareAt({ x = c.x + d[1], y = c.y, z = c.z + d[2] }) == "den",
				`inside edge {d[1]}, {d[2]}`
			)
		end
		-- a jump still counts
		assert(QuaisWorld.strikeSquareAt({ x = c.x, y = c.y + 4, z = c.z }) == "den")
		-- 1 stud outside each side (the edge is at 16)
		for _, d in { { 17, 0 }, { -17, 0 }, { 0, 17 }, { 0, -17 } } do
			assert(
				QuaisWorld.strikeSquareAt({ x = c.x + d[1], y = c.y, z = c.z + d[2] }) == nil,
				`1 stud outside {d[1]}, {d[2]}`
			)
		end
		-- the rest of the den: the entry, the corners
		assert(QuaisWorld.strikeSquareAt(assert(QuaisWorld.roomEntry("den"))) == nil)
		for _, corner in { { 4897, -148 }, { 4943, -148 }, { 4897, -103 }, { 4943, -103 } } do
			local p = { x = corner[1], y = c.y, z = corner[2] }
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == "den", `corner {corner[1]}, {corner[2]} is in the den`)
			assert(QuaisWorld.strikeSquareAt(p) == nil, `corner {corner[1]}, {corner[2]}`)
		end
		-- below the floor, far above, the other rooms, broken input
		assert(QuaisWorld.strikeSquareAt({ x = c.x, y = REAL_DEN.floor - 3, z = c.z }) == nil)
		assert(QuaisWorld.strikeSquareAt({ x = c.x, y = REAL_DEN.floor + 12, z = c.z }) == nil)
		assert(QuaisWorld.strikeSquareAt(assert(QuaisWorld.roomEntry("registre"))) == nil)
		assert(QuaisWorld.strikeSquareAt({ x = 0, y = 0, z = 0 }) == nil)
		assert(QuaisWorld.strikeSquareAt(nil) == nil)
		assert(QuaisWorld.strikeSquareAt({ x = 0 / 0, y = 0, z = 0 }) == nil)
		assert(QuaisWorld.strikeSquareAt({ x = "0", y = 0, z = 0 } :: any) == nil)
		assert(QuaisWorld.strikeSquare("registre") == nil and QuaisWorld.strikeSquare(5) == nil)
	end,

	["the chest floats over the square's centre at hammer reach, the board's anchor beside it"] = function()
		local square = assert(QuaisWorld.strikeSquare("den"))
		local chest = assert(QuaisWorld.chestCenter("den"))
		assert(
			math.abs(chest.x - square.center.x) < EPS and math.abs(chest.z - square.center.z) < EPS
		)
		local rise = chest.y - REAL_DEN.floor
		assert(rise >= 3.5 and rise <= 4.5, `chest {rise} studs over the floor`)
		assert(QuaisWorld.roomAt(chest) and (QuaisWorld.roomAt(chest) :: any).id == "den")
		assert(QuaisWorld.chestCenter("registre") == nil and QuaisWorld.chestCenter(nil) == nil)
		-- the two pages' anchors: upright portrait parts (9 x 13 studs) 13 studs
		-- from the chest, the loot page on the left of a player who comes in by
		-- the door (+x face) and looks at the chest (-x: left is +z), the bonus
		-- page on the right; both face the square's centre, bottom edge 1 stud
		-- over the floor
		local room = assert(QuaisWorld.room("den"))
		for _, spec in { { id = "den", side = 1 }, { id = "denBonus", side = -1 } } do
			local board = assert(QuaisWorld.board(spec.id), spec.id)
			assert(board.size.x == 9 and board.size.y == 13 and board.size.z == 0.5, spec.id)
			assert(math.abs(board.center.x - chest.x) < 0.01, `{spec.id} x {board.center.x}`)
			assert(math.abs(board.center.z - (chest.z + 13 * spec.side)) < 0.01, spec.id)
			assert(
				math.abs(board.center.y - board.size.y / 2 - (REAL_DEN.floor + 1)) < 0.01,
				spec.id
			)
			-- upright: it faces level, towards the square's centre
			assert(board.facing.y == 0 and board.facing.x == 0, spec.id)
			assert(board.facing.z == -spec.side, `{spec.id} faces the square`)
			assert(inside(room, board.center, { "x", "y", "z" }), spec.id)
			local y1, y2 = board.center.y - board.size.y / 2, board.center.y + board.size.y / 2
			assert(y1 > REAL_DEN.floor and y2 < REAL_DEN.ceiling, spec.id)
			local bz1, bz2 = board.center.z - board.size.x / 2, board.center.z + board.size.x / 2
			assert(
				bz1 - REAL_DEN.zMin > 6 and REAL_DEN.zMax - bz2 > 6,
				`{spec.id} clear of the walls`
			)
		end
		assert(QuaisWorld.board("registre") == nil)
	end,

	["the den's strike square: its centre, its corners and a jump are inside, one stud out is not"] = function()
		local sq = assert(QuaisWorld.strikeSquare("den"))
		local c, h = sq.center, sq.size
		local floor = c.y - h.y / 2
		local rootY = floor + QuaisWorldLayout.standHeight
		local function at(x: number, z: number, y: number?): any
			return { x = x, y = y or rootY, z = z }
		end
		local hx, hz = h.x / 2, h.z / 2
		assert(h.x == 32 and h.z == 32)
		local inner = {
			at(c.x, c.z),
			at(c.x - hx + 0.01, c.z - hz + 0.01),
			at(c.x + hx - 0.01, c.z - hz + 0.01),
			at(c.x - hx + 0.01, c.z + hz - 0.01),
			at(c.x + hx - 0.01, c.z + hz - 0.01),
			at(c.x, c.z, floor + 6), -- a jump
		}
		for i, p in inner do
			local room = QuaisWorld.roomAt(p)
			assert(room and room.id == "den", `point {i} is not in the den`)
			assert(QuaisWorld.strikeSquareAt(p) == "den", `point {i} is not on the square`)
		end
		local outer = {
			at(c.x - hx - 1, c.z),
			at(c.x + hx + 1, c.z),
			at(c.x, c.z - hz - 1),
			at(c.x, c.z + hz + 1),
		}
		for i, p in outer do
			assert(QuaisWorld.strikeSquareAt(p) == nil, `outside point {i} is on the square`)
			local room = QuaisWorld.roomAt(p)
			assert(room and room.id == "den", `outside point {i} left the den too`)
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
		assert(QuaisWorld.roomAt(QuaisWorld.tower().center) == nil, "the tower's middle is no room")
		assert(QuaisWorld.roomAt({ x = 0, y = 0, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0, y = -500, z = 0 }) == nil)
		assert(QuaisWorld.roomAt({ x = 0 / 0, y = 0 / 0, z = 0 / 0 }) == nil)
		assert(QuaisWorld.roomAt(nil :: any) == nil)
		assert(QuaisWorld.roomAt({ x = "0", y = 0, z = 0 } :: any) == nil)
	end,

	["inZone: the tower and every room, not the origin"] = function()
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

	["no grey staircase and no grey spawn are left"] = function()
		local api = QuaisWorld :: any
		for _, gone in { "step", "STEP_COUNT", "spawn", "spawnPart" } do
			assert(api[gone] == nil, `QuaisWorld.{gone} is still there`)
		end
		local layout = QuaisWorldLayout :: any
		for _, gone in { "stepsPerFlight", "step", "laneOffset", "spawnOffset", "spawnSize" } do
			assert(layout[gone] == nil, `QuaisWorldLayout.{gone} is still there`)
		end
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
		-- standing on a plate's corner (a root part ~3 studs up) is in reach of the
		-- server's 3D check, and a neighbouring plate's centre is not
		local layout = require("../src/shared/Config/QuaisWorldLayout")
		local T = layout.tree
		local corner = math.sqrt(2 * (T.plateSize / 2) ^ 2 + 3.5 ^ 2)
		assert(T.buyRange >= corner, "buyRange below a plate's corner")
		local neighbour = math.sqrt((T.rowSpacing - T.plateSize / 2) ^ 2 + 3 ^ 2)
		assert(T.buyRange < neighbour + 1, "buyRange reaches the next plate's centre")
		-- the rims lie inside the room too, and rims of two plates do not touch
		-- the user's rule: the plates plus about 8 studs of floor on every side,
		-- no more (a room is only a bit bigger than its game)
		local x1, x2 = minMax(arbre, "x")
		local z1, z2 = minMax(arbre, "z")
		local lo = { x = math.huge, z = math.huge }
		local hi = { x = -math.huge, z = -math.huge }
		for _, tile in tiles do
			lo.x = math.min(lo.x, tile.center.x - T.plateSize / 2)
			hi.x = math.max(hi.x, tile.center.x + T.plateSize / 2)
			lo.z = math.min(lo.z, tile.center.z - T.plateSize / 2)
			hi.z = math.max(hi.z, tile.center.z + T.plateSize / 2)
		end
		for name, gap in
			{ left = lo.x - x1, right = x2 - hi.x, back = lo.z - z1, front = z2 - hi.z }
		do
			assert(gap >= TREE_MARGIN, `plates {gap} studs from the {name} wall`)
			assert(gap <= TREE_MARGIN + 2.5, `{gap} studs of bare floor on the {name}`)
		end
		for _, tile in tiles do
			local half = T.plateSize / 2 + T.rimOutset
			assert(tile.center.x - half >= arbre.center.x - arbre.size.x / 2)
			assert(tile.center.x + half <= arbre.center.x + arbre.size.x / 2)
			assert(tile.center.z - half >= arbre.center.z - arbre.size.z / 2)
			assert(tile.center.z + half <= arbre.center.z + arbre.size.z / 2)
		end
		for i, a in tiles do
			for j, b in tiles do
				if j > i then
					local gap = math.max(
						math.abs(a.center.x - b.center.x),
						math.abs(a.center.z - b.center.z)
					) - T.plateSize - 2 * T.rimOutset
					assert(gap > 0, "two rims touch")
				end
			end
		end
		assert(QuaisWorld.treeTile("nope") == nil)
		assert(QuaisWorld.treeTile(1 :: any) == nil)
	end,

	["tree plates: the start is nearest the entry, the branches go away, a walkway links each pair"] = function()
		local arbre = QuaisWorld.rooms()[4]
		local inward, across = arbreAxes()
		local entry = assert(QuaisWorld.roomEntry("arbre"))
		local nearest, nearestId = math.huge, ""
		local byId: { [string]: ArbreLayout.Node } = {}
		for _, node in ArbreLayout do
			byId[node.id] = node
			local tile = assert(QuaisWorld.treeTile(node.id))
			local d = (tile.center.x - entry.x) ^ 2 + (tile.center.z - entry.z) ^ 2
			if d < nearest then
				nearest, nearestId = d, node.id
			end
		end
		assert(byId[nearestId].start, `{nearestId} is nearer the entry than the start`)
		local start = assert(QuaisWorld.treeTile(nearestId))
		-- the entry spot stands on the start plate
		assert(math.abs(entry.x - start.center.x) <= start.size.x / 2)
		assert(math.abs(entry.z - start.center.z) <= start.size.z / 2)
		-- the start plate is in line with the doorway, the first one walked on:
		-- all of it within the doorway's width
		local door = assert(QuaisWorld.door("arbre"))
		local off = (start.center.x - door.center.x) * across.x
			+ (start.center.z - door.center.z) * across.z
		assert(
			math.abs(off) + start.size.x / 2 <= door.width / 2,
			`the start plate is {off} studs off the doorway`
		)
		-- every other plate lies farther along the way in than the start row,
		-- in three columns across it
		local columns: { [number]: boolean } = {}
		for _, node in ArbreLayout do
			local tile = assert(QuaisWorld.treeTile(node.id))
			local ahead = (tile.center.x - start.center.x) * inward.x
				+ (tile.center.z - start.center.z) * inward.z
			assert(ahead >= -EPS, node.id .. " is behind the start")
			columns[math.floor(dot(tile.center, across) * 1000 + 0.5)] = true
		end
		local count = 0
		for _ in columns do
			count += 1
		end
		assert(count == 3, `{count} columns`)
		-- a strip per link, flat, inside the room, between two plates and
		-- overlapping none
		local walks = QuaisWorld.treeWalks()
		assert(#walks == #ArbreLayout - 1, `{#walks} walkways`)
		for _, walk in walks do
			assert(inside(arbre, walk.center, { "x", "z" }))
			assert(walk.size.y < 0.4 and walk.center.y - walk.size.y / 2 - arbre.floorY < EPS)
			assert(walk.size.x > 0 and walk.size.z > 0, "an empty walkway")
			for _, node in ArbreLayout do
				assert(
					not overlaps(walk, assert(QuaisWorld.treeTile(node.id))),
					"walkway on a plate"
				)
			end
		end
	end,

	["tree plates: their text turns with the way in"] = function()
		local inward = arbreAxes()
		-- a quarter turn reads upright walking in towards +z (checked in Play);
		-- the arbre is walked into towards -z: three quarters
		assert(inward.x == 0 and inward.z == -1, "the arbre is entered from its +z face")
		local yaw = QuaisWorld.treeYaw()
		assert(math.abs(yaw - (math.pi / 2 + math.atan2(inward.x, inward.z))) < EPS)
		assert(math.abs(math.sin(yaw) + 1) < EPS and math.abs(math.cos(yaw)) < EPS, tostring(yaw))
	end,

	["crate positions: in the crate area of the caisses, clear of its walls, deterministic"] = function()
		local caisses = QuaisWorld.rooms()[3]
		assert(caisses.id == "caisses")
		local area = QuaisWorld.crateArea()
		assert(table.isfrozen(area))
		local half = QuaisWorldLayout.crate.size / 2
		-- on the floor: a crate's half height over it
		assert(math.abs(area.center.y - (caisses.floorY + half)) < EPS)
		-- every crate of the area (its centre in it, its own half size around)
		-- lies in the room's footprint, WALL_MARGIN or more from every wall, and
		-- the room is only a bit bigger than the area
		local x1, x2 = minMax(caisses, "x")
		local z1, z2 = minMax(caisses, "z")
		local a1, a2 = minMax(area, "x")
		local b1, b2 = minMax(area, "z")
		for name, gap in
			{
				door = a1 - half - x1,
				back = x2 - (a2 + half),
				left = b1 - half - z1,
				right = z2 - (b2 + half),
			}
		do
			assert(gap >= WALL_MARGIN, `crates {gap} studs from the {name} wall`)
			assert(gap <= 8, `{gap} studs of bare floor by the {name} wall`)
		end
		-- room for the game: at least 24 x 24 studs of crate centres
		assert(area.size.x >= 24 and area.size.z >= 24)
		local rng = newRng(7)
		for i = 1, 300 do
			local p = QuaisWorld.cratePosition(rng, i)
			assert(inside(area, p, { "x", "y", "z" }), `crate {i} out of the crate area`)
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == "caisses", `crate {i} not in the caisses`)
		end
		local a = QuaisWorld.cratePosition(newRng(3), 1)
		local b = QuaisWorld.cratePosition(newRng(3), 1)
		assert(a.x == b.x and a.y == b.y and a.z == b.z)
		-- extreme and broken rngs still give a point in the area
		for _, v in { 0, 0.999999, 1, -5, 0 / 0 } do
			local p = QuaisWorld.cratePosition(constRng(v), 1)
			assert(inside(area, p, { "x", "z" }), `rng {v}`)
		end
		-- the crates stay off the entry spot's sign and every tree plate
		local sign = assert(QuaisWorld.signBox("caisses"))
		local reach: Box = {
			center = area.center,
			size = { x = area.size.x + 2 * half, y = area.size.y, z = area.size.z + 2 * half },
		}
		assert(not overlaps(reach, sign), "a crate in the sign")
	end,

	["the caisses is the real room E04 of the tower (step 44), its measured faces"] = function()
		local room = measuredFaces("caisses", REAL_CAISSES)
		assert(room.name == "The Crates")
		local x1, x2 = minMax(room, "x")
		local z1, z2 = minMax(room, "z")
		-- the doorway is on the -x face (east of its landing), a stud and a bit
		-- in front of it, facing -x towards the landing, opening into the room
		local door = assert(QuaisWorld.door("caisses"))
		assert(door.center.x < x1 and x1 - door.center.x < 1.5, tostring(door.center.x))
		assert(door.facing.x < -0.99, "the door faces the landing, west")
		assert(not door.solid and door.width == 14)
		assert(door.center.z > z1 + 7 and door.center.z < z2 - 7, "the doorway opens into the room")
		-- walked into: 4 studs inside the doorway, on the floor, across in the middle
		local p = assert(QuaisWorld.roomEntry("caisses"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "caisses")
		assert(math.abs(p.x - (REAL_CAISSES.xMin + 4)) < 1e-3, "4 studs inside the doorway")
		assert(math.abs(p.y - (REAL_CAISSES.floor + STAND)) < 1e-3)
		assert(math.abs(p.z - (z1 + z2) / 2) < 1e-3)
		assert(math.abs(p.z - door.center.z) < 7, "in line with the doorway")
		-- nothing grey is left of the old caisses (grey floor, slot x 12000)
		assert(p.x < 6000)
		assert(QuaisWorld.roomAt(assert(QuaisWorld.landing("caisses"))) == nil)
	end,

	["the arbre is the real room E05 of the tower (step 55), its measured faces"] = function()
		local room = measuredFaces("arbre", REAL_ARBRE)
		assert(room.name == "Skill Tree")
		local x1, x2 = minMax(room, "x")
		local z1, z2 = minMax(room, "z")
		-- the doorway is on the +z face (south of the room, like the
		-- registre's under it), facing +z towards the landing
		local door = assert(QuaisWorld.door("arbre"))
		assert(door.center.z > z2 and door.center.z - z2 < 1.5, tostring(door.center.z))
		assert(door.facing.z > 0.99, "the door faces the landing")
		assert(not door.solid and door.width == 14)
		assert(door.center.x > x1 + 7 and door.center.x < x2 - 7, "the doorway opens into the room")
		local p = assert(QuaisWorld.roomEntry("arbre"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "arbre")
		assert(math.abs(p.y - (REAL_ARBRE.floor + STAND)) < 1e-3)
		assert(math.abs(p.x - (x1 + x2) / 2) < 1e-3)
		assert(p.x < 6000)
		assert(QuaisWorld.roomAt(assert(QuaisWorld.landing("arbre"))) == nil)
		-- every plate and walkway is in the room, the start plate first through
		-- the doorway
		for _, node in ArbreLayout do
			local tile = assert(QuaisWorld.treeTile(node.id))
			local found2 =
				QuaisWorld.roomAt({ x = tile.center.x, y = room.floorY + 3, z = tile.center.z })
			assert(found2 and found2.id == "arbre", node.id)
		end
	end,

	["the titres is the real room E07 of the tower (step 77), its measured faces"] = function()
		local room = measuredFaces("titres", REAL_TITRES)
		local x1, x2 = minMax(room, "x")
		local z1, z2 = minMax(room, "z")
		-- about 40 x 40 outside: 38 x 40.8 inside
		assert(x2 - x1 > 37 and x2 - x1 < 40 and z2 - z1 > 39 and z2 - z1 < 42)
		-- the doorway is on the -z face, a stud and a bit in front of it,
		-- facing -z towards the landing
		local door = assert(QuaisWorld.door("titres"))
		assert(door.center.z < z1 and z1 - door.center.z < 1.5, tostring(door.center.z))
		assert(door.facing.z < -0.99, "the door faces the landing")
		assert(not door.solid and door.width == 14)
		assert(door.center.x > x1 + 7 and door.center.x < x2 - 7, "the doorway opens into the room")
		local p = assert(QuaisWorld.roomEntry("titres"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "titres")
		assert(math.abs(p.z - (REAL_TITRES.zMin + 4)) < 1e-3, "4 studs inside the doorway")
		assert(math.abs(p.y - (REAL_TITRES.floor + STAND)) < 1e-3)
		assert(math.abs(p.x - door.center.x) < 7, "in line with the doorway")
		assert(QuaisWorld.roomAt(assert(QuaisWorld.landing("titres"))) == nil)
	end,

	["the titres sign and the titles page stand side by side on its back wall"] = function()
		local room = assert(QuaisWorld.room("titres"))
		local sign = assert(QuaisWorld.sign("titres"))
		assert(sign.facing.x == 0 and sign.facing.z == -1, "facing the entry")
		local b = assert(QuaisWorld.signBox("titres"))
		local sx1, sx2 = minMax(b, "x")
		local sy1, sy2 = minMax(b, "y")
		local _, back = minMax(b, "z")
		-- against the back wall, a stud and a bit off it
		local gap = REAL_TITRES.zMax - back
		assert(gap > 1 and gap < 2, `the sign stands {gap} studs off the back wall`)
		-- the page the client mounts on it (QuaisTitlesBoardController)
		local page: Box = {
			center = {
				x = sign.center.x + PAGE_OFFSET.x,
				y = sign.center.y + PAGE_OFFSET.y,
				z = sign.center.z + PAGE_OFFSET.z,
			},
			size = { x = PAGE_STUDS.x, y = PAGE_STUDS.y, z = 0.1 },
		}
		local px1, px2 = minMax(page, "x")
		local py1, py2 = minMax(page, "y")
		-- side by side: the page on the sign's left (seen from the entry), apart
		assert(px2 < sx1, `the page (x {px1}..{px2}) overlaps the sign (x {sx1}..{sx2})`)
		assert(sx1 - px2 < 1, "the page stands right beside the sign")
		-- both inside the room, clear of the side walls by more than 3 studs
		assert(px1 > REAL_TITRES.xMin + 3, `the page is {px1 - REAL_TITRES.xMin} from the wall`)
		assert(sx2 < REAL_TITRES.xMax - 3, `the sign is {REAL_TITRES.xMax - sx2} from the wall`)
		assert(py1 > REAL_TITRES.floor and py2 < REAL_TITRES.ceiling, "the page leaves the room")
		assert(sy1 > REAL_TITRES.floor and sy2 < REAL_TITRES.ceiling, "the sign leaves the room")
		assert(inside(room, page.center, { "x", "y", "z" }), "the page is out of the room")
		-- the room's middle (where the roll spot is) is clear of both
		assert(room.center.z < page.center.z - 10 and room.center.z < sign.center.z - 10)
	end,

	["the boss is the real room E06 of the tower (step 88), its measured faces"] = function()
		local room = measuredFaces("boss", REAL_BOSS)
		local x1, x2 = minMax(room, "x")
		local z1, z2 = minMax(room, "z")
		-- the doorway is on the -x face, facing -x towards the landing
		local door = assert(QuaisWorld.door("boss"))
		assert(door.center.x < x1 and x1 - door.center.x < 1.5, tostring(door.center.x))
		assert(door.facing.x < -0.99, "the door faces the landing")
		assert(not door.solid and door.width == 14)
		assert(door.center.z > z1 + 7 and door.center.z < z2 - 7, "the doorway opens into the room")
		local p = assert(QuaisWorld.roomEntry("boss"))
		local found = QuaisWorld.roomAt(p)
		assert(found and found.id == "boss")
		assert(math.abs(p.x - (REAL_BOSS.xMin + 4)) < 1e-3, "4 studs inside the doorway")
		assert(math.abs(p.y - (REAL_BOSS.floor + STAND)) < 1e-3)
		assert(math.abs(p.z - door.center.z) < 7, "in line with the doorway")
		assert(QuaisWorld.roomAt(assert(QuaisWorld.landing("boss"))) == nil)
	end,

	["the boss room fits the fight"] = function()
		local Boss = require("../src/shared/Config/QuaisTuning").Boss
		local room = assert(QuaisWorld.room("boss"))
		-- a rectangle attack spans the room either way; a circle fits in it
		assert(room.size.x >= Boss.rectSize.x and room.size.z >= Boss.rectSize.x)
		assert(room.size.x >= 4 * Boss.circleRadius and room.size.z >= 4 * Boss.circleRadius)
		-- the dummy stands in the middle, inside the room
		local dummy = QuaisWorld.bossPart()
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = {
					x = dummy.center.x + sx * dummy.size.x / 2,
					y = dummy.center.y,
					z = dummy.center.z + sz * dummy.size.z / 2,
				}
				assert(inside(room, corner, { "x", "y", "z" }), "the dummy leaves the room")
			end
		end
		-- a player can step out of sword reach on every side, with room to dodge
		for _, axis in { "x", "z" } do
			local half = (room.size :: any)[axis] / 2
			assert(half > Boss.hitRange + 6, `{axis}: {half} studs from the boss to the wall`)
		end
		-- coming in through the door is out of reach: the fight starts on purpose
		local entry = assert(QuaisWorld.roomEntry("boss"))
		assert(not QuaisWorld.within(entry, QuaisWorld.bossCenter(), Boss.hitRange))
	end,

	["the rebirth room lies behind the boss room, its measured faces"] = function()
		local room = QuaisWorld.rebirthRoom()
		assert(table.isfrozen(room))
		local x1, x2 = minMax(room, "x")
		local y1, y2 = minMax(room, "y")
		local z1, z2 = minMax(room, "z")
		assert(math.abs(x1 - REAL_REBIRTH.xMin) < 0.01 and math.abs(x2 - REAL_REBIRTH.xMax) < 0.01)
		assert(
			math.abs(y1 - REAL_REBIRTH.floor) < 0.01 and math.abs(y2 - REAL_REBIRTH.ceiling) < 0.01
		)
		assert(math.abs(z1 - REAL_REBIRTH.zMin) < 0.01 and math.abs(z2 - REAL_REBIRTH.zMax) < 0.01)
		-- behind the boss room: past its back wall, farther from the tower
		local boss = assert(QuaisWorld.room("boss"))
		local _, bossBack = minMax(boss, "x")
		assert(x1 >= bossBack, "the rebirth room starts inside the boss room")
		local tower = QuaisWorld.tower()
		local function fromTower(b: Box): number
			return math.abs(b.center.x - tower.center.x) + math.abs(b.center.z - tower.center.z)
		end
		assert(fromTower(room) > fromTower(boss), "not behind the boss room")
		-- in no other room, and none of them is in it
		for _, other in QuaisWorld.rooms() do
			assert(not overlaps(room, other), `the rebirth room overlaps {other.id}`)
		end
		-- only as big as it needs: about 20 x 24 inside
		assert(room.size.x <= 24 and room.size.z <= 26)
	end,

	["the rebirth door: a 14 wide doorway in the boss room's back wall, facing the arena"] = function()
		local door = QuaisWorld.rebirthDoor()
		assert(table.isfrozen(door))
		assert(door.width == 14 and door.height == 16 and not door.solid)
		local f = door.facing
		assert(f.y == 0 and math.abs(f.x * f.x + f.z * f.z - 1) < 1e-3)
		assert(f.x < -0.99, "the door faces the boss room (west)")
		-- on the boss room's back wall, its foot on the arena's floor
		local boss = assert(QuaisWorld.room("boss"))
		assert(inside(boss, door.center, { "x", "y", "z" }), "the door is not in the boss room")
		assert(math.abs(door.center.y - door.height / 2 - boss.floorY) < 0.01)
		local room = QuaisWorld.rebirthRoom()
		local x1 = minMax(room, "x")
		assert(x1 - door.center.x > 0 and x1 - door.center.x < 1.5, "a wall's thickness away")
		-- the doorway opens into the rebirth room
		local z1, z2 = minMax(room, "z")
		assert(door.center.z > z1 + 7 and door.center.z < z2 - 7)
		-- and it does not stand on the boss dummy, nor on the boss room's own door
		assert(
			not overlaps(
				{ center = door.center, size = { x = 1, y = door.height, z = door.width } },
				QuaisWorld.bossPart()
			)
		)
	end,

	["the rebirth spot: on the rebirth room's floor, the room counts as in the zone"] = function()
		local spot = QuaisWorld.rebirthSpot()
		local room = QuaisWorld.rebirthRoom()
		assert(inside(room, spot, { "x", "y", "z" }), "the spot is not in the rebirth room")
		assert(math.abs(spot.y - (REAL_REBIRTH.floor + STAND)) < 0.01, "standing on the floor")
		assert(QuaisWorld.inRebirthRoom(spot))
		assert(QuaisWorld.inZone(spot))
		-- the rebirth room is no room of the session
		assert(QuaisWorld.roomAt(spot) == nil)
		assert(not QuaisWorld.inRebirthRoom(QuaisWorld.bossCenter()))
		assert(not QuaisWorld.inRebirthRoom(assert(QuaisWorld.landing("boss"))))
		for _, bad in { nil, 1, "x", { x = 0 / 0, y = 0, z = 0 } } :: { any } do
			assert(not QuaisWorld.inRebirthRoom(bad))
		end
	end,

	["the rebirth sign: inside the rebirth room, facing the way in, off the back wall"] = function()
		local sign = QuaisWorld.rebirthSign()
		assert(sign.size.x == 20 and sign.size.y == 10 and sign.size.z == 0.5)
		assert(sign.facing.x == -1 and sign.facing.z == 0, "facing the doorway")
		local room = QuaisWorld.rebirthRoom()
		local hx, hz = sign.size.z / 2, sign.size.x / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = {
						x = sign.center.x + sx * hx,
						y = sign.center.y + sy * sign.size.y / 2,
						z = sign.center.z + sz * hz,
					}
					assert(inside(room, corner, { "x", "y", "z" }), "the sign leaves the room")
				end
			end
		end
		local _, back = minMax(room, "x")
		local gap = back - (sign.center.x + hx)
		assert(gap > 1 and gap < 2, `{gap} studs off the back wall`)
		-- the spot is in front of it
		assert(QuaisWorld.rebirthSpot().x < sign.center.x - 5)
	end,

	["boss centre is in the boss room"] = function()
		local found = QuaisWorld.roomAt(QuaisWorld.bossCenter())
		assert(found and found.id == "boss")
	end,

	["signs: one per room, inside its room, a 20 x 10 board facing level"] = function()
		local tiles: { Box } = {}
		for _, node in ArbreLayout do
			table.insert(tiles, assert(QuaisWorld.treeTile(node.id)))
		end
		for _, room in QuaisWorld.rooms() do
			local sign = assert(QuaisWorld.sign(room.id), `no sign in {room.id}`)
			assert(table.isfrozen(sign), room.id)
			assert(sign.size.x == 20 and sign.size.y == 10 and sign.size.z == 0.5, room.id)
			local f = sign.facing
			assert(f.y == 0, `{room.id}: the sign leans`)
			assert(math.abs(f.x * f.x + f.z * f.z - 1) < EPS, `{room.id}: facing not a unit vector`)
			local b = assert(QuaisWorld.signBox(room.id))
			assert(QuaisWorld.within(b.center, sign.center, EPS), room.id)
			-- the whole board lies in the room's box (the registre's touches no wall)
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local corner = {
							x = b.center.x + sx * b.size.x / 2,
							y = b.center.y + sy * b.size.y / 2,
							z = b.center.z + sz * b.size.z / 2,
						}
						assert(
							inside(room, corner, { "x", "y", "z" }),
							`{room.id}: sign out of the room`
						)
					end
				end
			end
			-- the box turns the width across the facing and the thickness along it
			local across = if f.x ~= 0 then "z" else "x"
			local along = if f.x ~= 0 then "x" else "z"
			assert(math.abs((b.size :: any)[across] - 20) < EPS, room.id)
			assert(math.abs((b.size :: any)[along] - 0.5) < EPS, room.id)
			assert(math.abs(b.size.y - 10) < EPS, room.id)
			-- its readable face looks at the player coming in
			local entry = assert(QuaisWorld.roomEntry(room.id))
			local toEntry = (entry.x - sign.center.x) * f.x + (entry.z - sign.center.z) * f.z
			assert(toEntry > 0, `{room.id}: the sign turns its back to the entry`)
			-- it hides no tile or boss
			assert(not overlaps(b, QuaisWorld.bossPart()), room.id)
			for _, tile in tiles do
				assert(not overlaps(b, tile), `{room.id}: sign on a tree tile`)
			end
		end
		for _, bad in { "grenier", 1, nil, {}, 0 / 0 } :: { any } do
			assert(QuaisWorld.sign(bad) == nil)
			assert(QuaisWorld.signBox(bad) == nil)
		end
		local rgb = QuaisWorldLayout.signColor
		assert(rgb[1] == 14 and rgb[2] == 22 and rgb[3] == 48)
	end,

	["the registre sign: 1.5 studs off the back wall, facing the entry, verbatim"] = function()
		local sign = assert(QuaisWorld.sign("registre"))
		assert(sign.center.x == 5026.05 and sign.center.y == 196.6 and sign.center.z == -160.55)
		assert(sign.facing.x == 0 and sign.facing.y == 0 and sign.facing.z == 1)
		local b = assert(QuaisWorld.signBox("registre"))
		local back = b.center.z - b.size.z / 2
		assert(math.abs(back - (REAL_REGISTRE.zMin + 1.5)) < 1e-6, `back face at z {back}`)
		assert(math.abs(b.size.z - 0.5) < EPS and math.abs(b.size.x - 20) < EPS)
		-- along the wall: centred between the side walls, clear of both
		local x1, x2 = minMax(b, "x")
		assert(math.abs(x1 - 5016.05) < EPS and math.abs(x2 - 5036.05) < EPS)
		assert(x1 > REAL_REGISTRE.xMin and x2 < REAL_REGISTRE.xMax)
		-- y 191.6..201.6: above the floor, under the roof beams
		local y1, y2 = minMax(b, "y")
		assert(math.abs(y1 - 191.6) < 1e-6 and math.abs(y2 - 201.6) < 1e-6)
		assert(y1 > REAL_REGISTRE.floor and y2 < REAL_REGISTRE.ceiling)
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

	["crate slots: one per crate the area holds, in it, in the caisses, none overlapping"] = function()
		local Caisses = require("../src/shared/Core/Caisses")
		local slots = QuaisWorld.crateSlots()
		assert(table.isfrozen(slots))
		assert(#slots == Caisses.groundCapacity(), tostring(#slots))
		local area = QuaisWorld.crateArea()
		local apart = QuaisWorldLayout.crate.size + Caisses.CRATE_GAP
		for i, p in slots do
			assert(inside(area, p, { "x", "y", "z" }), `slot {i} out of the crate area`)
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == "caisses", `slot {i} not in the caisses`)
			for j = i + 1, #slots do
				local q = slots[j]
				local gap = math.max(math.abs(p.x - q.x), math.abs(p.z - q.z))
				assert(gap + EPS >= apart, `slots {i} and {j} {gap} apart`)
			end
		end
	end,
}
