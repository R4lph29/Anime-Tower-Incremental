--!strict
-- Stage 4 of Les Quais, l'Arbre: the upgrade tree, twelve plates on the floor of
-- the arbre room that the player walks onto to buy (nodes, links, prices,
-- currency, effect, place). Links are undirected: declare each one once, on
-- either node. Costs are plain numbers of the stated currency.
--
-- One start plate (depart_argent, nearest the room's entry) and three
-- branches going away from it, one per column of the room:
--   Chest (left, strikeLuck, strikeSpeed and goldenShare), Money (middle,
--   moneyMult), Crates (right, maxAliveBonus and pickupRange).
-- Each branch is four plates long (the start counts for the middle one;
-- rule 64, 2026-12-04: the golden crates plate moved from the right branch to
-- the left, and is bought with money to keep the alternation).
-- Along a branch the plates ALTERNATE their currency (money, jetons, money,
-- ...), each plate costing exactly ONE currency, so the player needs both to
-- progress. The seven original nodes keep their ids, prices and effects (they
-- were tuned with the simulator); the added plates cost about x2 to x2.5 more
-- than the previous plate of the same currency on the branch. Only effect
-- keys the game reads: moneyMult (Income.moneyMultiplier), strikeSpeed,
-- strikeLuck, maxAliveBonus, pickupRange, goldenShare. The tree belongs to the
-- zone: no node reaches beyond it.
--
-- `slot` is the plate's cell of the floor grid (QuaisWorld.treeTile): `col`
-- -1, 0, 1 across the room (right, middle, left as the player enters: see
-- QuaisWorldLayout's tree tiles), `row`
-- 0.. away from the entry.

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
	slot: { col: number, row: number },
}

local layout: { Node } = {
	{
		id = "depart_argent",
		start = true,
		neighbours = { "chance_contrebande_1", "argent_jetons_1", "plus_caisses_1" },
		cost = 200000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 1.5 },
		slot = { col = 0, row = 0 },
	},

	-- Chest branch (left): jetons, money, jetons, money
	{
		id = "chance_contrebande_1",
		neighbours = { "coffres_argent_1" },
		cost = 4000,
		currency = "jetons",
		effect = { key = "strikeLuck", kind = "mul", value = 1.5 },
		slot = { col = -1, row = 0 },
	},
	{
		id = "coffres_argent_1",
		neighbours = { "plus_coffres_1" },
		cost = 500000,
		currency = "argent",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.1 },
		slot = { col = -1, row = 1 },
	},
	{
		id = "plus_coffres_1",
		neighbours = { "caisses_dorees_1" },
		cost = 12000,
		currency = "jetons",
		effect = { key = "strikeSpeed", kind = "mul", value = 1.25 },
		slot = { col = -1, row = 2 },
	},
	{
		id = "caisses_dorees_1",
		neighbours = {},
		cost = 1250000,
		currency = "argent",
		effect = { key = "goldenShare", kind = "add", value = 0.05 },
		slot = { col = -1, row = 3 },
	},

	-- Money branch (middle): jetons, money, jetons
	{
		id = "argent_jetons_1",
		neighbours = { "plus_argent_2" },
		cost = 20000,
		currency = "jetons",
		effect = { key = "moneyMult", kind = "mul", value = 1.1 },
		slot = { col = 0, row = 1 },
	},
	{
		id = "plus_argent_2",
		neighbours = { "argent_jetons_2" },
		cost = 20000000,
		currency = "argent",
		effect = { key = "moneyMult", kind = "mul", value = 2 },
		slot = { col = 0, row = 2 },
	},
	{
		id = "argent_jetons_2",
		neighbours = {},
		cost = 60000,
		currency = "jetons",
		effect = { key = "moneyMult", kind = "mul", value = 1.1 },
		slot = { col = 0, row = 3 },
	},

	-- Crates branch (right): jetons, money, jetons, money
	{
		id = "plus_caisses_1",
		neighbours = { "caisses_argent_1" },
		cost = 15000,
		currency = "jetons",
		effect = { key = "maxAliveBonus", kind = "add", value = 2 },
		slot = { col = 1, row = 0 },
	},
	{
		id = "caisses_argent_1",
		neighbours = { "portee_ramassage_1" },
		cost = 1000000,
		currency = "argent",
		effect = { key = "maxAliveBonus", kind = "add", value = 1 },
		slot = { col = 1, row = 1 },
	},
	{
		id = "portee_ramassage_1",
		neighbours = { "caisses_argent_2" },
		cost = 40000,
		currency = "jetons",
		effect = { key = "pickupRange", kind = "add", value = 1.5 },
		slot = { col = 1, row = 2 },
	},
	{
		id = "caisses_argent_2",
		neighbours = {},
		cost = 2500000,
		currency = "argent",
		effect = { key = "pickupRange", kind = "add", value = 1 },
		slot = { col = 1, row = 3 },
	},
}

return layout
