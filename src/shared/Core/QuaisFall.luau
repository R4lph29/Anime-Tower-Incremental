--!strict
-- Les Quais, rule of the fall: a player who falls off the tower's stairs is
-- put back on the step he fell from, so that a slip never costs a new climb.
-- Pure: no Roblox service, no Instance. The server (QuaisService) turns the
-- place's StairParts into plain `Support`s and calls `step` every frame.
--
-- A support is a flat box a player can stand on: a bought step (one of the
-- tower's steps, `need` = its index) or a palier block (`need` = the steps to own for it
-- to exist). It counts only once `owned >= need` (the next step is a ghost,
-- the client draws it without collision).
--   - standing on a support: that support becomes the safe spot;
--   - below the safe spot by more than `drop` studs, near it, and on no
--     support: the safe spot is returned (the caller puts the player there);
--   - in a room, or with nothing to track: the memory is wiped.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local F = QuaisTuning.Stairs.fall

export type Pos = { x: number, y: number, z: number }

-- (x, y, z) the centre; (ux, uz) the unit vector of the box's own x axis on
-- the ground (its z axis is (-uz, ux)); (hx, hy, hz) the half sizes.
export type Support = {
	x: number,
	y: number,
	z: number,
	ux: number,
	uz: number,
	hx: number,
	hy: number,
	hz: number,
	need: number,
}

export type State = { safe: Pos? }

local QuaisFall = {}

function QuaisFall.new(): State
	return { safe = nil }
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function validPos(p: any): boolean
	return type(p) == "table" and finite(p.x) and finite(p.y) and finite(p.z)
end

--- The support `pos` (a root part position) stands on, or nil: inside the
--- box's footprint (plus `margin` studs) and between `below` under its top
--- and `above` over it (a jump).
function QuaisFall.supportAt(supports: { Support }, owned: number, pos: Pos): Support?
	if not validPos(pos) then
		return nil
	end
	for _, s in supports do
		if s.need <= owned then
			local dx, dz = pos.x - s.x, pos.z - s.z
			local along = dx * s.ux + dz * s.uz
			local across = -dx * s.uz + dz * s.ux
			local top = s.y + s.hy
			if
				math.abs(along) <= s.hx + F.margin
				and math.abs(across) <= s.hz + F.margin
				and pos.y >= top - F.below
				and pos.y <= top + F.above
			then
				return s
			end
		end
	end
	return nil
end

--- One frame. `active` is false while the player is in a room or has no
--- character (the memory is wiped). Returns the position to put the player
--- on (the step he fell from, standing height included), or nil.
function QuaisFall.step(
	state: State,
	pos: Pos?,
	supports: { Support },
	owned: number,
	active: boolean
): Pos?
	if not active or pos == nil or not validPos(pos) then
		state.safe = nil
		return nil
	end
	local on = QuaisFall.supportAt(supports, owned, pos)
	if on then
		state.safe = { x = on.x, y = on.y + on.hy + F.stand, z = on.z }
		return nil
	end
	local safe = state.safe
	if safe == nil then
		return nil
	end
	local dx, dz = pos.x - safe.x, pos.z - safe.z
	if dx * dx + dz * dz > F.radius * F.radius then
		-- far from the stairs (left the tower): nothing to come back to
		state.safe = nil
		return nil
	end
	if pos.y < safe.y - F.drop then
		return { x = safe.x, y = safe.y, z = safe.z }
	end
	return nil
end

return QuaisFall
