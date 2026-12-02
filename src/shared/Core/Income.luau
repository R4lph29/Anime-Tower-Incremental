--!strict
-- Income of Les Quais: money and Jetons per second, from the levels of every
-- stage. Pure rules, no Roblox service; numbers in QuaisTuning.Income and the
-- Cale definition QuaisTuning.Cale (its rules in Core/Cale). Which room a
-- player stands in, and whether he strikes in the Cale's square, is passed in;
-- service level (Task 10) decides when crates really exist.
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
	cale: Cale.Finds, -- what was found in the Cale of the zone
	arbre: { [string]: boolean },
	titres: { equipped: { string }, chanceLevel: number, vitesseLevel: number },
	-- rebirths done (none yet in the game: absent counts as 0)
	rebirths: number?,
}

export type Room = "registre" | "cale" | "caisses" | "arbre" | "titres" | "boss"

local Tuning = QuaisTuning.Income
local CaleDef = QuaisTuning.Cale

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

local function registrePayout(state: PlayerQuaisState): BigNum
	return Registre.payoutPerTick(state.registre.rendement, BigNum.new(Tuning.baseTickMoney))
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
--- the Cale's money multiplier x rebirths.
function Income.moneyMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Caisses.moneyBoost(state.caisses.boost),
		Arbre.effectsOf(state.arbre).moneyMult or 1,
		Titres.effectsOf(state.titres.equipped).moneyMult,
		Cale.multipliers(CaleDef, state.cale).money,
		Income.rebirthMultiplier(state.rebirths),
	})
end

--- Multiplier applied to every jetons income (a crate picked up, the jetons
--- per second): titles x the Cale's jetons multiplier.
function Income.jetonsMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Titres.effectsOf(state.titres.equipped).jetonsMult,
		Cale.multipliers(CaleDef, state.cale).jetons,
	})
end

--- Seconds between two strikes in the Cale: its strikeInterval divided by the
--- tree's strikeSpeed (Cale.strikeInterval).
function Income.strikeInterval(state: PlayerQuaisState): number
	return Cale.strikeInterval(CaleDef, Arbre.effectsOf(state.arbre).strikeSpeed or 1)
end

--- Money of one strike: the Cale's moneyFraction of one Registre payout, times
--- the money multiplier.
function Income.moneyPerStrike(state: PlayerQuaisState): BigNum
	return BigNum.mulN(registrePayout(state), CaleDef.moneyFraction * Income.moneyMultiplier(state))
end

--- Money per second. The Registre pays in every room (nil = on the stairs);
--- the strikes of the Cale only count while `room` is "cale" and the player
--- stands in its strike square (`striking`).
function Income.perSecond(state: PlayerQuaisState, room: Room?, striking: boolean?): BigNum
	local registre = BigNum.mulN(
		registrePayout(state),
		Income.moneyMultiplier(state) / Registre.interval(state.registre.frequence)
	)
	if room == "cale" and striking == true then
		return BigNum.add(
			registre,
			BigNum.mulN(Income.moneyPerStrike(state), 1 / Income.strikeInterval(state))
		)
	end
	return registre
end

--- Jetons de quai per second: crates only appear in room "caisses", so every
--- other room gives zero.
function Income.jetonsPerSecond(state: PlayerQuaisState, room: Room?): BigNum
	if room ~= "caisses" then
		return BigNum.new(0)
	end
	local perCrate = Caisses.jetonsPerCrate(state.caisses.valeur)
	local rate = perCrate / Caisses.spawnInterval(state.caisses.apparition)
	return BigNum.new(rate * Income.jetonsMultiplier(state))
end

return Income
