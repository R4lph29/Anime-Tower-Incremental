-- Review fixes 2026-12-04 (rules 56 and 59), Edit mode only: the stair
-- templates in ReplicatedStorage.StairParts (the client clones them, the
-- server reads their boxes for the fall rule).
--   * rule 56: the steps and landings in a lighter indigo-violet that sits
--     with the blue cell walls (they were a near-black violet); the runtime
--     pillars, their plinths and capitals and the landing supports in the
--     blue-family stone (they were cream limestone).
--   * rule 59: a cyan nosing on the outer side of each step (the side facing
--     the middle of the shaft), on the top edge like the front nosing, so
--     the two cyan surfaces read from above.
--     A corner piece (NOSE_CORNER) fills the gap between the front nosing and
--     the side one, so the two cyan bars meet with no blue notch.
--   * rule 70: each step showed its blue rim bar twice. The step body mesh
--     ("Corps calcaire") has its own rounded rim bar on top (0.52 high, over
--     a groove); "Corps calcaire2" was a second copy of that bar 0.055 lower,
--     showing in the groove as a second blue bar. It is parked in
--     ServerStorage.Zone1_Parked_Decor.Stairs_lower_rim_bar (ParkedFrom).
-- Every box stays the same: the side nosing lies inside the step's box
-- (checked, the run fails and undoes itself otherwise). First colours and
-- materials are kept in RF_* attributes; MODE "restore" puts them back and
-- parks the side nosings in ServerStorage.Zone1_Parked_Decor.Stairs_side_nosing.
-- Run it again at will. Never saves.
local MODE = "apply" -- "apply" or "restore"
local SIDE = Color3.fromRGB(76, 94, 176) -- step bodies (sides, riser)
local TOP = Color3.fromRGB(98, 120, 212) -- step treads
local LAND = Color3.fromRGB(86, 104, 188) -- landing blocks
local STONE = Color3.fromRGB(96, 140, 210) -- runtime pillars and supports: tints the block variant
local STONE_MAT, STONE_MV = Enum.Material.Limestone, "LimestoneBlockQuai" -- the decor pillars' blue block stone
local NOSE_W = 0.7 -- side nosing width across the step, studs
local NOSE = "Nez latéral turquoise"
local NOSE_CORNER = "Nez coin turquoise"
local LOWER_BAR = "Corps calcaire2" -- rule 70: the lower copy of the rim bar

local SP = game.ReplicatedStorage.StairParts
local parked = game.ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if not parked then
	parked = Instance.new("Folder")
	parked.Name = "Zone1_Parked_Decor"
	parked.Parent = game.ServerStorage
end
local axis = CFrame.new(4987.9, 163.4, -87.2) -- the shaft's middle (tower frame T)

local function keep(p)
	if p:GetAttribute("RF_Color") == nil then
		p:SetAttribute("RF_Color", p.Color)
		p:SetAttribute("RF_Material", p.Material.Name)
		p:SetAttribute("RF_Variant", p.MaterialVariant)
	end
end
local function restore(p)
	local c = p:GetAttribute("RF_Color")
	if c ~= nil then
		p.Color = c
		p.Material = Enum.Material[p:GetAttribute("RF_Material")]
		p.MaterialVariant = p:GetAttribute("RF_Variant") or ""
	end
end

local function folder(name)
	local f = parked:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = parked
	return f
end
local log = { mode = MODE, steps = 0, noses = 0, landings = 0, stone = 0, boxErr = 0, rimBars = 0 }
-- rule 70: restore puts the lower rim bars back in their steps
if MODE == "restore" then
	for _, d in folder("Stairs_lower_rim_bar"):GetChildren() do
		local step = SP:FindFirstChild(d:GetAttribute("ParkedStep") or "")
		local into = step and step:FindFirstChild(d:GetAttribute("ParkedModel") or "", true)
		if into then
			d.Parent = into
			log.rimBars -= 1
		end
	end
end
for _, item in SP:GetChildren() do
	local idx = item:GetAttribute("Idx")
	-- rule 70: the lower rim bar, parked, not deleted
	if MODE == "apply" then
		for _, d in item:GetDescendants() do
			if d.Name == LOWER_BAR and d:IsA("BasePart") then
				d:SetAttribute("ParkedFrom", d.Parent:GetFullName())
				d:SetAttribute("ParkedStep", item.Name)
				d:SetAttribute("ParkedModel", d.Parent.Name)
				d.Parent = folder("Stairs_lower_rim_bar")
				log.rimBars += 1
			end
		end
	end
	-- old side nosings and corners: parked, not deleted
	for _, d in item:GetDescendants() do
		if d.Name == NOSE or d.Name == NOSE_CORNER then
			local f = parked:FindFirstChild("Stairs_side_nosing") or Instance.new("Folder")
			f.Name = "Stairs_side_nosing"
			f.Parent = parked
			d:SetAttribute("ParkedFrom", item.Name)
			d.Parent = f
		end
	end
	if idx and item:IsA("Model") then
		local cf0, sz0 = item:GetBoundingBox()
		local nez = item:FindFirstChild("Nez turquoise", true)
		for _, d in item:GetDescendants() do
			if d:IsA("BasePart") then
				if MODE == "restore" then
					restore(d)
				elseif
					d.Name == "Assise marche"
					or (
						d.Name:match("^Corps calcaire%d?$")
						and (d:GetAttribute("RF_Color") ~= nil or d.Color.B < 0.5)
					)
				then
					keep(d)
					d.Color = SIDE
				elseif d.Name == "Dessus marche" then
					keep(d)
					d.Color = TOP
				elseif d.Name == "Bloc palier" then
					keep(d)
					d.Color = LAND
					log.landings += 1
				end
			end
		end
		if nez and MODE == "apply" then
			-- the step's own frame: x across, z along the climb
			local half = sz0 / 2
			local lc = cf0:PointToObjectSpace(axis.Position)
			local out = lc.X < 0 and -1 or 1 -- the end facing the middle of the shaft
			local nz = cf0:PointToObjectSpace(nez.Position).Z
			local front = nz < 0 and -1 or 1
			local nezBack = nz - front * nez.Size.Z / 2
			local back = -front * (half.Z - 0.15)
			local z0, z1 = math.min(back, nezBack), math.max(back, nezBack)
			local h = nez.Size.Y
			local p = nez:Clone()
			p.Name = NOSE
			p.Size = Vector3.new(NOSE_W, h, z1 - z0)
			p.CFrame = cf0 * CFrame.new(out * (half.X - NOSE_W / 2), half.Y - h / 2, (z0 + z1) / 2)
			p.Parent = nez.Parent
			-- the corner between the front nosing's end and the side nosing
			local nx = cf0:PointToObjectSpace(nez.Position).X
			local endX = nx + out * nez.Size.X / 2
			local w = math.abs(out * half.X - endX)
			if w > 0.02 then
				local c = nez:Clone()
				c.Name = NOSE_CORNER
				c.Size = Vector3.new(w, h, nez.Size.Z)
				c.CFrame = cf0 * CFrame.new((out * half.X + endX) / 2, half.Y - h / 2, nz)
				c.Parent = nez.Parent
			end
			log.noses += 1
		end
		local cf1, sz1 = item:GetBoundingBox()
		if (cf1.Position - cf0.Position).Magnitude > 1e-3 or (sz1 - sz0).Magnitude > 1e-3 then
			log.boxErr += 1
		end
		log.steps += 1
	elseif item:IsA("BasePart") then
		local n = item.Name
		if
			n == "Pilier puits"
			or n == "Socle pilier"
			or n == "Chapiteau pilier"
			or n == "Support palier"
		then
			if MODE == "restore" then
				restore(item)
			else
				keep(item)
				item.Color = STONE
				item.Material = STONE_MAT
				item.MaterialVariant = STONE_MV
				log.stone += 1
			end
		end
	end
end
if log.boxErr > 0 then
	-- a box moved: undo the nosings at once (the fall rule reads these boxes)
	for _, d in SP:GetDescendants() do
		if d.Name == NOSE or d.Name == NOSE_CORNER then
			d.Parent = parked
		end
	end
end
return ("%s: %d steps/landings, %d side nosings, %d landing blocks recoloured, %d stone parts, %d lower rim bars parked (rule 70), %d boxes changed"):format(
	log.mode,
	log.steps,
	log.noses,
	log.landings,
	log.stone,
	log.rimBars,
	log.boxErr
)
