--!strict
-- The timing of a strike in the Smugglers' Den, pure numbers (the client
-- QuaisChestsController draws from it; nothing here touches the engine).
--
-- One strike is one loop of `phase` 0..1: wind-up (0 to WIND_END, the hammer
-- goes back over the head), strike (WIND_END to IMPACT, it comes down hard)
-- and recover (IMPACT to 1, the arm goes back to its rest pose). The impact is
-- the moment the server counts a strike. The server counts strikes on its own
-- clock and the client only sees them in the 5 Hz snapshot, so the loop runs
-- free on the client and `serverStrike` nudges it (never backwards, at most
-- half a second per second) until its impact lands on the server's.
-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")
-- selene: allow(incorrect_standard_library_use)
local Chests = require("./Chests")
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local QuaisStrike = {}

QuaisStrike.WIND_END = 0.4
QuaisStrike.IMPACT = 0.5

-- angles of the right arm, in degrees: rotation about the shoulder's X axis,
-- positive swings the arm forward and up (R15, arm hanging at 0)
QuaisStrike.SHOULDER = { rest = 0, up = 170, hit = 100 }
QuaisStrike.ELBOW = { rest = 0, up = 75, hit = 8 }

-- the longest and shortest period the loop may take, seconds
QuaisStrike.MIN_PERIOD = 0.25
QuaisStrike.MAX_PERIOD = 3

-- the loop stretches or shrinks by at most this share to catch the server
local MAX_NUDGE = 0.5
-- how fast a pending correction is spent, per second
local NUDGE_RATE = 10

export type Clock = {
	active: boolean,
	phase: number, -- 0..1 inside the loop
	correction: number, -- phase still to gain (+) or lose (-), from serverStrike
}

export type Pose = { shoulder: number, elbow: number } -- radians

local function easeOut(x: number): number
	return 1 - (1 - x) * (1 - x)
end

local function easeIn(x: number): number
	return x * x * x
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

local function lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end

--- The arm at `phase` (taken modulo 1), in radians.
function QuaisStrike.pose(phase: number): Pose
	local p = phase % 1
	local s, e = QuaisStrike.SHOULDER, QuaisStrike.ELBOW
	local shoulder: number
	local elbow: number
	if p < QuaisStrike.WIND_END then
		local x = easeOut(p / QuaisStrike.WIND_END)
		shoulder = lerp(s.rest, s.up, x)
		elbow = lerp(e.rest, e.up, x)
	elseif p < QuaisStrike.IMPACT then
		local x = easeIn((p - QuaisStrike.WIND_END) / (QuaisStrike.IMPACT - QuaisStrike.WIND_END))
		shoulder = lerp(s.up, s.hit, x)
		elbow = lerp(e.up, e.hit, x)
	else
		local x = smooth((p - QuaisStrike.IMPACT) / (1 - QuaisStrike.IMPACT))
		shoulder = lerp(s.hit, s.rest, x)
		elbow = lerp(e.hit, e.rest, x)
	end
	return { shoulder = math.rad(shoulder), elbow = math.rad(elbow) }
end

function QuaisStrike.newClock(): Clock
	return { active = false, phase = 0, correction = 0 }
end

--- Advances the loop by `dt` seconds of a loop of `period` seconds. `run` is
--- whether the player strikes now: a stopped player finishes the swing in
--- progress (smoothly, no effect) and rests. Returns whether the impact was
--- crossed during this step and the server is expected to count it (only
--- while `run`).
function QuaisStrike.step(clock: Clock, dt: number, period: number, run: boolean): boolean
	if not (dt > 0) then
		return false
	end
	-- a broken period (NaN) counts as the default one
	local safe = if period == period then period else QuaisTuning.SmugglersDen.strikeInterval
	local length = math.clamp(safe, QuaisStrike.MIN_PERIOD, QuaisStrike.MAX_PERIOD)
	if not clock.active then
		if not run then
			return false
		end
		clock.active = true
		clock.phase = 0
		clock.correction = 0
	end
	local advance = dt / length
	local nudge = 0
	if run then
		local limit = MAX_NUDGE * advance
		nudge = math.clamp(clock.correction * math.min(1, dt * NUDGE_RATE), -limit, limit)
		clock.correction -= nudge
	else
		clock.correction = 0
	end
	local before = clock.phase
	local after = before + advance + nudge
	local crossed = math.floor(after - QuaisStrike.IMPACT) > math.floor(before - QuaisStrike.IMPACT)
	if after >= 1 then
		after -= math.floor(after)
		if not run then
			clock.active = false
			clock.phase = 0
			return false
		end
	end
	clock.phase = after
	return crossed and run
end

--- The server just counted a strike: lines the next impacts up with it.
--- Ignored while the loop does not run.
function QuaisStrike.serverStrike(clock: Clock)
	if not clock.active then
		return
	end
	local error = (QuaisStrike.IMPACT - clock.phase + 0.5) % 1 - 0.5
	clock.correction = error
end

--- Seconds between two strikes for a snapshot: the Smugglers' Den's
--- strikeInterval over the tree's strikeSpeed (the same rule as the server).
function QuaisStrike.period(snap: any): number
	local owned: { [string]: boolean } = {}
	local tree = if type(snap) == "table" and type(snap.tree) == "table" then snap.tree else {}
	local list = if type(tree.owned) == "table" then tree.owned else {}
	for key, value in list do
		if type(value) == "string" then
			owned[value] = true
		elseif type(key) == "string" and value == true then
			owned[key] = true
		end
	end
	local speed = Arbre.effectsOf(owned).strikeSpeed
	local seconds = Chests.strikeInterval(QuaisTuning.SmugglersDen, speed or 1)
	if seconds ~= seconds or seconds <= 0 or seconds == math.huge then
		return QuaisTuning.SmugglersDen.strikeInterval
	end
	return seconds
end

-- The found item's flight ---------------------------------------------------------

QuaisStrike.POP_RISE = 0.3 -- seconds: out of the chest, up
QuaisStrike.POP_TRAVEL = 1.1 -- seconds: from there to the board

--- Where a find is `t` seconds after the impact: `rise` 0..1 (out of the chest,
--- fast then slowing, with a small overshoot), `travel` 0..1 (towards the
--- board, slow then fast) and `alpha` 0..1 (opaque, then fading as it arrives).
--- `done` once it has arrived.
function QuaisStrike.pop(t: number): { rise: number, travel: number, alpha: number, done: boolean }
	local rise = math.clamp(t / QuaisStrike.POP_RISE, 0, 1)
	local overshoot = 1 + 0.12 * math.sin(math.pi * rise)
	local travel = math.clamp((t - QuaisStrike.POP_RISE) / QuaisStrike.POP_TRAVEL, 0, 1)
	local alpha = if travel < 0.7 then 1 else 1 - (travel - 0.7) / 0.3
	return {
		rise = easeOut(rise) * overshoot,
		travel = easeIn(travel),
		alpha = alpha,
		done = t >= QuaisStrike.POP_RISE + QuaisStrike.POP_TRAVEL,
	}
end

--- How hard the chest shakes `t` seconds after an impact: 1 at the impact,
--- 0 from SHAKE_TIME on.
QuaisStrike.SHAKE_TIME = 0.32
function QuaisStrike.shake(t: number): number
	if t < 0 or t >= QuaisStrike.SHAKE_TIME then
		return 0
	end
	local x = 1 - t / QuaisStrike.SHAKE_TIME
	return x * x
end

-- The chest's motion ----------------------------------------------------------------

QuaisStrike.TURN_SPEED = 0.6 -- radians per second, the slow turn
QuaisStrike.BOB_HEIGHT = 0.35 -- studs, how far it floats up and down
QuaisStrike.BOB_SPEED = 1.7 -- radians per second
QuaisStrike.SHAKE_OFFSET = 0.35 -- studs, the shake at its hardest
QuaisStrike.SHAKE_ROLL = 0.14 -- radians, the roll at its hardest

--- How the chest is moved away from its anchor, `elapsed` seconds into the
--- session and `sinceImpact` seconds after the last impact: an offset in studs
--- from the anchor, the yaw (the slow turn) and a roll in radians. The chest
--- is placed at `anchor + offset`, turned about its own centre: the offset
--- stays within MAX_OFFSET studs of the anchor, whatever the angle.
function QuaisStrike.chestMotion(
	elapsed: number,
	sinceImpact: number
): { x: number, y: number, z: number, yaw: number, roll: number }
	local shake = QuaisStrike.shake(sinceImpact)
	local x, y, z, roll =
		0, math.sin(elapsed * QuaisStrike.BOB_SPEED) * QuaisStrike.BOB_HEIGHT, 0, 0
	if shake > 0 then
		local amount = QuaisStrike.SHAKE_OFFSET * shake
		x += math.sin(elapsed * 95) * amount
		y += 0.6 * math.cos(elapsed * 83) * amount
		z += math.sin(elapsed * 71 + 1) * amount
		roll = QuaisStrike.SHAKE_ROLL * shake * math.sin(elapsed * 110)
	end
	return { x = x, y = y, z = z, yaw = elapsed * QuaisStrike.TURN_SPEED, roll = roll }
end

-- the farthest the chest's centre can be from its anchor
QuaisStrike.MAX_OFFSET = QuaisStrike.BOB_HEIGHT + QuaisStrike.SHAKE_OFFSET * math.sqrt(1 + 0.36 + 1)

return QuaisStrike
