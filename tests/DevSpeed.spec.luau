--!strict
local DevSpeed = require("../src/shared/Core/DevSpeed")

return {
	["speed x3 is 48 and off is the default 16"] = function()
		assert(DevSpeed.walkSpeed(true) == 48 and DevSpeed.walkSpeed(false) == 16)
	end,

	["a respawned character (default speed) needs the toggle set again, not an up to date one"] = function()
		assert(DevSpeed.needsSet(16, true))
		assert(not DevSpeed.needsSet(48, true))
		assert(DevSpeed.needsSet(48, false))
		assert(not DevSpeed.needsSet(16, false))
		assert(DevSpeed.needsSet(nil, true) and DevSpeed.needsSet("fast", false))
	end,
}
