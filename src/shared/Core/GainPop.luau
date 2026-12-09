--!strict
-- Les Quais: the "+amount" pop by the money and jetons counters (rule 63).
-- Pure: a State follows one counter's value, snapshot after snapshot; the
-- gains (an increase) pile up, a spend is never a gain, and the pile is given
-- back as one text once `window` seconds passed since its first gain, so a
-- passive income that ticks several times a second shows one pop per window.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

export type BigNum = BigNum.BigNum
export type State = {
	prev: BigNum?, -- the last value seen (nil before the first)
	pending: BigNum, -- the gains not shown yet
	since: number, -- the time of the first of them
}

local GainPop = {}

--- A fresh state: the first value fed only becomes the reference.
function GainPop.new(): State
	return { prev = nil, pending = BigNum.ZERO, since = 0 }
end

--- Feeds the counter's value at time `now`. Returns true when a gain was
--- added to the pile.
function GainPop.feed(state: State, value: BigNum, now: number): boolean
	local prev = state.prev
	state.prev = value
	if prev == nil or BigNum.cmp(value, prev) <= 0 then
		return false
	end
	if BigNum.isZero(state.pending) then
		state.since = now
	end
	state.pending = BigNum.add(state.pending, BigNum.sub(value, prev))
	return true
end

--- The pile as "+1.2K" when it is `window` seconds old or more, which empties
--- it; nil while it is empty or younger.
function GainPop.take(state: State, now: number, window: number): string?
	if BigNum.isZero(state.pending) or now - state.since < window then
		return nil
	end
	local text = `+{BigNum.format(state.pending)}`
	state.pending = BigNum.ZERO
	return text
end

--- True when something is waiting in the pile.
function GainPop.waiting(state: State): boolean
	return not BigNum.isZero(state.pending)
end

--- Seconds left before the pile is due (0 when due or empty).
function GainPop.due(state: State, now: number, window: number): number
	if BigNum.isZero(state.pending) then
		return 0
	end
	return math.max(0, window - (now - state.since))
end

return GainPop
