--!strict
local Daily = require("../src/shared/Core/Daily")
local BigNum = require("../src/shared/Core/BigNum")
local Income = require("../src/shared/Core/Income")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local QuaisView = require("../src/shared/Core/QuaisView")

local Tuning = QuaisTuning.Daily
local DAY = Tuning.cooldown
local T0 = 1_700_000_000 -- a server time (os.time) to start from
local NAN = 0 / 0

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- claims at `now` and returns the new state (asserts it was accepted)
local function claim(state: Daily.State, now: number, day: number): Daily.State
	local ok, got, nextState = Daily.claim(state, now)
	assert(ok and got == day and nextState, `expected day {day}, got {got}`)
	return nextState :: Daily.State
end

return {
	["a calendar never claimed gives day 1 at once"] = function()
		local status = Daily.status(Daily.new(), T0)
		assert(status.day == 1 and status.ready and status.readyIn == 0 and status.claimed == 0)
	end,

	["one claim per 24 h: refused before, accepted after"] = function()
		local s = claim(Daily.new(), T0, 1)
		local ok = Daily.claim(s, T0 + DAY - 1)
		assert(not ok, "a second claim inside the 24 h is refused")
		local status = Daily.status(s, T0 + 3600)
		assert(not status.ready and status.readyIn == DAY - 3600 and status.day == 2)
		assert(status.claimed == 1)
		s = claim(s, T0 + DAY, 2)
		assert(s.streak == 2 and s.lastClaim == T0 + DAY)
	end,

	["the streak resets when a day is missed"] = function()
		local s = claim(Daily.new(), T0, 1)
		s = claim(s, T0 + DAY, 2)
		s = claim(s, T0 + 2 * DAY, 3)
		-- 48 h or more after the last claim: back to day 1
		local status = Daily.status(s, T0 + 2 * DAY + Tuning.resetAfter)
		assert(status.day == 1 and status.ready and status.claimed == 0)
		s = claim(s, T0 + 2 * DAY + Tuning.resetAfter, 1)
		assert(s.streak == 1)
	end,

	["after day 7 the calendar starts again at day 1"] = function()
		local s = Daily.new()
		for d = 1, 7 do
			s = claim(s, T0 + (d - 1) * DAY, d)
		end
		local waiting = Daily.status(s, T0 + 6 * DAY + 10)
		assert(waiting.claimed == 7 and not waiting.ready and waiting.day == 1)
		s = claim(s, T0 + 7 * DAY, 1)
		assert(s.streak == 1)
	end,

	["broken times and states: no claim on a NaN clock, a broken state is a new one"] = function()
		assert(not Daily.claim(Daily.new(), NAN))
		local broken: any = { streak = NAN, lastClaim = "yesterday" }
		local status = Daily.status(broken, T0)
		assert(status.day == 1 and status.ready)
		-- a clock that went back waits the whole cooldown from the last claim
		local s = claim(Daily.new(), T0, 1)
		local back = Daily.status(s, T0 - 500)
		assert(not back.ready and back.readyIn == DAY)
	end,

	["the reward is minutes of income, day 7 the biggest, with a floor"] = function()
		local poor = Daily.reward(1, BigNum.new(0), 0)
		assert(BigNum.toNumber(poor.money) == Tuning.minMoney and poor.jetons == Tuning.minJetons)
		local rich = Daily.reward(3, BigNum.new(1000), 2)
		assert(BigNum.toNumber(rich.money) == 1000 * 60 * Tuning.minutes[3])
		assert(rich.jetons == 2 * 60 * Tuning.minutes[3])
		local d6 = Daily.reward(6, BigNum.new(1000), 2)
		local d7 = Daily.reward(7, BigNum.new(1000), 2)
		assert(BigNum.gte(d7.money, BigNum.mulN(d6.money, 2)), "day 7 is the big one")
		assert(Daily.reward(2, BigNum.new(1000), NAN).jetons == Tuning.minJetons)
	end,

	["the session pays the day's reward once and keeps the calendar on rebirth"] = function()
		local s = QuaisSession.new()
		local perSecond = Income.perSecond(s.state, nil, false)
		local expected = Daily.reward(1, perSecond, 0)
		local ok, reason, day = QuaisSession.claimDaily(s, T0)
		assert(ok and reason == nil and day == 1)
		assert(BigNum.gte(s.money, expected.money))
		assert(s.jetons >= Tuning.minJetons)
		local again, why = QuaisSession.claimDaily(s, T0 + 60)
		assert(not again and why == "cooldown")
		local snap = QuaisSession.snapshot(s, T0 + 60)
		assert(snap.daily.day == 2 and snap.daily.ready == false and snap.daily.claimed == 1)
		assert(#snap.daily.rewards == 7 and snap.daily.readyIn == DAY - 60)
		s.bossDefeated = true
		s.money = BigNum.add(s.money, QuaisSession.rebirthPrice(0))
		assert(QuaisSession.rebirth(s))
		assert(
			s.daily.streak == 1 and s.daily.lastClaim == T0,
			"the calendar is not part of the run"
		)
	end,

	["ClaimDaily: server clock only, no argument, rate limited"] = function()
		local ctx = QuaisServerLogic.newContext(newRng(1), newRng(2))
		local clock = T0
		ctx.wallClock = function()
			return clock
		end
		-- a time sent by the client is refused
		local ok, reason = QuaisServerLogic.request(ctx, 1, nil, "ClaimDaily", T0 + 10 * DAY)
		assert(not ok and reason == "bad_request")
		ok = QuaisServerLogic.request(ctx, 2, nil, "ClaimDaily")
		assert(ok and ctx.session.daily.streak == 1)
		ok, reason = QuaisServerLogic.request(ctx, 3, nil, "ClaimDaily")
		assert(not ok and reason == "cooldown")
		clock += DAY
		ok = QuaisServerLogic.request(ctx, 4, nil, "ClaimDaily")
		assert(ok and ctx.session.daily.streak == 2)
		-- spam at one instant runs out of the bucket
		local limited = false
		for _ = 1, 100 do
			local _, why = QuaisServerLogic.request(ctx, 5, nil, "ClaimDaily")
			if why == "rate_limited" then
				limited = true
				break
			end
		end
		assert(limited)
	end,

	["the calendar view: claimed days, the day due, a countdown, the locked days"] = function()
		local s = QuaisSession.new()
		assert(QuaisSession.claimDaily(s, T0))
		local waiting = QuaisView.daily(QuaisSession.snapshot(s, T0 + 3600))
		assert(waiting.tiles[1].state == "claimed" and waiting.tiles[1].button == "CLAIMED")
		assert(waiting.tiles[2].state == "wait" and waiting.tiles[2].button == "23:00:00")
		assert(waiting.tiles[3].state == "locked" and waiting.tiles[7].button == "LOCKED")
		assert(not waiting.ready and string.find(waiting.pill, "23:00:00", 1, true))
		local due = QuaisView.daily(QuaisSession.snapshot(s, T0 + DAY))
		assert(due.ready and due.day == 2 and due.tiles[2].state == "claim")
		assert(due.tiles[1].label == "DAY 1" and string.sub(due.tiles[1].money, 1, 1) == "$")
		-- a broken packet reads as a calendar never claimed
		local broken = QuaisView.daily({ daily = { day = NAN, claimed = "x" } })
		assert(broken.tiles[1].state == "locked" or broken.tiles[1].state == "wait")
		assert(#broken.tiles == 7)
	end,

	["the friends badge text"] = function()
		assert(
			QuaisView.friends({ friends = { count = 3, max = 5, percent = 15 } }).text
				== "Friends 3/5  +15% luck"
		)
		assert(QuaisView.friends(nil).text == "Friends 0/5  +0% luck")
		assert(QuaisView.friends({ friends = { count = 99, max = 5, percent = 25 } }).count == 5)
	end,
}
