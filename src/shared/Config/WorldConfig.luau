--!strict
-- The worlds of the game. A world is one tower: its zones from the ground up,
-- each zone a run of floors closed by a boss. Pure data: no engine types.
--
-- A zone has its own resource (earned by hitting something, spent on that
-- zone's upgrades); money is shared by the whole game. Numbers (prices,
-- incomes, boss health) are not here yet: they come with each zone's build.

local WorldConfig = {}

export type Zone = {
	id: string,
	name: string,
	floors: number,
	-- what the player hits, and what it gives
	target: string?,
	resource: string?,
	boss: string,
}

export type World = {
	id: string,
	name: string,
	zones: { Zone },
}

-- the floors where a zone's optional collection room stands
WorldConfig.COLLECTION_EVERY = 3

WorldConfig.Worlds = {
	{
		id = "world1",
		name = "La Tour des Marées",
		zones = {
			{
				id = "quais",
				name = "Les Quais sous péage",
				floors = 6,
				target = "Caisses saisies",
				resource = "Jetons de quai",
				boss = "Captain Bramble",
			},
			{ id = "citernes", name = "Les Citernes rouges", floors = 6, boss = "Intendant Veyr" },
			{ id = "orage", name = "Les Îles de l'Orage", floors = 6, boss = "Sentinelle Nacre" },
			{
				id = "chantiers",
				name = "Les Chantiers sous scellés",
				floors = 6,
				boss = "Agente Silex",
			},
			{
				id = "epaves",
				name = "La Flotte des épaves",
				floors = 6,
				boss = "Ferrailleur Brume",
			},
			{ id = "fort", name = "Le Fort des marées", floors = 6, boss = "Amirale Cendre" },
			{ id = "pression", name = "La Cité sous pression", floors = 6, boss = "Chef Marn" },
			{
				id = "automates",
				name = "La Cité des automates",
				floors = 6,
				boss = "Régent Voss",
			},
			{
				id = "festin",
				name = "L'Archipel du Festin",
				floors = 6,
				boss = "Matriarche Mélasse",
			},
			-- the finale: three settings of six floors (forge, laboratory, citadel)
			{
				id = "couronne",
				name = "La Couronne des géants",
				floors = 18,
				boss = "Le Régent d'Ivoire",
			},
		},
	},
} :: { World }

--- The world with that id, or nil.
function WorldConfig.world(id: string): World?
	for _, world in WorldConfig.Worlds do
		if world.id == id then
			return world
		end
	end
	return nil
end

--- How many floors the tower of that world has.
function WorldConfig.floorCount(world: World): number
	local n = 0
	for _, zone in world.zones do
		n += zone.floors
	end
	return n
end

--- Where a floor of the tower (1 = the first) is: its zone, the zone's index
--- and the floor's number inside the zone. Nil outside the tower.
function WorldConfig.locate(world: World, floor: number): (Zone?, number?, number?)
	if floor < 1 or floor % 1 ~= 0 then
		return nil, nil, nil
	end
	local first = 1
	for index, zone in world.zones do
		if floor < first + zone.floors then
			return zone, index, floor - first + 1
		end
		first += zone.floors
	end
	return nil, nil, nil
end

--- True on the floors that hold a collection room (every third floor of a zone).
function WorldConfig.hasCollection(floorInZone: number): boolean
	return floorInZone % WorldConfig.COLLECTION_EVERY == 0
end

return WorldConfig
