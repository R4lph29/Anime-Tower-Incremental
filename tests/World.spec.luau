--!strict
local WorldConfig = require("../src/shared/Config/WorldConfig")

return {
	["world 1 is ten zones, 72 floors, the last zone 18"] = function()
		local world = WorldConfig.world("world1")
		assert(world, "world1 exists")
		assert(#world.zones == 10)
		assert(world.zones[10].floors == 18)
		assert(WorldConfig.floorCount(world) == 72)
		assert(WorldConfig.world("nope") == nil)
	end,

	["zone ids are unique and every zone has a boss"] = function()
		for _, world in WorldConfig.Worlds do
			local seen = {}
			for _, zone in world.zones do
				assert(not seen[zone.id], "duplicate zone id " .. zone.id)
				seen[zone.id] = true
				assert(zone.boss ~= "" and zone.name ~= "" and zone.floors >= 1)
			end
		end
	end,

	["locate: a floor of the tower to its zone"] = function()
		local world = assert(WorldConfig.world("world1"))
		local zone, index, inZone = WorldConfig.locate(world, 1)
		assert(zone and zone.id == "quais" and index == 1 and inZone == 1)
		zone, index, inZone = WorldConfig.locate(world, 6)
		assert(zone and zone.id == "quais" and inZone == 6)
		zone, index, inZone = WorldConfig.locate(world, 7)
		assert(zone and zone.id == "citernes" and index == 2 and inZone == 1)
		zone, index, inZone = WorldConfig.locate(world, 72)
		assert(zone and zone.id == "couronne" and index == 10 and inZone == 18)
		assert(WorldConfig.locate(world, 0) == nil)
		assert(WorldConfig.locate(world, 73) == nil)
		assert(WorldConfig.locate(world, 2.5) == nil)
	end,

	["a collection room every third floor"] = function()
		assert(WorldConfig.hasCollection(3) and WorldConfig.hasCollection(6))
		assert(not WorldConfig.hasCollection(1) and not WorldConfig.hasCollection(4))
		assert(WorldConfig.hasCollection(18))
	end,
}
