--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- the zone sells 88 steps (QuaisTuning.Stairs.total), so the tower's
-- staircase stops at step 88. Every template of ReplicatedStorage.StairParts
-- past it (the steps "Marche_089" .. "Marche_187", Idx > 88, and the decor
-- whose Need is above 88: supports, posts, lanterns, ropes) moves, unchanged
-- (same names, same CFrames), into ServerStorage.Zone2_Stairs_Parked, kept for
-- zone 2. Nothing is deleted.
--
-- The place's StepsClient reads StairParts once: TOTAL = #marches (88, the
-- Idx 1..88 contiguous), so its ghost stops after step 88 and no price is
-- shown past it; the decor loop only clones what is left. QuaisService's fall
-- rule reads the same folder. Replayable: a second run moves nothing. One undo
-- step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local LAST_STEP = 88

local stairs = ReplicatedStorage:FindFirstChild("StairParts")
assert(stairs, "ReplicatedStorage.StairParts is missing")

local recording = ChangeHistoryService:TryBeginRecording("Park zone 2 stairs")
local park = ServerStorage:FindFirstChild("Zone2_Stairs_Parked")
if park == nil then
	park = Instance.new("Folder")
	park.Name = "Zone2_Stairs_Parked"
	park.Parent = ServerStorage
end
local moved = 0
for _, item in stairs:GetChildren() do
	local key = item:GetAttribute("Idx") or item:GetAttribute("Need") or 0
	if type(key) == "number" and key > LAST_STEP then
		item.Parent = park
		moved += 1
	end
end
for index = 1, LAST_STEP do
	local found = false
	for _, item in stairs:GetChildren() do
		if item:GetAttribute("Idx") == index then
			found = true
			break
		end
	end
	assert(found, `step {index} is missing from StairParts`)
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(`[park_zone2_stairs] moved {moved}; StairParts keeps steps 1..{LAST_STEP}`)
