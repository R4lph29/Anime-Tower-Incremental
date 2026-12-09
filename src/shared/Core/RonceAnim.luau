--!strict
-- Capitaine Ronce's animated model on the client (rule 66), the pure part:
--
-- - which baked sample of RonceClips to show at a clip time (loops wrap, the
--   attacks hold their last pose);
-- - the clip clock: snapshots come at 5 Hz, so the client runs the clip time
--   itself and only jumps to the server's when the clip changes or the two
--   drift apart by more than RESYNC;
-- - where he stands and whether he shows: the saw dash glides from where he
--   stood to the end of the dash in step with the clip, the jump is out of
--   sight in the clip's gone frames and comes down on its landing spot.
--
-- The controller (QuaisWorldController) turns the samples into CFrames.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")
-- selene: allow(incorrect_standard_library_use)
local RonceClips = require("../Config/RonceClips")

export type Clip = RonceClips.Clip

export type Clock = {
	clip: string,
	base: number, -- clip time at `at`
	at: number, -- local time of the last jump to the server's clip time
}

--- What the client knows of him from a snapshot (QuaisClientLogic.boss).
export type Pose = {
	x: number,
	z: number,
	toX: number,
	toZ: number,
	clip: string,
	hidden: boolean,
}

local RonceAnim = {}

RonceAnim.STRIDE = 7 -- numbers per sample: x, y, z, qx, qy, qz, qw
RonceAnim.RESYNC = 0.25 -- seconds of drift from the server's clip time before a jump
RonceAnim.IDLE = "arret"

--- The clip called `name`, or the idle clip for a name the model lacks.
function RonceAnim.clip(name: string): Clip
	return RonceClips.clips[name] or RonceClips.clips[RonceAnim.IDLE]
end

--- `t` seconds into `clip`, inside it: a loop wraps, the others clamp.
function RonceAnim.localTime(clip: Clip, t: number): number
	if t ~= t then
		return 0
	end
	if clip.loop and clip.duration > 0 then
		return t % clip.duration
	end
	return math.clamp(t, 0, clip.duration)
end

--- The samples to blend at `t` seconds into `clip`: sample `j` (0-based)
--- toward sample `j + 1` by `k` in [0, 1].
function RonceAnim.sample(clip: Clip, t: number): (number, number)
	local count = 0
	for _, flat in clip.tracks do
		count = #flat // RonceAnim.STRIDE
		break
	end
	if count < 2 then
		return 0, 0
	end
	local x = math.clamp(RonceAnim.localTime(clip, t) * clip.rate, 0, count - 1)
	local j = math.min(math.floor(x), count - 2)
	return j, math.clamp(x - j, 0, 1)
end

function RonceAnim.newClock(clip: string, t: number, now: number): Clock
	return { clip = clip, base = t, at = now }
end

--- The clip time the client shows at local time `now`.
function RonceAnim.time(clock: Clock, now: number): number
	return clock.base + math.max(0, now - clock.at)
end

--- Takes the server's `clip` and clip time `t` (a snapshot) at local time
--- `now`: the clock keeps running unless the clip changed or it drifted
--- farther than RESYNC from `t`.
function RonceAnim.sync(clock: Clock, clip: string, t: number, now: number)
	if clock.clip ~= clip or math.abs(RonceAnim.time(clock, now) - t) > RonceAnim.RESYNC then
		clock.clip, clock.base, clock.at = clip, t, now
	end
end

--- Where he stands at clip time `t` of `pose.clip` and whether he shows.
--- `dashFrom` is where he stood when the saw's dash began (the caller keeps
--- the last spot seen before it). `exact` is true when the spot follows the
--- clip (the dash, the landing): the caller sets it without easing.
function RonceAnim.place(
	pose: Pose,
	t: number,
	dashFromX: number?,
	dashFromZ: number?
): (number, number, boolean, boolean)
	local Ronce = QuaisTuning.Boss.ronce
	if pose.clip == "saut_abyssal" then
		local gone = RonceAnim.clip("saut_abyssal").gone
		if gone and t >= gone[1] then
			if t < gone[2] then
				return pose.x, pose.z, false, false
			end
			-- dropping out of the sky onto the circle
			return pose.toX, pose.toZ, true, true
		end
		return pose.x, pose.z, true, false
	elseif pose.clip == "charge_scie" then
		local p = Ronce.charge_scie
		if t >= p.telegraph then
			local fx = if dashFromX ~= nil then dashFromX else pose.x
			local fz = if dashFromZ ~= nil then dashFromZ else pose.z
			local k = math.clamp((t - p.telegraph) / (p.dashEnd - p.telegraph), 0, 1)
			return fx + (pose.toX - fx) * k, fz + (pose.toZ - fz) * k, not pose.hidden, true
		end
	end
	return pose.x, pose.z, not pose.hidden, false
end

return RonceAnim
