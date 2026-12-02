--!strict
-- The world of Les Quais, as plain geometry: the grey rooms (far from the
-- user's map), their tree tiles, crate spots and boss, the tower of the Studio
-- place with its landings, and the door prompt spots between the two. Pure, no
-- Roblox service, no Vector3: a position is a { x, y, z } table of studs.
-- Numbers in QuaisWorldLayout. The staircase is the tower's own (170 steps,
-- drawn by the place's scripts): nothing here describes steps.
--
-- A Box is axis-aligned: `center` and full `size`. A room's box is the volume
-- above its floor where a character counts as being in that room; the floor
-- slab itself is `floorPart`. Everything returned is frozen.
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
}
export type Rng = { NextNumber: (self: any) -> number }

local L = QuaisWorldLayout
local ROOMS = QuaisRequests.ROOMS

local QuaisWorld = {}

QuaisWorld.CRATE_MARGIN = L.crate.margin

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

for k, id in ROOMS do
	local x = COLUMN_X[if k % 2 == 1 then 1 else 2]
	local floorY = L.origin.y + (k - 1) * L.floorSpacing
	local room: Room = table.freeze({
		id = id,
		name = (L.names :: any)[id] or id,
		center = pos(x, floorY + L.room.height / 2, L.origin.z),
		size = pos(SIZE, L.room.height, SIZE),
		floorY = floorY,
	})
	table.insert(rooms, room)
	roomById[id] = room
	floors[id] = box(
		pos(x, floorY - L.room.floorThickness / 2, L.origin.z),
		pos(SIZE, L.room.floorThickness, SIZE)
	)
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
for _, room in rooms do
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
local landings: { [string]: Pos } = {}
local landingParts: { [string]: Box } = {}
local exitParts: { [string]: Box } = {}
local entries: { [string]: Pos } = {}
for _, room in rooms do
	local top = (L.landings :: any)[room.id]
	local standing = pos(top.x, top.y + STAND, top.z)
	landings[room.id] = standing
	landingParts[room.id] = box(standing, pos(PART, PART, PART))
	local exitZ = room.center.z - SIZE / 2 + L.door.exitInset
	local exitAt = pos(room.center.x, room.floorY + STAND, exitZ)
	exitParts[room.id] = box(exitAt, pos(PART, PART, PART))
	entries[room.id] = pos(exitAt.x, exitAt.y, exitZ + L.door.entryGap)
end

local tiles: { [string]: Box } = {}
do
	local arbre = roomById.arbre
	local cols = L.tree.columns
	local rows = math.ceil(#ArbreLayout / cols)
	for i, node in ArbreLayout do
		local col = (i - 1) % cols
		local row = (i - 1) // cols
		tiles[node.id] = box(
			pos(
				arbre.center.x + (col - (cols - 1) / 2) * L.tree.spacing,
				arbre.floorY + L.tree.tileHeight / 2,
				arbre.center.z + (row - (rows - 1) / 2) * L.tree.spacing
			),
			pos(L.tree.tileSize, L.tree.tileHeight, L.tree.tileSize)
		)
	end
end

local registre = roomById.registre

local bossRoom = roomById.boss
local bossCenter = pos(bossRoom.center.x, bossRoom.floorY + L.boss.size.y / 2, bossRoom.center.z)

local groundTop = registre.floorY - L.room.floorThickness
local ground = box(
	pos(greyCenter.x, groundTop - L.ground.thickness / 2, greyCenter.z),
	pos(L.ground.size, L.ground.thickness, L.ground.size)
)

local function byRoom<T>(map: { [string]: T }, id: any): T?
	if type(id) ~= "string" then
		return nil
	end
	return map[id]
end

-- API -----------------------------------------------------------------------------

--- The six rooms, bottom to top (the order of QuaisRequests.ROOMS).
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

--- The plate under the tower: its top is the bottom of the registre floor.
function QuaisWorld.groundPart(): Box
	return ground
end

--- The floor slab under a room (its top is the room's floorY), or nil.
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

--- The invisible part carrying the "Entrer" prompt on that landing, or nil.
function QuaisWorld.landingPart(room: any): Box?
	return byRoom(landingParts, room)
end

--- The invisible part carrying the "Sortir" prompt inside the grey room, or nil.
function QuaisWorld.exitPart(room: any): Box?
	return byRoom(exitParts, room)
end

--- Where a character entering the grey room stands: on its floor, next to
--- its exit, inside the room. Nil for anything not a room.
function QuaisWorld.roomEntry(room: any): Pos?
	return byRoom(entries, room)
end

--- The grey room whose volume holds `p`, or nil (on the tower, outside, or a
--- broken position).
function QuaisWorld.roomAt(p: any): Room?
	if not isPos(p) then
		return nil
	end
	for _, room in rooms do
		if contains(room, p) then
			return room
		end
	end
	return nil
end

--- Whether `p` is in the zone: inside the tower's box or inside a grey room.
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

--- Where crate `_index` lies: a point drawn from `rng` on the caisses floor
--- (the crate's centre), at least CRATE_MARGIN from every edge. Two draws of
--- the rng; the index does not change the spot (it names the crate only).
function QuaisWorld.cratePosition(rng: Rng, _index: number): Pos
	local room = roomById.caisses
	local span = SIZE - 2 * L.crate.margin
	return pos(
		room.center.x + (draw(rng) - 0.5) * span,
		room.floorY + L.crate.size / 2,
		room.center.z + (draw(rng) - 0.5) * span
	)
end

--- The tile of a tree node on the arbre floor (grid in layout order), or nil.
function QuaisWorld.treeTile(nodeId: any): Box?
	if type(nodeId) ~= "string" then
		return nil
	end
	return tiles[nodeId]
end

--- Centre of Capitaine Ronce, standing on the middle of the boss floor.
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
