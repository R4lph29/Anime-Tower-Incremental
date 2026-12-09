--!strict
local BigNum = require("../src/shared/Core/BigNum")
local BossFight = require("../src/shared/Core/BossFight")

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-6 * math.max(1, math.abs(b))
end

local function killedBy(maxHp: BigNum.BigNum, dmg: BigNum.BigNum, hits: number): string
	local s = BossFight.newFight(maxHp)
	for _ = 1, hits do
		s = BossFight.hit(s, dmg, false)
	end
	return s.outcome
end

return {
	-- rule 76: no floor, a player far under the zone's income hits for little
	["a small income hits for exactly that little"] = function()
		local d = BossFight.damage(BigNum.new(2))
		assert(near(BigNum.toNumber(d), 2))
	end,

	["three touches lose the fight"] = function()
		local s = { lives = 3, hp = BigNum.new(100) }
		-- hit returns a new table: feed it the returned state each time
		s = BossFight.hit(s, BigNum.new(0), true)
		s = BossFight.hit(s, BigNum.new(0), true)
		s = BossFight.hit(s, BigNum.new(0), true)
		assert(s.outcome == "lost")
		assert(s.lives == 0)
	end,

	["max hp is 30 seconds of max income"] = function()
		local hp = BossFight.maxHp(BigNum.new(500))
		assert(near(BigNum.toNumber(hp), 15000))
	end,

	-- rule 76: each sword hit deals exactly the money per second (300/s: 300)
	["a hit deals the money per second"] = function()
		local d = BossFight.damage(BigNum.new(300))
		assert(near(BigNum.toNumber(d), 300))
		d = BossFight.damage(BigNum.new(33))
		assert(near(BigNum.toNumber(d), 33))
	end,

	-- rule 18b: a rebirth's x10 money hits ten times harder, no cap
	["income above the maximum is not capped"] = function()
		local d = BossFight.damage(BigNum.new(1e9))
		assert(near(BigNum.toNumber(d), 1e9))
	end,

	["the damage is a copy of the income"] = function()
		local income = BigNum.new(500)
		local d = BossFight.damage(income)
		assert(d ~= income)
		d.m = 9
		assert(near(BigNum.toNumber(income), 500))
	end,

	["zero, negative, NaN or infinite income hits for 0"] = function()
		assert(BigNum.isZero(BossFight.damage(BigNum.new(0))))
		assert(BigNum.isZero(BossFight.damage(BigNum.new(-50))))
		assert(BigNum.isZero(BossFight.damage(BigNum.fromParts(0 / 0, 0))))
		assert(BigNum.isZero(BossFight.damage({ m = 0 / 0, e = 3 })))
		assert(BigNum.isZero(BossFight.damage({ m = math.huge, e = 0 })))
		assert(BigNum.isZero(BossFight.damage({ m = -2, e = 5 })))
	end,

	["damage equals the income at every size"] = function()
		for _, income in { 1, 4.9, 33, 1e6, 1e300 } do
			local d = BigNum.toNumber(BossFight.damage(BigNum.new(income)))
			assert(near(d, income), tostring(d))
		end
	end,

	-- max hp is 30 s of the full income: 30 hits, one a second, at full income
	["30 hits of the full income win and 29 do not"] = function()
		local hp = BigNum.new(1000)
		-- a hair over 1000 / 30, so float rounding leaves no crumb of hp
		local d = BossFight.damage(BigNum.new(1000 / 30 * (1 + 1e-9)))
		assert(killedBy(hp, d, 29) == "ongoing")
		assert(killedBy(hp, d, 30) == "won")
	end,

	-- rule 76, no floor: a tenth of the full income needs ten times the hits
	["a tenth of the full income needs 300 hits"] = function()
		local hp = BigNum.new(1000)
		local d = BossFight.damage(BigNum.new(1000 / 300 * (1 + 1e-9)))
		assert(killedBy(hp, d, 299) == "ongoing")
		assert(killedBy(hp, d, 300) == "won")
	end,

	["a killing blow on the same call as a touch is won"] = function()
		local s = { lives = 1, hp = BigNum.new(10) }
		local r = BossFight.hit(s, BigNum.new(10), true)
		assert(r.outcome == "won")
		assert(r.lives == 0)
		assert(BigNum.isZero(r.hp))
	end,

	["hp floors at zero and lives never go below zero"] = function()
		local s = { lives = 1, hp = BigNum.new(10) }
		local r = BossFight.hit(s, BigNum.new(1e6), false)
		assert(BigNum.isZero(r.hp))
		local l = BossFight.hit({ lives = 1, hp = BigNum.new(10) }, BigNum.new(1), true)
		assert(l.lives == 0 and l.outcome == "lost")
		l = BossFight.hit(l, BigNum.new(1), true)
		assert(l.lives == 0)
	end,

	["terminal state is unchanged by further hits"] = function()
		local lost = BossFight.hit({ lives = 1, hp = BigNum.new(10) }, BigNum.new(1), true)
		local again = BossFight.hit(lost, BigNum.new(10), false)
		assert(again.outcome == "lost")
		assert(again.lives == 0)
		assert(BigNum.toNumber(again.hp) == 9)

		local won = BossFight.hit({ lives = 2, hp = BigNum.new(10) }, BigNum.new(10), false)
		local after = BossFight.hit(won, BigNum.new(0), true)
		assert(after.outcome == "won")
		assert(after.lives == 2)
	end,

	["hit does not mutate the input state"] = function()
		local hp = BigNum.new(100)
		local s = { lives = 3, hp = hp }
		local r = BossFight.hit(s, BigNum.new(40), true)
		assert(s.lives == 3)
		assert(s.hp == hp and near(BigNum.toNumber(s.hp), 100))
		assert(r ~= (s :: any))
		assert(r.lives == 2 and near(BigNum.toNumber(r.hp), 60))
	end,

	["a zero damage hit is allowed"] = function()
		local r = BossFight.hit({ lives = 3, hp = BigNum.new(100) }, BigNum.new(0), false)
		assert(r.outcome == "ongoing" and r.lives == 3 and BigNum.toNumber(r.hp) == 100)
	end,

	["newFight starts full and fights are independent"] = function()
		local hp = BigNum.new(1000)
		local a = BossFight.newFight(hp)
		assert(a.lives == 3)
		assert(BigNum.toNumber(a.hp) == 1000)
		local b = BossFight.newFight(hp)
		assert(a ~= b)
		local lostA = a
		for _ = 1, 3 do
			lostA = BossFight.hit(lostA, BigNum.new(1), true)
		end
		assert(lostA.outcome == "lost")
		local c = BossFight.newFight(hp)
		assert(c.lives == 3 and BigNum.toNumber(c.hp) == 1000)
		assert(c ~= lostA)
		assert(b.lives == 3 and BigNum.toNumber(b.hp) == 1000)
	end,

	["huge values do not break"] = function()
		local maxHp = BigNum.fromParts(1, 300)
		local hundredth = BossFight.damage(BigNum.fromParts(1 + 1e-9, 300 - 2))
		assert(hundredth.e == 298)
		assert(killedBy(maxHp, hundredth, 99) == "ongoing")
		assert(killedBy(maxHp, hundredth, 100) == "won")
		local hp = BossFight.maxHp(BigNum.fromParts(1, 299))
		assert(hp.e == 300)
		assert(near(hp.m, 3))
	end,
}
