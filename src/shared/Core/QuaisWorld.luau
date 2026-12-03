--!strict
-- The world of Les Quais, as plain geometry: the real rooms of the tower (the
-- registre workshop, the Smugglers' Den, the crates and the skill tree, each
-- behind its door, the den with its strike square, its floating chest and its
-- loot board, the caisses with their crate area, the arbre with its walk-on
-- plates), the grey rooms (far from the user's map) and the boss, the tower of the Studio place
-- with its landings, the door of each room on its landing and the exit prompt
-- spots of the grey rooms. Pure, no Roblox service, no Vector3: a position is
-- a { x, y, z } table of studs. Numbers in QuaisWorldLayout. The staircase is
-- the tower's own (187 steps, drawn by the place's scripts): nothing here
-- describes steps.
--
-- A Box is axis-aligned: `center` and full `size`. A room's box is the volume
-- above its floor where a character counts as being in that room; the floor
-- slab of a grey room is `floorPart`. A real room (`real`) is part of the
-- user's tower: it has no floor slab and no exit prompt, it is entered on
-- foot through its own door. Everything returned is frozen.
-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorldLayout = require("../Config/QuaisWorldLayout")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")

export type Pos = { x: number, y: number, z: number }
export type Box = { center: Pos, size: Pos }
export type Room = {
	id: string,
	name: string,
	center: Pos,
	size: Pos,
	floorY: number,
	real: boolean, -- a real room of the tower, not a grey one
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

local SIZE = L.room.size
local STAND = L.standHeight
local COLUMN_X = { L.origin.x, L.origin.x + SIZE + L.columnGap }

local rooms: { Room } = {}
local roomById: { [string]: Room } = {}
local floors: { [string]: Box } = {}
local realRooms: { Room } = {}
local greyRooms: { Room } = {}

for k, id in ROOMS do
	local name = (L.names :: any)[id] or id
	local real = (L.realRooms :: any)[id]
	local room: Room
	if real then
		local c, s = real.center, real.size
		room = table.freeze({
			id = id,
			name = name,
			center = pos(c.x, c.y, c.z),
			size = pos(s.x, s.y, s.z),
			floorY = c.y - s.y / 2,
			real = true,
		})
		table.insert(realRooms, room)
	else
		-- a grey room keeps the slot of its rank, so the others never move
		local x = COLUMN_X[if k % 2 == 1 then 1 else 2]
		local floorY = L.origin.y + (k - 1) * L.floorSpacing
		room = table.freeze({
			id = id,
			name = name,
			center = pos(x, floorY + L.room.height / 2, L.origin.z),
			size = pos(SIZE, L.room.height, SIZE),
			floorY = floorY,
			real = false,
		})
		table.insert(greyRooms, room)
		floors[id] = box(
			pos(x, floorY - L.room.floorThickness / 2, L.origin.z),
			pos(SIZE, L.room.floorThickness, SIZE)
		)
	end
	table.insert(rooms, room)
	roomById[id] = room
end
table.freeze(rooms)

-- Bounding box of the grey rooms and their floors (the ground lies under it).
local lo = { x = math.huge, y = math.huge, z = math.huge }
local hi = { x = -math.huge, y = -math.huge, z = -math.huge }
local function grow(b: Box)
	for _, axis in { "x", "y", "z" } do
		local c, h = (b.center :: any)[axis], (b.size :: any)[axis] / 2
		lo[axis] = math.min(lo[axis], c - h)
		hi[axis] = math.max(hi[axis], c + h)
	end
end
for _, room in greyRooms do
	grow(room)
	grow(floors[room.id])
end
local greyCenter = pos((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)

-- The tower of the Studio place, its landings and the doors.
local tower = box(
	pos(L.tower.center.x, L.tower.center.y, L.tower.center.z),
	pos(L.tower.size.x, L.tower.size.y, L.tower.size.z)
)
local PART = L.door.partSize
local DOORS = L.doors
local landings: { [string]: Pos } = {}
local exitParts: { [string]: Box } = {}
local entries: { [string]: Pos } = {}
local doorRooms: { string } = {}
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
for _, room in greyRooms do
	local exitZ = room.center.z - SIZE / 2 + L.door.exitInset
	local exitAt = pos(room.center.x, room.floorY + STAND, exitZ)
	exitParts[room.id] = box(exitAt, pos(PART, PART, PART))
	entries[room.id] = pos(exitAt.x, exitAt.y, exitZ + L.door.entryGap)
	table.insert(doorRooms, room.id)
end
table.freeze(doorRooms)
for _, room in realRooms do
	-- standing on its floor, just inside its door: on the face of the box its
	-- `doorFace` names (the den's door is on its +x face, the caisses' on its
	-- -x face, the arbre's on its +z face), the +z face when it names none
	-- (the registre's), across in the box's middle
	local real = (L.realRooms :: any)[room.id]
	local inset = real.entryInset
	local face = real.doorFace or { x = 0, z = 1 }
	entries[room.id] = pos(
		room.center.x + face.x * (room.size.x / 2 - inset),
		room.floorY + STAND,
		room.center.z + face.z * (room.size.z / 2 - inset)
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

-- The crate area of the caisses (QuaisWorldLayout.crateAreas), on its floor.
local crateArea: Box
do
	local caisses = roomById.caisses
	local a = (L.crateAreas :: any).caisses
	local h = L.crate.size
	crateArea = box(pos(a.center.x, caisses.floorY + h / 2, a.center.z), pos(a.size.x, h, a.size.z))
end

local bossRoom = roomById.boss
local bossCenter = pos(bossRoom.center.x, bossRoom.floorY + L.boss.size.y / 2, bossRoom.center.z)

-- one floor slab below the bottom slot (the origin), where it always was
local groundTop = L.origin.y - L.room.floorThickness
local ground = box(
	pos(greyCenter.x, groundTop - L.ground.thickness / 2, greyCenter.z),
	pos(L.ground.size, L.ground.thickness, L.ground.size)
)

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
-- the middle of its volume; the floor marking lies at its bottom face. The
-- chests floating over them and the loot boards on a wall.
local strikeSquares: { [string]: Box } = {}
local chests: { [string]: Pos } = {}
local boards: { [string]: Sign } = {}
for id, sq in L.strikeSquares :: any do
	strikeSquares[id] =
		box(pos(sq.center.x, sq.center.y, sq.center.z), pos(sq.size.x, sq.size.y, sq.size.z))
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

local function byRoom<T>(map: { [string]: T }, id: any): T?
	if type(id) ~= "string" then
		return nil
	end
	return map[id]
end

-- API -----------------------------------------------------------------------------

--- The six rooms, in the order of QuaisRequests.ROOMS: the real registre and
--- den of the tower, then the grey rooms bottom to top.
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

--- The plate under the grey rooms: its top is one floor slab below the
--- origin (the bottom slot).
function QuaisWorld.groundPart(): Box
	return ground
end

--- The ids of the grey rooms, in room order: the rooms that have an "Exit"
--- prompt inside and that an open door moves the player into. Never a real
--- room.
function QuaisWorld.doorRooms(): { string }
	return doorRooms
end

--- The floor slab under a grey room (its top is the room's floorY), or nil
--- (a real room has its own floor in the tower).
function QuaisWorld.floorPart(id: any): Box?
	if type(id) ~= "string" then
		return nil
	end
	return floors[id]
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
--- buys the door, or once open enters a grey room. `size` in its own frame
--- (x across, y up, z from the wall to the landing); the server makes it
--- CFrame.lookAt(center, center + facing). nil for anything not a room.
function QuaisWorld.doorTouch(room: any): Sign?
	return byRoom(doorTouches, room)
end

--- The invisible part carrying the "Exit" prompt inside the grey room, or
--- nil (a real room has none).
function QuaisWorld.exitPart(room: any): Box?
	return byRoom(exitParts, room)
end

--- Where a character entering the room stands, inside it, root part height:
--- in a grey room on its floor next to its exit; in a real room on its floor
--- just inside its door (4 studs behind the doorway, on the face of the box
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

--- The room whose volume holds `p`, or nil (on the tower outside a real room,
--- outside, or a broken position). The real rooms are checked first.
function QuaisWorld.roomAt(p: any): Room?
	if not isPos(p) then
		return nil
	end
	for _, room in realRooms do
		if contains(room, p) then
			return room
		end
	end
	for _, room in greyRooms do
		if contains(room, p) then
			return room
		end
	end
	return nil
end

--- The strike square of room `id` (the den's): the volume above its floor
--- marking where the hammer loop runs; its bottom face is the floor. nil for a
--- room without one.
function QuaisWorld.strikeSquare(id: any): Box?
	return byRoom(strikeSquares, id)
end

--- The room whose strike square holds `p` (a character standing on it, a jump
--- included), or nil: off the square, a broken position, anywhere else.
function QuaisWorld.strikeSquareAt(p: any): string?
	if not isPos(p) then
		return nil
	end
	for id, square in strikeSquares do
		if contains(square, p) then
			return id
		end
	end
	return nil
end

--- Where the floating chest of room `id` hangs (its middle), or nil.
function QuaisWorld.chestCenter(id: any): Pos?
	return byRoom(chests, id)
end

--- The loot board of room `id` (QuaisWorldLayout.boards), shaped like a sign,
--- or nil.
function QuaisWorld.board(id: any): Sign?
	return byRoom(boards, id)
end

--- Whether `p` is in the zone: inside the tower's box (the real rooms lie in
--- it) or inside a grey room.
function QuaisWorld.inZone(p: any): boolean
	return isPos(p) and (contains(tower, p) or QuaisWorld.roomAt(p) ~= nil)
end

-- A draw of the rng in [0, 1]; a broken rng gives the middle.
local function draw(rng: Rng): number
	local u = rng:NextNumber()
	if not isFinite(u) then
		return 0.5
	end
	return math.clamp(u, 0, 1)
end

--- The box the crates' centres are drawn in, on the caisses floor
--- (QuaisWorldLayout.crateAreas): its middle a crate's half height over the
--- floor, `size.y` a crate's height.
function QuaisWorld.crateArea(): Box
	return crateArea
end

--- Where crate `_index` lies: a point drawn from `rng` in the crate area of
--- the caisses (the crate's centre, on the floor). Two draws of the rng; the
--- index does not change the spot (it names the crate only).
function QuaisWorld.cratePosition(rng: Rng, _index: number): Pos
	local c, size = crateArea.center, crateArea.size
	return pos(c.x + (draw(rng) - 0.5) * size.x, c.y, c.z + (draw(rng) - 0.5) * size.z)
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

--- Centre of Captain Bramble (the boss), standing on the middle of the boss floor.
function QuaisWorld.bossCenter(): Pos
	return bossCenter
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
