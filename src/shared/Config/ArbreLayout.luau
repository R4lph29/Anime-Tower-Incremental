--!strict
-- Stage 4 of Les Quais, l'Arbre: the skill tree layout (nodes, links, prices,
-- currency, effect). Links are undirected: declare each one once, on either
-- node. Costs are plain numbers of the stated currency, tuned with the
-- simulator (Task 9, then the cheap-start run recorded in QuaisTuning: the
-- second money node x10, every jetons node x3); the simulator never buys the
-- nodes whose effect Income does not read (maxAliveBonus, pickupRange,
-- goldenShare), so their prices are set by hand in the same range as their
-- neighbours.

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
		cost = 200000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.5 },
	},
	{
		id = "plus_argent_2",
		neighbours = { "depart_argent" },
		cost = 20000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 2 },
	},
	-- the two nodes of the Smugglers' Den: its strike speed (divides the strike interval) and
	-- its strike luck (Chests.rollStrike); ids kept from the chests they replace
	{
		id = "plus_coffres_1",
		neighbours = { "depart_argent", "chance_contrebande_1" },
		cost = 450,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.25 },
	},
	{
		id = "chance_contrebande_1",
		neighbours = { "plus_coffres_1" },
		cost = 180,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.5 },
	},
	{
		id = "plus_caisses_1",
		neighbours = { "depart_argent", "portee_ramassage_1", "caisses_dorees_1" },
		cost = 600,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 2 },
	},
	{
		id = "portee_ramassage_1",
		neighbours = { "plus_caisses_1" },
		cost = 1200,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 1.5 },
	},
	{
		id = "caisses_dorees_1",
		neighbours = { "plus_caisses_1" },
		cost = 1800,
		currency = "jetons",
		effect = { key = "goldenShare", kind = "add", value = 0.05 },
	},
}

return layout
