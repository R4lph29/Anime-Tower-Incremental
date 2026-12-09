--!strict
-- Capitaine Ronce's behaviour in a fight: he walks at the player, then plays
-- the next pattern of QuaisTuning.Boss.ronce.cycle, always in the same order:
--
-- - marteau_abordage: both fists down on a circle just in front of him;
-- - charge_scie: a lane from his feet toward the player, then a dash along it
--   (it starts at his feet, so it also catches a player in melee);
-- - saut_abyssal: he leaves the floor, a circle marks where the player stood
--   when he left, and he comes down on it.
--
-- Pure, no Roblox service, no Vector3: positions are x/z on the arena floor.
-- `step` moves him and returns the attacks to telegraph; the caller owns their
-- landing and the hit test (BossAttacks.hits). `clip` and `clipTime` name the
-- animation of the model to show ("marche" and "arret" between patterns).
-- selene: allow(incorrect_standard_library_use)
local BossAttacks = require("./BossAttacks")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type Pos = BossAttacks.Pos
export type Attack = BossAttacks.Attack

--- The arena: its middle on the floor and the radius of its round wall's
--- inner face (rule 66: a circle, QuaisWorldLayout.arena).
export type Arena = { x: number, y: number, z: number, radius: number }

export type State = {
	x: number,
	z: number,
	dirX: number, -- unit vector he faces, on the floor
	dirZ: number,
	phase: "approach" | "attack",
	t: number, -- seconds in the current phase
	nextPattern: number, -- index in the cycle of the next pattern
	clip: string, -- "marche", "arret" or the pattern being played
	clipTime: number, -- seconds into `clip`
	hidden: boolean, -- up in the air, out of sight and out of reach
	-- the pattern being played
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
}

local Ronce = QuaisTuning.Boss.ronce
local SLICE = 1 / 30 -- seconds: the longest stretch moved in one go
local EPS = 1e-9

local BossPattern = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isPos(p: any): boolean
	return type(p) == "table" and isFinite(p.x) and isFinite(p.z)
end

-- The point of the disc `wallMargin` inside the wall that is nearest to
-- (x, z): the point itself when it lies in it.
local function clampInto(arena: Arena, x: number, z: number): (number, number)
	local limit = math.max(0, arena.radius - Ronce.wallMargin)
	local dx, dz = x - arena.x, z - arena.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= limit then
		return x, z
	end
	return arena.x + dx * limit / d, arena.z + dz * limit / d
end

-- How far he can go from (x, z) along the unit vector (dx, dz) and stay
-- `wallMargin` inside the wall (0 from outside that disc).
local function reachInside(arena: Arena, x: number, z: number, dx: number, dz: number): number
	local limit = math.max(0, arena.radius - Ronce.wallMargin)
	local ox, oz = x - arena.x, z - arena.z
	local b = ox * dx + oz * dz
	local c = ox * ox + oz * oz - limit * limit
	local disc = b * b - c
	if disc < 0 then
		return 0
	end
	return math.max(0, -b + math.sqrt(disc))
end

--- A fresh Ronce at `spawn`, facing (`dirX`, `dirZ`) (default: +x).
function BossPattern.new(spawn: Pos, dirX: number?, dirZ: number?): State
	local dx, dz = dirX or 1, dirZ or 0
	local len = math.sqrt(dx * dx + dz * dz)
	if not isFinite(len) or len < EPS then
		dx, dz, len = 1, 0, 1
	end
	return {
		x = spawn.x,
		z = spawn.z,
		dirX = dx / len,
		dirZ = dz / len,
		phase = "approach",
		t = 0,
		nextPattern = 1,
		clip = "arret",
		clipTime = 0,
		hidden = false,
		fromX = spawn.x,
		fromZ = spawn.z,
		toX = spawn.x,
		toZ = spawn.z,
	}
end

--- The pattern being played, nil between two patterns.
function BossPattern.current(state: State): string?
	return if state.phase == "attack" then state.clip else nil
end

local function face(state: State, target: Pos?)
	if not isPos(target) then
		return
	end
	local dx, dz = (target :: Pos).x - state.x, (target :: Pos).z - state.z
	local len = math.sqrt(dx * dx + dz * dz)
	if len > 1e-3 then
		state.dirX, state.dirZ = dx / len, dz / len
	end
end

local function circle(arena: Arena, x: number, z: number, radius: number, telegraph: number): Attack
	return {
		id = 0,
		shape = "circle",
		center = { x = x, y = arena.y, z = z },
		radius = radius,
		telegraph = telegraph,
	}
end

-- Starts the next pattern of the cycle, aimed at `target`; returns its first
-- telegraph if it shows one at once.
local function begin(state: State, arena: Arena, target: Pos?): Attack?
	local name = Ronce.cycle[state.nextPattern]
	state.nextPattern = state.nextPattern % #Ronce.cycle + 1
	face(state, target)
	state.phase = "attack"
	state.t = 0
	state.clip = name
	state.clipTime = 0
	state.fromX, state.fromZ = state.x, state.z
	state.toX, state.toZ = state.x, state.z

	if name == "marteau_abordage" then
		local p = Ronce.marteau_abordage
		return circle(
			arena,
			state.x + state.dirX * p.reach,
			state.z + state.dirZ * p.reach,
			p.radius,
			p.telegraph
		)
	elseif name == "charge_scie" then
		local p = Ronce.charge_scie
		-- the round wall can shorten the dash, never turn it
		local along = math.min(p.dash, reachInside(arena, state.x, state.z, state.dirX, state.dirZ))
		state.toX, state.toZ = state.x + state.dirX * along, state.z + state.dirZ * along
		local length = along + p.laneExtra
		local mid = p.laneNear + length / 2
		return {
			id = 0,
			shape = "rect",
			center = {
				x = state.x + state.dirX * mid,
				y = arena.y,
				z = state.z + state.dirZ * mid,
			},
			size = { x = length, z = p.laneWidth },
			-- BossAttacks: local x points along world (cos yaw, 0, -sin yaw)
			yaw = math.atan2(-state.dirZ, state.dirX),
			telegraph = p.telegraph,
		}
	end
	return nil -- saut_abyssal shows its circle when he leaves the floor
end

-- Moves an attack from `prev` to `now` seconds; returns a telegraph shown in
-- that stretch.
local function attackSlice(
	state: State,
	arena: Arena,
	prev: number,
	now: number,
	target: Pos?
): Attack?
	local out: Attack? = nil
	if state.clip == "charge_scie" then
		local p = Ronce.charge_scie
		local k = math.clamp((now - p.telegraph) / (p.dashEnd - p.telegraph), 0, 1)
		state.x = state.fromX + (state.toX - state.fromX) * k
		state.z = state.fromZ + (state.toZ - state.fromZ) * k
	elseif state.clip == "saut_abyssal" then
		local p = Ronce.saut_abyssal
		local landAt = p.leaveAt + p.telegraph
		if prev < p.leaveAt and now >= p.leaveAt then
			local tx, tz = state.x, state.z
			if isPos(target) then
				tx, tz = clampInto(arena, (target :: Pos).x, (target :: Pos).z)
			end
			state.toX, state.toZ = tx, tz
			state.hidden = true
			out = circle(arena, tx, tz, p.radius, p.telegraph)
		end
		if prev < landAt and now >= landAt then
			state.x, state.z = state.toX, state.toZ
			state.hidden = false
		end
	end
	return out
end

--- Moves Ronce by `dt` seconds toward and against `target` (the character;
--- nil or broken: he stays where he is and attacks straight ahead). Returns
--- the attacks to telegraph now, in order, their `id` left at 0.
function BossPattern.step(state: State, dt: number, arena: Arena, target: Pos?): { Attack }
	local out: { Attack } = {}
	local left = if isFinite(dt) then math.clamp(dt, 0, 10) else 0
	while left > EPS do
		local h = math.min(left, SLICE)
		left -= h
		if state.phase == "approach" then
			state.t += h
			local dist = math.huge
			if isPos(target) then
				face(state, target)
				local dx, dz = (target :: Pos).x - state.x, (target :: Pos).z - state.z
				dist = math.sqrt(dx * dx + dz * dz)
			end
			local walking = dist ~= math.huge and dist > Ronce.engageRange
			if walking then
				local move = math.min(Ronce.walkSpeed * h, dist - Ronce.engageRange)
				state.x, state.z =
					clampInto(arena, state.x + state.dirX * move, state.z + state.dirZ * move)
			end
			local clip = if walking then "marche" else "arret"
			if clip ~= state.clip then
				state.clip, state.clipTime = clip, 0
			else
				state.clipTime += h
			end
			if state.t + EPS >= Ronce.gapMin and (not walking or state.t + EPS >= Ronce.gapMax) then
				local shown = begin(state, arena, target)
				if shown then
					table.insert(out, shown)
				end
			end
		else
			local prev = state.t
			state.t += h
			state.clipTime = state.t
			local shown = attackSlice(state, arena, prev, state.t, target)
			if shown then
				table.insert(out, shown)
			end
			if state.t + EPS >= (Ronce :: any)[state.clip].duration then
				state.phase = "approach"
				state.t = 0
				state.clip = "arret"
				state.clipTime = 0
				state.hidden = false
			end
		end
	end
	return out
end

--- Whether a sword can reach him from `pos`: not while he is in the air.
function BossPattern.reachable(state: State, pos: Pos?, range: number): boolean
	if state.hidden or not isPos(pos) then
		return false
	end
	local dx, dz = (pos :: Pos).x - state.x, (pos :: Pos).z - state.z
	return dx * dx + dz * dz <= range * range
end

return BossPattern
