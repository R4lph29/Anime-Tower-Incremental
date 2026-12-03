--!strict
-- The Studio dev panel's speed toggle: the walk speed on and off. Pure.
local DevSpeed = {}

DevSpeed.DEFAULT = 16 -- Roblox's default WalkSpeed
DevSpeed.MULTIPLIER = 3

--- The WalkSpeed to set: 3 x the default while on, the default while off.
function DevSpeed.walkSpeed(on: boolean): number
	return if on then DevSpeed.DEFAULT * DevSpeed.MULTIPLIER else DevSpeed.DEFAULT
end

--- Whether a character's current WalkSpeed is not the one the toggle wants (a
--- respawn resets it): true when it has to be set again. A broken value counts
--- as different.
function DevSpeed.needsSet(current: any, on: boolean): boolean
	return type(current) ~= "number" or current ~= DevSpeed.walkSpeed(on)
end

return DevSpeed
