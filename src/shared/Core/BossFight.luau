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

-- Hits are floats: 50 floor hits of 2 % could leave a crumb of hp. Rounding the
-- floor up by a hair keeps "50 hits at worst" true.
local ROUNDING_MARGIN = 1 + 1e-9

local BossFight = {}

--- Boss hp: `incomeSeconds` seconds of the maximum income per second.
function BossFight.maxHp(maxIncomePerSecond: BigNum): BigNum
	return BigNum.mulN(maxIncomePerSecond, Tuning.incomeSeconds)
end

--- Damage of one hit. The income is compared with the maximum income implied
--- by `maxHp`: full income (or more) hits for `fullHitFraction` of the hp,
--- less income hits proportionally, never under `damageFloorFraction`.
function BossFight.damage(currentIncome: BigNum, maxHp: BigNum): BigNum
	local floorHit = BigNum.mulN(maxHp, Tuning.damageFloorFraction * ROUNDING_MARGIN)
	local maxIncome = BigNum.mulN(maxHp, 1 / Tuning.incomeSeconds)
	local ratio = BigNum.ratio(currentIncome, maxIncome)
	if ratio ~= ratio or ratio <= 0 then
		return floorHit
	end
	local hit = BigNum.mulN(maxHp, Tuning.fullHitFraction * math.min(1, ratio))
	if BigNum.cmp(hit, floorHit) < 0 then
		return floorHit
	end
	return hit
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
