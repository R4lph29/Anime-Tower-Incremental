--!strict
local Friends = require("../src/shared/Core/Friends")
local Income = require("../src/shared/Core/Income")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")

local NAN = 0 / 0

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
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
	-- rule 95: +5 % per friend, at most 5 friends (+25 %), nothing beyond
	["0, 1, 5 and 9 friends: x1, x1.05, x1.25, x1.25"] = function()
		assert(Friends.luck(0) == 1)
		assert(near(Friends.luck(1), 1.05))
		assert(near(Friends.luck(5), 1.25))
		assert(near(Friends.luck(9), 1.25), "past 5 friends nothing more")
		assert(Friends.count(9) == 5 and Friends.count(1) == 1)
		assert(Friends.percent(0) == 0 and Friends.percent(1) == 5)
		assert(Friends.percent(3) == 15 and Friends.percent(9) == 25)
	end,

	["a broken count is no friend: NaN, negative, nil, text; infinity stops at 5"] = function()
		for _, bad in { NAN, -1, -math.huge, "3" :: any, nil :: any, {} :: any } do
			assert(Friends.count(bad) == 0 and Friends.luck(bad) == 1, tostring(bad))
		end
		assert(Friends.count(math.huge) == 5)
		assert(Friends.count(2.9) == 2, "only whole friends count")
	end,

	["a pair has one cache key whatever the order"] = function()
		assert(Friends.pairKey(10, 3) == Friends.pairKey(3, 10))
		assert(Friends.pairKey(3, 10) == "3:10")
	end,

	["countFor counts the known friends among the others, never the player"] = function()
		local known = {
			[Friends.pairKey(1, 2)] = true,
			[Friends.pairKey(1, 3)] = false,
			[Friends.pairKey(1, 1)] = true,
		}
		-- 4 not looked up yet: no friend until it is
		assert(Friends.countFor(1, { 1, 2, 3, 4 }, known) == 1)
		assert(Friends.countFor(1, {}, known) == 0)
	end,

	-- rule 95b: the bonus goes on EVERY luck
	["the chest room's strike luck takes the friends bonus"] = function()
		local s = QuaisSession.new()
		local base = Income.strikeLuck(s.state)
		assert(near(Income.strikeLuck(s.state, 0), base))
		assert(near(Income.strikeLuck(s.state, 3), base * 1.15))
		assert(near(Income.strikeLuck(s.state, 9), base * 1.25))
		assert(near(Income.strikeLuck(s.state, NAN), base))
	end,

	["the title roll luck and the snapshot take the friends bonus"] = function()
		local s = QuaisSession.new()
		local alone = QuaisSession.snapshot(s)
		QuaisSession.setFriends(s, 3)
		local three = QuaisSession.snapshot(s)
		assert(near(three.roll.luck, alone.roll.luck * 1.15))
		assert(near(three.smugglersDen.strikeLuck, alone.smugglersDen.strikeLuck * 1.15))
		assert(three.friends.count == 3 and three.friends.max == 5 and three.friends.percent == 15)
		QuaisSession.setFriends(s, 9)
		local nine = QuaisSession.snapshot(s)
		assert(nine.friends.count == 5 and nine.friends.percent == 25)
		assert(near(nine.roll.luck, alone.roll.luck * 1.25))
		QuaisSession.setFriends(s, NAN)
		assert(QuaisSession.snapshot(s).friends.count == 0)
	end,

	["a rebirth keeps the friends (they are not part of the run)"] = function()
		local s = QuaisSession.new()
		QuaisSession.setFriends(s, 2)
		s.bossDefeated = true
		s.money = QuaisSession.rebirthPrice(0)
		local ok = QuaisSession.rebirth(s)
		assert(ok and s.friends == 2)
	end,

	["the client cannot set its friends: there is no such method"] = function()
		local ctx = QuaisServerLogic.newContext(newRng(1), newRng(2))
		local ok, reason = QuaisServerLogic.request(ctx, 1, nil, "SetFriends", 5)
		assert(not ok and reason == "bad_request")
		assert(ctx.session.friends == 0)
	end,
}
