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
-- the den's floor tiles (the Sol, turned with the tower: yaw -91.858 degrees
-- in Studio), the way in from the back wall to the doorway
local DEN_ALONG = { x = 0.9994743, z = 0.0324216 }

-- the world point `u` studs along the den square's way in and `v` across it
-- (+v on the left of a player coming in, towards +z), `y` high
local function onDenSquare(u: number, v: number, y: number): Pos
	local c = QuaisWorldLayout.strikeSquares.den.center
	local a = DEN_ALONG
	return { x = c.x + u * a.x - v * a.z, y = y, z = c.z + u * a.z + v * a.x }
end

-- the inner faces of the real crates room of the Studio place (E04 "Quai de
-- pêche", behind the door of step 44), sized from its game in round 10 (about
-- 68 x 82 around its collecting floor; the front wall and its doorway
-- unchanged), 44 high since round 10c (rule 33: was 22), measured there by
-- raycasts from its floor's centre. Its door is on its -x face.
local REAL_CAISSES = {
	xMin = 5030.12, -- the doorway (the middle of its threshold)
	xMax = 5111.926, -- the back wall
	zMin = -82.172,
	zMax = -14.136,
	floor = 262.58,
	ceiling = 306.58,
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
-- des titres", behind the door of step 77), sized from its game in round 10
-- (references 38 to 42: about 68 x 59 inside), 44 high since round 10c (was
-- 22), measured there by raycasts from its floor's centre. Its door is on its
-- -z face.
local REAL_TITRES = {
	xMin = 4899.23,
	xMax = 4967.266,
	zMin = -45.01, -- the doorway (the middle of its threshold)
	zMax = 13.777, -- the back wall
	floor = 336.83,
	ceiling = 380.83,
}

-- the inner faces of the real boss room of the Studio place (E06 "Arène de
-- Ronce", behind the door of step 88), an arena since round 10 (about 89 x 88
-- inside), 80 high since round 10c (was 40), measured there by raycasts from
-- its floor's centre. Its door is on its -x face.
local REAL_BOSS = {
	xMin = 5030.12, -- the doorway (the middle of its threshold)
	xMax = 5119.426, -- the back wall
	zMin = -92.056,
	zMax = -4.01,
	floor = 361.58,
	ceiling = 441.58,
}

-- the inner faces of the rebirth room of the Studio place ("E06b - Rebirth
-- Room", built behind E06's back wall), measured there by raycasts from its
-- floor's centre (44 high since round 10c, was 22). Its door is on its -x
-- face, in E06's back wall.
local REAL_REBIRTH = {
	xMin = 5119.99, -- the doorway (the rebirth room's side of E06's back wall)
	xMax = 5139.99, -- its back wall
	zMin = -46.254,
	zMax = -22.241,
	floor = 361.58,
	ceiling = 405.58,
}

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
		assert(rooms[1].name == "The Ledger" and rooms[4].name == "Upgrade Tree")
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
			local sign = QuaisWorld.signBox(room.id)
			assert(sign == nil or overlaps(sign, near), `{room.id}: sign`)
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
		assert(room.real and room.name == "The Smuggler's Chest")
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

	["the strike square: 32 x 32 near the centre of the den's floor, its edges on tile joints"] = function()
		local square = assert(QuaisWorld.strikeSquare("den"))
		assert(square.size.x == DEN_SQUARE and square.size.z == DEN_SQUARE)
		assert(square.size.y == 8, "the zone is 8 studs high, a jump included")
		-- rule 86: square with the floor tiles (the Sol's frame), its edges on
		-- the joints of its 4-stud tiles, which start at the Sol's corner (52 x
		-- 50.5): from the Sol's centre, joints at 2 mod 4 across its local x
		-- and 2.75 mod 4 along its local z (measured in Studio)
		local along = assert(QuaisWorld.strikeSquareAlong("den"))
		assert(math.abs(along.x - DEN_ALONG.x) < 1e-6 and math.abs(along.z - DEN_ALONG.z) < 1e-6)
		local dx, dz = square.center.x - REAL_DEN.floorX, square.center.z - REAL_DEN.floorZ
		local solX = -dx * DEN_ALONG.z + dz * DEN_ALONG.x -- the Sol's RightVector
		local solZ = -(dx * DEN_ALONG.x + dz * DEN_ALONG.z) -- its local z is -LookVector
		local function joint(value: number, phase: number): boolean
			local m = (value - phase) % 4
			return m < 0.02 or m > 3.98
		end
		for _, edge in { -DEN_SQUARE / 2, DEN_SQUARE / 2 } do
			assert(joint(solX + edge, 2), `an edge across at {solX + edge}`)
			assert(joint(solZ + edge, 2.75), `an edge along at {solZ + edge}`)
		end
		-- no further from the floor's centre than half a tile and a bit
		assert(math.abs(solX) <= 2.01 and math.abs(solZ) <= 2.01, `{solX}, {solZ}`)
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
		-- (6 or more: the square moved 2 studs across onto the tile joints)
		assert(sx1 - REAL_DEN.xMin > 6 and REAL_DEN.xMax - sx2 > 6)
		assert(sz1 - REAL_DEN.zMin > 6 and REAL_DEN.zMax - sz2 > 6)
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

	["the den's upgrades board: flat on the -z side wall, at the floor centre's x, square with it"] = function()
		local sign = assert(QuaisWorld.sign("den"))
		-- it faces into the room square with the wall (turned with the tower)
		assert(sign.facing.y == 0)
		assert(
			math.abs(sign.facing.x + DEN_ALONG.z) < 1e-6
				and math.abs(sign.facing.z - DEN_ALONG.x) < 1e-6
		)
		local b = assert(QuaisWorld.signBox("den"))
		local back = minMax(b, "z")
		-- on the wall (rule 24): its middle under 0.5 stud off the wall's face,
		-- its back never in it
		assert(math.abs(sign.center.z - REAL_DEN.zMin) < 0.5, `sign z {sign.center.z}`)
		assert(
			back > REAL_DEN.zMin - 0.5,
			`the sign's back at z {back}, the wall at {REAL_DEN.zMin}`
		)
		assert(math.abs(sign.center.x - REAL_DEN.floorX) < 0.01, `sign x {sign.center.x}`)
		-- left of the GUIDE sign (rule 36), 2 studs or more between them
		local guide = assert(QuaisWorld.guide("den"))
		local gap = (guide.center.x - guide.size.x / 2) - (sign.center.x + sign.size.x / 2)
		assert(gap >= 2 and gap <= 6, `{gap} studs between the board and the guide`)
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
		local centre = QuaisWorldLayout.strikeSquares.den.center
		local c = { x = centre.x, y = REAL_DEN.floor + STAND, z = centre.z }
		assert(QuaisWorld.strikeSquareAt(c) == "den", "the centre")
		-- its corners in its own frame, square with the floor tiles
		for _, d in { { 15.9, 15.9 }, { -15.9, -15.9 }, { 15.9, -15.9 }, { 0, 15.9 } } do
			assert(
				QuaisWorld.strikeSquareAt(onDenSquare(d[1], d[2], c.y)) == "den",
				`inside edge {d[1]}, {d[2]}`
			)
		end
		-- a jump still counts
		assert(QuaisWorld.strikeSquareAt({ x = c.x, y = c.y + 4, z = c.z }) == "den")
		-- 1 stud outside each side (the edge is at 16)
		for _, d in { { 17, 0 }, { -17, 0 }, { 0, 17 }, { 0, -17 } } do
			assert(
				QuaisWorld.strikeSquareAt(onDenSquare(d[1], d[2], c.y)) == nil,
				`1 stud outside {d[1]}, {d[2]}`
			)
		end
		-- turned with the tiles: a world-axis corner (16, 16) is 0.5 stud out
		assert(QuaisWorld.strikeSquareAt({ x = c.x + 15.9, y = c.y, z = c.z + 15.9 }) == nil)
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
		-- the two pages' anchors (rules 86 and 101): small upright portrait parts
		-- (7 x 10.11 studs, the pages' 630 x 910) floating over the square's two
		-- BACK corners, the loot page over the back-left one for a player who
		-- comes in by the door (+x face) and looks at the chest (-x: left is
		-- +z), the bonus page over the back-right one; both square with the
		-- floor tiles, facing the doorway, bottom edge 1.5 studs over the floor
		local room = assert(QuaisWorld.room("den"))
		local along = assert(QuaisWorld.strikeSquareAlong("den"))
		for _, spec in { { id = "den", side = 1 }, { id = "denBonus", side = -1 } } do
			local board = assert(QuaisWorld.board(spec.id), spec.id)
			assert(board.size.x == 7 and board.size.z == 0.2, spec.id)
			assert(
				math.abs(board.size.y - 7 * 910 / 630) < 0.01,
				`{spec.id} keeps the page's shape`
			)
			-- its middle 14.5 to the side: the corner (16) lies under its outer part
			local spot = onDenSquare(-DEN_SQUARE / 2, spec.side * 14.5, 0)
			assert(math.abs(board.center.x - spot.x) < 0.01, `{spec.id} x {board.center.x}`)
			assert(math.abs(board.center.z - spot.z) < 0.01, `{spec.id} z {board.center.z}`)
			assert(14.5 + board.size.x / 2 > DEN_SQUARE / 2, `{spec.id} covers its corner`)
			assert(
				math.abs(board.center.y - board.size.y / 2 - (REAL_DEN.floor + 1.5)) < 0.01,
				spec.id
			)
			-- upright, level, square with the tiles: it faces the doorway
			assert(board.facing.y == 0, spec.id)
			assert(math.abs(board.facing.x - along.x) < 1e-6, `{spec.id} faces the doorway`)
			assert(math.abs(board.facing.z - along.z) < 1e-6, `{spec.id} faces the doorway`)
			-- the whole square lies in front of it (a player anywhere on it reads it)
			local behind = (chest.x - board.center.x) * along.x
				+ (chest.z - board.center.z) * along.z
			assert(math.abs(behind - DEN_SQUARE / 2) < 0.01, spec.id)
			assert(inside(room, board.center, { "x", "y", "z" }), spec.id)
			local y1, y2 = board.center.y - board.size.y / 2, board.center.y + board.size.y / 2
			assert(y1 > REAL_DEN.floor and y2 < REAL_DEN.ceiling, spec.id)
			-- its width runs across the room (along z, turned 1.86 degrees): 4
			-- studs or more of floor between it and the side walls, and the
			-- back wall well behind it
			local half = board.size.x / 2 * along.x
			local bz1, bz2 = board.center.z - half, board.center.z + half
			assert(
				bz1 - REAL_DEN.zMin > 4 and REAL_DEN.zMax - bz2 > 4,
				`{spec.id} clear of the walls`
			)
			assert(board.center.x - REAL_DEN.xMin > 6, `{spec.id} clear of the back wall`)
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
		-- in the square's own frame (square with the floor tiles)
		local function local_(u: number, v: number): any
			local p = onDenSquare(u, v, rootY)
			return at(p.x, p.z)
		end
		local inner = {
			at(c.x, c.z),
			local_(-hx + 0.01, -hz + 0.01),
			local_(hx - 0.01, -hz + 0.01),
			local_(-hx + 0.01, hz - 0.01),
			local_(hx - 0.01, hz - 0.01),
			at(c.x, c.z, floor + 6), -- a jump
		}
		for i, p in inner do
			local room = QuaisWorld.roomAt(p)
			assert(room and room.id == "den", `point {i} is not in the den`)
			assert(QuaisWorld.strikeSquareAt(p) == "den", `point {i} is not on the square`)
		end
		local outer = {
			local_(-hx - 1, 0),
			local_(hx + 1, 0),
			local_(0, -hz - 1),
			local_(0, hz + 1),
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

	-- rule 35 (round 13, 2026-12-03): the crates spawn only on a pick-up pier
	-- in front of the entry, no longer over the whole floor (until round 10c
	-- this test asked for at most 8 studs of bare floor by every wall)
	["crate positions: on the caisses' pick-up pier in front of the entry, deterministic"] = function()
		local caisses = QuaisWorld.rooms()[3]
		assert(caisses.id == "caisses")
		local area = QuaisWorld.crateArea()
		assert(table.isfrozen(area))
		local half = QuaisWorldLayout.crate.size / 2
		local layout = (QuaisWorldLayout.crateAreas :: any).caisses
		-- on the deck: a crate's half height over its top, `lift` over the floor
		assert(layout.lift > 0 and layout.lift <= 1, "a low deck, stepped onto")
		assert(math.abs(area.center.y - (caisses.floorY + layout.lift + half)) < EPS)
		-- the deck, in the room's frame: `along` the way in, `across` it
		local deck = layout.deck
		local d = deck.along
		assert(d.y == 0 and math.abs(d.x * d.x + d.z * d.z - 1) < 1e-6, "along: a unit vector")
		local function onDeck(p: { x: number, z: number }): (number, number)
			local u, v = p.x - deck.center.x, p.z - deck.center.z
			return u * d.x + v * d.z, u * d.z - v * d.x
		end
		-- every crate of the area (its centre in it, its own half size around)
		-- lies on the deck, 1.5 studs or more inside its edge (the border posts
		-- stand 0.6 inside it, 0.9 wide)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = {
					x = area.center.x + sx * (area.size.x / 2 + half),
					z = area.center.z + sz * (area.size.z / 2 + half),
				}
				local along, across = onDeck(corner)
				assert(math.abs(along) <= deck.depth / 2 - 1.5, `a crate {along} along the deck`)
				assert(math.abs(across) <= deck.width / 2 - 1.5, `a crate {across} across the deck`)
			end
		end
		-- the deck lies in the room, WALL_MARGIN or more from every wall
		local x1, x2 = minMax(caisses, "x")
		local z1, z2 = minMax(caisses, "z")
		for _, sa in { -1, 1 } do
			for _, sc in { -1, 1 } do
				local a, c = sa * deck.depth / 2, sc * deck.width / 2
				local x = deck.center.x + a * d.x + c * d.z
				local z = deck.center.z + a * d.z - c * d.x
				assert(x - x1 >= WALL_MARGIN and x2 - x >= WALL_MARGIN, `deck corner x {x}`)
				assert(z - z1 >= WALL_MARGIN and z2 - z >= WALL_MARGIN, `deck corner z {z}`)
			end
		end
		-- in front of the entry: the deck in line with the doorway, the way in
		-- running along it, its near edge a short walk ahead of the entry spot
		local door = assert(QuaisWorld.door("caisses"))
		local inward = { x = -door.facing.x, z = -door.facing.z }
		assert(inward.x * d.x + inward.z * d.z > 0.99, "the deck runs along the way in")
		local _, doorAcross = onDeck(door.center)
		assert(math.abs(doorAcross) < 1, `the deck {doorAcross} studs off the doorway's line`)
		local entry = assert(QuaisWorld.roomEntry("caisses"))
		local entryAlong = onDeck(entry)
		local walk = -deck.depth / 2 - entryAlong
		assert(walk > 0 and walk <= 25, `{walk} studs from the entry spot to the deck`)
		-- a part of the room, not the whole floor: the deck at most 30% of the
		-- floor, the crates' reach at most 25%
		local floor = caisses.size.x * caisses.size.z
		assert(deck.depth * deck.width <= 0.3 * floor, "the deck covers the floor")
		assert(
			(area.size.x + 2 * half) * (area.size.z + 2 * half) <= 0.25 * floor,
			"the crates cover the floor"
		)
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
		-- rule 72: the Upgrade Tree, never "Skill Tree"
		assert(room.name == "Upgrade Tree")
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
		-- sized from its game (round 10): about 68 x 59 inside
		assert(x2 - x1 > 66 and x2 - x1 < 70 and z2 - z1 > 57 and z2 - z1 < 61)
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

	["the titres: the index flat on the back wall, the upgrades on the right wall, the circle in the middle"] = function()
		local room = assert(QuaisWorld.room("titres"))
		local x1, x2 = minMax(room, "x")
		local z1, z2 = minMax(room, "z")
		-- a board flat on a wall: square to the room (turned 1.86 degrees),
		-- its back 0.05 off the wall's face, inside the room, over the floor
		local function flat(
			id: string,
			wallFace: number,
			axis: string,
			width: number,
			height: number
		)
			local board = assert(QuaisWorld.board(id), id)
			assert(board.size.x == width and board.size.y == height and board.size.z == 0.2, id)
			local f = board.facing
			assert(f.y == 0 and math.abs(f.x * f.x + f.z * f.z - 1) < 1e-4, id)
			local back = (board.center :: any)[axis] - (f :: any)[axis] * 0.1
			local gap = math.abs(wallFace - back)
			assert(gap < 0.3, `{id}: {gap} studs off its wall`)
			assert(board.center.y - height / 2 > REAL_TITRES.floor + 1, id)
			assert(board.center.y + height / 2 < REAL_TITRES.ceiling - 2, id)
			assert(board.center.x > x1 and board.center.x < x2, id)
			assert(board.center.z > z1 and board.center.z < z2, id)
			return board
		end
		-- the index (reference 38): 28 wide, 16:9, on the back wall facing the
		-- entry, centred on the room
		local index = flat("titresIndex", REAL_TITRES.zMax, "z", 28, 15.75)
		assert(index.facing.z < -0.99, "the index faces the entry")
		assert(math.abs(index.center.x - room.center.x) < 1.5)
		-- rule 73: raised over the wainscot's cap line (top y 341.13) and
		-- under the bay's banner (bottom y 357.78), measured in Studio
		local bottom = index.center.y - 15.75 / 2
		local top = index.center.y + 15.75 / 2
		assert(bottom > 341.13 + 0.3 and top < 357.78 - 0.3, `the index spans {bottom} to {top}`)
		assert(bottom - REAL_TITRES.floor > 4, "raised off the floor")
		-- no upgrades board on the right wall (rule 65)
		assert(QuaisWorld.board("titresUpgrades") == nil)
		-- the roll circle in the middle of the floor, clear of the boards
		local circle = QuaisWorld.rollCircle()
		-- rule 74: 1.5 times the place's disc of 16 across, still inside the
		-- room with room to spare, clear of the boards on the walls
		assert(circle.radius == 12)
		assert(
			circle.center.x - circle.radius > x1 + 10 and circle.center.x + circle.radius < x2 - 10
		)
		assert(
			circle.center.z - circle.radius > z1 + 10 and circle.center.z + circle.radius < z2 - 10
		)
		assert(
			index.center.z - circle.center.z > circle.radius + 10,
			"the index is well past the circle"
		)
		assert(math.abs(circle.center.y - REAL_TITRES.floor) < 0.01)
		assert(math.abs(circle.center.x - room.center.x) < 1.5)
		assert(math.abs(circle.center.z - room.center.z) < 1.5)
		local c = circle.center
		assert(QuaisWorld.inRollCircle({ x = c.x, y = c.y + 3, z = c.z }))
		assert(QuaisWorld.inRollCircle({ x = c.x + 11.9, y = c.y + 3, z = c.z }))
		assert(not QuaisWorld.inRollCircle({ x = c.x + 12.1, y = c.y + 3, z = c.z }))
		assert(not QuaisWorld.inRollCircle({ x = c.x, y = c.y + 9, z = c.z }))
		for _, bad in { nil, 1, "x", { x = 0 / 0, y = 0, z = 0 } } :: { any } do
			assert(not QuaisWorld.inRollCircle(bad))
		end
		-- the room entry is out of the circle: rolling starts on purpose
		assert(not QuaisWorld.inRollCircle(assert(QuaisWorld.roomEntry("titres"))))
		-- the room panel stands on the left wall (+x), facing the room, off
		-- the index and the upgrades
		local sign = assert(QuaisWorld.sign("titres"))
		assert(sign.facing.x < -0.99, "the sign faces the room")
		local gap = REAL_TITRES.xMax - sign.center.x
		assert(gap > 1.2 and gap < 2, `the sign stands {gap} studs off the left wall`)
		-- a spot for the Robux stand, on the floor by the right wall
		local stand = assert(QuaisWorld.robuxStand("titres"))
		assert(math.abs(stand.center.y - REAL_TITRES.floor) < 0.01)
		assert(
			inside(
				room,
				{ x = stand.center.x, y = room.floorY + 3, z = stand.center.z },
				{ "x", "y", "z" }
			)
		)
		assert(stand.center.x - x1 < 6, "by the right wall")
		local dx, dz = stand.center.x - c.x, stand.center.z - c.z
		assert(math.sqrt(dx * dx + dz * dz) > circle.radius + 4, "off the circle")
		assert(QuaisWorld.robuxStand("boss") == nil and QuaisWorld.robuxStand(1) == nil)
	end,

	["guides: a standing board near each room's entry, inside the room, facing into it"] = function()
		local tiles: { Box } = {}
		for _, node in ArbreLayout do
			table.insert(tiles, assert(QuaisWorld.treeTile(node.id)))
		end
		local reach = QuaisWorld.crateArea()
		for _, room in QuaisWorld.rooms() do
			if room.id == "arbre" then
				-- rule 64: no guide panel in the tree room
				assert(QuaisWorld.guide("arbre") == nil, "the tree room has no guide")
				continue
			end
			local g = assert(QuaisWorld.guide(room.id), `no guide in {room.id}`)
			assert(table.isfrozen(g))
			-- 16:9, about 10 wide (the registre's 9: its front wall's width)
			assert(math.abs(g.size.x / g.size.y - 16 / 9) < 1e-3, room.id)
			assert(g.size.x >= 9 and g.size.x <= 10, room.id)
			local f = g.facing
			assert(f.y == 0 and math.abs(f.x * f.x + f.z * f.z - 1) < 1e-4, room.id)
			-- inside the room, its bottom over the floor and its top under 12
			-- (a guide hung from a gantry over the way in, rule 36 round 13b:
			-- its bottom over the heads, 7.5 studs over the floor)
			local hung = QuaisWorldLayout.hungGuides[room.id] == true
			-- the caisses' wall is turned 1.86 degrees with the tower: a board
			-- flat on it can lie 1 stud outside the room's axis-aligned box
			local slack = if room.id == "caisses" then 1.2 else 0
			local box: Box = {
				center = room.center,
				size = { x = room.size.x, y = room.size.y, z = room.size.z + 2 * slack },
			}
			assert(
				inside(box, { x = g.center.x, y = g.center.y, z = g.center.z }, { "x", "y", "z" }),
				room.id
			)
			assert(g.center.y - g.size.y / 2 > room.floorY + (if hung then 4 else 2), room.id)
			assert(hung or g.center.y + g.size.y / 2 < room.floorY + 12, room.id)
			-- near the entry: at most 13 studs inside the front wall (the door's
			-- plane), on the first stretch of a side wall (a hung guide: at most
			-- 20, over the way in; the rule 36 test checks the caisses' angle)
			local door = assert(QuaisWorld.door(room.id))
			local depth = (door.center.x - g.center.x) * door.facing.x
				+ (door.center.z - g.center.z) * door.facing.z
			assert(
				depth > 0 and depth < (if hung then 20 else 13),
				`{room.id}: the guide is {depth} studs inside`
			)
			-- its face looks at the player coming in (rule 36, round 13: until
			-- then this asked for the room's middle, which the caisses' guide,
			-- turned towards the door beside its room panel, no longer faces)
			local entry = assert(QuaisWorld.roomEntry(room.id))
			local toEntry = (entry.x - g.center.x) * f.x + (entry.z - g.center.z) * f.z
			assert(toEntry > 0, `{room.id}: the guide turns its back to the entry`)
			-- not on a tree plate, the boss, the den's square, the crates
			local hx = math.abs(f.z) * g.size.x / 2 + math.abs(f.x) * g.size.z / 2
			local hz = math.abs(f.x) * g.size.x / 2 + math.abs(f.z) * g.size.z / 2
			local b: Box = { center = g.center, size = { x = 2 * hx, y = g.size.y, z = 2 * hz } }
			for _, tile in tiles do
				assert(not overlaps(b, tile), `{room.id}: guide on a tree plate`)
			end
			assert(not overlaps(b, QuaisWorld.bossPart()), room.id)
			assert(not overlaps(b, assert(QuaisWorld.strikeSquare("den"))), room.id)
			local crates: Box = {
				center = reach.center,
				size = { x = reach.size.x + 3, y = 40, z = reach.size.z + 3 },
			}
			assert(not overlaps(b, crates), `{room.id}: guide in the crates`)
			local sign = QuaisWorld.signBox(room.id)
			assert(sign == nil or not overlaps(b, sign), `{room.id}: guide on the room panel`)
		end
		for _, bad in { "grenier", 1, nil, {}, 0 / 0 } :: { any } do
			assert(QuaisWorld.guide(bad) == nil)
		end
	end,

	["rule 62: the caisses' guide and room panel side by side, flat on the left wall near the entry"] = function()
		local g = assert(QuaisWorld.guide("caisses"))
		local s = assert(QuaisWorld.sign("caisses"))
		local room = assert(QuaisWorld.room("caisses"))
		local door = assert(QuaisWorld.door("caisses"))
		local f = g.facing
		-- one notice wall: the same facing, the two faces in one plane
		assert(s.facing.x == f.x and s.facing.y == f.y and s.facing.z == f.z, "one facing")
		local dx, dy, dz = s.center.x - g.center.x, s.center.y - g.center.y, s.center.z - g.center.z
		-- the boards' centres differ in thickness (0.3 and 0.5): their faces are
		-- 0.05 apart at most in depth, the centres 0.1 at most
		assert(math.abs(dx * f.x + dz * f.z) < 0.15, "the two boards on one wall")
		-- side by side: their edges 0.25 to 2 studs apart along the wall, their
		-- middles level
		local apart = math.abs(dx * f.z - dz * f.x)
		local gap = apart - g.size.x / 2 - s.size.x / 2
		assert(gap >= 0.25 and gap <= 2, `{gap} studs between the guide and the panel`)
		assert(math.abs(dy) < 0.5, "the middles level")
		-- on the LEFT wall for a player coming in: his right is the door's facing
		-- crossed with +y (he looks along -door.facing), so the left wall lies on
		-- the other side of the room's middle, and the boards face into the room
		local right = { x = door.facing.z, z = -door.facing.x }
		for name, b in { guide = g, panel = s } :: { [string]: any } do
			local side = (b.center.x - room.center.x) * right.x
				+ (b.center.z - room.center.z) * right.z
			assert(side < -room.size.z / 2 + 2, `the {name} is not on the left wall ({side})`)
			local into = f.x * -right.x + f.z * -right.z
			assert(into < 0, `the {name} does not face into the room`)
			-- flat on the wall: at most 0.6 studs off it, at least 0.05 clear
			local off = -side - room.size.z / 2
			assert(math.abs(off) < 2, name)
			-- near the entry: within 40 studs inside the front wall, its bottom
			-- 4 studs or more over the floor, its top under the ceiling
			local depth = (door.center.x - b.center.x) * door.facing.x
				+ (door.center.z - b.center.z) * door.facing.z
			assert(depth > 0 and depth <= 40, `the {name} is {depth} studs inside`)
			assert(b.center.y - b.size.y / 2 >= room.floorY + 4, name)
			assert(b.center.y + b.size.y / 2 <= room.floorY + 20, name)
		end
		-- the crates' reach is clear of the panel (the guides' test checks the guide)
		local area = QuaisWorld.crateArea()
		local reach: Box = {
			center = area.center,
			size = { x = area.size.x + 3, y = 40, z = area.size.z + 3 },
		}
		assert(not overlaps(reach, assert(QuaisWorld.signBox("caisses"))), "the panel on the pier")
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
		-- the dummy stands at the far side, inside the room, in line with the
		-- doorway; the attacks are drawn around the arena's middle
		local x1, x2 = minMax(room, "x")
		local boss = QuaisWorld.bossCenter()
		assert(boss.x - x1 > 0.6 * (x2 - x1), "the boss stands at the far side")
		local door = assert(QuaisWorld.door("boss"))
		assert(math.abs(boss.z - door.center.z) < 7, "in line with the doorway")
		local arena = QuaisWorld.arenaCenter()
		assert(math.abs(arena.x - room.center.x) < EPS and math.abs(arena.z - room.center.z) < EPS)
		assert(math.abs(arena.y - boss.y) < EPS)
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
		local x1b, x2b = minMax(room, "x")
		local z1b, z2b = minMax(room, "z")
		for name, gap in
			{ back = x2b - boss.x, front = boss.x - x1b, left = boss.z - z1b, right = z2b - boss.z }
		do
			assert(gap > Boss.hitRange + 6, `{name}: {gap} studs from the boss to the wall`)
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

	["signs: one per room but the boss and the tree, inside its room, a 20 x 10 board facing level"] = function()
		local tiles: { Box } = {}
		for _, node in ArbreLayout do
			table.insert(tiles, assert(QuaisWorld.treeTile(node.id)))
		end
		for _, room in QuaisWorld.rooms() do
			-- the boss room has none (rule 22): its fight window is on screen;
			-- nor the tree room (rule 72): its plates on the floor say it all
			if room.id == "boss" or room.id == "arbre" then
				assert(
					QuaisWorld.sign(room.id) == nil and QuaisWorld.signBox(room.id) == nil,
					room.id
				)
				continue
			end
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
						-- the boards flat on a turned wall (caisses, den: rules 62, 87)
						local slack = if room.id == "caisses" or room.id == "den" then 1.2 else 0
						local box: Box = {
							center = room.center,
							size = { x = room.size.x, y = room.size.y, z = room.size.z + 2 * slack },
						}
						assert(
							inside(box, corner, { "x", "y", "z" }),
							`{room.id}: sign out of the room`
						)
					end
				end
			end
			-- the box turns the width across the facing and the thickness along
			-- it (a sign square to a wall of a room turned 1.86 degrees is a
			-- little wider than its board)
			local across = if math.abs(f.x) > math.abs(f.z) then "z" else "x"
			local along = if math.abs(f.x) > math.abs(f.z) then "x" else "z"
			local c, sn =
				math.max(math.abs(f.x), math.abs(f.z)), math.min(math.abs(f.x), math.abs(f.z))
			assert(math.abs((b.size :: any)[across] - (20 * c + 0.5 * sn)) < EPS, room.id)
			assert(math.abs((b.size :: any)[along] - (0.5 * c + 20 * sn)) < EPS, room.id)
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

	["rule 33: the crates, titles and rebirth rooms are 44 high inside, the boss arena 80, each under what stands over it"] = function()
		local function high(id: string): number
			local r = assert(QuaisWorld.room(id))
			return r.center.y + r.size.y / 2 - r.floorY
		end
		-- twice their height before round 10c (22, 22, 40 and 22)
		assert(math.abs(high("caisses") - 44) < 1e-6, tostring(high("caisses")))
		assert(math.abs(high("titres") - 44) < 1e-6, tostring(high("titres")))
		assert(math.abs(high("boss") - 80) < 1e-6, tostring(high("boss")))
		local rebirth = QuaisWorld.rebirthRoom()
		local boss = assert(QuaisWorld.room("boss"))
		assert(math.abs(rebirth.center.y - rebirth.size.y / 2 - boss.floorY) < 1e-6, "one floor")
		assert(math.abs(rebirth.size.y - 44) < 1e-6, tostring(rebirth.size.y))
		-- the crates room stays under the boss arena's floor (1 stud thick),
		-- the first thing over it (measured in Studio: 98 studs over its floor)
		local caisses = assert(QuaisWorld.room("caisses"))
		assert(caisses.center.y + caisses.size.y / 2 + 1 <= boss.floorY - 1)
		-- the floors did not move (the stairs' landings and the doors line up)
		assert(math.abs(caisses.floorY - REAL_CAISSES.floor) < 1e-6)
		assert(math.abs(assert(QuaisWorld.room("titres")).floorY - REAL_TITRES.floor) < 1e-6)
		assert(math.abs(boss.floorY - REAL_BOSS.floor) < 1e-6)
	end,
}
