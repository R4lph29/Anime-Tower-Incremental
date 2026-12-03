--!strict
-- Stage 4 of Les Quais, l'Arbre: the skill tree layout (nodes, links, prices,
-- currency, effect). Links are undirected: declare each one once, on either
-- node. Costs are plain numbers of the stated currency, tuned with the
-- simulator (Task 9, then the cheap-start run recorded in QuaisTuning: the
-- second money node x10, every jetons node x3); the simulator never buys the
-- nodes whose effect Income does not read (maxAliveBonus, pickupRange,
-- goldenShare), so their prices are set by hand in the same range as their
-- neighbours.
--
-- About thirty nodes in branches off the start node (depart_argent), drawn by
-- the tree window (QuaisTreeController) at `pos` (x, y in 0..1 of its canvas):
--   Money (moneyMult, right), Titles (titleLuck, up), Chest (strikeSpeed and
--   strikeLuck, down), Crates (maxAliveBonus, pickupRange, goldenShare, left),
--   Jetons (jetonsMult, up left). Only effect keys the game reads: moneyMult
--   (Income.moneyMultiplier), jetonsMult (Income.jetonsMultiplier), strikeSpeed,
--   strikeLuck, titleLuck (QuaisSession.titresLuck), maxAliveBonus, pickupRange,
--   goldenShare. Along a branch the cost grows by about x2.2 to x2.5 per tier
--   (the two legacy chest nodes keep their tuned prices).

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
	pos: { x: number, y: number }, -- where the tree window draws it, 0..1
}

local layout: { Node } = {
	{
		id = "depart_argent",
		start = true,
		neighbours = { "plus_argent_2", "plus_coffres_1", "plus_caisses_1" },
		cost = 200000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.5 },
		pos = { x = 0.42, y = 0.5 },
	},
	{
		id = "plus_argent_2",
		neighbours = { "depart_argent" },
		cost = 20000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 2 },
		pos = { x = 0.53, y = 0.5 },
	},
	-- the two nodes of the Smugglers' Den: its strike speed (divides the strike interval) and
	-- its strike luck (Chests.rollStrike); ids kept from the chests they replace
	{
		id = "plus_coffres_1",
		neighbours = { "depart_argent", "chance_contrebande_1" },
		cost = 450,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.25 },
		pos = { x = 0.42, y = 0.66 },
	},
	{
		id = "chance_contrebande_1",
		neighbours = { "plus_coffres_1" },
		cost = 180,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.5 },
		pos = { x = 0.53, y = 0.66 },
	},
	{
		id = "plus_caisses_1",
		neighbours = { "depart_argent", "portee_ramassage_1", "caisses_dorees_1" },
		cost = 600,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 2 },
		pos = { x = 0.3, y = 0.5 },
	},
	{
		id = "portee_ramassage_1",
		neighbours = { "plus_caisses_1" },
		cost = 1200,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 1.5 },
		pos = { x = 0.3, y = 0.35 },
	},
	{
		id = "caisses_dorees_1",
		neighbours = { "plus_caisses_1" },
		cost = 1800,
		currency = "jetons",
		effect = { key = "goldenShare", kind = "add", value = 0.05 },
		pos = { x = 0.3, y = 0.65 },
	},
	{
		id = "plus_argent_3",
		neighbours = { "plus_argent_2" },
		cost = 50000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.1 },
		pos = { x = 0.62, y = 0.5 },
	},
	{
		id = "plus_argent_4",
		neighbours = { "plus_argent_3" },
		cost = 120000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.1 },
		pos = { x = 0.71, y = 0.5 },
	},
	{
		id = "plus_argent_5",
		neighbours = { "plus_argent_4" },
		cost = 300000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.2 },
		pos = { x = 0.8, y = 0.5 },
	},
	{
		id = "plus_argent_6",
		neighbours = { "plus_argent_5" },
		cost = 700000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.2 },
		pos = { x = 0.89, y = 0.5 },
	},
	{
		id = "titres_chance_1",
		neighbours = { "depart_argent" },
		cost = 450000,
		currency = "argent",
		effect = { key = "titleLuck", kind = "mul", value = 1.25 },
		pos = { x = 0.42, y = 0.34 },
	},
	{
		id = "titres_chance_2",
		neighbours = { "titres_chance_1" },
		cost = 1100000,
		currency = "argent",
		effect = { key = "titleLuck", kind = "mul", value = 1.25 },
		pos = { x = 0.42, y = 0.19 },
	},
	{
		id = "titres_chance_3",
		neighbours = { "titres_chance_2" },
		cost = 2600000,
		currency = "argent",
		effect = { key = "titleLuck", kind = "mul", value = 1.5 },
		pos = { x = 0.53, y = 0.12 },
	},
	{
		id = "titres_chance_4",
		neighbours = { "titres_chance_3" },
		cost = 6200000,
		currency = "argent",
		effect = { key = "titleLuck", kind = "mul", value = 1.5 },
		pos = { x = 0.64, y = 0.12 },
	},
	{
		id = "vitesse_coffres_2",
		neighbours = { "plus_coffres_1" },
		cost = 1000,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.2 },
		pos = { x = 0.42, y = 0.81 },
	},
	{
		id = "vitesse_coffres_3",
		neighbours = { "vitesse_coffres_2" },
		cost = 2200,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.2 },
		pos = { x = 0.31, y = 0.93 },
	},
	{
		id = "vitesse_coffres_4",
		neighbours = { "vitesse_coffres_3" },
		cost = 4800,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.2 },
		pos = { x = 0.2, y = 0.93 },
	},
	{
		id = "chance_contrebande_2",
		neighbours = { "chance_contrebande_1" },
		cost = 400,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.3 },
		pos = { x = 0.62, y = 0.66 },
	},
	{
		id = "chance_contrebande_3",
		neighbours = { "chance_contrebande_2" },
		cost = 900,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.3 },
		pos = { x = 0.71, y = 0.66 },
	},
	{
		id = "chance_contrebande_4",
		neighbours = { "chance_contrebande_3" },
		cost = 2000,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.3 },
		pos = { x = 0.8, y = 0.66 },
	},
	{
		id = "plus_caisses_2",
		neighbours = { "plus_caisses_1" },
		cost = 1300,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 2 },
		pos = { x = 0.19, y = 0.5 },
	},
	{
		id = "plus_caisses_3",
		neighbours = { "plus_caisses_2" },
		cost = 2900,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 3 },
		pos = { x = 0.08, y = 0.5 },
	},
	{
		id = "portee_ramassage_2",
		neighbours = { "portee_ramassage_1" },
		cost = 2600,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 1.5 },
		pos = { x = 0.19, y = 0.35 },
	},
	{
		id = "portee_ramassage_3",
		neighbours = { "portee_ramassage_2" },
		cost = 5800,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 2 },
		pos = { x = 0.08, y = 0.35 },
	},
	{
		id = "caisses_dorees_2",
		neighbours = { "caisses_dorees_1" },
		cost = 4000,
		currency = "jetons",
		effect = { key = "goldenShare", kind = "add", value = 0.05 },
		pos = { x = 0.19, y = 0.65 },
	},
	{
		id = "caisses_dorees_3",
		neighbours = { "caisses_dorees_2" },
		cost = 9000,
		currency = "jetons",
		effect = { key = "goldenShare", kind = "add", value = 0.1 },
		pos = { x = 0.08, y = 0.65 },
	},
	{
		id = "jetons_plus_1",
		neighbours = { "portee_ramassage_2" },
		cost = 5800,
		currency = "jetons",
		effect = { key = "jetonsMult", kind = "mul", value = 1.25 },
		pos = { x = 0.19, y = 0.21 },
	},
	{
		id = "jetons_plus_2",
		neighbours = { "jetons_plus_1" },
		cost = 13000,
		currency = "jetons",
		effect = { key = "jetonsMult", kind = "mul", value = 1.25 },
		pos = { x = 0.3, y = 0.21 },
	},
	{
		id = "jetons_plus_3",
		neighbours = { "jetons_plus_2" },
		cost = 29000,
		currency = "jetons",
		effect = { key = "jetonsMult", kind = "mul", value = 1.5 },
		pos = { x = 0.19, y = 0.07 },
	},
}

return layout
