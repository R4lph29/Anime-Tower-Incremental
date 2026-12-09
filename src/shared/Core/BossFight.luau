--!strict
-- Stage 6 of Les Quais, Capitaine Ronce: rules of the boss fight. Pure rules,
-- no Roblox service; numbers in QuaisTuning. A fight lives only in memory: a
-- fresh state always comes from newFight, nothing is kept between attempts.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type Outcome = "ongoing" | "won" | "lost"
export type State = { lives: number, hp: BigNum }
export type Result = { lives: number, hp: BigNum, outcome: Outcome }

local Tuning = QuaisTuning.Boss

local BossFight = {}

--- Boss hp: `incomeSeconds` seconds of the maximum income per second.
function BossFight.maxHp(maxIncomePerSecond: BigNum): BigNum
	return BigNum.mulN(maxIncomePerSecond, Tuning.incomeSeconds)
end

--- Damage of one sword hit (at most one per Boss.hitInterval): exactly the
--- player's money per second, 300/s hits for 300 (rule 76). No floor: a
--- player far under the zone's income needs many hits, on purpose. No cap: a
--- rebirth's x10 money hits ten times harder (rule 18b). A bad income (zero,
--- negative, NaN, infinite) hits for 0. Returns a fresh BigNum.
function BossFight.damage(currentIncome: BigNum): BigNum
	return BigNum.mulN(currentIncome, 1)
end

--- A brand new fight: full hp, full lives.
function BossFight.newFight(maxHp: BigNum): State
	return { lives = Tuning.lives, hp = maxHp }
end

local function outcomeOf(lives: number, hp: BigNum): Outcome
	if BigNum.isZero(hp) then
		return "won"
	elseif lives <= 0 then
		return "lost"
	end
	return "ongoing"
end

--- One round: `dmg` is removed from the hp, and a life is lost if the player
--- `touched` the boss. Returns a new table; a finished fight is returned as
--- is. A killing blow wins even on a call that also touched the player.
function BossFight.hit(state: State, dmg: BigNum, touched: boolean): Result
	local lives = math.max(0, state.lives)
	if lives <= 0 or BigNum.isZero(state.hp) then
		return { lives = lives, hp = state.hp, outcome = outcomeOf(lives, state.hp) }
	end
	local hp = BigNum.sub(state.hp, dmg)
	if touched then
		lives -= 1
	end
	return { lives = lives, hp = hp, outcome = outcomeOf(lives, hp) }
end

return BossFight
