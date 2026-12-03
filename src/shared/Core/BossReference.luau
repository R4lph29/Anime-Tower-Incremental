--!strict
-- Max hp of Capitaine Ronce, from QuaisTuning.Boss.reference: the income of
-- the most a player can reach in Les Quais (every button and tree node at its
-- max but the Registre's, at its reference levels, the reference titles
-- equipped, the reference Smugglers' Den counts, Registre income only). One
-- function for the game session and the simulator. Pure rules, no Roblox
-- service.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("./Titres")

-- selene: allow(incorrect_standard_library_use)
local BossFight = require("./BossFight")

-- selene: allow(incorrect_standard_library_use)
local Income = require("./Income")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")

local BossReference = {}

--- The reference player state (a fresh table on every call).
function BossReference.state(): Income.PlayerQuaisState
	local all: { [string]: boolean } = {}
	for _, node in ArbreLayout do
		all[node.id] = true
	end
	local reference = QuaisTuning.Boss.reference
	local equipped: { string } = {}
	for _, id in reference.titles do
		equipped = Titres.equip(equipped, id, reference.titles)
	end
	return {
		registre = {
			rendement = math.min(reference.registre.rendement, Registre.maxLevel("rendement")),
			frequence = math.min(reference.registre.frequence, Registre.maxLevel("frequence")),
			vitesse = math.min(reference.registre.vitesse, Registre.maxLevel("vitesse")),
		},
		caisses = {
			valeur = Caisses.maxLevel("valeur"),
			apparition = Caisses.maxLevel("apparition"),
			boost = Caisses.maxLevel("boost"),
		},
		smugglersDen = { counts = table.clone(reference.smugglersDen) :: any, shiny = {} },
		arbre = all,
		titres = {
			equipped = equipped,
			chanceLevel = Titres.maxLevel("chance"),
			vitesseLevel = Titres.maxLevel("vitesse"),
		},
	}
end

--- Income per second of the reference state (Registre only, room nil).
function BossReference.income(): BigNum
	return Income.perSecond(BossReference.state(), nil)
end

local cachedMaxHp: BigNum? = nil

--- Max hp of the boss after `rebirths` rebirths (nil or a broken count: none):
--- BossFight.maxHp of the reference income, times the money multiplier of
--- those rebirths (Income.rebirthMultiplier, QuaisTuning.Rebirth): the boss
--- grows as the player's money income does, so every hit (a share of max hp
--- set by income / max hp, BossFight.damage) takes the same share of it and
--- a fight after N rebirths lasts as long as the first. The base is computed
--- once; every call returns a fresh value, so a caller cannot change the next.
function BossReference.maxHp(rebirths: number?): BigNum
	if cachedMaxHp == nil then
		cachedMaxHp = BossFight.maxHp(BossReference.income())
	end
	local hp = cachedMaxHp :: BigNum
	local grow = Income.rebirthMultiplier(rebirths)
	if grow == 1 then
		return { m = hp.m, e = hp.e }
	end
	return BigNum.mulN({ m = hp.m, e = hp.e }, grow)
end

return BossReference
