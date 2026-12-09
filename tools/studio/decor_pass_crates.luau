-- Decor pass, crates room (template). Edit mode only. Rebuilds Décor.Decor_Pass.
-- Review fixes 2026-12-04 (rule 62): the guide and the room panel lie flat on
-- the player's left wall coming in (local +x here, "R"; world -z), read from
-- QuaisWorld. Along their span nothing stands on that wall: the timber posts
-- there start above the boards on stepped stone corbels (no plinth), their
-- lanterns move up above the boards (same light: rule 41), the bays keep only
-- their banner (raised clear of the boards) and the wall life moves to the
-- post after the span. Then run tools/studio/review_fix_clips.luau.
local ServerStorage = game:GetService("ServerStorage")
local room
for _, d in workspace:GetDescendants() do
	if d:IsA("Model") and d.Name:find("E04") then
		room = d
		break
	end
end
assert(room, "room not found")
local S = room.Structure
local decor = room:FindFirstChild("Décor")
local B = S.Sol.CFrame * CFrame.new(0, 0.5, 0) -- room frame: y=0 floor top
local H = 29.333 -- ceiling underside
local XW, ZF, ZB = 34, -40.5, 40 -- inner wall faces
local DOOR0, DOOR1 = -5.69, 8.31
local test = workspace:FindFirstChild("_DecorTest") or ServerStorage:FindFirstChild("_DecorTest") -- the mesh templates (ServerStorage since 2026-12-04: not seen in Play)
local rng = Random.new(1204)

local old = decor:FindFirstChild("Decor_Pass")
if old then
	-- the build before the review fixes is parked once; later builds are ours
	local pk = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
	if
		not old:GetAttribute("ReviewBuild")
		and pk
		and not pk:FindFirstChild("E04_DecorPass_before_review")
	then
		old.Name = "E04_DecorPass_before_review"
		old.Parent = pk
	else
		old:Destroy()
	end
end
local F = Instance.new("Folder")
F.Name = "Decor_Pass"
F:SetAttribute("ReviewBuild", "20261204")

-- the boards on wall R (the guide and the room panel, QuaisWorld): their span
-- along the wall (local z, 0.5 margin) and the top of the highest
local QW = require(game:GetService("ReplicatedStorage").Shared.Core.QuaisWorld)
local SPAN0, SPAN1, BOARD_TOP = math.huge, -math.huge, 0
for _, b in { QW.sign("caisses"), QW.guide("caisses") } do
	local c = B:PointToObjectSpace(Vector3.new(b.center.x, b.center.y, b.center.z))
	SPAN0 = math.min(SPAN0, c.Z - b.size.x / 2 - 0.5)
	SPAN1 = math.max(SPAN1, c.Z + b.size.x / 2 + 0.5)
	BOARD_TOP = math.max(BOARD_TOP, c.Y + b.size.y / 2)
end
local function onBoards(w, z, half) -- a piece on wall w around z (half width) in the span
	return w == "R" and z + half > SPAN0 and z - half < SPAN1
end
local CORBEL0 = BOARD_TOP + 0.12 -- a post over the boards starts here
local function sub(n)
	local f = Instance.new("Folder")
	f.Name = n
	f.Parent = F
	return f
end
local fWalls, fFrame, fCeil, fBays, fLife, fLights =
	sub("Walls"),
	sub("TimberFrame"),
	sub("Ceiling"),
	sub("WallBays"),
	sub("WallLife"),
	sub("Lanterns")

local WHITE = Color3.new(1, 1, 1)
local TURQ = Color3.fromRGB(46, 214, 200)
local WOOD = Color3.fromRGB(80, 55, 38)
local nParts, nMesh = 0, 0

local function part(parent, name, size, lcf, mat, mv, col)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = B * lcf
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = mat
	p.MaterialVariant = mv or ""
	p.Color = col or WHITE
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	nParts += 1
	return p
end
local function box(parent, name, x0, x1, y0, y1, z0, z1, mat, mv, col)
	return part(
		parent,
		name,
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		mat,
		mv,
		col
	)
end
local LIME = function(parent, name, x0, x1, y0, y1, z0, z1)
	return box(parent, name, x0, x1, y0, y1, z0, z1, Enum.Material.Limestone, "LimestoneBlockQuai")
end

-- mesh clone: pivot placed at lcf (room frame), optional per-axis scale
local function mesh(parent, name, lcf, scale, shadow)
	local src = test[name]:FindFirstChildWhichIsA("MeshPart")
	local m = src:Clone()
	-- the test copies carry a rotated PivotOffset: keep only its position (back face / top / bottom)
	local sv = scale and (typeof(scale) == "Vector3" and scale or Vector3.new(scale, scale, scale))
		or Vector3.one
	m.Size = src.Size * sv
	m.PivotOffset = CFrame.new(src.PivotOffset.Position * sv)
	m.Anchored = true
	m.CanCollide = false
	m.CanTouch = false
	m.CanQuery = false
	m.Color = WHITE
	m.CastShadow = shadow ~= false
	m:PivotTo(B * lcf)
	m.Parent = parent
	nMesh += 1
	return m
end
local function lamp(m, offset)
	local a = Instance.new("Attachment")
	a.Name = "LightPoint"
	a.Position = offset
	a.Parent = m
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 190, 110)
	l.Range = 18
	l.Brightness = 0.4
	l.Shadows = false
	l.Parent = a
end

-- wall frames: pivot on the surface, look into the wall, spin in the wall plane
local WALL = {
	L = function(a, y, off)
		return Vector3.new(-XW + off, y, a), Vector3.new(-1, 0, 0)
	end,
	R = function(a, y, off)
		return Vector3.new(XW - off, y, a), Vector3.new(1, 0, 0)
	end,
	B = function(a, y, off)
		return Vector3.new(a, y, ZB - off), Vector3.new(0, 0, 1)
	end,
	F = function(a, y, off)
		return Vector3.new(a, y, ZF + off), Vector3.new(0, 0, -1)
	end,
}
local function wallCF(w, a, y, off, rotDeg)
	local p, d = WALL[w](a, y, off or 0)
	return CFrame.lookAt(p, p + d) * CFrame.Angles(0, 0, math.rad(rotDeg or 0))
end
local function courseOff(y) -- distance of the visible surface from the wall at height y
	if y < 4 then
		return 0.6
	elseif y < 4.35 then
		return 0.8
	end
	return 0
end

-- 1. Floor and ceiling surfaces (originals kept in attributes)
for _, p in { S.Sol, S.Plafond } do
	if p:GetAttribute("DecorPassOrigMaterial") == nil then
		p:SetAttribute("DecorPassOrigMaterial", p.Material.Name)
		p:SetAttribute("DecorPassOrigVariant", p.MaterialVariant)
		p:SetAttribute("DecorPassOrigColor", p.Color)
	end
end
S.Sol.Material = Enum.Material.Pavement
S.Sol.MaterialVariant = "PavementQuaiSand"
S.Sol.Color = WHITE
S.Plafond.Material = Enum.Material.WoodPlanks
S.Plafond.MaterialVariant = "WoodPlanksQuaiDeck"
S.Plafond.Color = WHITE

-- 2. Walls: base course 4 high, turquoise cap line, frieze (indigo band + turquoise line)
-- each kind of piece goes a different depth into the wall/floor/ceiling, so no two faces share a plane (rule 40)
local E = {
	course = 0.10,
	cap = 0.15,
	band = 0.20,
	line = 0.25,
	shaft = 0.30,
	plinth = 0.35,
	pcap = 0.40,
	pplinth = 0.45,
	post = 0.50,
}
-- run along a wall: from the wall face (embedded e) out to `out`, between a0 and a1, heights y0..y1
local function run(name, w, a0, a1, out, y0, y1, e, mat, mv, col)
	if w == "L" then
		return box(fWalls, name, -XW - e, -XW + out, y0, y1, a0, a1, mat, mv, col)
	elseif w == "R" then
		return box(fWalls, name, XW - out, XW + e, y0, y1, a0, a1, mat, mv, col)
	elseif w == "B" then
		return box(fWalls, name, a0, a1, y0, y1, ZB - out, ZB + e, mat, mv, col)
	else
		return box(fWalls, name, a0, a1, y0, y1, ZF - e, ZF + out, mat, mv, col)
	end
end
local LM, LV = Enum.Material.Limestone, "LimestoneBlockQuai"
local SP = Enum.Material.SmoothPlastic
local SL, SV = Enum.Material.Slate, "SlateTileQuaiIndigo"
-- base course (0.6 out, 4 high) and turquoise cap line (0.8 out)
for _, w in { "L", "R" } do
	run("BaseCourse_" .. w, w, ZF - E.course, ZB + E.course, 0.6, -E.course, 4, E.course, LM, LV)
	run("CapLine_" .. w, w, ZF - E.cap, ZB + E.cap, 0.8, 4, 4.3, E.cap, SP, "", TURQ)
	run("FriezeBand_" .. w, w, ZF - E.band, ZB + E.band, 0.35, 27.6, H + E.band, E.band, SL, SV)
	run("FriezeLine_" .. w, w, ZF - E.line, ZB + E.line, 0.5, 27.3, 27.6, E.line, SP, "", TURQ)
end
run("BaseCourse_B", "B", -XW + 0.6, XW - 0.6, 0.6, -E.course, 4, E.course, LM, LV)
run("CapLine_B", "B", -XW + 0.8, XW - 0.8, 0.8, 4, 4.3, E.cap, SP, "", TURQ)
run("FriezeBand_B", "B", -XW + 0.35, XW - 0.35, 0.35, 27.6, H + E.band, E.band, SL, SV)
run("FriezeLine_B", "B", -XW + 0.5, XW - 0.5, 0.5, 27.3, 27.6, E.line, SP, "", TURQ)
run("BaseCourse_F1", "F", -XW + 0.6, -6.0, 0.6, -E.course, 4, E.course, LM, LV)
run("BaseCourse_F2", "F", 8.6, XW - 0.6, 0.6, -E.course, 4, E.course, LM, LV)
run("CapLine_F1", "F", -XW + 0.8, -6.05, 0.8, 4, 4.3, E.cap, SP, "", TURQ)
run("CapLine_F2", "F", 8.65, XW - 0.8, 0.8, 4, 4.3, E.cap, SP, "", TURQ)
run("FriezeBand_F", "F", -XW + 0.35, XW - 0.35, 0.35, 27.6, H + E.band, E.band, SL, SV)
run("FriezeLine_F", "F", -XW + 0.5, XW - 0.5, 0.5, 27.3, 27.6, E.line, SP, "", TURQ)

-- pilasters (limestone): shaft, plinth, cap; corners and both sides of the doorway
local function corner(name, sx, sz) -- sx, sz: +-1, the corner's sides
	local zw = sz > 0 and ZB or ZF
	local function xs(a, b)
		return math.min(sx * a, sx * b), math.max(sx * a, sx * b)
	end
	local function zs(a, b)
		return math.min(zw - sz * a, zw - sz * b), math.max(zw - sz * a, zw - sz * b)
	end
	local x0, x1 = xs(XW + E.shaft, XW - 2.4)
	local z0, z1 = zs(-E.shaft, 2.4)
	LIME(fWalls, name .. "_Shaft", x0, x1, -E.shaft, H + E.shaft, z0, z1)
	x0, x1 = xs(XW + E.plinth, XW - 3.0)
	z0, z1 = zs(-E.plinth, 3.0)
	LIME(fWalls, name .. "_Plinth", x0, x1, -E.plinth, 4.6, z0, z1)
	x0, x1 = xs(XW + E.pcap, XW - 3.0)
	z0, z1 = zs(-E.pcap, 3.0)
	LIME(fWalls, name .. "_Cap", x0, x1, 26.4, 27.2, z0, z1)
end
corner("Pilaster_BL", -1, 1)
corner("Pilaster_BR", 1, 1)
corner("Pilaster_FL", -1, -1)
corner("Pilaster_FR", 1, -1)
-- doorway pilasters: their doorway-side faces step 0.1 apart, all inside the jamb (DOOR0 / DOOR1)
LIME(fWalls, "Pilaster_DoorL_Shaft", -8.3, -5.9, -E.shaft, H + E.shaft, ZF - E.shaft, ZF + 1.4)
LIME(fWalls, "Pilaster_DoorL_Plinth", -8.7, -5.8, -E.plinth, 4.6, ZF - E.plinth, ZF + 1.8)
LIME(fWalls, "Pilaster_DoorL_Cap", -8.7, -5.8, 26.4, 27.2, ZF - E.pcap, ZF + 1.8)
LIME(fWalls, "Pilaster_DoorR_Shaft", 8.5, 10.9, -E.shaft, H + E.shaft, ZF - E.shaft, ZF + 1.4)
LIME(fWalls, "Pilaster_DoorR_Plinth", 8.4, 11.3, -E.plinth, 4.6, ZF - E.plinth, ZF + 1.8)
LIME(fWalls, "Pilaster_DoorR_Cap", 8.4, 11.3, 26.4, 27.2, ZF - E.pcap, ZF + 1.8)

-- 3/4. Timber frames: plinth, post, curved knee brace, tie beam (CeilingBeam timbers)
local FRAMES = { -28, -14, 0, 14, 28 }
local TIE_TOP = H - 1.2 -- tie beams pass under the long purlins
local TIE_UNDER = TIE_TOP - 1.245
for _, z in FRAMES do
	for _, s in { -1, 1 } do
		local function bx(name, xa, xb, y0, y1, z0, z1, mat, mv, col)
			return box(
				fFrame,
				name,
				math.min(s * xa, s * xb),
				math.max(s * xa, s * xb),
				y0,
				y1,
				z0,
				z1,
				mat,
				mv,
				col
			)
		end
		if onBoards(s > 0 and "R" or "L", z, 1.3) then
			-- over the boards: two stepped stone corbels, then the post
			bx(
				"PostCorbel_Low",
				XW + 0.4,
				XW - 1.2,
				CORBEL0,
				CORBEL0 + 0.6,
				z - 0.7,
				z + 0.7,
				Enum.Material.Limestone,
				"LimestoneBlockQuai"
			)
			bx(
				"PostCorbel_High",
				XW + 0.45,
				XW - 1.75,
				CORBEL0 + 0.6,
				CORBEL0 + 1.3,
				z - 1.0,
				z + 1.0,
				Enum.Material.Limestone,
				"LimestoneBlockQuai"
			)
			bx(
				"Post",
				XW + E.post,
				32.45,
				CORBEL0 + 1.3,
				TIE_UNDER + 0.05,
				z - 0.8,
				z + 0.8,
				Enum.Material.Wood,
				"",
				WOOD
			)
		else
			bx(
				"PostPlinth",
				XW + E.pplinth,
				32.2,
				-E.pplinth,
				4.6,
				z - 1.3,
				z + 1.3,
				Enum.Material.Limestone,
				"LimestoneBlockQuai"
			)
			bx(
				"Post",
				XW + E.post,
				32.45,
				4.55,
				TIE_UNDER + 0.05,
				z - 0.8,
				z + 0.8,
				Enum.Material.Wood,
				"",
				WOOD
			)
		end
		-- quarter arc from the post face to the tie beam underside, 3 chords
		local R = 7
		local cx, cy = s * (32.45 - R), TIE_UNDER - R
		local depths = { 1.0, 0.8, 1.0 }
		for i = 1, 3 do
			local t0, t1 = math.rad((i - 1) * 30), math.rad(i * 30)
			local p0 = Vector3.new(cx + s * R * math.cos(t0), cy + R * math.sin(t0), z)
			local p1 = Vector3.new(cx + s * R * math.cos(t1), cy + R * math.sin(t1), z)
			local mid = (p0 + p1) / 2
			local dir = (p1 - p0).Unit
			local ang = math.atan2(dir.Y, dir.X)
			-- push the chord 0.45 outward so its inner face follows the arc
			local nrm = Vector3.new(s * math.cos((t0 + t1) / 2), math.sin((t0 + t1) / 2), 0)
			mid += nrm * 0.45
			part(
				fFrame,
				"KneeBrace",
				Vector3.new((p1 - p0).Magnitude + 0.45, 0.9, depths[i]),
				CFrame.new(mid) * CFrame.Angles(0, 0, ang),
				Enum.Material.Wood,
				"",
				WOOD
			)
		end
	end
	-- tie beam: 8 timbers across
	local n, span = 8, 67.8
	local len = span / n
	for i = 1, n do
		local x = -span / 2 + (i - 0.5) * len
		mesh(fFrame, "CeilingBeam", CFrame.new(x, TIE_TOP, z), Vector3.new(len / 8, 1, 1))
	end
end

-- ceiling purlins along the room, 10 timbers each, brackets at the wall ends
for _, x in { -12, 0, 12 } do
	local n, span = 10, 80.5
	local len = span / n
	for i = 1, n do
		local z = ZF + (i - 0.5) * len
		mesh(
			fCeil,
			"CeilingBeam",
			CFrame.new(x, H + 0.02, z) * CFrame.Angles(0, math.rad(90), 0),
			Vector3.new(len / 8, 1, 1)
		)
	end
	local under = H + 0.02 - 1.245
	mesh(fCeil, "BeamBracket", wallCF("B", x, under - 0.86, 0.5))
	mesh(fCeil, "BeamBracket", wallCF("F", x, under - 0.86, 0.5))
end

-- hanging lanterns over the play zone, from the centre purlin, between the frames
for _, z in { -7, 7, 21 } do
	local m = mesh(fLights, "HangingLantern", CFrame.new(0, H + 0.02 - 1.245 + 0.02, z))
	lamp(m, Vector3.new(0, -0.804, 0))
end

-- wall lanterns: on every post, both sides (same light), and two on the back wall
for _, z in FRAMES do
	for _, w in { "L", "R" } do
		-- over the boards the lantern goes up above them (same lamp, same light)
		local m = mesh(
			fLights,
			"WallLantern",
			wallCF(w, z, onBoards(w, z, 0.8) and CORBEL0 + 3.35 or 10.5, 1.55)
		)
		lamp(m, Vector3.new(0, -0.285, 0.145))
	end
end
for _, x in { -20, 20 } do
	local m = mesh(fLights, "WallLantern", wallCF("B", x, 17, 0))
	lamp(m, Vector3.new(0, -0.285, 0.145))
end

-- 5. one story group per bay: banner high, centrepiece below, lanterns on the posts either side
local BAYS = { -33.45, -21, -7, 7, 21, 33.2 }
local PIECES = {
	L = {
		"ShipWheel_Wall",
		"OarsCrossed",
		"FishingNet_Wall",
		"ShipWheel_Wall",
		"OarsCrossed",
		"FishingNet_Wall",
	},
	R = {
		"OarsCrossed",
		"FishingNet_Wall",
		"ShipWheel_Wall",
		"OarsCrossed",
		"FishingNet_Wall",
		"ShipWheel_Wall",
	},
}
for w, list in PIECES do
	for i, z in BAYS do
		if onBoards(w, z, 3) then
			mesh(fBays, "Banner_Wall", wallCF(w, z, 18.0, 0)) -- its foot clear of the boards' top
		else
			mesh(fBays, "Banner_Wall", wallCF(w, z, 17.5, 0))
			mesh(fBays, list[i], wallCF(w, z, 9.5, 0))
		end
	end
end
for _, x in { -27, 27 } do
	mesh(fBays, "Banner_Wall", wallCF("B", x, 17.5, 0))
end

-- scatter "life": seeded clumps of three at corners, seams and the wall foot
local function wallLife(name, w, a, y, scale)
	local rot = rng:NextNumber(-45, 45)
	return mesh(
		fLife,
		name,
		wallCF(w, a, y, courseOff(y - 0.5)),
		scale or rng:NextNumber(0.9, 1.15),
		false
	)
end
local function floorLife(name, x, y, z, scale)
	return mesh(
		fLife,
		name,
		CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0),
		scale,
		false
	)
end
local function wallLifeRot(name, w, a, y, scale)
	local m = wallLife(name, w, a, y, scale)
	m:PivotTo(m:GetPivot() * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-40, 40))))
	return m
end
-- back-left corner, in the tide pool
wallLife("SeaweedTuft", "L", 35.6, 1.35)
wallLife("SeaweedTuft", "B", -27.2, 1.45)
floorLife("CoralClump", -29.3, 0.17, 37.9, 1)
-- back-right corner, in the tide pool
floorLife("CoralClump", 29.5, 0.17, 37.6, 1.1)
wallLife("SeaweedTuft", "R", 35.4, 1.35)
wallLifeRot("BarnacleCluster_C", "R", 33.8, 6.0)
-- left wall seam beside the middle post
wallLifeRot("BarnacleCluster_A", "L", 2.4, 5.4)
wallLifeRot("BarnacleCluster_B", "L", 3.7, 6.7)
wallLifeRot("BarnacleCluster_C", "L", 2.2, 7.6, 0.8)
-- right wall seam beside a post (the first post after the boards' span)
wallLifeRot("BarnacleCluster_A", "R", 2.4, 5.5)
wallLifeRot("BarnacleCluster_C", "R", 3.3, 6.8)
wallLife("SeaweedTuft", "R", 3.0, 1.45, 0.9)
-- entrance-left corner
floorLife("CoralClump", -31.6, 0, -35.4, 0.9)
floorLife("ShellCluster", -30.0, 0, -37.0, 1.4)
wallLifeRot("BarnacleCluster_B", "L", -35.0, 5.6)
-- entrance-right corner
floorLife("ShellCluster", 30.4, 0, -36.8, 1.3)
floorLife("ShellCluster", 31.7, 0, -35.0, 1.5)
wallLife("SeaweedTuft", "R", -35.8, 1.35)
-- left wall foot by a post
floorLife("ShellCluster", -32.3, 0, 16.3, 1.35)
floorLife("ShellCluster", -31.6, 0, 17.6, 1.25)
wallLifeRot("BarnacleCluster_A", "L", 16.4, 5.4)

-- park what this pass replaces (old ribs, glass, and the old frame now hidden above the ceiling)
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
local pf = parked:FindFirstChild("E04_DecorPass_replaced")
if not pf then
	pf = Instance.new("Folder")
	pf.Name = "E04_DecorPass_replaced"
	pf.Parent = parked
end
local REPL = {
	["Nervure du quai"] = true,
	["Verre ambré"] = true,
	["Aisselier"] = true,
	["Entrait de charpente"] = true,
}
local nParked = 0
for _, c in decor:GetChildren() do
	if REPL[c.Name] then
		c:SetAttribute("ParkedFrom", c:GetFullName())
		c.Parent = pf
		nParked += 1
	end
end

F.Parent = decor
return ("parts=%d meshes=%d parked=%d"):format(nParts, nMesh, nParked)
