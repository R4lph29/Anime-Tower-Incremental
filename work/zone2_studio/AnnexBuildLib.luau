-- Build helpers for "E05b - Annexe de l'arbre" (the zone 2 tree annex behind
-- E05's back wall), used from execute_luau in Edit mode. Installed in Studio
-- as ServerStorage._AnnexBuildLib (a ModuleScript) only while building, then
-- removed. Same style values as HelionBuildLib.luau.
--
-- Annex frame (measured from E05's "Mur du fond" CFrame, 2026-12-09):
--   origin O = the middle of E05's back wall (its mid-plane) on E05's axis, at
--              floor top y 287.3333
--   along  a = -(Mur du fond).LookVector = (0.0324216, 0, -0.9994743), into the annex
--   across k = (along.z, 0, -along.x) = (-0.9994743, 0, -0.0324216): + is the
--              LEFT of a player walking in (zone 1's column +1 side; about -x)
--   up     y = (0, 1, 0)
--   world = O + a*along + k*across + y*up
-- Prop yaw in this frame: 0 = its front faces along (into the annex), 180 =
-- faces the door, -90 = faces -k (a prop on the left wall, k +25), 90 =
-- faces +k (a prop on the right wall, k -25).
local L = {}
local E = Enum.Material

L.O = Vector3.new(5027.8208, 287.3333, -197.169434)
L.A = Vector3.new(0.0324216224, 0, -0.999474287)
L.K = Vector3.new(-0.999474287, 0, -0.0324216224)
-- local X = right (-K), Y = up, Z = -along  (LookVector = along)
L.F = CFrame.fromMatrix(L.O, -L.K, Vector3.yAxis, -L.A)
L.lib = game:GetService("ReplicatedStorage"):WaitForChild("HelionProps")
L.WARM = Color3.fromHex("FFCF82")

L.S = {
	wall = { m = E.Limestone, v = "HelionSandstoneBlock", col = "FFF0D8" },
	side = { m = E.Limestone, v = "HelionSandstoneSide", col = "F3DEB8" },
	base = { m = E.Limestone, v = "HelionSandstoneSide", col = "E2C08E" },
	ceil = { m = E.Limestone, v = "HelionSandstoneSide", col = "E9D3AA" },
	paver = { m = E.Pavement, v = "HelionPaverSand", col = "FFF3E0" },
	path = { m = E.Pavement, v = "HelionPaverSand", col = "FFE6C2" },
	sand = { m = E.Sand, v = "HelionSandFloor", col = "FFFFFF" },
	lapis = { m = E.Slate, v = "HelionLapisTile", col = "9CC9C4" },
	gold = { m = E.Metal, v = "HelionGoldTrim", col = "FFD27A" },
	glass = { m = E.Glass, col = "FFE7B8", tr = 0.6 },
}

function L.p(a: number, k: number, y: number): Vector3
	return L.O + L.A * a + L.K * k + Vector3.new(0, y, 0)
end
function L.cf(a: number, k: number, y: number, yaw: number?): CFrame
	return L.F * CFrame.new(-k, y, -a) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end
-- the frame coordinates (a, k, y) of a world point
function L.loc(p: Vector3): (number, number, number)
	local d = p - L.O
	return d:Dot(L.A), d:Dot(L.K), d.Y
end

function L.look(p: BasePart, s)
	s = s or {}
	p.Material = s.m or E.SmoothPlastic
	p.MaterialVariant = s.v or ""
	local col = s.col
	p.Color = if typeof(col) == "string" then Color3.fromHex(col) elseif col then col else Color3.new(1, 1, 1)
	local cc = s.cc ~= false
	p.CanCollide = cc
	p.CanQuery = if s.q ~= nil then s.q else cc
	p.CanTouch = false
	p.Transparency = s.tr or 0
	p.CastShadow = s.shadow ~= false
	p.Reflectance = 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end
function L.with(s, extra)
	local t = table.clone(s or {})
	for k, v in extra or {} do
		t[k] = v
	end
	return t
end

-- a box from ranges in the frame: a0..a1 along, k0..k1 across, y0..y1 up
function L.box(parent, name, a0, a1, k0, k1, y0, y1, s)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(math.abs(k1 - k0), math.abs(y1 - y0), math.abs(a1 - a0))
	p.CFrame = L.cf((a0 + a1) / 2, (k0 + k1) / 2, (y0 + y1) / 2)
	L.look(p, s)
	p.Parent = parent
	return p
end

function L.light(part: Instance, range: number?, bright: number?, col: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range or 14
	l.Brightness = bright or 0.9
	l.Color = col or L.WARM
	l.Shadows = false
	l.Parent = part
	return l
end

-- a prop of ReplicatedStorage.HelionProps, its pivot at (a, k, y), turned yaw
function L.prop(parent, src: string, name: string, a, k, y, yaw, scale: number?)
	local m = L.lib:FindFirstChild(src)
	assert(m, "no prop " .. src)
	m = m:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(L.cf(a, k, y, yaw))
	m.Name = name
	m.Parent = parent
	return m
end
-- decor never blocks: no collision, no touch, no query
function L.ghost(m: Instance)
	local list = m:GetDescendants()
	table.insert(list, m)
	for _, d in list do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	return m
end

-- a marker: a small invisible part, no collision
function L.mark(parent, name, a, k, y, size: Vector3?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size or Vector3.new(1, 0.2, 1)
	p.CFrame = L.cf(a, k, y)
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = E.SmoothPlastic
	p.Parent = parent
	return p
end

-- Non-overlapping floor tiles from prioritised rectangles {a0, a1, k0, k1,
-- kind} (later wins): cut on every edge, then merge runs. Returns a list of
-- {a0, a1, k0, k1, kind}.
function L.tile(rects)
	local as, ks = {}, {}
	local function add(t, v)
		for _, x in t do
			if math.abs(x - v) < 1e-6 then
				return
			end
		end
		table.insert(t, v)
	end
	for _, r in rects do
		add(as, r[1])
		add(as, r[2])
		add(ks, r[3])
		add(ks, r[4])
	end
	table.sort(as)
	table.sort(ks)
	local function kindAt(a, k)
		local kind = nil
		for _, r in rects do
			if a > r[1] and a < r[2] and k > r[3] and k < r[4] then
				kind = r[5]
			end
		end
		return kind
	end
	-- runs along k for each a-strip, then merge identical runs of adjacent strips
	local strips = {}
	for i = 1, #as - 1 do
		local a0, a1 = as[i], as[i + 1]
		local runs = {}
		local cur
		for j = 1, #ks - 1 do
			local k0, k1 = ks[j], ks[j + 1]
			local kind = kindAt((a0 + a1) / 2, (k0 + k1) / 2)
			if cur and cur.kind == kind and math.abs(cur.k1 - k0) < 1e-6 then
				cur.k1 = k1
			else
				cur = { k0 = k0, k1 = k1, kind = kind }
				table.insert(runs, cur)
			end
		end
		table.insert(strips, { a0 = a0, a1 = a1, runs = runs })
	end
	local out = {}
	local open = {} -- key "k0|k1|kind" -> tile
	for _, s in strips do
		local nextOpen = {}
		for _, r in s.runs do
			if r.kind then
				local key = string.format("%.4f|%.4f|%s", r.k0, r.k1, r.kind)
				local t = open[key]
				if t and math.abs(t[2] - s.a0) < 1e-6 then
					t[2] = s.a1
				else
					t = { s.a0, s.a1, r.k0, r.k1, r.kind }
					table.insert(out, t)
				end
				nextOpen[key] = t
			end
		end
		open = nextOpen
	end
	return out
end

-- the annex model and its four sub-models (made if missing)
function L.room()
	local salles = workspace["Piece carree"].Zone_02_Helion.Salles
	local r = salles:FindFirstChild("E05b - Annexe de l'arbre")
	if not r then
		r = Instance.new("Model")
		r.Name = "E05b - Annexe de l'arbre"
		r.Parent = salles
	end
	local parts = {}
	for _, n in { "Structure", "Décor", "Repères", "Jeu" } do
		local m = r:FindFirstChild(n)
		if not m then
			m = Instance.new("Model")
			m.Name = n
			m.Parent = r
		end
		parts[n] = m
	end
	return r, parts
end
-- a named sub-model of `parent`, emptied
function L.group(parent, name)
	local g = parent:FindFirstChild(name)
	if g then
		g:Destroy()
	end
	g = Instance.new("Model")
	g.Name = name
	g.Parent = parent
	return g
end

return L
