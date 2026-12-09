--!strict
-- Everything the player reads is English: QuaisText holds no accent and none of
-- the common French words the interface used to carry.
local QuaisText = require("../src/shared/Config/QuaisText")

local FRENCH = {
	"le",
	"la",
	"les",
	"des",
	"du",
	"de",
	"pas",
	"assez",
	"argent",
	"acheter",
	"titre",
	"titres",
	"marche",
	"marches",
	"encore",
	"porte",
	"salle",
	"caisse",
	"caisses",
	"registre",
	"tirage",
	"lancer",
	"vies",
	"frapper",
	"combat",
	"combattre",
	"sur",
	"une",
	"est",
	"tu",
	"ton",
	"vaincu",
	"vitesse",
	"frequence",
	"rendement",
	"terminé",
	"gratuite",
	"chemin",
	"équiper",
	"retirer",
	"verrouillé",
	"indisponible",
	"trop",
	"loin",
	"déjà",
	"demandes",
	"niveau",
	"personnage",
}

local function walk(value: any, path: string, visit: (text: string, path: string) -> ())
	if type(value) == "string" then
		visit(value, path)
	elseif type(value) == "table" then
		for key, inner in value do
			walk(inner, `{path}.{key}`, visit)
		end
	end
end

return {
	["QuaisText has no accent and no common French word"] = function()
		local checked = 0
		walk(QuaisText, "QuaisText", function(text: string, path: string)
			checked += 1
			assert(
				not string.find(text, "\195[\128-\191]") and not string.find(text, "\197\147"),
				`{path}: an accent in "{text}"`
			)
			for word in string.gmatch(string.lower(text), "%a+") do
				for _, french in FRENCH do
					assert(word ~= french, `{path}: the French word "{word}" in "{text}"`)
				end
			end
		end)
		assert(checked > 150, `only {checked} texts scanned`)
	end,

	-- rule 72: the tree is the Upgrade Tree, never the "Skill Tree", in every
	-- text the player reads (QuaisText and the names on the floors)
	["the tree is the Upgrade Tree, never the Skill Tree"] = function()
		local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
		local function check(text: string, path: string)
			assert(not string.find(string.lower(text), "skill", 1, true), `{path}: "{text}"`)
		end
		walk(QuaisText, "QuaisText", check)
		walk(QuaisWorldLayout.names, "QuaisWorldLayout.names", check)
		assert(QuaisText.rooms.arbre == "Upgrade Tree")
		assert(QuaisText.ui.treeTitle == "Upgrade Tree")
	end,

	["numbers read with a dot and no space between thousands"] = function()
		walk(QuaisText, "QuaisText", function(text: string, path: string)
			assert(not string.find(text, "%d,%d"), `{path}: a comma in a number: "{text}"`)
		end)
	end,
}
