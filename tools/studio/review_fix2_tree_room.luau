-- Second Play review 2026-12-04 (rule 72), Edit mode only: the Upgrade Tree
-- room ("E05 - Chambre des cartes"). The pulley with its hook (Quais_Poulie,
-- a Kit Arlong prop, 1.9 x 3 x 0.6) stood against the back wall at knee
-- height, half in the base course, with no rope, no load and nothing to lift:
-- a prop with no reason (rule 37). It is parked, not deleted, in
-- ServerStorage.Zone1_Parked_Decor.E05_Pulley (attribute ParkedFrom).
-- review_fix_clips.luau had cut a notch in the back wall's base course
-- (BaseCourse_B1) around it: the notch's six cut pieces are parked with it and
-- the cut piece on the pulley's left is stretched to meet the one on its right
-- (its first CFrame / size in R72OrigCF / R72OrigSize).
-- MODE "restore" puts it all back. Never saves.
local MODE = "apply" -- "apply" or "restore"
local ServerStorage = game:GetService("ServerStorage")
local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E05 - Chambre des cartes"]
local decor = room["Décor"]
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if not parked then
	parked = Instance.new("Folder")
	parked.Name = "Zone1_Parked_Decor"
	parked.Parent = ServerStorage
end
local f = parked:FindFirstChild("E05_Pulley")
if not f then
	f = Instance.new("Folder")
	f.Name = "E05_Pulley"
	f.Parent = parked
end
if MODE == "restore" then
	for _, m in f:GetChildren() do
		m.Parent = if m.Name == "BaseCourse_B1" then decor.Decor_Pass.Walls else decor
		m:SetAttribute("ParkedFrom", nil)
	end
	for _, p in decor.Decor_Pass.Walls:GetChildren() do
		if p:GetAttribute("R72OrigCF") then
			p.Size = p:GetAttribute("R72OrigSize")
			p.CFrame = p:GetAttribute("R72OrigCF")
			p:SetAttribute("R72OrigCF", nil)
			p:SetAttribute("R72OrigSize", nil)
		end
	end
	return "pulley and base course notch put back"
end
local p = decor:FindFirstChild("Quais_Poulie")
local at = Vector3.new(5011.1, 288.8, -196.6) -- where it stood
local msg = "no Quais_Poulie in the room (already parked?)"
if p then
	at = p:GetBoundingBox().Position
	p:SetAttribute("ParkedFrom", p:GetFullName())
	p.Parent = f
	msg = "Quais_Poulie parked in ServerStorage.Zone1_Parked_Decor.E05_Pulley"
end
-- the base course notch: the long cut pieces either side, the short ones in between
local walls = decor.Decor_Pass.Walls
local A, B, notch = nil, nil, {}
for _, q in walls:GetChildren() do
	if q.Name == "BaseCourse_B1" and q:GetAttribute("ClipPiece") and q:GetAttribute("R72OrigCF") == nil then
		if (q.Position - at).Magnitude < 3 then
			table.insert(notch, q)
		elseif q.Size.X > 4 and (q.Position - at).Magnitude < 20 then
			if A == nil or (q.Position - at).Magnitude < (A.Position - at).Magnitude then
				A, B = q, A
			else
				B = q
			end
		end
	end
end
if A and B and #notch > 0 then
	local e1 = B.CFrame:PointToWorldSpace(Vector3.new(B.Size.X / 2, 0, 0))
	local e2 = B.CFrame:PointToWorldSpace(Vector3.new(-B.Size.X / 2, 0, 0))
	local near = if (e1 - A.Position).Magnitude < (e2 - A.Position).Magnitude then e1 else e2
	local ln = A.CFrame:PointToObjectSpace(near)
	local far = (if ln.X > 0 then -1 else 1) * A.Size.X / 2
	A:SetAttribute("R72OrigCF", A.CFrame)
	A:SetAttribute("R72OrigSize", A.Size)
	A.CFrame = A.CFrame * CFrame.new((ln.X + far) / 2, 0, 0)
	A.Size = Vector3.new(math.abs(ln.X - far), A.Size.Y, A.Size.Z)
	for _, q in notch do
		q:SetAttribute("ParkedFrom", q:GetFullName())
		q.Parent = f
	end
	msg ..= (", base course notch closed (%d pieces parked)"):format(#notch)
end
return msg
