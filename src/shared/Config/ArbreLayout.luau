--!strict
-- Stage 4 of Les Quais, l'Arbre: the skill tree layout (nodes, links, prices,
-- currency, effect). Links are undirected: declare each one once, on either
-- node. Costs are plain numbers of the stated currency; they are placeholders
-- that Task 9 retunes.

export type Currency = "jetons" | "argent"

export type Effect = {
	key: string,
	kind: "mul" | "add",
	value: number,
}

export type Node = {
	id: string,
	neighbours: { string },
	cost: number,
	currency: Currency,
	start: boolean?,
	effect: Effect,
}

local layout: { Node } = {
	{
		id = "depart_argent",
		start = true,
		neighbours = { "plus_argent_2", "plus_coffres_1", "plus_caisses_1" },
		cost = 100,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.5 },
	},
	{
		id = "plus_argent_2",
		neighbours = { "depart_argent" },
		cost = 1000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 2 },
	},
	{
		id = "plus_coffres_1",
		neighbours = { "depart_argent", "chance_contrebande_1" },
		cost = 10,
		currency = "jetons",
		effect = { key = "caleChests", kind = "add", value = 1 },
	},
	{
		id = "chance_contrebande_1",
		neighbours = { "plus_coffres_1" },
		cost = 25,
		currency = "jetons",
		effect = { key = "contrabandLuck", kind = "mul", value = 1.5 },
	},
	{
		id = "plus_caisses_1",
		neighbours = { "depart_argent", "portee_ramassage_1", "caisses_dorees_1" },
		cost = 15,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 2 },
	},
	{
		id = "portee_ramassage_1",
		neighbours = { "plus_caisses_1" },
		cost = 30,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 1.5 },
	},
	{
		id = "caisses_dorees_1",
		neighbours = { "plus_caisses_1" },
		cost = 40,
		currency = "jetons",
		effect = { key = "goldenShare", kind = "add", value = 0.05 },
	},
}

return layout
