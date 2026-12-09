--!strict
-- The world of Les Quais, as plain geometry: the real rooms of the tower (the
-- registre workshop, the Smugglers' Den, the crates, the upgrade tree, the
-- titles and the boss arena, each behind its door; the den with its strike
-- square, its floating chest and its loot board, the caisses with their crate
-- area, the arbre with its walk-on plates, the boss with its dummy), the tower
-- of the Studio place with its landings and the door of each room on its
-- landing. Pure, no Roblox service, no Vector3: a position is a { x, y, z }
-- table of studs. Numbers in QuaisWorldLayout. The staircase is the tower's
-- own (drawn by the place's scripts): nothing here describes steps.
--
-- A Box is axis-aligned: `center` and full `size`. A room's box is the volume
-- above its floor where a character counts as being in that room. Every room
-- is a real room of the user's tower (`real`), entered on foot through its own
-- door: nothing is built away from the tower. Everything returned is frozen.
-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorldLayout = require("../Config/QuaisWorldLayout")

-- selene: allow(incorrect_standard_library_use)
local Zone2WorldLayout = require("../Config/Zone2WorldLayout")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")
-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

export type Pos = { x: number, y: number, z: number }
export type Box = { center: Pos, size: Pos }
export type Room = {
	id: string,
	name: string,
	center: Pos,
	size: Pos,
	floorY: number,
	real: boolean, -- a real room of the tower: always, since 2026-12-05
}
export type Rng = { NextNumber: (self: any) -> number }
-- The room panel's sign: `size` in its own frame (x across, y up, z its
-- thickness), `facing` the horizontal unit vector its readable face looks to.
export type Sign = { center: Pos, size: Pos, facing: Pos }
-- A room's door on its landing: `center` the middle of the doorway on the
-- wall's outer face, `facing` the horizontal unit vector to the landing,
-- `solid` when the wall behind has no opening.
export type Door = {
	center: Pos,
	facing: Pos,
	width: number,
	height: number,
	solid: boolean,
}

local L = QuaisWorldLayout
local ROOMS = QuaisRequests.ROOMS

local QuaisWorld = {}

local function pos(x: number, y: number, z: number): Pos
	return table.freeze({ x = x, y = y, z = z })
end

local function box(center: Pos, size: Pos): Box
	return table.freeze({ center = center, size = size })
end

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isPos(p: any): boolean
	return type(p) == "table" and isFinite(p.x) and isFinite(p.y) and isFinite(p.z)
end

local function contains(b: Box, p: Pos): boolean
	return math.abs(p.x - b.center.x) <= b.size.x / 2
		and math.abs(p.y - b.center.y) <= b.size.y / 2
		and math.abs(p.z - b.center.z) <= b.size.z / 2
end

-- Geometry, built once -------------------------------------------------------------

local STAND = L.standHeight

local rooms: { Room } = {}
local roomById: { [string]: Room } = {}

for _, id in ROOMS do
	local name = (L.names :: any)[id] or id
	local real = (L.realRooms :: any)[id]
	assert(real, `QuaisWorldLayout.realRooms has no {id}: every room is a room of the tower`)
	local c, s = real.center, real.size
	local room: Room = table.freeze({
		id = id,
		name = name,
		center = pos(c.x, c.y, c.z),
		size = pos(s.x, s.y, s.z),
		floorY = c.y - s.y / 2,
		real = true,
	})
	table.insert(rooms, room)
	roomById[id] = room
end
table.freeze(rooms)

-- The tower of the Studio place, its landings and the doors.
local tower = box(
	pos(L.tower.center.x, L.tower.center.y, L.tower.center.z),
	pos(L.tower.size.x, L.tower.size.y, L.tower.size.z)
)
local DOORS = L.doors
local landings: { [string]: Pos } = {}
local entries: { [string]: Pos } = {}
local doors: { [string]: Door } = {}
local doorTouches: { [string]: Sign } = {}
for _, room in rooms do
	local top = (L.landings :: any)[room.id]
	landings[room.id] = pos(top.x, top.y + STAND, top.z)
	local d = (DOORS.rooms :: any)[room.id]
	local c, f = d.center, d.facing
	local width: number = d.width or DOORS.width
	doors[room.id] = table.freeze({
		center = pos(c.x, c.y, c.z),
		facing = pos(f.x, f.y, f.z),
		width = width,
		height = DOORS.height,
		solid = d.solid == true,
	})
	-- the touch part: from the wall's face touchDepth towards the landing,
	-- touchHeight up from the landing's top, as wide as the door
	local half = DOORS.touchDepth / 2
	doorTouches[room.id] = table.freeze({
		center = pos(
			c.x + f.x * half,
			c.y - DOORS.height / 2 + DOORS.touchHeight / 2,
			c.z + f.z * half
		),
		size = pos(width, DOORS.touchHeight, DOORS.touchDepth),
		facing = pos(f.x, f.y, f.z),
	})
end
for _, room in rooms do
	-- standing on its floor, just inside its door: on the face of the box its
	-- `doorFace` names (the den's door is on its +x face, the caisses' and the
	-- boss's on their -x face, the arbre's on its +z face, the titres' on its
	-- -z face), the +z face when it names none
	-- (the registre's), across in the box's middle, or at `entryAcross` when
	-- the room says so (the titres', grown sideways away from its doorway)
	local real = (L.realRooms :: any)[room.id]
	local inset = real.entryInset
	local face = real.doorFace or { x = 0, z = 1 }
	local across = real.entryAcross
	entries[room.id] = pos(
		if face.x ~= 0
			then room.center.x + face.x * (room.size.x / 2 - inset)
			else across or room.center.x,
		room.floorY + STAND,
		if face.z ~= 0
			then room.center.z + face.z * (room.size.z / 2 - inset)
			else across or room.center.z
	)
end

-- The tree's plates: from the arbre's centre, `firstRowOffset` plus a row's
-- spacing per row along the way in (from its door to its back: the opposite
-- of its real room's `doorFace`, +z for a room without one), a column's
-- spacing per column across it, column +1 on the left of a player coming in
-- (across = (inward.z, 0, -inward.x): +x when walking in towards +z).
local tiles: { [string]: Box } = {}
local walks: { Box } = {}
local treeYaw: number
do
	local arbre = roomById.arbre
	local T = L.tree
	local real = (L.realRooms :: any).arbre
	local face = if real and real.doorFace then real.doorFace else { x = 0, z = -1 }
	local inX, inZ = -face.x, -face.z
	local acX, acZ = inZ, -inX
	-- the plates' quarter turn reads upright from the entry towards +z
	-- (checked in Play); a way in along another axis turns them with it
	treeYaw = math.pi / 2 + math.atan2(inX, inZ)
	local function plateCentre(col: number, row: number): (number, number)
		local along = T.firstRowOffset + row * T.rowSpacing
		return arbre.center.x + col * T.columnSpacing * acX + along * inX,
			arbre.center.z + col * T.columnSpacing * acZ + along * inZ
	end
	for _, node in ArbreLayout do
		local x, z = plateCentre(node.slot.col, node.slot.row)
		tiles[node.id] = box(
			pos(x, arbre.floorY + T.plateHeight / 2, z),
			pos(T.plateSize, T.plateHeight, T.plateSize)
		)
	end
	-- a flat strip between the facing edges of two linked plates (they share a
	-- column or a row: their centres share x or z)
	local byId: { [string]: ArbreLayout.Node } = {}
	for _, node in ArbreLayout do
		byId[node.id] = node
	end
	local half = T.plateSize / 2
	for _, node in ArbreLayout do
		for _, otherId in node.neighbours do
			local other = byId[otherId]
			local ax, az = plateCentre(node.slot.col, node.slot.row)
			local bx, bz = plateCentre(other.slot.col, other.slot.row)
			local y = arbre.floorY + T.walkHeight / 2
			if math.abs(ax - bx) < 1e-6 then
				local lo, hi = math.min(az, bz) + half, math.max(az, bz) - half
				table.insert(
					walks,
					box(pos(ax, y, (lo + hi) / 2), pos(T.walkWidth, T.walkHeight, hi - lo))
				)
			else
				local lo, hi = math.min(ax, bx) + half, math.max(ax, bx) - half
				table.insert(
					walks,
					box(pos((lo + hi) / 2, y, az), pos(hi - lo, T.walkHeight, T.walkWidth))
				)
			end
		end
	end
end
table.freeze(walks)

-- The crate area of the caisses (QuaisWorldLayout.crateAreas), on its pier:
-- `lift` studs over the floor (the deck's top).
local crateArea: Box
do
	local caisses = roomById.caisses
	local a = (L.crateAreas :: any).caisses
	local h = L.crate.size
	crateArea = box(
		pos(a.center.x, caisses.floorY + (a.lift or 0) + h / 2, a.center.z),
		pos(a.size.x, h, a.size.z)
	)
end

-- The crate slots: Caisses.groundGrid's columns x rows spread over the whole
-- crate area, so two neighbours are at least a crate plus Caisses.CRATE_GAP
-- apart (no crate ever overlaps another).
local crateSlots: { Pos } = {}
do
	local columns, rows = Caisses.groundGrid()
	local c, size = crateArea.center, crateArea.size
	for i = 0, columns - 1 do
		for j = 0, rows - 1 do
			local x = c.x
				- size.x / 2
				+ (if columns > 1 then size.x * i / (columns - 1) else size.x / 2)
			local z = c.z - size.z / 2 + (if rows > 1 then size.z * j / (rows - 1) else size.z / 2)
			table.insert(crateSlots, pos(x, c.y, z))
		end
	end
	table.freeze(crateSlots)
end

-- The rebirth room behind the boss room (QuaisWorldLayout.rebirthRoom): no
-- room of the session, a box of its own, its door, spot and sign.
local rebirthRoom: Box
local rebirthDoor: Door
local rebirthSpot: Pos
local rebirthSign: Sign
do
	local R = L.rebirthRoom
	local c, size = R.center, R.size
	rebirthRoom = box(pos(c.x, c.y, c.z), pos(size.x, size.y, size.z))
	local d = R.door
	rebirthDoor = table.freeze({
		center = pos(d.center.x, d.center.y, d.center.z),
		facing = pos(d.facing.x, d.facing.y, d.facing.z),
		width = d.width,
		height = DOORS.height,
		solid = false,
	})
	rebirthSpot = pos(R.spot.x, c.y - size.y / 2 + STAND, R.spot.z)
	local sg = R.sign
	rebirthSign = table.freeze({
		center = pos(sg.center.x, sg.center.y, sg.center.z),
		size = pos(sg.size.x, sg.size.y, sg.size.z),
		facing = pos(sg.facing.x, sg.facing.y, sg.facing.z),
	})
end

local bossRoom = roomById.boss
-- the boss stands on its spot at the arena's far side (QuaisWorldLayout
-- .boss.spot), its middle half its height over the floor; the attacks are
-- drawn around the arena's middle, at the same height
local bossCenter = pos(L.boss.spot.x, bossRoom.floorY + L.boss.size.y / 2, L.boss.spot.z)
local arenaCenter = pos(L.arena.center.x, bossCenter.y, L.arena.center.z)

-- The round arena (QuaisWorldLayout.arena): its gates on the circle, each
-- facing into it, and the exit spot (standing height).
export type ArenaGate = { center: Pos, facing: Pos, width: number }
export type Arena = {
	center: Pos, -- on the floor
	radius: number,
	gates: { [string]: ArenaGate },
	exit: Pos,
}
local arena: Arena
do
	local A = L.arena
	local gates: { [string]: ArenaGate } = {}
	for id, degrees in A.gates :: { [string]: number } do
		local a = math.rad(degrees)
		local cx, cz = math.cos(a), math.sin(a)
		gates[id] = table.freeze({
			center = pos(A.center.x + cx * A.radius, bossRoom.floorY, A.center.z + cz * A.radius),
			facing = pos(-cx, 0, -cz),
			width = A.gateWidth,
		})
	end
	arena = table.freeze({
		center = pos(A.center.x, bossRoom.floorY, A.center.z),
		radius = A.radius,
		gates = table.freeze(gates),
		exit = pos(A.exit.x, bossRoom.floorY + STAND, A.exit.z),
	})
end

-- The GUIDE sign of each room (QuaisWorldLayout.guides), shaped like a sign.
local guides: { [string]: Sign } = {}
for id, g in L.guides :: any do
	local c, size, f = g.center, g.size, g.facing
	guides[id] = table.freeze({
		center = pos(c.x, c.y, c.z),
		size = pos(size.x, size.y, size.z),
		facing = pos(f.x, f.y, f.z),
	})
end

-- The titres' roll circle (QuaisWorldLayout.rollCircle), on its floor.
local rollCircle = table.freeze({
	center = pos(L.rollCircle.center.x, L.rollCircle.center.y, L.rollCircle.center.z),
	radius = L.rollCircle.radius,
})

-- The Robux stand spots (QuaisWorldLayout.robuxStands), by room.
local robuxStands: { [string]: { center: Pos, facing: Pos } } = {}
for id, r in L.robuxStands :: any do
	robuxStands[id] = table.freeze({
		center = pos(r.center.x, r.center.y, r.center.z),
		facing = pos(r.facing.x, r.facing.y, r.facing.z),
	})
end

-- The room panel's signs (QuaisWorldLayout.signs), one per room.
local signs: { [string]: Sign } = {}
local signBoxes: { [string]: Box } = {}
for _, room in rooms do
	local s = (L.signs :: any)[room.id]
	if s then
		local c, size, f = s.center, s.size, s.facing
		signs[room.id] = table.freeze({
			center = pos(c.x, c.y, c.z),
			size = pos(size.x, size.y, size.z),
			facing = pos(f.x, f.y, f.z),
		})
		-- a horizontal facing: the sign's width runs along (-f.z, 0, f.x)
		local hx = math.abs(f.z) * size.x / 2 + math.abs(f.x) * size.z / 2
		local hz = math.abs(f.x) * size.x / 2 + math.abs(f.z) * size.z / 2
		signBoxes[room.id] = box(pos(c.x, c.y, c.z), pos(2 * hx, size.y, 2 * hz))
	end
end

-- The strike squares (QuaisWorldLayout.strikeSquares): a floor zone, `center`
-- the middle of its volume; the floor marking lies at its bottom face. Its
-- `size` is in its own frame: x along `along` (a horizontal unit vector, the
-- room's floor tiles: the tower is turned 1.86 degrees), z across it, y up.
-- The chests floating over them and the loot boards on a wall.
local strikeSquares: { [string]: Box } = {}
local strikeAlong: { [string]: Pos } = {}
local chests: { [string]: Pos } = {}
local boards: { [string]: Sign } = {}
for id, sq in L.strikeSquares :: any do
	strikeSquares[id] =
		box(pos(sq.center.x, sq.center.y, sq.center.z), pos(sq.size.x, sq.size.y, sq.size.z))
	local a = sq.along or { x = 1, y = 0, z = 0 }
	local length = math.sqrt(a.x * a.x + a.z * a.z)
	strikeAlong[id] = pos(a.x / length, 0, a.z / length)
end

-- Whether `p` is inside the strike square `id` (its own frame: turned with
-- the floor tiles; y straight up).
local function onSquare(id: string, p: Pos): boolean
	local square, a = strikeSquares[id], strikeAlong[id]
	local dx, dz = p.x - square.center.x, p.z - square.center.z
	local along = dx * a.x + dz * a.z
	local across = -dx * a.z + dz * a.x
	return math.abs(along) <= square.size.x / 2
		and math.abs(across) <= square.size.z / 2
		and math.abs(p.y - square.center.y) <= square.size.y / 2
end
for id, c in L.chests :: any do
	chests[id] = pos(c.center.x, c.center.y, c.center.z)
end
for id, b in L.boards :: any do
	local c, size, f = b.center, b.size, b.facing
	boards[id] = table.freeze({
		center = pos(c.x, c.y, c.z),
		size = pos(size.x, size.y, size.z),
		facing = pos(f.x, f.y, f.z),
	})
end

-- Zone 2 (Helion Sands) ------------------------------------------------------------
-- Its rooms are described in their own frame (Zone2WorldLayout): origin the
-- middle of the door's sill on the room's floor, `along` into the room,
-- `across` to the right of a player walking in. They are kept apart from
-- `rooms` (zone 1's six, which the world service and the views walk), but
-- roomAt, landing, door, doorTouch, roomEntry and strikeSquareAt know them.

type Frame = { origin: Pos, along: Pos, across: Pos }

local Z2 = Zone2WorldLayout
local zone2Rooms: { Room } = {}

-- the annex of the zone 2 tree: a box turned as E05, tested in its own frame
-- (along into it, across to the left of a player walking in)
local ANNEX = (Z2 :: any).treeAnnex
local tree2Tiles: { [string]: Box } = {}
for id, c in ANNEX.centres do
	tree2Tiles[id] = box(
		pos(c.x, c.y + ANNEX.plateHeight / 2, c.z),
		pos(ANNEX.plateSize, ANNEX.plateHeight, ANNEX.plateSize)
	)
end

local function inAnnex(p: Pos): boolean
	local o, a = ANNEX.origin, ANNEX.along
	local dx, dz = p.x - o.x, p.z - o.z
	local along = dx * a.x + dz * a.z
	local across = dx * a.z - dz * a.x
	return along >= ANNEX.alongRange[1]
		and along <= ANNEX.alongRange[2]
		and across >= ANNEX.acrossRange[1]
		and across <= ANNEX.acrossRange[2]
		and p.y >= o.y - 1
		and p.y <= o.y + ANNEX.height
end
local frames: { [string]: Frame } = {}
-- a room's box in its own frame: along 0 .. depth, across acrossMin ..
-- acrossMax, y floor .. height
type Bounds = { depth: number, acrossMin: number, acrossMax: number, floor: number, height: number }
local zone2Sizes: { [string]: Bounds } = {}

-- A place { along, across, y } of a room's frame, in the world.
local function toWorld(f: Frame, along: number, across: number, y: number): Pos
	return pos(
		f.origin.x + f.along.x * along + f.across.x * across,
		f.origin.y + y,
		f.origin.z + f.along.z * along + f.across.z * across
	)
end

-- A world position in a room's frame: along, across, height above the floor.
local function toLocal(f: Frame, p: Pos): (number, number, number)
	local dx, dz = p.x - f.origin.x, p.z - f.origin.z
	return dx * f.along.x + dz * f.along.z, dx * f.across.x + dz * f.across.z, p.y - f.origin.y
end

for _, id in QuaisRequests.ZONE2_ROOMS do
	local r = (Z2.rooms :: any)[id]
	assert(r, `Zone2WorldLayout.rooms has no {id}`)
	local fx, fz = r.facing.x, r.facing.z
	local length = math.sqrt(fx * fx + fz * fz)
	fx, fz = fx / length, fz / length
	-- into the room is minus the facing; right of a player walking in is
	-- along x up: (-along.z, 0, along.x)
	local along = pos(-fx, 0, -fz)
	local across = pos(fz, 0, -fx)
	local floorY = r.doorCenter.y - Z2.door.height / 2
	local frame: Frame = table.freeze({
		origin = pos(r.doorCenter.x, floorY, r.doorCenter.z),
		along = along,
		across = across,
	})
	frames[id] = frame
	local bounds: Bounds = {
		depth = r.depth,
		acrossMin = r.acrossMin or -r.width / 2,
		acrossMax = r.acrossMax or r.width / 2,
		floor = r.floor or 0,
		height = r.height,
	}
	zone2Sizes[id] = bounds
	-- the world box that holds the room (the room is turned a little with
	-- the tower: the box is a hair larger than the room)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, corner in
		{
			{ 0, bounds.acrossMin },
			{ 0, bounds.acrossMax },
			{ 1, bounds.acrossMin },
			{ 1, bounds.acrossMax },
		}
	do
		local c = toWorld(frame, corner[1] * r.depth, corner[2], 0)
		minX, maxX = math.min(minX, c.x), math.max(maxX, c.x)
		minZ, maxZ = math.min(minZ, c.z), math.max(maxZ, c.z)
	end
	local tall = bounds.height - bounds.floor
	local room: Room = table.freeze({
		id = id,
		name = r.name,
		center = pos((minX + maxX) / 2, floorY + bounds.floor + tall / 2, (minZ + maxZ) / 2),
		size = pos(maxX - minX, tall, maxZ - minZ),
		floorY = floorY,
		real = true,
	})
	table.insert(zone2Rooms, room)
	roomById[id] = room
	landings[id] = toWorld(frame, -Z2.landingOffset, 0, STAND)
	entries[id] = toWorld(frame, r.entryInset, 0, STAND)
	local doorFacing = pos(fx, 0, fz)
	doors[id] = table.freeze({
		center = pos(r.doorCenter.x, r.doorCenter.y, r.doorCenter.z),
		facing = doorFacing,
		width = Z2.door.width,
		height = Z2.door.height,
		solid = false,
	})
	local half = DOORS.touchDepth / 2
	doorTouches[id] = table.freeze({
		center = pos(
			r.doorCenter.x + fx * half,
			floorY + DOORS.touchHeight / 2,
			r.doorCenter.z + fz * half
		),
		size = pos(Z2.door.width, DOORS.touchHeight, DOORS.touchDepth),
		facing = doorFacing,
	})
	local b = r.board
	if b then
		local c = toWorld(frame, b.center.along, b.center.across, b.center.y)
		local fxw = along.x * b.faces.along + across.x * b.faces.across
		local fzw = along.z * b.faces.along + across.z * b.faces.across
		local n = math.sqrt(fxw * fxw + fzw * fzw)
		boards[id] = table.freeze({
			center = c,
			size = pos(b.size.w, b.size.h, 0.2),
			facing = pos(fxw / n, 0, fzw / n),
		})
	end
	if r.chest then
		chests[id] = toWorld(frame, r.chest.along, r.chest.across, r.chest.y)
	end
	local sq = r.strikeSquare
	if sq then
		strikeSquares[id] = box(
			toWorld(frame, sq.center.along, sq.center.across, sq.center.y),
			pos(sq.size.along, sq.size.y, sq.size.across)
		)
		strikeAlong[id] = along
	end
end
table.freeze(zone2Rooms)

-- The incubators' plates (rule 133), in their room's frame.
local INCUBATORS = (Z2.rooms :: any).incubateurs
local plateCenters: { Pos } = {}
for _, p in INCUBATORS.plates do
	table.insert(plateCenters, toWorld(frames.incubateurs, p.along, p.across, p.y))
end
table.freeze(plateCenters)
-- the machines' feet, one per plate (the client hangs each one's label)
local machineFeet: { Pos } = {}
for _, m in INCUBATORS.machines do
	table.insert(machineFeet, toWorld(frames.incubateurs, m.along, m.across, m.y))
end
table.freeze(machineFeet)

-- Whether `p` is inside zone 2 room `id` (its own frame, so the turn of the
-- tower does not let the room's box spill over its walls).
local function inZone2Room(id: string, p: Pos): boolean
	local along, across, y = toLocal(frames[id], p)
	local b = zone2Sizes[id]
	return along >= 0
		and along <= b.depth
		and across >= b.acrossMin
		and across <= b.acrossMax
		and y >= b.floor
		and y <= b.height
end

-- The spots of zone 2's upper rooms, in the world: the observatory's three
-- buttons (special key -> place), the merchant's and the boss's spots, the
-- rebirth spot and the portal behind the throne.
local function spot(id: string, l: any): Pos
	return toWorld(frames[id], l.along, l.across, l.y)
end
local SPECIAL_ROOM = (Z2.rooms :: any).speciales
local specialButtons: { [string]: Pos } = {}
for key, l in SPECIAL_ROOM.buttons do
	specialButtons[key] = spot("speciales", l)
end
table.freeze(specialButtons)
local PALAIS = (Z2.rooms :: any).palais
local MARCHAND = (Z2.rooms :: any).marchand
-- the Sovereign's arena (landing 176), on the palace's floor
local PALAIS_ARENA = PALAIS.arena
local palaisArena = table.freeze({
	center = spot(
		"palais",
		{ along = PALAIS_ARENA.center.along, across = PALAIS_ARENA.center.across, y = 0 }
	),
	radius = PALAIS_ARENA.radius,
	exit = spot(
		"palais",
		{ along = PALAIS_ARENA.exit.along, across = PALAIS_ARENA.exit.across, y = STAND }
	),
})
local bazaarStalls: { [string]: Pos } = {}
for id, l in MARCHAND.stalls do
	bazaarStalls[id] = spot("marchand", l)
end
table.freeze(bazaarStalls)
local zone2Spots: { [string]: Pos } = table.freeze({
	merchant = spot("marchand", MARCHAND.merchantSpot),
	countdown = spot("marchand", MARCHAND.countdownSpot),
	boss = spot("palais", PALAIS.bossSpot),
	rebirth = spot("palais", PALAIS.rebirthSpot),
	portal = spot("palais", PALAIS.portalCenter),
})

local function byRoom<T>(map: { [string]: T }, id: any): T?
	if type(id) ~= "string" then
		return nil
	end
	return map[id]
end

-- API -----------------------------------------------------------------------------

--- The six rooms, in the order of QuaisRequests.ROOMS, each a room of the
--- tower, bottom to top.
function QuaisWorld.rooms(): { Room }
	return rooms
end

--- The room with this id, or nil.
function QuaisWorld.room(id: any): Room?
	if type(id) ~= "string" then
		return nil
	end
	return roomById[id]
end

--- The tower room of the Studio place (`Piece carree`), as measured there.
function QuaisWorld.tower(): Box
	return tower
end

--- Where a character stands on the tower's landing of `room` (the landing's
--- top + standHeight, root part height), or nil for anything not a room.
function QuaisWorld.landing(room: any): Pos?
	return byRoom(landings, room)
end

--- The door of `room` on its tower landing (QuaisWorldLayout.doors), or nil
--- for anything not a room. Every room has one, the registre included.
function QuaisWorld.door(room: any): Door?
	return byRoom(doors, room)
end

--- The invisible touch part in front of the door of `room`: walking into it
--- buys the door (once open, the player walks in through it). `size` in its own frame
--- (x across, y up, z from the wall to the landing); the server makes it
--- CFrame.lookAt(center, center + facing). nil for anything not a room.
function QuaisWorld.doorTouch(room: any): Sign?
	return byRoom(doorTouches, room)
end

--- Where a character entering the room stands, inside it, root part height:
--- on its floor just inside its door (4 studs behind the doorway, on the face of the box
--- that holds it: QuaisWorldLayout.realRooms doorFace, +z by default). Nil for
--- anything not a room.
function QuaisWorld.roomEntry(room: any): Pos?
	return byRoom(entries, room)
end

--- The room panel's sign of `room` (QuaisWorldLayout.signs), or nil for
--- anything not a room. The server makes a part of it whose Front face looks
--- along `facing`: CFrame.lookAt(center, center + facing), Size (x, y, z).
function QuaisWorld.sign(room: any): Sign?
	return byRoom(signs, room)
end

--- The world axis-aligned box a sign fills (its width and thickness turned
--- to the world axes by its facing), or nil for anything not a room.
function QuaisWorld.signBox(room: any): Box?
	return byRoom(signBoxes, room)
end

--- The room whose volume holds `p`, or nil (on the tower outside a room,
--- outside, or a broken position).
function QuaisWorld.roomAt(p: any): Room?
	if not isPos(p) then
		return nil
	end
	for _, room in rooms do
		if contains(room, p) then
			return room
		end
	end
	for _, room in zone2Rooms do
		if inZone2Room(room.id, p) then
			return room
		end
	end
	-- the annex of the tree of zone 2 is part of the tree room
	if inAnnex(p) then
		return roomById.arbre
	end
	return nil
end

--- Whether `p` stands in the annex of the zone 2 tree (behind E05).
function QuaisWorld.inTreeAnnex(p: any): boolean
	return isPos(p) and inAnnex(p)
end

--- The plate of zone 2 tree node `id` (its box on the annex's floor), or nil.
function QuaisWorld.tree2Tile(id: any): Box?
	if type(id) ~= "string" then
		return nil
	end
	return tree2Tiles[id]
end

--- Whether the plates of the zone 2 tree are measured in Studio (they are
--- then bought standing on them).
function QuaisWorld.tree2Measured(): boolean
	return ANNEX.measured == true
end

--- The incubators' feet (landing 110), machine 1 to 6, on the floor: the
--- client hangs each one's label (tornado, ready, price of a locked one).
function QuaisWorld.machines(): { Pos }
	return machineFeet
end

--- The world place of special upgrade `key`'s button on the observatory's
--- map table (landing 165); nil for anything else.
function QuaisWorld.specialButton(key: any): Pos?
	return byRoom(specialButtons, key)
end

--- A spot of zone 2's upper rooms: "merchant", "countdown" (landing 132),
--- "boss", "rebirth", "portal" (landing 176); nil for anything else.
function QuaisWorld.zone2Spot(name: any): Pos?
	return byRoom(zone2Spots, name)
end

--- The spot of merchant item `id` in the bazaar (landing 132): its stall
--- or stand, where its "Trade" prompt stands; nil for anything else.
function QuaisWorld.bazaarStall(id: any): Pos?
	return byRoom(bazaarStalls, id)
end

--- Which way the merchant faces (towards his door), on the floor.
function QuaisWorld.merchantFacing(): Pos
	local f = frames.marchand
	return pos(-f.along.x, 0, -f.along.z)
end

--- The Dune Sovereign's arena (landing 176): `center` on the palace's floor,
--- `radius` its wall's inner face, `exit` where a lost fight puts the
--- character (the vestibule, standing).
function QuaisWorld.palaisArena(): { center: Pos, radius: number, exit: Pos }
	return palaisArena
end

local function palaisDistance(p: any): number?
	if
		type(p) ~= "table"
		or type(p.x) ~= "number"
		or type(p.z) ~= "number"
		or p.x ~= p.x
		or p.z ~= p.z
	then
		return nil
	end
	local dx, dz = p.x - palaisArena.center.x, p.z - palaisArena.center.z
	return math.sqrt(dx * dx + dz * dz)
end

--- Whether `p` stands in the throne's apse of the Sovereign's palace (behind
--- his arena, where the rebirth 2 panel and the portal are).
function QuaisWorld.inPalaisApse(p: any): boolean
	if
		type(p) ~= "table"
		or type(p.x) ~= "number"
		or type(p.z) ~= "number"
		or type(p.y) ~= "number"
	then
		return false
	end
	if not inZone2Room("palais", p) then
		return false
	end
	local along = toLocal(frames.palais, p)
	return along >= PALAIS.apseFrom
end

--- Whether `p` stands in the Sovereign's arena, `inset` inside its wall.
function QuaisWorld.inPalaisArena(p: any, inset: number?): boolean
	local d = palaisDistance(p)
	local room = QuaisWorld.roomAt(p)
	return d ~= nil
		and room ~= nil
		and room.id == "palais"
		and d <= palaisArena.radius - (inset or 0)
end

--- Where to put a character at `p` back into the Sovereign's arena during
--- his fight (as confineToArena); nil while it is far enough inside.
function QuaisWorld.confineToPalaisArena(p: any): Pos?
	local d = palaisDistance(p)
	local limit = palaisArena.radius - PALAIS_ARENA.playerMargin
	if d == nil or d <= limit then
		return nil
	end
	local k = (limit - 0.5) / d
	local c = palaisArena.center
	return pos(c.x + (p.x - c.x) * k, p.y, c.z + (p.z - c.z) * k)
end

--- The rooms of zone 2 the game knows (QuaisRequests.ZONE2_ROOMS), each
--- placed in its own frame (Zone2WorldLayout: targets until measured).
function QuaisWorld.zone2Rooms(): { Room }
	return zone2Rooms
end

--- The centres of the incubators' plates, machine 1 to 6, on the floor.
function QuaisWorld.plates(): { Pos }
	return plateCenters
end

--- The radius and the height of a plate's touch volume (a cylinder over it).
function QuaisWorld.plateSize(): (number, number)
	return INCUBATORS.plateRadius, INCUBATORS.plateHeight
end

--- The incubator whose plate `p` stands on (within its radius, at most its
--- height above it), or nil: off every plate, a broken position.
function QuaisWorld.plateAt(p: any): number?
	if not isPos(p) then
		return nil
	end
	local radius, height = INCUBATORS.plateRadius, INCUBATORS.plateHeight
	for i, c in plateCenters do
		local dx, dz = p.x - c.x, p.z - c.z
		local up = p.y - c.y
		if dx * dx + dz * dz <= radius * radius and up >= 0 and up <= height then
			return i
		end
	end
	return nil
end

--- The strike square of room `id` (the den's): the volume above its floor
--- marking where the hammer loop runs; its bottom face is the floor. `size`
--- is in the square's own frame (x along QuaisWorld.strikeSquareAlong(id), z
--- across it). nil for a room without one.
function QuaisWorld.strikeSquare(id: any): Box?
	return byRoom(strikeSquares, id)
end

--- The horizontal unit vector the strike square of room `id` runs along (its
--- size.x side), square with the room's floor tiles: the server turns its
--- marking with it (CFrame.lookAt(center, center + along)). nil for a room
--- without one.
function QuaisWorld.strikeSquareAlong(id: any): Pos?
	return byRoom(strikeAlong, id)
end

--- The room whose strike square holds `p` (a character standing on it, a jump
--- included), or nil: off the square, a broken position, anywhere else.
function QuaisWorld.strikeSquareAt(p: any): string?
	if not isPos(p) then
		return nil
	end
	for id in strikeSquares do
		if onSquare(id, p) then
			return id
		end
	end
	return nil
end

--- Where the floating chest of room `id` hangs (its middle), or nil.
function QuaisWorld.chestCenter(id: any): Pos?
	return byRoom(chests, id)
end

--- The board `id` (QuaisWorldLayout.boards: the den's loot and bonus
--- pages, the titres' index and upgrades), shaped like a sign, or nil.
function QuaisWorld.board(id: any): Sign?
	return byRoom(boards, id)
end

--- The GUIDE sign of `room` (QuaisWorldLayout.guides), or nil. The server
--- makes a part `GuideSupport_<room>` of it whose Front face looks along
--- `facing`.
function QuaisWorld.guide(room: any): Sign?
	return byRoom(guides, room)
end

--- The titres' roll circle: `center` on the floor top, `radius` in studs.
function QuaisWorld.rollCircle(): { center: Pos, radius: number }
	return rollCircle
end

--- Whether `p` (a root part position) stands in the roll circle: within its
--- radius across, and from the floor to 8 studs over it (a jump included).
--- False for a broken position.
function QuaisWorld.inRollCircle(p: any): boolean
	if not isPos(p) then
		return false
	end
	local c = rollCircle.center
	local dx, dz = p.x - c.x, p.z - c.z
	return dx * dx + dz * dz <= rollCircle.radius * rollCircle.radius
		and p.y >= c.y
		and p.y <= c.y + 8
end

--- Where the Robux stand of `room` will stand (a floor spot and the way its
--- face looks), or nil when the room has none yet.
function QuaisWorld.robuxStand(room: any): { center: Pos, facing: Pos }?
	return byRoom(robuxStands, room)
end

--- Whether `p` is in the zone: inside the tower's box or inside one of its
--- rooms, the rebirth room included (some lie partly outside the box).
function QuaisWorld.inZone(p: any): boolean
	return isPos(p)
		and (contains(tower, p) or QuaisWorld.roomAt(p) ~= nil or contains(rebirthRoom, p))
end

--- The rebirth room's volume above its floor (QuaisWorldLayout.rebirthRoom).
function QuaisWorld.rebirthRoom(): Box
	return rebirthRoom
end

--- Whether `p` stands in the rebirth room; false for a broken position.
function QuaisWorld.inRebirthRoom(p: any): boolean
	return isPos(p) and contains(rebirthRoom, p)
end

--- The door from the boss room to the rebirth room, in the boss room's back
--- wall, facing into the arena (open once the boss of the run is beaten:
--- QuaisSession.rebirthDoorOpen; the client draws it).
function QuaisWorld.rebirthDoor(): Door
	return rebirthDoor
end

--- Where a character stands to rebirth (root part height): the middle of
--- the rebirth room's floor circle.
function QuaisWorld.rebirthSpot(): Pos
	return rebirthSpot
end

--- The panel of the rebirth room the client draws the rebirth button on
--- (`Workspace.Quais.Signs.Sign_rebirth`).
function QuaisWorld.rebirthSign(): Sign
	return rebirthSign
end

-- A draw of the rng in [0, 1]; a broken rng gives the middle.
local function draw(rng: Rng): number
	local u = rng:NextNumber()
	if not isFinite(u) then
		return 0.5
	end
	return math.clamp(u, 0, 1)
end

--- The box the crates' centres are drawn in, on the caisses' pick-up pier
--- (QuaisWorldLayout.crateAreas): its middle a crate's half height over the
--- deck's top (`lift` over the floor), `size.y` a crate's height.
function QuaisWorld.crateArea(): Box
	return crateArea
end

--- Where crate `_index` lies: a point drawn from `rng` in the crate area of
--- the caisses (the crate's centre, on the pier). Two draws of the rng; the
--- index does not change the spot (it names the crate only).
function QuaisWorld.cratePosition(rng: Rng, _index: number): Pos
	local c, size = crateArea.center, crateArea.size
	return pos(c.x + (draw(rng) - 0.5) * size.x, c.y, c.z + (draw(rng) - 0.5) * size.z)
end

--- The crate slots of the caisses (Caisses.groundCapacity of them): where
--- crates lie side by side, none overlapping another. Frozen.
function QuaisWorld.crateSlots(): { Pos }
	return crateSlots
end

--- The yaw (radians, about +y) of the tree's plates, so that the text on
--- their top face reads upright for a player walking in from the arbre's
--- door: CFrame.new(centre) * CFrame.Angles(0, treeYaw(), 0).
function QuaisWorld.treeYaw(): number
	return treeYaw
end

--- The plate of a tree node on the arbre floor (ArbreLayout.slot on the
--- layout's grid), or nil.
function QuaisWorld.treeTile(nodeId: any): Box?
	if type(nodeId) ~= "string" then
		return nil
	end
	return tiles[nodeId]
end

--- The flat walkway strips between linked plates.
function QuaisWorld.treeWalks(): { Box }
	return walks
end

--- Centre of Captain Bramble (the boss), standing on its spot at the far
--- side of the arena.
function QuaisWorld.bossCenter(): Pos
	return bossCenter
end

--- The middle of the arena at the boss's height: the attacks are kept inside
--- the arena around it (BossAttacks.next).
function QuaisWorld.arenaCenter(): Pos
	return arenaCenter
end

--- The round arena of the boss room: its middle on the floor, the radius of
--- its wall's inner face, its gates and the exit spot.
function QuaisWorld.arena(): Arena
	return arena
end

-- the horizontal distance from the arena's middle, nil for a broken position
local function arenaDistance(p: any): number?
	if not isPos(p) then
		return nil
	end
	local dx, dz = p.x - arena.center.x, p.z - arena.center.z
	return math.sqrt(dx * dx + dz * dz)
end

--- Whether `p` stands in the boss room at least `inset` studs (default 0)
--- inside the arena's wall. False for a broken position.
function QuaisWorld.inArena(p: any, inset: number?): boolean
	local d = arenaDistance(p)
	local room = QuaisWorld.roomAt(p)
	return d ~= nil and room ~= nil and room.id == "boss" and d <= arena.radius - (inset or 0)
end

--- Where to put a character at `p` back into the arena during a fight: nil
--- while it stands at least QuaisWorldLayout.arena.playerMargin inside the
--- wall (or for a broken position), else the point that far inside, on the
--- same line from the middle and at the same height.
function QuaisWorld.confineToArena(p: any): Pos?
	local d = arenaDistance(p)
	local limit = arena.radius - L.arena.playerMargin
	if d == nil or d <= limit then
		return nil
	end
	local k = (limit - 0.5) / d
	return pos(
		arena.center.x + (p.x - arena.center.x) * k,
		p.y,
		arena.center.z + (p.z - arena.center.z) * k
	)
end

--- The boss dummy part.
function QuaisWorld.bossPart(): Box
	local size = L.boss.size
	return box(bossCenter, pos(size.x, size.y, size.z))
end

--- Whether a and b are at most `range` studs apart (3D). False for anything
--- not finite: NaN or infinite coordinates or range, a negative range.
function QuaisWorld.within(a: any, b: any, range: any): boolean
	if not isPos(a) or not isPos(b) or not isFinite(range) or range < 0 then
		return false
	end
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return dx * dx + dy * dy + dz * dz <= range * range
end

return QuaisWorld
