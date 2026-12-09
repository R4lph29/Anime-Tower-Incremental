--!strict
-- The Dune Sovereign's behaviour in a fight (landing 176, the boss of Helion
-- Sands): he plays SouverainTuning.cycle, always in this order:
--
-- - lame_des_dunes: a cone from his feet toward the player, aimed as the
--   windup starts;
-- - sables_mouvants: three pits, each opening on the player where they stand;
-- - plongee: he dives under the sand, a circle follows the player, locks
--   before the hit and he bursts out at its centre;
-- - oeil_du_cyclone, straight after the dive: a ring around him, the safe eye
--   inside it.
--
-- Between two patterns (not between the dive and the ring) he walks slowly
-- and keeps his distance: away from a player too near, toward one too far,
-- never a chase. Pure, no Roblox service: positions are x/z on the arena
-- floor. Unlike BossPattern (Ronce), this module owns its zones from their
-- telegraph to the end of their hit window: `step` returns how many of them
-- touched the player (each zone touches once at most).
-- selene: allow(incorrect_standard_library_use)
local BossAttacks = require("./BossAttacks")

-- selene: allow(incorrect_standard_library_use)
local SouverainTuning = require("../Config/SouverainTuning")

export type Pos = BossAttacks.Pos
export type Attack = BossAttacks.Attack
export type Arena = { x: number, y: number, z: number, radius: number }

--- A zone on the floor: shown now, hitting from `landsIn` seconds for
--- `lasts` seconds; a dive's circle follows the player for `follows` more.
export type Zone = {
	attack: Attack,
	landsIn: number,
	lasts: number,
	follows: number,
	touched: boolean,
}

export type State = {
	x: number,
	z: number,
	dirX: number, -- unit vector he faces, on the floor
	dirZ: number,
	phase: "walk" | "attack",
	t: number, -- seconds in the current walk
	nextPattern: number, -- index in the cycle of the next pattern
	clip: string, -- "marche", "arret" or the pattern being played
	clipTime: number, -- seconds into `clip`
	hidden: boolean, -- under the sand, out of sight and out of reach
	zones: { Zone },
	nextId: number,
	pits: number, -- pits of sables_mouvants opened so far
	appeared: boolean, -- the pattern's single zone is out
}

local T = SouverainTuning
local SLICE = 1 / 30 -- seconds: the longest stretch moved in one go
local EPS = 1e-9

local SouverainPattern = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isPos(p: any): boolean
	return type(p) == "table" and isFinite(p.x) and isFinite(p.z)
end

-- The point of the disc `wallMargin` inside the wall nearest to (x, z).
local function clampInto(arena: Arena, x: number, z: number): (number, number)
	local limit = math.max(0, arena.radius - T.wallMargin)
	local dx, dz = x - arena.x, z - arena.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= limit then
		return x, z
	end
	return arena.x + dx * limit / d, arena.z + dz * limit / d
end

--- A new fight's state: on `spawn`, facing (dirX, dirZ) (default -z), about
--- to walk before his first pattern.
function SouverainPattern.new(spawn: Pos, dirX: number?, dirZ: number?): State
	local fx, fz = dirX or 0, dirZ or -1
	local n = math.sqrt(fx * fx + fz * fz)
	if not isFinite(n) or n < EPS then
		fx, fz, n = 0, -1, 1
	end
	return {
		x = spawn.x,
		z = spawn.z,
		dirX = fx / n,
		dirZ = fz / n,
		phase = "walk",
		t = 0,
		nextPattern = 1,
		clip = "arret",
		clipTime = 0,
		hidden = false,
		zones = {},
		nextId = 1,
		pits = 0,
		appeared = false,
	}
end

--- The pattern being played, or nil while he walks.
function SouverainPattern.current(state: State): string?
	return if state.phase == "attack" then state.clip else nil
end

local function face(state: State, target: Pos?)
	if not isPos(target) then
		return
	end
	local t = target :: Pos
	local dx, dz = t.x - state.x, t.z - state.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > EPS then
		state.dirX, state.dirZ = dx / d, dz / d
	end
end

local function addZone(
	state: State,
	attack: Attack,
	landsIn: number,
	lasts: number,
	follows: number
)
	attack.id = state.nextId
	state.nextId += 1
	attack.telegraph = landsIn
	table.insert(state.zones, {
		attack = attack,
		landsIn = landsIn,
		lasts = lasts,
		follows = follows,
		touched = false,
	})
end

-- Where a zone aimed at the player lands: the player inside the arena, or
-- in front of him without one.
local function aimAt(state: State, arena: Arena, target: Pos?): (number, number)
	if isPos(target) then
		local t = target :: Pos
		return clampInto(arena, t.x, t.z)
	end
	return clampInto(arena, state.x + state.dirX * 8, state.z + state.dirZ * 8)
end

local function startPattern(state: State, target: Pos?)
	local name = T.cycle[state.nextPattern]
	state.nextPattern = state.nextPattern % #T.cycle + 1
	state.phase = "attack"
	state.clip = name
	state.clipTime = 0
	state.pits = 0
	state.appeared = false
	if name ~= "oeil_du_cyclone" then
		face(state, target)
	end
end

local function endPattern(state: State, target: Pos?)
	state.hidden = false
	local next = T.cycle[state.nextPattern]
	if (T.chained :: any)[next] then
		startPattern(state, target)
	else
		state.phase = "walk"
		state.t = 0
		state.clip = "arret"
		state.clipTime = 0
	end
end

-- The zones of the pattern being played whose time has come (clip time
-- `now`, `before` at the slice's start).
local function spawnZones(state: State, arena: Arena, target: Pos?, before: number, now: number)
	local name = state.clip
	local y = arena.y
	local function crossed(t: number): boolean
		return (before < t or (before <= EPS and t <= EPS)) and t <= now + EPS
	end
	if name == "lame_des_dunes" then
		local p = T.lame_des_dunes
		if not state.appeared and crossed(p.appear) then
			state.appeared = true
			addZone(state, {
				id = 0,
				shape = "cone",
				center = { x = state.x, y = y, z = state.z },
				radius = p.radius,
				halfAngle = p.halfAngle,
				dir = { x = state.dirX, z = state.dirZ },
				telegraph = 0,
			}, p.hit - now, p.hitEnd - p.hit, 0)
		end
	elseif name == "sables_mouvants" then
		local p = T.sables_mouvants
		while state.pits < #p.pits and crossed(p.pits[state.pits + 1].appear) do
			state.pits += 1
			local pit = p.pits[state.pits]
			local x, z = aimAt(state, arena, target)
			addZone(state, {
				id = 0,
				shape = "circle",
				center = { x = x, y = y, z = z },
				radius = p.radius,
				telegraph = 0,
			}, pit.hit - now, pit.hitEnd - pit.hit, 0)
		end
	elseif name == "plongee" then
		local p = T.plongee
		if not state.appeared and crossed(p.appear) then
			state.appeared = true
			local x, z = aimAt(state, arena, target)
			addZone(state, {
				id = 0,
				shape = "circle",
				center = { x = x, y = y, z = z },
				radius = p.radius,
				telegraph = 0,
			}, p.hit - now, p.hitEnd - p.hit, p.followUntil - now)
		end
	elseif name == "oeil_du_cyclone" then
		local p = T.oeil_du_cyclone
		if not state.appeared and crossed(p.appear) then
			state.appeared = true
			addZone(state, {
				id = 0,
				shape = "ring",
				center = { x = state.x, y = y, z = state.z },
				radius = p.radius,
				inner = p.inner,
				telegraph = 0,
			}, p.hit - now, p.hitEnd - p.hit, 0)
		end
	end
end

-- The dive's circle: the newest zone that still follows.
local function diveZone(state: State): Zone?
	for i = #state.zones, 1, -1 do
		local zone = state.zones[i]
		if zone.attack.shape == "circle" and zone.lasts > 0 and state.clip == "plongee" then
			return zone
		end
	end
	return nil
end

local function walk(state: State, h: number, arena: Arena, target: Pos?)
	state.t += h
	local moving = false
	if isPos(target) then
		local t = target :: Pos
		local dx, dz = t.x - state.x, t.z - state.z
		local d = math.sqrt(dx * dx + dz * dz)
		face(state, target)
		local sign = if d < T.keepMin then -1 elseif d > T.keepMax then 1 else 0
		if sign ~= 0 and d > EPS then
			local nx, nz = clampInto(
				arena,
				state.x + sign * dx / d * T.walkSpeed * h,
				state.z + sign * dz / d * T.walkSpeed * h
			)
			moving = math.abs(nx - state.x) + math.abs(nz - state.z) > EPS
			state.x, state.z = nx, nz
		end
	end
	local clip = if moving then "marche" else "arret"
	if clip ~= state.clip then
		state.clip = clip
		state.clipTime = 0
	else
		state.clipTime = (state.clipTime + h) % (T :: any)[clip].duration
	end
	if state.t + EPS >= T.gap then
		startPattern(state, target)
	end
end

local function attackStep(state: State, h: number, arena: Arena, target: Pos?)
	local before = state.clipTime
	state.clipTime += h
	spawnZones(state, arena, target, before, state.clipTime)
	if state.clip == "plongee" then
		local p = T.plongee
		if state.clipTime + EPS >= p.under and state.clipTime < p.out - EPS then
			state.hidden = true
		elseif state.hidden and state.clipTime + EPS >= p.out then
			state.hidden = false
			local zone = diveZone(state)
			if zone then
				state.x, state.z = zone.attack.center.x, zone.attack.center.z
			end
		end
	end
	local duration = (T :: any)[state.clip].duration
	if state.clipTime + EPS >= duration then
		endPattern(state, target)
	end
end

--- Moves him and his zones by `dt` seconds toward `target` (the player's
--- character, nil without one) and tests the zones that hit against it.
--- Returns how many zones touched the player in this step.
function SouverainPattern.step(state: State, dt: number, arena: Arena, target: Pos?): number
	local left = if isFinite(dt) and dt > 0 then math.min(dt, 1) else 0
	local touches = 0
	local aim = if isPos(target) then target else nil
	while left > EPS do
		local h = math.min(SLICE, left)
		left -= h
		-- the zones on the floor: a dive's circle follows, then each hits
		-- through its window, once
		local kept: { Zone } = {}
		for _, zone in state.zones do
			if zone.follows > EPS and aim then
				local x, z = clampInto(arena, aim.x, aim.z)
				zone.attack.center = { x = x, y = arena.y, z = z }
			end
			zone.follows = math.max(0, zone.follows - h)
			zone.landsIn -= h
			if zone.landsIn <= EPS and not zone.touched and aim then
				-- the ring follows him (he stands still while it turns)
				if BossAttacks.hits(zone.attack, aim) then
					zone.touched = true
					touches += 1
				end
			end
			if zone.landsIn + zone.lasts > EPS then
				table.insert(kept, zone)
			end
		end
		state.zones = kept
		if state.phase == "walk" then
			walk(state, h, arena, aim)
		else
			attackStep(state, h, arena, aim)
		end
	end
	return touches
end

--- Whether a sword at `pos` reaches him: within `range` and not under the
--- sand.
function SouverainPattern.reachable(state: State, pos: Pos?, range: number): boolean
	if state.hidden or not isPos(pos) then
		return false
	end
	local p = pos :: Pos
	local dx, dz = p.x - state.x, p.z - state.z
	return dx * dx + dz * dz <= range * range
end

return SouverainPattern
