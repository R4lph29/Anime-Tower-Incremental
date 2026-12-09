--!strict
local DoorConfig = require("../src/shared/Config/DoorConfig")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

return {
	-- the Studio door script reads DoorConfig; the rules read QuaisTuning: one
	-- number each, set in one place
	["DoorConfig is the registre door of the tuning"] = function()
		assert(DoorConfig.Price == QuaisTuning.Doors.registre, tostring(DoorConfig.Price))
		assert(
			DoorConfig.StepsNeeded == QuaisTuning.Stairs.roomSteps.registre,
			tostring(DoorConfig.StepsNeeded)
		)
	end,

	["DoorConfig keeps its public fields and values"] = function()
		assert(DoorConfig.Price == 100)
		assert(DoorConfig.StepsNeeded == 11)
		local count = 0
		for _ in DoorConfig :: any do
			count += 1
		end
		assert(count == 2, "only Price and StepsNeeded")
	end,
}
