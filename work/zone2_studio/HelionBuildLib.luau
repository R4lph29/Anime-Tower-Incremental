-- Build helpers for zone 2 (Helion Sands) rooms, used from execute_luau in Edit mode.
-- Installed in Studio as ServerStorage._HelionBuildLib (a ModuleScript) while building;
-- this file is its source. Room frame (spec zone2-rooms-99-110 section 0):
-- origin = door centre on the room floor, along = -facing (into the room),
-- across = right of a player walking in, y up. Local CFrame axes: X = across,
-- Y = up, -Z = along.
local L = {}
local GeometryService = game:GetService("GeometryService")
L.lib = game:GetService("ReplicatedStorage"):WaitForChild("HelionProps")

local E = Enum.Material
L.S = {
	wall = { m = E.Limestone, v = "HelionSandstoneBlock" },
	wallLow = { m = E.Limestone, v = "HelionSandstoneSide", col = "D8BE92" },
	frieze = { m = E.Limestone, v = "HelionSandstoneFrieze" },
	side = { m = E.Limestone, v = "HelionSandstoneSide" },
	floor = { m = E.Pavement, v = "HelionPaverSand" },
	sand = { m = E.Sand, v = "HelionSandFloor" },
	lapis = { m = E.Slate, v = "HelionLapisTile" },
	gold = { m = E.Metal, v = "HelionGoldTrim" },
	glow = { m = E.Neon, col = "FFD45A" },
	cloth = { m = E.Fabric, v = "HelionStripedCloth" },
	tomb = { m = E.Slate, v = "HelionTombStone" },
	wood = { m = E.Wood, col = "7A4E2C" },
	woodDark = { m = E.Wood, col = "5A3820" },
	red = { m = E.SmoothPlastic, col = "E0322B" },
	tread = { m = E.Slate, v = "HelionStairTread" },
	riser = { m = E.Limestone, v = "HelionStairRiser" },
	landing = { m = E.Pavement, v = "HelionStairLanding" },
}
L.FACE = { back = 0, door = 180, right = -90, left = 90 }
L.WARM = Color3.fromHex("FFCF82")

function L.frame(doorCenter: Vector3, facing: Vector3, floorY: number): CFrame
	local along = Vector3.new(-facing.X, 0, -facing.Z).Unit
	local across = Vector3.new(facing.Z, 0, -facing.X).Unit
	return CFrame.fromMatrix(Vector3.new(doorCenter.X, floorY, doorCenter.Z), across, Vector3.yAxis, -along)
end
function L.p(F: CFrame, a: number, c: number, y: number): Vector3
	return F:PointToWorldSpace(Vector3.new(c, y, -a))
end
function L.cf(F: CFrame, a: number, c: number, y: number, yaw: number?): CFrame
	return F * CFrame.new(c, y, -a) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

function L.look(p: BasePart, s)
	s = s or {}
	p.Material = s.m or E.SmoothPlastic
	p.MaterialVariant = s.v or ""
	local col = s.col
	p.Color = if typeof(col) == "string" then Color3.fromHex(col) elseif col then col else Color3.new(1, 1, 1)
	local cc = s.cc ~= false
	p.CanCollide = cc
	p.CanQuery = s.q ~= nil and s.q or cc
	p.CanTouch = false
	p.Transparency = s.tr or 0
	p.CastShadow = s.shadow ~= false
	p.Reflectance = 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end
local function with(s, extra)
	if not extra then
		return s
	end
	local t = table.clone(s or {})
	for k, v in extra do
		t[k] = v
	end
	return t
end
L.with = with

-- an axis-aligned (in the room frame) box from ranges
function L.box(parent, name, F, a0, a1, c0, c1, y0, y1, s, yaw)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.abs(c1 - c0), math.abs(y1 - y0), math.abs(a1 - a0))
	p.CFrame = L.cf(F, (a0 + a1) / 2, (c0 + c1) / 2, (y0 + y1) / 2, yaw)
	L.look(p, s)
	p.Parent = parent
	return p
end
-- a box from a centre and a size (sx across, sy up, sz along), rotated yaw
function L.blk(parent, name, F, a, c, y, sx, sy, sz, s, yaw)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = L.cf(F, a, c, y, yaw)
	L.look(p, s)
	p.Parent = parent
	return p
end
-- an upright cylinder (or a disc): diameter d, height h, centre at (a, c, y)
function L.cyl(parent, name, F, a, c, y, d, h, s)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.Size = Vector3.new(h, d, d)
	p.CFrame = L.cf(F, a, c, y) * CFrame.Angles(0, 0, math.rad(90))
	L.look(p, s)
	p.Parent = parent
	return p
end
-- a horizontal cylinder (beam, rope) between two local points
function L.rod(parent, name, F, p0: Vector3, p1: Vector3, d, s)
	local w0, w1 = L.p(F, p0.X, p0.Y, p0.Z), L.p(F, p1.X, p1.Y, p1.Z) -- vectors as (a, c, y)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.Size = Vector3.new((w1 - w0).Magnitude, d, d)
	p.CFrame = CFrame.lookAt((w0 + w1) / 2, w1) * CFrame.Angles(0, math.rad(90), 0)
	L.look(p, s)
	p.Parent = parent
	return p
end

function L.light(part: Instance, range: number?, bright: number?, col: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range or 14
	l.Brightness = bright or 1.2
	l.Color = col or L.WARM
	l.Shadows = false
	l.Parent = part
	return l
end

-- a prop from ReplicatedStorage.HelionProps, its pivot at cf
function L.prop(parent, name: string, cf: CFrame, scale: number?, rename: string?)
	local src = L.lib:FindFirstChild(name)
	assert(src, "no prop " .. name)
	local m = src:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	if rename then
		m.Name = rename
	end
	m.Parent = parent
	return m
end
function L.mainPart(m: Model): BasePart
	return (m:FindFirstChild(m.Name) or m:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
end
-- decor never blocks: no collision, no touch, no query
function L.ghost(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	if m:IsA("BasePart") then
		m.CanCollide = false
		m.CanTouch = false
		m.CanQuery = false
	end
	return m
end

-- regular octagon solid, flats on along / across, flat-to-flat D, height h
function L.octagon(F, a, c, y0, y1, D, s)
	local sq = Instance.new("Part")
	sq.Anchored = true
	sq.Size = Vector3.new(D, y1 - y0, D)
	sq.CFrame = L.cf(F, a, c, (y0 + y1) / 2)
	local dia = sq:Clone()
	dia.CFrame = L.cf(F, a, c, (y0 + y1) / 2, 45)
	local res = GeometryService:IntersectAsync(sq, { dia }, {
		CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
		RenderFidelity = Enum.RenderFidelity.Precise,
		SplitApart = false,
	})
	sq:Destroy()
	dia:Destroy()
	local u = res[1]
	L.look(u, s)
	u.Anchored = true
	return u
end
function L.subtract(base: BasePart, cutters: { BasePart }, s)
	local res = GeometryService:SubtractAsync(base, cutters, {
		CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
		RenderFidelity = Enum.RenderFidelity.Precise,
		SplitApart = false,
	})
	for _, c in cutters do
		c:Destroy()
	end
	base:Destroy()
	local u = res[1]
	L.look(u, s)
	u.Anchored = true
	return u
end

-- the 8 walls of an octagon room (inner faces at D/2 from the centre),
-- k = 0 back, 2 right, 4 front (door side), 6 left; returns {k = part}
function L.octWalls(parent, F, ca, cc, D, y0, y1, t, s, skip)
	local side = D * math.tan(math.rad(22.5)) + 2 * t * math.tan(math.rad(22.5))
	local out = {}
	for k = 0, 7 do
		if not (skip and skip[k]) then
			local th = math.rad(k * 45)
			local r = D / 2 + t / 2
			local a, c = ca + r * math.cos(th), cc + r * math.sin(th)
			local p = L.blk(parent, "Mur " .. k, F, a, c, (y0 + y1) / 2, side, y1 - y0, t, s, -k * 45)
			out[k] = p
		end
	end
	return out, side
end

-- markers (Repères): small invisible parts, as in zone 1
function L.mark(parent, name, F, a, c, y, size: Vector3?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size or Vector3.new(0.2, 0.1, 0.2)
	p.CFrame = L.cf(F, a, c, y)
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = E.SmoothPlastic
	p.Parent = parent
	return p
end

function L.room(name: string, landing: number, F: CFrame)
	local pc = workspace["Piece carree"]
	local zone = pc:FindFirstChild("Zone_02_Helion")
	if not zone then
		zone = Instance.new("Model")
		zone.Name = "Zone_02_Helion"
		zone.Parent = pc
	end
	local salles = zone:FindFirstChild("Salles")
	if not salles then
		salles = Instance.new("Model")
		salles.Name = "Salles"
		salles.Parent = zone
	end
	local old = salles:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local r = Instance.new("Model")
	r.Name = name
	r:SetAttribute("Landing", landing)
	r:SetAttribute("FrameOrigin", F.Position)
	r:SetAttribute("FrameAlong", F.LookVector)
	local parts = {}
	for _, n in { "Structure", "Décor", "Repères" } do
		local m = Instance.new("Model")
		m.Name = n
		m.Parent = r
		parts[n] = m
	end
	return r, parts.Structure, parts["Décor"], parts["Repères"], salles
end

return L
