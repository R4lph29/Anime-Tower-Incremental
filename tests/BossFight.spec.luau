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
	["damage never drops below 2 percent of max hp"] = function()
		local hp = BigNum.new(1000)
		local d = BossFight.damage(BigNum.new(0), hp)
		assert(BigNum.gte(d, BigNum.new(20)))
		assert(near(BigNum.toNumber(d), 20))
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

	["full income gives 15 percent of max hp"] = function()
		local d = BossFight.damage(BigNum.new(1000 / 30), BigNum.new(1000))
		assert(near(BigNum.toNumber(d), 150))
	end,

	["income above the maximum is capped at the full hit"] = function()
		local d = BossFight.damage(BigNum.new(1e9), BigNum.new(1000))
		assert(near(BigNum.toNumber(d), 150))
	end,

	["half income gives half a full hit"] = function()
		local d = BossFight.damage(BigNum.new(1000 / 60), BigNum.new(1000))
		assert(near(BigNum.toNumber(d), 75))
	end,

	["zero, negative or NaN income gives the floor"] = function()
		local hp = BigNum.new(1000)
		assert(near(BigNum.toNumber(BossFight.damage(BigNum.new(0), hp)), 20))
		assert(near(BigNum.toNumber(BossFight.damage(BigNum.new(-50), hp)), 20))
		assert(near(BigNum.toNumber(BossFight.damage(BigNum.fromParts(0 / 0, 0), hp)), 20))
	end,

	["damage is never negative and never above max hp"] = function()
		local hp = BigNum.new(1000)
		for _, income in { 0, -1, 1, 33, 1e6, 1e300 } do
			local d = BigNum.toNumber(BossFight.damage(BigNum.new(income), hp))
			assert(d >= 0 and d <= 1000)
		end
	end,

	["7 full hits win and 6 do not"] = function()
		local hp = BigNum.new(1000)
		local d = BossFight.damage(BigNum.new(1000 / 30), hp)
		assert(killedBy(hp, d, 6) == "ongoing")
		assert(killedBy(hp, d, 7) == "won")
	end,

	["50 floor hits win and 49 do not"] = function()
		local hp = BigNum.new(1000)
		local d = BossFight.damage(BigNum.new(0), hp)
		assert(killedBy(hp, d, 49) == "ongoing")
		assert(killedBy(hp, d, 50) == "won")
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
		local full = BossFight.damage(BigNum.fromParts(1, 300 - 2), maxHp)
		assert(full.e == 299 or full.e == 298)
		local floor = BossFight.damage(BigNum.new(0), maxHp)
		assert(BigNum.cmp(floor, maxHp) < 0)
		assert(not BigNum.isZero(floor))
		assert(killedBy(maxHp, floor, 50) == "won")
		local hp = BossFight.maxHp(BigNum.fromParts(1, 299))
		assert(hp.e == 300)
		assert(near(hp.m, 3))
	end,
}
