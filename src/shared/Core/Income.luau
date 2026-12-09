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
local DenUpgrades = require("./DenUpgrades")
-- selene: allow(incorrect_standard_library_use)
local HelionSands = require("./HelionSands")

-- selene: allow(incorrect_standard_library_use)
local Friends = require("./Friends")

-- selene: allow(incorrect_standard_library_use)
local ServerBoost = require("./ServerBoost")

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
	-- the chest room's 3 upgrades (rule 87, Core/DenUpgrades); absent (an old
	-- save) reads as level 0
	denUpgrades: DenUpgrades.Levels?,
	-- the server boost (rule 107, Core/ServerBoost) the server sets on every
	-- player while it runs (QuaisSession.setBoost): x2 on every currency gain
	-- and every luck; absent (the sim, no boost) is x1
	serverBoost: number?,
	-- zone 2 (Core/HelionSands): the incubators (Incubators.State) and the sables
	-- chest finds (Chests.Finds); absent (zone 1, old saves, BossReference) is x1
	incubators: any?,
	sables: any?,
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

--- The server boost's factor (rule 107): x2 while a boost runs on the server,
--- else 1, never more than x2 (ServerBoost.factor). EVERY currency gain and
--- every luck reads it here: money (moneyMultiplier), jetons
--- (jetonsMultiplier), the chest luck (strikeLuck) and the title luck
--- (QuaisSession). A new currency multiplies its gain by it too.
function Income.boostFactor(state: PlayerQuaisState): number
	return ServerBoost.factor(state.serverBoost)
end

--- Multiplier applied to every money income: Caisses boost x tree x titles x
--- the Smugglers' Den's money multiplier x rebirths x zone 2's incubators and
--- sables items (HelionSands) x the server boost.
function Income.moneyMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Caisses.moneyBoost(state.caisses.boost),
		Arbre.effectsOf(state.arbre).moneyMult or 1,
		Titres.effectsOf(state.titres.equipped).moneyMult,
		Chests.multipliers(SmugglersDen, state.smugglersDen).money,
		Income.rebirthMultiplier(state.rebirths),
		HelionSands.moneyMultiplier(state),
		Income.boostFactor(state),
	})
end

--- Multiplier applied to every jetons income (a crate picked up, the jetons
--- per second): titles x the Smugglers' Den's jetons multiplier x the server
--- boost.
function Income.jetonsMultiplier(state: PlayerQuaisState): number
	return Income.multiplier({
		Titres.effectsOf(state.titres.equipped).jetonsMult,
		Chests.multipliers(SmugglersDen, state.smugglersDen).jetons,
		Income.boostFactor(state),
	})
end

--- Seconds between two strikes in the Smugglers' Den: its strikeInterval divided by the
--- tree's strikeSpeed (Chests.strikeInterval), then by the Faster Hits upgrade
--- (rule 87), never under DenUpgrades.minStrikeInterval.
function Income.strikeInterval(state: PlayerQuaisState): number
	local tree = Chests.strikeInterval(SmugglersDen, Arbre.effectsOf(state.arbre).strikeSpeed or 1)
	local level = DenUpgrades.levelOf(state.denUpgrades, "speed")
	return DenUpgrades.interval(tree, DenUpgrades.speedFactor(level))
end

--- Rolls of the chest at one strike (the More Loot upgrade, rule 87): each
--- finds at most one item (Chests.rollStrike).
function Income.rollsPerHit(state: PlayerQuaisState): number
	return DenUpgrades.rollsPerHit(DenUpgrades.levelOf(state.denUpgrades, "loot"))
end

--- Money of one strike: exactly the chest room's fixed moneyPerStrike, whatever
--- the state (rule 83): not the tree, the rebirths, the items, the titles, the
--- Registre nor the Caisses boost. The items' money bonus, the tree's money
--- plates and the rebirths raise the money per second of the Registre only
--- (Income.moneyMultiplier); the rebirths raise the chest loot instead
--- (Income.rebirthLuck). The server boost (rule 107) does not touch it either:
--- the boost multiplies the main multipliers only (money, currencies, luck).
function Income.moneyPerStrike(_state: PlayerQuaisState): BigNum
	return BigNum.new(SmugglersDen.moneyPerStrike)
end

--- Luck factor the rebirths add to the chest room's strikes (rule 83):
--- min(1 + luckPerRebirth x rebirths, luckCap). A count that is not a finite
--- number above 0 gives 1; huge counts stop at the cap.
function Income.rebirthLuck(rebirths: number?): number
	local n = rebirths
	if type(n) ~= "number" or n ~= n or n <= 0 then
		return 1
	end
	local R = QuaisTuning.Rebirth
	return math.min(1 + R.luckPerRebirth * math.floor(n), R.luckCap)
end

--- Luck of one strike: the tree's strikeLuck x the rebirths' luck x the
--- Chest Luck upgrade (rule 87) x the friends bonus of `friends` friends in
--- the server (rule 95b, Core/Friends; nil: none) x the server boost (rule 107).
function Income.strikeLuck(state: PlayerQuaisState, friends: number?): number
	return (Arbre.effectsOf(state.arbre).strikeLuck or 1)
		* Income.rebirthLuck(state.rebirths)
		* DenUpgrades.luckFactor(DenUpgrades.levelOf(state.denUpgrades, "luck"))
		* Friends.luck(friends)
		* Income.boostFactor(state)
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
	-- a rebirth's crates: the same count, each worth Caisses.crateWorth x (rule 88)
	local perCrate = Caisses.jetonsPerCrate(state.caisses.valeur)
		* Caisses.crateWorth(state.rebirths)
	local rate = perCrate / Caisses.spawnInterval(state.caisses.apparition)
	return BigNum.new(rate * Income.jetonsMultiplier(state))
end

return Income
