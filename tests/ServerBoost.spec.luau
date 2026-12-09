--!strict
-- The server boost (rules 107 and 108): x2 on every currency gain and every
-- luck for every player of the server, 15 minutes a purchase, at most 2 hours
-- left, never more than x2.
local BigNum = require("../src/shared/Core/BigNum")
local Income = require("../src/shared/Core/Income")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local ServerBoost = require("../src/shared/Core/ServerBoost")

local T = QuaisTuning.ServerBoost
local NAN = 0 / 0
local MIN = 60

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(a), math.abs(b))
end

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

return {
	["the tuning is the owner's: x2, 15 minutes a purchase, 2 hours at most, 99 Robux, no product yet"] = function()
		assert(T.multiplier == 2)
		assert(T.addSeconds == 15 * MIN)
		assert(T.maxRemaining == 120 * MIN)
		assert(T.priceRobux == 99)
		assert(T.productId == 0, "the product id stays 0 until the owner creates it")
	end,

	["a first purchase starts 15 minutes from now"] = function()
		assert(ServerBoost.extend(nil, 1000) == 1000 + 15 * MIN)
	end,

	["a purchase during a boost adds 15 minutes to the time left (stacking)"] = function()
		local now = 1000
		local ends = ServerBoost.extend(nil, now) :: number
		-- 5 minutes later, 10 left: a second purchase gives 25 left
		local later = now + 5 * MIN
		ends = ServerBoost.extend(ends, later) :: number
		assert(near(ServerBoost.remaining(ends, later), 25 * MIN))
	end,

	["the time left never goes above 2 hours (cap)"] = function()
		local now = 0
		local ends: number? = nil
		for _ = 1, 20 do
			ends = ServerBoost.extend(ends, now)
		end
		assert(ServerBoost.remaining(ends, now) == 120 * MIN)
		-- one more at the cap changes nothing; a minute later it tops up again
		assert(ServerBoost.extend(ends, now) == 120 * MIN)
		assert(ServerBoost.extend(ends, now + MIN) == now + MIN + 120 * MIN)
	end,

	["a boost ends at its end; a purchase after it starts again from now (expiry)"] = function()
		local ends = ServerBoost.extend(nil, 0) :: number
		assert(ServerBoost.isActive(ends, ends - 0.01))
		assert(not ServerBoost.isActive(ends, ends), "the end itself is no boost")
		assert(ServerBoost.multiplier(ends, ends + 1) == 1)
		assert(ServerBoost.remaining(ends, ends + 1) == 0)
		local again = ServerBoost.extend(ends, ends + 100) :: number
		assert(again == ends + 100 + 15 * MIN, "no leftover from the old boost")
	end,

	["x2 never becomes x4: any number of purchases is x2"] = function()
		local ends: number? = nil
		for i = 1, 8 do
			ends = ServerBoost.extend(ends, i)
			assert(ServerBoost.multiplier(ends, i) == 2)
		end
		assert(ServerBoost.factor(4) == 2 and ServerBoost.factor(2) == 2)
		assert(ServerBoost.factor(1.5) == 1.5)
	end,

	["a broken multiplier or time is no boost"] = function()
		for _, bad in { NAN, -1, 0, 1, 0.5, math.huge, -math.huge, "2" :: any, {} :: any } do
			local f = ServerBoost.factor(bad)
			assert(f == 1 or (bad == math.huge and f == 2), tostring(bad))
		end
		assert(ServerBoost.factor(math.huge) == 1, "infinity is broken, not x2")
		assert(ServerBoost.multiplier(NAN, 0) == 1 and ServerBoost.multiplier(10, NAN) == 1)
		assert(ServerBoost.extend(NAN, 0) == 15 * MIN)
		assert(ServerBoost.extend(500, NAN) == 500, "a broken clock changes nothing")
	end,

	["the timer reads mm:ss, rounded up, past an hour in minutes"] = function()
		assert(ServerBoost.clock(15 * MIN) == "15:00")
		assert(ServerBoost.clock(14 * MIN + 59.2) == "15:00")
		assert(ServerBoost.clock(0.2) == "00:01")
		assert(ServerBoost.clock(0) == "00:00" and ServerBoost.clock(-3) == "00:00")
		assert(ServerBoost.clock(120 * MIN) == "120:00")
		assert(ServerBoost.clock(NAN) == "00:00")
	end,

	-- the main multipliers read Income.boostFactor; a chest hit does not
	["the boost doubles the money and the jetons, never the fixed chest hit"] = function()
		local s = QuaisSession.new()
		local money = Income.moneyMultiplier(s.state)
		local jetons = Income.jetonsMultiplier(s.state)
		local hit = BigNum.toNumber(Income.moneyPerStrike(s.state))
		local perSecond = BigNum.toNumber(Income.perSecond(s.state, "registre"))
		QuaisSession.setBoost(s, 2)
		assert(near(Income.moneyMultiplier(s.state), 2 * money))
		assert(near(Income.jetonsMultiplier(s.state), 2 * jetons))
		assert(near(BigNum.toNumber(Income.moneyPerStrike(s.state)), hit), "a hit stays fixed")
		assert(near(BigNum.toNumber(Income.perSecond(s.state, "registre")), 2 * perSecond))
		QuaisSession.setBoost(s, 1)
		assert(s.state.serverBoost == nil, "no boost is stored as nothing")
		assert(near(Income.moneyMultiplier(s.state), money))
	end,

	["the boost doubles the chest luck, with the friends bonus on top"] = function()
		local s = QuaisSession.new()
		local base = Income.strikeLuck(s.state, 3)
		QuaisSession.setBoost(s, 2)
		assert(near(Income.strikeLuck(s.state, 3), 2 * base))
	end,

	["a boosted session earns twice the money in the same time"] = function()
		local plain = QuaisSession.new()
		local boosted = QuaisSession.new()
		QuaisSession.setBoost(boosted, 2)
		for _ = 1, 600 do
			QuaisSession.tick(plain, 0.1, newRng(1))
			QuaisSession.tick(boosted, 0.1, newRng(1))
		end
		local a = BigNum.toNumber(plain.money)
		local b = BigNum.toNumber(boosted.money)
		assert(a > 0 and near(b, 2 * a), `{a} vs {b}`)
	end,

	["setBoost never stores more than x2"] = function()
		local s = QuaisSession.new()
		QuaisSession.setBoost(s, 4)
		assert(s.state.serverBoost == 2)
		QuaisSession.setBoost(s, NAN)
		assert(s.state.serverBoost == nil)
	end,

	-- the receipt ledger: one PurchaseId, one grant
	["a receipt is claimed once; its duplicate is processed with no second grant"] = function()
		local ledger = ServerBoost.newLedger()
		assert(ServerBoost.begin(ledger, "p1") == "claim")
		assert(
			ServerBoost.begin(ledger, "p1") == "busy",
			"a second call while the first runs waits"
		)
		assert(ServerBoost.finish(ledger, "p1", "granted") == true)
		assert(ServerBoost.begin(ledger, "p1") == "done", "delivered again: processed, not granted")
		assert(ServerBoost.begin(ledger, "p2") == "claim", "another purchase is its own")
	end,

	["a failed claim stays retryable; one already recorded is acknowledged"] = function()
		local ledger = ServerBoost.newLedger()
		assert(ServerBoost.begin(ledger, "p1") == "claim")
		assert(ServerBoost.finish(ledger, "p1", "failed") == false, "NotProcessedYet")
		assert(ServerBoost.begin(ledger, "p1") == "claim", "the retry claims again")
		assert(ServerBoost.finish(ledger, "p1", "already") == true)
		assert(ServerBoost.begin(ledger, "p1") == "done")
	end,

	-- Top Boosters of the month (rule 108)
	["the month key is the UTC calendar month"] = function()
		-- 2026-12-04 12:00 UTC and 2027-01-01 00:00:30 UTC
		assert(ServerBoost.monthKey(1796385600) == "2026_12")
		assert(ServerBoost.monthKey(1798761630) == "2027_01")
		assert(ServerBoost.monthLabel(1796385600) == "2026-12")
		assert(ServerBoost.storeName(1796385600, false) == "Boosters_2026_12")
		assert(ServerBoost.storeName(1796385600, true) == "Boosters_Studio_2026_12")
	end,

	["board keys keep the user id as a plain substring"] = function()
		assert(ServerBoost.playerKey(123) == "player_123")
		assert(ServerBoost.userIdOfKey("player_123") == 123)
		assert(ServerBoost.userIdOfKey("player_") == nil)
		assert(ServerBoost.userIdOfKey("123") == nil and ServerBoost.userIdOfKey(5) == nil)
	end,

	["the board shows the top 10, the most boosts first, ties by user id"] = function()
		local entries = {}
		for i = 1, 14 do
			table.insert(entries, { key = "player_" .. i, value = i % 5 })
		end
		table.insert(entries, { key = "junk", value = 99 })
		local rows = ServerBoost.boardRows(entries, { [4] = "Ralph" }, 10)
		assert(#rows == 10)
		assert(rows[1].count == 4 and rows[1].userId == 4 and rows[1].name == "Ralph")
		assert(rows[2].count == 4 and rows[2].userId == 9 and rows[2].name == "Player 9")
		for i, row in rows do
			assert(row.rank == i and row.count >= 1)
		end
		assert(#ServerBoost.boardRows({}, {}, 10) == 0)
	end,
}
