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
-- "cone" and "ring" are the Dune Sovereign's (zone 2, Core/SouverainPattern)
export type Shape = "circle" | "rect" | "cone" | "ring"
export type Attack = {
	id: number,
	shape: Shape,
	center: Pos,
	radius: number?, -- circle
	size: { x: number, z: number }?, -- rect
	yaw: number?, -- rect, radians in [0, pi]
	inner: number?, -- ring: the safe disc inside it (radius = its outer edge)
	dir: { x: number, z: number }?, -- cone: the unit vector it points along
	halfAngle: number?, -- cone: degrees each side of `dir` (radius = its reach)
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
	elseif attack.shape == "ring" then
		local r, inner = attack.radius, attack.inner
		if not isFinite(r) or not isFinite(inner) then
			return false
		end
		local d2 = dx * dx + dz * dz
		return d2 <= r * r and d2 >= inner * inner
	elseif attack.shape == "cone" then
		local r, half, dir = attack.radius, attack.halfAngle, attack.dir
		if not isFinite(r) or not isFinite(half) or not isPos(dir) then
			return false
		end
		local d2 = dx * dx + dz * dz
		if d2 > r * r then
			return false
		elseif d2 < 1e-12 then
			return true -- at his feet
		end
		local cosAngle = (dx * dir.x + dz * dir.z) / math.sqrt(d2)
		return cosAngle >= math.cos(math.rad(half)) - 1e-9
	end
	return false
end

return BossAttacks
