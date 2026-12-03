--!strict
-- Income of Les Quais: money and Jetons per second, from the levels of every
-- stage. Pure rules, no Roblox service; numbers in QuaisTuning.Income and the
-- Chests definition of the Smugglers' Den QuaisTuning.SmugglersDen (its rules in
-- Core/Chests). Which room a player stands in, and whether he strikes in the
-- Smugglers' Den's square, is passed in;
-- service level (Task 10) decides when crates really exist.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

-- selene: allow(incorrect_standard_library_use)
local Chests = require("./Chests")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("./Titres")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type PlayerQuaisState = {
	registre: { rendement: number, frequence: number, vitesse: number },
	caisses: { valeur: number, apparition: number, boost: number },
	smugglersDen: Chests.Finds, -- what was found in the Smugglers' Den, the Chests floor of the zone
	arbre: { [string]: boolean },
	titres: { equipped: { string }, chanceLevel: number, vitesseLevel: number },
	-- rebirths done (none yet in the game: absent counts as 0)
	rebirths: number?,
}

export type Room = "registre" | "den" | "caisses" | "arbre" | "titres" | "boss"

local Tuning = QuaisTuning.Income
local SmugglersDen = QuaisTuning.SmugglersDen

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
--- the Smugglers' Den's money multiplier x rebirths.
function Income.moneyMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Caisses.moneyBoost(state.caisses.boost),
		Arbre.effectsOf(state.arbre).moneyMult or 1,
		Titres.effectsOf(state.titres.equipped).moneyMult,
		Chests.multipliers(SmugglersDen, state.smugglersDen).money,
		Income.rebirthMultiplier(state.rebirths),
	})
end

--- Multiplier applied to every jetons income (a crate picked up, the jetons
--- per second): titles x the Smugglers' Den's jetons multiplier.
function Income.jetonsMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Titres.effectsOf(state.titres.equipped).jetonsMult,
		Chests.multipliers(SmugglersDen, state.smugglersDen).jetons,
	})
end

--- Seconds between two strikes in the Smugglers' Den: its strikeInterval divided by the
--- tree's strikeSpeed (Chests.strikeInterval).
function Income.strikeInterval(state: PlayerQuaisState): number
	return Chests.strikeInterval(SmugglersDen, Arbre.effectsOf(state.arbre).strikeSpeed or 1)
end

--- Money of one strike: the Smugglers' Den's fixed moneyPerStrike, raised only by
--- the tree's money plates, the items' money bonus and the rebirths (rule 34: not
--- by the Registre, the Caisses boost or the titles).
function Income.moneyPerStrike(state: PlayerQuaisState): BigNum
	return BigNum.mulN(
		BigNum.new(SmugglersDen.moneyPerStrike),
		Income.multiplier({
			Arbre.effectsOf(state.arbre).moneyMult or 1,
			Chests.multipliers(SmugglersDen, state.smugglersDen).money,
			Income.rebirthMultiplier(state.rebirths),
		})
	)
end

--- Money per second. The Registre pays in every room (nil = on the stairs);
--- the strikes of the Smugglers' Den only count while `room` is "den" and the player
--- stands in its strike square (`striking`).
function Income.perSecond(state: PlayerQuaisState, room: Room?, striking: boolean?): BigNum
	local registre = BigNum.mulN(
		registrePayout(state),
		Income.moneyMultiplier(state) / Registre.interval(state.registre.frequence)
	)
	if room == "den" and striking == true then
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
	-- a rebirth's crates: Caisses.crowd's count x value is always this factor
	local perCrate = Caisses.jetonsPerCrate(state.caisses.valeur)
		* Caisses.rebirthMultiplier(state.rebirths)
	local rate = perCrate / Caisses.spawnInterval(state.caisses.apparition)
	return BigNum.new(rate * Income.jetonsMultiplier(state))
end

return Income
