-- Second Play review 2026-12-04 (rule 73 follow-up), Edit mode only: the
-- titles room ("E07 - Salle des titres"). review_fix_clips.luau cut the back
-- wall's base course and cap line (BaseCourse_B1, CapLine_B1) around the OLD
-- titles board (bottom 1.5 over the floor): under it, a 30-stud slice of each
-- was pulled back into the wall (the base course 1.45 high instead of 4.1, the
-- cap line 0.26 deep instead of 0.95). The board was raised (bottom y 341.58,
-- 0.45 over the cap line's top 341.13), so the slices now show as a gap in the
-- trim. Nothing clips there any more: the two whole originals (parked by
-- review_fix_clips in ServerStorage.Zone1_Parked_Decor.Clip_fixed) go back on
-- the wall, and their three cut pieces each are parked in
-- ServerStorage.Zone1_Parked_Decor.E07_TrimGap (attribute ParkedFrom).
-- MODE "restore" undoes it. Never saves.
local MODE = "apply" -- "apply" or "restore"
local NAMES = { CapLine_B1 = true, BaseCourse_B1 = true }

local ServerStorage = game:GetService("ServerStorage")
local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E07 - Salle des titres"]
local walls = room["Décor"].Decor_Pass.Walls
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
assert(parked, "no Zone1_Parked_Decor")
local clipFixed = parked:FindFirstChild("Clip_fixed")
local gap = parked:FindFirstChild("E07_TrimGap")
if not gap then
	gap = Instance.new("Folder")
	gap.Name = "E07_TrimGap"
	gap.Parent = parked
end

local log = {}
if MODE == "restore" then
	for _, p in walls:GetChildren() do
		if NAMES[p.Name] and p:GetAttribute("R73TrimBack") then
			p:SetAttribute("R73TrimBack", nil)
			local ov = Instance.new("ObjectValue")
			ov.Name = "ClipParent"
			ov.Value = walls
			ov.Parent = p
			p.Parent = clipFixed
			table.insert(log, p.Name .. " back in Clip_fixed")
		end
	end
	for _, p in gap:GetChildren() do
		p:SetAttribute("ParkedFrom", nil)
		p.Parent = walls
		table.insert(log, p.Name .. " piece back on the wall")
	end
	return table.concat(log, "\n")
end

for _, p in clipFixed and clipFixed:GetChildren() or {} do
	local ov = p:FindFirstChild("ClipParent")
	if NAMES[p.Name] and ov and ov.Value == walls then
		-- park the cut pieces of that part
		local n = 0
		for _, q in walls:GetChildren() do
			if q.Name == p.Name and q:GetAttribute("ClipPiece") then
				q:SetAttribute("ParkedFrom", q:GetFullName())
				q.Parent = gap
				n += 1
			end
		end
		ov:Destroy()
		p:SetAttribute("R73TrimBack", true)
		p.Parent = walls
		table.insert(log, ("%s whole again (%.2f long), %d cut pieces parked"):format(p.Name, p.Size.X, n))
	end
end
return #log > 0 and table.concat(log, "\n") or "nothing to do (already whole?)"
