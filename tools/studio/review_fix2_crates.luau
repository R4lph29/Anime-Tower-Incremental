-- Second Play review 2026-12-04 (rule 78), Edit mode only: the crate pier
-- room ("E04 - Quai de pêche").
--   * Props in the void or with no reason: they were the mesh templates of
--     the decor passes, workspace._DecorTest (a row of 14 loose props at
--     world x 5040, y 262.6..266: a ceiling beam on the floor along the guide
--     wall, a beam bracket, a fishing net, a ship wheel and crossed oars lying
--     on the floor of the way in, barnacles, seaweed, coral and shells, and
--     three pieces inside the walls). The recipes read them from
--     ServerStorage._DecorTest as well ("ServerStorage since 2026-12-04: not
--     seen in Play"), so the folder moves there, whole. Nothing is deleted.
--   * The crate stacks and barrels of the way in (PropSlots, room-local z
--     under -25) go straight back (room -z) against the front wall: their
--     nearest mesh vertex ends GAP in front of the wall's surface at that
--     vertex's height (base course, its cap line, the plaster above), found
--     by a ray from each vertex to the wall parts. The vertices come from the
--     mesh (EditableMesh), not from the collision box. First pivots kept in
--     R78Orig; MODE "restore" puts them back (and _DecorTest back in
--     Workspace). Never saves.
local MODE = "apply" -- "apply" or "restore"
local GAP = 0.08
local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E04 - Quai de pêche"]
local rcf = room:GetBoundingBox()
local slots = room["Décor"].CratePier.PropSlots
local log = {}

-- 1. the loose templates
if MODE == "restore" then
	local t = ServerStorage:FindFirstChild("_DecorTest")
	if t and t:GetAttribute("R78MovedFrom") == "Workspace" then
		t:SetAttribute("R78MovedFrom", nil)
		t.Parent = workspace
		table.insert(log, "_DecorTest back in Workspace")
	end
else
	local t = workspace:FindFirstChild("_DecorTest")
	if t then
		if ServerStorage:FindFirstChild("_DecorTest") then
			table.insert(log, "ServerStorage already holds a _DecorTest: left alone")
		else
			t:SetAttribute("R78MovedFrom", "Workspace")
			t.Parent = ServerStorage
			table.insert(log, ("_DecorTest (%d props) moved to ServerStorage"):format(#t:GetChildren()))
		end
	end
end

-- 2. the way-in props against the front wall
local wallParts = {}
for _, d in room.Structure:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(wallParts, d)
	end
end
for _, d in room["Décor"].Decor_Pass.Walls:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(wallParts, d)
	end
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = wallParts
-- the walls may not answer rays (CanQuery off): switch it on for the measure
local queryOff = {}
for _, p in wallParts do
	if not p.CanQuery then
		queryOff[p] = true
		p.CanQuery = true
	end
end

local meshCache = {}
local function verticesOf(mp)
	-- the mesh's vertices in world space
	local id = mp.MeshId
	local verts = meshCache[id]
	if verts == nil then
		local ok, em = pcall(function()
			return AssetService:CreateEditableMeshAsync(Content.fromUri(id))
		end)
		if not ok or em == nil then
			return nil
		end
		verts = {}
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, v in em:GetVertices() do
			local p = em:GetPosition(v)
			table.insert(verts, p)
			lo = lo:Min(p)
			hi = hi:Max(p)
		end
		em:Destroy()
		meshCache[id] = { verts = verts, mid = (lo + hi) / 2, ext = hi - lo }
		verts = meshCache[id]
	end
	local scale = mp.Size / verts.ext
	local out = table.create(#verts.verts)
	for i, p in verts.verts do
		out[i] = mp.CFrame:PointToWorldSpace((p - verts.mid) * scale)
	end
	return out
end

-- the clearance between the prop and the front wall (room -z): min over vertices
local function clearance(model)
	local mp = model:FindFirstChildWhichIsA("MeshPart", true)
	local pts = mp and verticesOf(mp)
	if pts == nil then
		return nil, "no mesh"
	end
	local best, at = math.huge, nil
	local back = math.huge
	for _, w in pts do
		back = math.min(back, rcf:PointToObjectSpace(w).Z)
	end
	for _, w in pts do
		local l = rcf:PointToObjectSpace(w)
		if l.Z < back + 1.0 then
			local hit = workspace:Raycast(w, rcf:VectorToWorldSpace(Vector3.new(0, 0, -12)), rp)
			if hit then
				local g = l.Z - rcf:PointToObjectSpace(hit.Position).Z
				if g < best then
					best, at = g, hit.Instance.Name
				end
			end
		end
	end
	return best, at
end

for _, m in slots:GetChildren() do
	if m:IsA("Model") and (m.Name == "CrateStack" or m.Name == "Barrel") then
		local c = m:GetBoundingBox()
		local l = rcf:PointToObjectSpace(c.Position)
		if l.Z < -25 then
			if MODE == "restore" then
				local o = m:GetAttribute("R78Orig")
				if o then
					m:PivotTo(o)
					m:SetAttribute("R78Orig", nil)
					table.insert(log, m.Name .. " put back")
				end
			else
				local g, at = clearance(m)
				if g == nil then
					table.insert(log, ("%s at x %.1f: %s, left"):format(m.Name, l.X, tostring(at)))
				else
					if m:GetAttribute("R78Orig") == nil then
						m:SetAttribute("R78Orig", m:GetPivot())
					end
					local move = g - GAP
					m:PivotTo(m:GetPivot() + rcf:VectorToWorldSpace(Vector3.new(0, 0, -move)))
					local g2, at2 = clearance(m)
					table.insert(
						log,
						("%s at x %.1f: was %.2f from the wall (%s), moved %.2f back, now %.3f (%s)"):format(
							m.Name,
							l.X,
							g,
							at,
							move,
							g2,
							at2
						)
					)
				end
			end
		end
	end
end
for p in queryOff do
	p.CanQuery = false
end
return table.concat(log, "\n")
