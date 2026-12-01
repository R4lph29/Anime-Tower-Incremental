--!strict
-- The greybox world of Les Quais, as plain geometry: rooms, steps, tree tiles,
-- crate spots, the boss and the spawn. Pure, no Roblox service, no Vector3:
-- a position is a { x, y, z } table of studs. Numbers in QuaisWorldLayout; the
-- shape of the tower is described there.
--
-- A Box is axis-aligned: `center` and full `size`. A room's box is the volume
-- above its floor where a character counts as being in that room; the floor
-- slab itself is `floorPart`. Everything returned is frozen.
-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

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
local PER_ROOM = QuaisTuning.Stairs.perRoom
local ROOMS = QuaisRequests.ROOMS
local STEP_COUNT = PER_ROOM * (#ROOMS - 1)

local QuaisWorld = {}

QuaisWorld.STEP_COUNT = STEP_COUNT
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
local GAP = PER_ROOM * L.step.run -- one flight long
local FLOOR_SPACING = PER_ROOM * L.step.rise -- one flight high
local COLUMN_X = { L.origin.x, L.origin.x + SIZE + GAP }

local rooms: { Room } = {}
local roomById: { [string]: Room } = {}
local floors: { [string]: Box } = {}

for k, id in ROOMS do
	local x = COLUMN_X[if k % 2 == 1 then 1 else 2]
	local floorY = L.origin.y + (k - 1) * FLOOR_SPACING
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

local steps: { Box } = {}
for k = 1, #ROOMS - 1 do
	local from = rooms[k]
	local dir = if k % 2 == 1 then 1 else -1
	local lane = L.origin.z + (if k % 2 == 1 then -L.laneOffset else L.laneOffset)
	local edge = from.center.x + dir * SIZE / 2
	for j = 1, PER_ROOM do
		local top = from.floorY + j * L.step.rise
		table.insert(
			steps,
			box(
				pos(edge + dir * (j - 0.5) * L.step.run, top - L.step.thickness / 2, lane),
				pos(L.step.run, L.step.thickness, L.step.width)
			)
		)
	end
end

-- The zone: bounding box of every room, floor and step, grown by zoneMargin.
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
for _, s in steps do
	grow(s)
end
local m = L.zoneMargin
local zone = box(
	pos((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2),
	pos(hi.x - lo.x + 2 * m, hi.y - lo.y + 2 * m, hi.z - lo.z + 2 * m)
)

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
local spawnPoint =
	pos(registre.center.x + L.spawnOffset.x, registre.floorY, registre.center.z + L.spawnOffset.z)

local bossRoom = roomById.boss
local bossCenter = pos(bossRoom.center.x, bossRoom.floorY + L.boss.size.y / 2, bossRoom.center.z)

local groundTop = registre.floorY - L.room.floorThickness
local ground = box(
	pos(zone.center.x, groundTop - L.ground.thickness / 2, zone.center.z),
	pos(L.ground.size, L.ground.thickness, L.ground.size)
)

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

--- Step `index` (1..STEP_COUNT): step i leads up from room (i - 1) // perRoom
--- + 1 towards the next one; its top is the tread. Nil for anything else.
function QuaisWorld.step(index: any): Box?
	if not isFinite(index) or index % 1 ~= 0 then
		return nil
	end
	return steps[index]
end

--- The room whose volume holds `p`, or nil (on the stairs, outside, or a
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

--- Whether `p` is inside the tower's bounding box (rooms, floors, steps and
--- zoneMargin around them).
function QuaisWorld.inZone(p: any): boolean
	return isPos(p) and contains(zone, p)
end

--- The spawn point, on the registre floor surface.
function QuaisWorld.spawn(): Pos
	return spawnPoint
end

--- The SpawnLocation part: standing on the floor at the spawn point.
function QuaisWorld.spawnPart(): Box
	local size = L.spawnSize
	return box(
		pos(spawnPoint.x, spawnPoint.y + size.y / 2, spawnPoint.z),
		pos(size.x, size.y, size.z)
	)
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
