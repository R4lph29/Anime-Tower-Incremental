--!strict
-- Ground attacks of Capitaine Ronce for the greybox: red circles aimed near
-- the player and long rectangles laid across the room through the player.
-- Pure, no Roblox service, no Vector3; heights are ignored (the attacks are on
-- the floor). Numbers in QuaisTuning.Boss (placeholders, not simulated).
--
-- A rectangle is `size.x` long along its local x and `size.z` wide, turned by
-- `yaw` radians about the vertical: the same box as
-- CFrame.new(center) * CFrame.Angles(0, yaw, 0) with Size (size.x, h, size.z),
-- so its local x axis points along world (cos yaw, 0, -sin yaw).
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type Pos = { x: number, y: number, z: number }
export type Shape = "circle" | "rect"
export type Attack = {
	id: number,
	shape: Shape,
	center: Pos,
	radius: number?, -- circle
	size: { x: number, z: number }?, -- rect
	yaw: number?, -- rect, radians in [0, pi]
	telegraph: number, -- seconds between showing it and its landing
}
export type Rng = { NextNumber: (self: any) -> number }

local Boss = QuaisTuning.Boss

local BossAttacks = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isPos(p: any): boolean
	return type(p) == "table" and isFinite(p.x) and isFinite(p.z)
end

local function draw(rng: Rng): number
	local u = rng:NextNumber()
	if not isFinite(u) then
		return 0.5
	end
	return math.clamp(u, 0, 1)
end

--- The next attack. `bossCenter` is the middle of the room and `roomSize` its
--- size (x and z used); `playerPos` may be nil or broken, the attack is then
--- aimed at the boss. The centre always lies inside the room. `id` names the
--- attack (0 when not given; the scheduler numbers them).
function BossAttacks.next(
	rng: Rng,
	bossCenter: Pos,
	roomSize: Pos,
	playerPos: Pos?,
	id: number?
): Attack
	local target = if isPos(playerPos) then playerPos :: Pos else bossCenter
	local halfX, halfZ = roomSize.x / 2, roomSize.z / 2
	local function clampX(x: number): number
		return math.clamp(x, bossCenter.x - halfX, bossCenter.x + halfX)
	end
	local function clampZ(z: number): number
		return math.clamp(z, bossCenter.z - halfZ, bossCenter.z + halfZ)
	end

	if draw(rng) < Boss.circleShare then
		local angle = draw(rng) * 2 * math.pi
		local off = draw(rng) * Boss.aimJitter
		return {
			id = id or 0,
			shape = "circle",
			center = {
				x = clampX(target.x + math.cos(angle) * off),
				y = bossCenter.y,
				z = clampZ(target.z + math.sin(angle) * off),
			},
			radius = Boss.circleRadius,
			telegraph = Boss.telegraph,
		}
	end

	-- a bar through the player: shifted across its width by at most aimJitter
	local yaw = draw(rng) * math.pi
	local shift = (draw(rng) * 2 - 1) * Boss.aimJitter
	-- local z axis in world (x, z): (sin yaw, cos yaw)
	return {
		id = id or 0,
		shape = "rect",
		center = {
			x = clampX(target.x + math.sin(yaw) * shift),
			y = bossCenter.y,
			z = clampZ(target.z + math.cos(yaw) * shift),
		},
		size = { x = Boss.rectSize.x, z = Boss.rectSize.z },
		yaw = yaw,
		telegraph = Boss.telegraph,
	}
end

--- Whether the attack covers `p` (edges included; height ignored). False for
--- a broken attack or position (NaN, infinities, missing fields).
function BossAttacks.hits(attack: any, p: any): boolean
	if type(attack) ~= "table" or not isPos(attack.center) or not isPos(p) then
		return false
	end
	local dx, dz = p.x - attack.center.x, p.z - attack.center.z
	if attack.shape == "circle" then
		local r = attack.radius
		return isFinite(r) and dx * dx + dz * dz <= r * r
	elseif attack.shape == "rect" then
		local size, yaw = attack.size, attack.yaw
		if
			type(size) ~= "table"
			or not isFinite(size.x)
			or not isFinite(size.z)
			or not isFinite(yaw)
		then
			return false
		end
		local c, s = math.cos(yaw), math.sin(yaw)
		local lx = c * dx - s * dz
		local lz = s * dx + c * dz
		-- a hair of slack so that a point exactly on an edge counts after the
		-- rotation's rounding
		local eps = 1e-9
		return math.abs(lx) <= size.x / 2 + eps and math.abs(lz) <= size.z / 2 + eps
	end
	return false
end

return BossAttacks
