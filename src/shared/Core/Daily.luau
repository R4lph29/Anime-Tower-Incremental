--!strict
-- Les Quais, the daily reward (rule 95), pure: a 7-day calendar, one claim
-- per Daily.cooldown seconds of SERVER time (the caller passes os.time() from
-- the server; the client never sends a time). A claim more than
-- Daily.resetAfter seconds after the last one has missed a day: the streak
-- starts again at day 1. After day 7 the calendar starts again at day 1.
--
-- Day d pays the money the Registre makes in Daily.minutes[d] minutes and the
-- jetons the crates pier makes in the same time, at least minMoney / minJetons
-- (QuaisTuning.Daily); day 7 is the big one.
--
-- The state lives in the session only (no DataStore yet): it does not survive
-- a rejoin.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.Daily

--- `streak`: the last day claimed in the current calendar (0 before the
--- first claim, 1..7); `lastClaim`: the server time of that claim.
export type State = { streak: number, lastClaim: number? }

--- What the calendar shows at time `now`: `day` is the day the next claim
--- gives (1..7), `ready` whether it can be claimed now, `readyIn` the seconds
--- left before it can (0 when ready), `claimed` the days already claimed in
--- the calendar shown (0..7; 0 once the streak is broken).
export type Status = { day: number, ready: boolean, readyIn: number, claimed: number }

export type Reward = { money: BigNum, jetons: number }

local Daily = {}

Daily.DAYS = #Tuning.minutes
Daily.COOLDOWN = Tuning.cooldown
Daily.RESET_AFTER = Tuning.resetAfter

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

--- A calendar never claimed.
function Daily.new(): State
	return { streak = 0, lastClaim = nil }
end

--- The last day claimed, whole and within 0..DAYS (a broken value: 0).
local function streakOf(state: any): number
	local n = if type(state) == "table" then state.streak else nil
	if not finite(n) or n < 0 then
		return 0
	end
	return math.min(Daily.DAYS, math.floor(n))
end

--- The calendar at server time `now` (see Status). A state with no claim, or a
--- broken one, is ready for day 1. A `now` before the last claim (a clock
--- that went back) waits the whole cooldown from the last claim.
function Daily.status(state: any, now: number): Status
	local last = if type(state) == "table" then state.lastClaim else nil
	if not finite(last) or not finite(now) then
		return { day = 1, ready = finite(now), readyIn = 0, claimed = 0 }
	end
	local streak = streakOf(state)
	local elapsed = now - last
	if elapsed >= Daily.RESET_AFTER then
		-- a day was missed: the calendar starts again
		return { day = 1, ready = true, readyIn = 0, claimed = 0 }
	end
	local day = if streak >= Daily.DAYS then 1 else streak + 1
	if elapsed >= Daily.COOLDOWN then
		-- a finished calendar shows empty once the next one can start
		return { day = day, ready = true, readyIn = 0, claimed = if day == 1 then 0 else streak }
	end
	local wait = Daily.COOLDOWN - math.max(0, elapsed)
	return { day = day, ready = false, readyIn = wait, claimed = streak }
end

--- Claims the day due at `now`: (ok, day?, newState?). Refused ("cooldown")
--- while the cooldown runs, or when `now` is not a finite number. The state
--- given is not changed: the new one is returned.
function Daily.claim(state: any, now: number): (boolean, number?, State?)
	local status = Daily.status(state, now)
	if not status.ready then
		return false, nil, nil
	end
	return true, status.day, { streak = status.day, lastClaim = now }
end

--- The minutes of income day `d` pays (a day outside 1..DAYS: day 1's).
function Daily.minutes(d: number): number
	return Tuning.minutes[d] or Tuning.minutes[1]
end

--- What day `d` pays for a player making `moneyPerSecond` (the Registre) and
--- `jetonsPerSecond` (the crates pier): Daily.minutes(d) minutes of each, at
--- least minMoney and minJetons, jetons whole. Broken rates count as 0.
function Daily.reward(d: number, moneyPerSecond: BigNum, jetonsPerSecond: number): Reward
	local seconds = Daily.minutes(d) * 60
	local money = BigNum.mulN(moneyPerSecond, seconds)
	local floor = BigNum.new(Tuning.minMoney)
	if not BigNum.gte(money, floor) then
		money = floor
	end
	local rate = if finite(jetonsPerSecond) and jetonsPerSecond > 0 then jetonsPerSecond else 0
	local jetons = math.max(Tuning.minJetons, math.floor(rate * seconds))
	return { money = money, jetons = jetons }
end

return Daily
