--!strict
-- Income of Les Quais: money and Jetons per second, from the levels of every
-- stage. Pure rules, no Roblox service; numbers in QuaisTuning.Income. Which
-- room a player stands in is passed in; service level (Task 10) decides when
-- crates really exist.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

-- selene: allow(incorrect_standard_library_use)
local Cale = require("./Cale")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("./Titres")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type PlayerQuaisState = {
	registre: { rendement: number, frequence: number, vitesse: number },
	caisses: { valeur: number, apparition: number, boost: number },
	cale: { [string]: number },
	arbre: { [string]: boolean },
	titres: { equipped: { string }, chanceLevel: number, vitesseLevel: number },
	-- rebirths done (none yet in the game: absent counts as 0)
	rebirths: number?,
}

export type Room = "registre" | "cale" | "caisses" | "arbre" | "titres" | "boss"

local Tuning = QuaisTuning.Income

local Income = {}

local function isUsable(value: number): boolean
	return value == value and value > 0 and value < math.huge
end

--- Product of all parts. A part that is NaN, infinite or <= 0 counts as 1, so a
--- bad part can never zero or negate the income. Empty list gives 1.
function Income.multiplier(parts: { number }): number
	local product = 1
	for _, part in parts do
		if isUsable(part) then
			product *= part
		end
	end
	return product
end

-- 1 + sum(count x bonus); counts clamped to [0, cap], unknown ids ignored.
local function contrabandMultiplier(counts: { [string]: number }): number
	local total = 1
	for id, count in counts do
		local bonus = Tuning.contrabandBonusPerFind[id :: any]
		if type(bonus) == "number" and count == count then
			total += math.clamp(count, 0, Cale.contrabandCap(id)) * bonus
		end
	end
	return total
end

--- Money multiplier of `rebirths` rebirths: Rebirth.moneyMultiplier per
--- whole rebirth; 1 for none (or a bad count: not a number, nan, negative,
--- infinite).
function Income.rebirthMultiplier(rebirths: number?): number
	local n = rebirths or 0
	if type(n) ~= "number" or n ~= n or n <= 0 or n == math.huge then
		return 1
	end
	return QuaisTuning.Rebirth.moneyMultiplier ^ math.floor(n)
end

--- Multiplier applied to every money income: Caisses boost x tree x titles x
--- contraband x rebirths.
function Income.moneyMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Caisses.moneyBoost(state.caisses.boost),
		Arbre.effectsOf(state.arbre).moneyMult or 1,
		Titres.effectsOf(state.titres.equipped).moneyMult,
		contrabandMultiplier(state.cale),
		Income.rebirthMultiplier(state.rebirths),
	})
end

--- Money per second. The Registre pays in every room (nil = on the stairs);
--- the Cale chests only count while `room` is "cale".
function Income.perSecond(state: PlayerQuaisState, room: Room?): BigNum
	local payout =
		Registre.payoutPerTick(state.registre.rendement, BigNum.new(Tuning.baseTickMoney))
	local total = BigNum.mulN(payout, 1 / Registre.interval(state.registre.frequence))
	if room == "cale" then
		local chests = 1 + (Arbre.effectsOf(state.arbre).caleChests or 0)
		local perChest = BigNum.mulN(payout, Tuning.caleChestMoneyFraction)
		total = BigNum.add(total, BigNum.mulN(perChest, chests / Tuning.caleChestInterval))
	end
	return BigNum.mulN(total, Income.moneyMultiplier(state))
end

--- Jetons de quai per second: crates only appear in room "caisses", so every
--- other room gives zero.
function Income.jetonsPerSecond(state: PlayerQuaisState, room: Room?): BigNum
	if room ~= "caisses" then
		return BigNum.new(0)
	end
	local perCrate = Caisses.jetonsPerCrate(state.caisses.valeur)
	local rate = perCrate / Caisses.spawnInterval(state.caisses.apparition)
	return BigNum.new(
		rate * Income.multiplier({ Titres.effectsOf(state.titres.equipped).jetonsMult })
	)
end

return Income
