-- Second Play review 2026-12-04 (rule 81), Edit mode only: the titles room's
-- roll circle ("E07 - Salle des titres" > Décor > "Cercle des titres") was a
-- flat orange disc. It becomes a floor piece, from the centre out:
--   * the centre, r 0..3: a flat pale marble medallion (plain Marble: the
--     variant marbre_clair renders near black here), free:
--     the "Last title" shows over it (QuaisReelController);
--   * a thin turquoise neon ring around it (r 3..3.25);
--   * an 8-point compass rose on the indigo field (SlateTileQuaiIndigo): four
--     long brass points (north to r 9) and four short limestone ones, each
--     point split in a light and a dark half like a carved bevel;
--   * a brass inlay ring (r 9.4..9.75);
--   * a turquoise glow groove (neon, r 9.9..10.3) at the foot of
--   * a carved limestone rim (r 10.3..12, LimestoneBlockQuai), cut by 24
--     radial joints, with 8 brass studs.
--   * one soft turquoise PointLight over the centre (no shadows).
-- The disc itself stays the roll circle's part: same name, same place, a
-- cylinder 24 across (the layout's radius 12: QuaisWorldService then leaves
-- it alone), now the indigo field. Its first look is kept in R81_* attributes.
-- Everything added is decor (no collision, no query, no touch, no shadow) in
-- the Model "Cercle des titres - Décor" next to it. Faces are stacked 0.06
-- apart at least (rule 40). MODE "restore" puts the disc back and removes the
-- added model (our own parts). Never saves.
local MODE = "apply" -- "apply" or "restore"

local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E07 - Salle des titres"]
local decor = room["Décor"]
local disc = decor["Cercle des titres"]
local DECO = "Cercle des titres - Décor"

local old = decor:FindFirstChild(DECO)
if old then
	old:Destroy() -- our own model from an earlier run
end
if MODE == "restore" then
	if disc:GetAttribute("R81_Size") then
		disc.Size = disc:GetAttribute("R81_Size")
		disc.Color = disc:GetAttribute("R81_Color")
		disc.Material = Enum.Material[disc:GetAttribute("R81_Material")]
		disc.MaterialVariant = disc:GetAttribute("R81_Variant")
		for _, a in { "R81_Size", "R81_Color", "R81_Material", "R81_Variant" } do
			disc:SetAttribute(a, nil)
		end
	end
	return "roll circle put back"
end

local C = disc.Position
local F = C.Y - disc.Size.X / 2 -- the floor top (the disc's bottom)
local FLAT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis (x) upright

local BRASS_LIGHT = Color3.fromRGB(255, 214, 120)
local BRASS_DARK = Color3.fromRGB(196, 140, 60)
local STONE_LIGHT = Color3.fromRGB(238, 232, 218)
local STONE_DARK = Color3.fromRGB(196, 184, 160)
local TURQUOISE = Color3.fromRGB(57, 255, 232)

-- the disc: the indigo field, 24 across
if disc:GetAttribute("R81_Size") == nil then
	disc:SetAttribute("R81_Size", disc.Size)
	disc:SetAttribute("R81_Color", disc.Color)
	disc:SetAttribute("R81_Material", disc.Material.Name)
	disc:SetAttribute("R81_Variant", disc.MaterialVariant)
end
local fieldTop = F + 0.095
disc.Size = Vector3.new(0.095, 24, 24)
disc.CFrame = CFrame.new(C.X, F + 0.0475, C.Z) * FLAT
disc.Material = Enum.Material.Slate
disc.MaterialVariant = "SlateTileQuaiIndigo"
disc.Color = Color3.fromRGB(70, 66, 140)

local model = Instance.new("Model")
model.Name = DECO

local function decorPart(p: BasePart, name: string, color: Color3, material: Enum.Material, variant: string?)
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	if variant then
		p.MaterialVariant = variant
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function cylinder(r: number, top: number, bottom: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(top - bottom, r * 2, r * 2)
	p.CFrame = CFrame.new(C.X, (top + bottom) / 2, C.Z) * FLAT
	return p
end

-- a flat ring r0..r1, top at `top`, `depth` deep (CSG: a cylinder minus a cylinder)
local function ring(name: string, r0: number, r1: number, top: number, depth: number, cuts: { BasePart }?): BasePart
	local outer = cylinder(r1, top, top - depth)
	local inner = cylinder(r0, top + 0.2, top - depth - 0.2)
	local list = { inner }
	for _, c in cuts or {} do
		table.insert(list, c)
	end
	-- the CSG API wants its parts in the DataModel
	outer.Anchored = true
	outer.Parent = workspace
	for _, c in list do
		c.Anchored = true
		c.Parent = workspace
	end
	local u = outer:SubtractAsync(list)
	outer:Destroy()
	inner:Destroy()
	for _, c in cuts or {} do
		c:Destroy()
	end
	u.Name = name
	u.UsePartColor = true
	u.CollisionFidelity = Enum.CollisionFidelity.Box
	return u
end

-- a flat right triangle: right angle at `v`, legs along unit `a` (length la)
-- and unit `b` (length lb), all horizontal; top at `top`, `thick` thick
local function triangle(v: Vector3, a: Vector3, la: number, b: Vector3, lb: number, top: number, thick: number): WedgePart
	local w = Instance.new("WedgePart")
	-- a WedgePart's right angle is at local (y -h/2, z +d/2), its legs along +y and -z
	local up, back = a, -b
	local right = up:Cross(back)
	w.Size = Vector3.new(thick, la, lb)
	local centre = v + a * (la / 2) + b * (lb / 2)
	w.CFrame = CFrame.fromMatrix(Vector3.new(centre.X, top - thick / 2, centre.Z), right, up, back)
	return w
end

local top1 = fieldTop + 0.06 -- the inlays' top (medallion, compass, brass, neon)

-- the centre medallion and its neon ring
decorPart(cylinder(3, top1, fieldTop - 0.04), "Médaillon central", STONE_LIGHT, Enum.Material.Marble).Parent =
	model
decorPart(ring("Anneau lumineux intérieur", 3, 3.25, top1, 0.1), "Anneau lumineux intérieur", TURQUOISE, Enum.Material.Neon).Parent =
	model

-- the compass rose: 4 long brass points, 4 short limestone ones, each in two halves
for k = 0, 7 do
	local ang = math.rad(k * 45)
	local u = Vector3.new(math.sin(ang), 0, -math.cos(ang)) -- k = 0 points to -z (the room's north)
	local p = Vector3.new(-u.Z, 0, u.X) -- perpendicular, in the floor
	local long = k % 2 == 0
	local r0, r1, half = 3.3, if long then 9.0 else 7.0, if long then 1.1 else 0.8
	local light = if long then BRASS_LIGHT else STONE_LIGHT
	local dark = if long then BRASS_DARK else STONE_DARK
	local mat = if long then Enum.Material.Metal else Enum.Material.Marble
	local v = Vector3.new(C.X, 0, C.Z) + u * r0
	local t1 = triangle(v, u, r1 - r0, p, half, top1, 0.08)
	local t2 = triangle(v, u, r1 - r0, -p, half, top1, 0.08)
	decorPart(t1, ("Rose %d clair"):format(k + 1), light, mat).Parent = model
	decorPart(t2, ("Rose %d sombre"):format(k + 1), dark, mat).Parent = model
end

-- the brass inlay and the glow groove
decorPart(ring("Incrustation laiton", 9.4, 9.75, top1, 0.1), "Incrustation laiton", BRASS_LIGHT, Enum.Material.Metal).Parent =
	model
decorPart(ring("Rainure lumineuse", 9.9, 10.3, top1, 0.1), "Rainure lumineuse", TURQUOISE, Enum.Material.Neon).Parent =
	model

-- the carved rim: a limestone ring cut by 24 radial joints
local rimTop = F + 0.24
local joints = {}
for k = 0, 23 do
	local ang = math.rad(k * 15 + 7.5)
	local u = Vector3.new(math.sin(ang), 0, -math.cos(ang))
	local j = Instance.new("Part")
	j.Size = Vector3.new(0.12, 0.16, 2.4) -- 0.08 deep from the rim's top
	j.CFrame = CFrame.lookAt(Vector3.new(C.X, rimTop, C.Z) + u * 11.15, Vector3.new(C.X, rimTop, C.Z) + u * 20)
	table.insert(joints, j)
end
local rim = ring("Margelle sculptée", 10.3, 12, rimTop, rimTop - F + 0.02, joints)
decorPart(rim, "Margelle sculptée", Color3.fromRGB(232, 222, 196), Enum.Material.Limestone, "LimestoneBlockQuai").Parent =
	model

-- 8 brass studs on the rim
for k = 0, 7 do
	local ang = math.rad(k * 45)
	local u = Vector3.new(math.sin(ang), 0, -math.cos(ang))
	local s = cylinder(0.32, rimTop + 0.06, rimTop - 0.06)
	s.CFrame = CFrame.new(Vector3.new(C.X, rimTop, C.Z) + u * 11.15) * FLAT
	decorPart(s, ("Clou laiton %d"):format(k + 1), BRASS_LIGHT, Enum.Material.Metal).Parent = model
end

-- one soft turquoise light over the centre
local holder = decorPart(Instance.new("Part"), "Lueur", TURQUOISE, Enum.Material.SmoothPlastic)
holder.Size = Vector3.new(0.2, 0.2, 0.2)
holder.Transparency = 1
holder.CFrame = CFrame.new(C.X, F + 1.5, C.Z)
local light = Instance.new("PointLight")
light.Color = TURQUOISE
light.Brightness = 0.35 -- brighter tints the brass green
light.Range = 10
light.Shadows = false
light.Parent = holder
holder.Parent = model

model.Parent = decor
local n = 0
for _, d in model:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return ("roll circle rebuilt: disc %s at %s, %d decor parts, floor top %.3f, inlay top %.3f, rim top %.3f"):format(
	tostring(disc.Size),
	tostring(disc.Position),
	n,
	F,
	top1,
	rimTop
)
