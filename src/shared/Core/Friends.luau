--!strict
-- Les Quais, the friends bonus (rules 95 and 95b), pure: +5 % luck for each
-- friend of the player present in the same server, at most 5 friends (+25 %),
-- nothing beyond. It multiplies every luck of the game: the title roll's and
-- the chest room's (Income.strikeLuck). The server counts the friends
-- (Player:IsFriendsWith, cached per pair); the client never sends a count.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.Friends

local Friends = {}

Friends.MAX = Tuning.max
Friends.STEP = Tuning.step

--- The friends that count: a whole number from 0 to MAX. Anything that is not
--- a number, NaN or below 0 counts as 0; a huge count stops at MAX.
function Friends.count(n: any): number
	if type(n) ~= "number" or n ~= n or n <= 0 then
		return 0
	end
	return math.min(Friends.MAX, math.floor(n))
end

--- The luck factor of `n` friends: 1 + STEP x count (x1 to x1.25).
function Friends.luck(n: any): number
	return 1 + Friends.STEP * Friends.count(n)
end

--- The bonus in whole percent: 0, 5, ... 25.
function Friends.percent(n: any): number
	return math.floor(Friends.STEP * Friends.count(n) * 100 + 0.5)
end

--- The cache key of a pair of players, the same whatever the order.
function Friends.pairKey(a: number, b: number): string
	if a > b then
		a, b = b, a
	end
	return `{a}:{b}`
end

--- How many of `others` (user ids, `me` skipped) are known friends of
--- `me` in `known` (pair key -> true / false; a pair not looked up yet
--- counts as no friend until it is). The raw count, not capped.
function Friends.countFor(me: number, others: { number }, known: { [string]: boolean }): number
	local n = 0
	for _, other in others do
		if other ~= me and known[Friends.pairKey(me, other)] == true then
			n += 1
		end
	end
	return n
end

return Friends
