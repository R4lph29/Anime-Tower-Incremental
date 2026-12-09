--!strict
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")

local BUTTONS = {
	rendement = QuaisTuning.Registre.rendement.maxLevel,
	frequence = QuaisTuning.Registre.frequence.maxLevel,
	vitesse = QuaisTuning.Registre.vitesse.maxLevel,
	valeur = QuaisTuning.Caisses.valeur.maxLevel,
	apparition = QuaisTuning.Caisses.apparition.maxLevel,
	boost = QuaisTuning.Caisses.boost.maxLevel,
	titresChance = QuaisTuning.Titres.chance.maxLevel,
	titresVitesse = QuaisTuning.Titres.vitesse.maxLevel,
	denLoot = QuaisTuning.DenUpgrades.loot.maxLevel,
	denSpeed = QuaisTuning.DenUpgrades.speed.maxLevel,
	denLuck = QuaisTuning.DenUpgrades.luck.maxLevel,
}

-- Values no validator may ever accept.
local HOSTILE: { any } = {
	0 / 0,
	math.huge,
	-math.huge,
	{},
	{ "rendement" },
	true,
	false,
	function() end,
	"",
	-1,
	1.5,
}

return {
	-- The two tests of the plan (Task 10, step 1).
	["a buy of an unknown button is refused"] = function()
		assert(QuaisRequests.validateBuy("inconnu", 1) == false)
	end,

	["a buy-max names a known button only"] = function()
		assert(QuaisRequests.validateBuyMax("rendement"))
		assert(QuaisRequests.validateBuyMax("inconnu") == false)
		assert(QuaisRequests.validateBuyMax(nil) == false)
	end,

	["a buy of level zero is refused"] = function()
		assert(QuaisRequests.validateBuy("rendement", 0) == false)
	end,

	["every button accepts levels 1 to its max"] = function()
		for button, maxLevel in BUTTONS do
			assert(QuaisRequests.validateBuy(button, 1), button)
			assert(QuaisRequests.validateBuy(button, maxLevel), button)
			assert(not QuaisRequests.validateBuy(button, maxLevel + 1), button)
		end
	end,

	["exactly the eleven buttons are known"] = function()
		local count = 0
		for _, info in QuaisRequests.BUTTONS do
			count += 1
			assert(BUTTONS[info.id] ~= nil, info.id)
			assert(info.maxLevel == BUTTONS[info.id], info.id)
		end
		assert(count == 11)
	end,

	["a huge, fractional or hostile expected level is refused"] = function()
		assert(not QuaisRequests.validateBuy("rendement", 1e9))
		assert(not QuaisRequests.validateBuy("rendement", 1.5))
		for _, value in HOSTILE do
			assert(not QuaisRequests.validateBuy("rendement", value), tostring(value))
			assert(not QuaisRequests.validateBuy(value, 1), tostring(value))
		end
		assert(not QuaisRequests.validateBuy(nil, nil))
		assert(not QuaisRequests.validateBuy("rendement", "1"))
	end,

	["nodes of the layout are valid, anything else is not"] = function()
		for _, node in ArbreLayout do
			assert(QuaisRequests.validateNode(node.id), node.id)
		end
		assert(not QuaisRequests.validateNode("inconnu"))
		assert(not QuaisRequests.validateNode(nil))
		for _, value in HOSTILE do
			assert(not QuaisRequests.validateNode(value), tostring(value))
		end
	end,

	["titles of the list are valid, anything else is not"] = function()
		for _, entry in QuaisTuning.Titres.list do
			assert(QuaisRequests.validateTitle(entry.id), entry.id)
		end
		assert(not QuaisRequests.validateTitle("roi"))
		assert(not QuaisRequests.validateTitle(nil))
		for _, value in HOSTILE do
			assert(not QuaisRequests.validateTitle(value), tostring(value))
		end
	end,

	["the six rooms are valid, anything else is not"] = function()
		for _, room in { "registre", "den", "caisses", "arbre", "titres", "boss" } do
			assert(QuaisRequests.validateRoom(room), room)
		end
		assert(not QuaisRequests.validateRoom("Registre"))
		assert(not QuaisRequests.validateRoom(nil))
		for _, value in HOSTILE do
			assert(not QuaisRequests.validateRoom(value), tostring(value))
		end
	end,

	["crate ids are positive integers"] = function()
		assert(QuaisRequests.validateCrateId(1))
		assert(QuaisRequests.validateCrateId(123456))
		assert(not QuaisRequests.validateCrateId(0))
		assert(not QuaisRequests.validateCrateId("1"))
		assert(not QuaisRequests.validateCrateId(nil))
		assert(not QuaisRequests.validateCrateId(2 ^ 60))
		for _, value in HOSTILE do
			assert(not QuaisRequests.validateCrateId(value), tostring(value))
		end
	end,
}
