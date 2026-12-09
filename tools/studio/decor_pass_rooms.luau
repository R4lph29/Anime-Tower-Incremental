-- Decor pass, the other zone 1 rooms, from the crates-room template
-- (tools/studio/decor_pass_crates.luau). Edit mode only. ModuleScript: put it
-- in ServerStorage as "DecorPassBuilder", then from the command bar / MCP:
--   require(game.ServerStorage.DecorPassBuilder:Clone()).build("E01")
-- (or .build(key, cfg) with a room table of the same shape as ROOMS.E01)
-- Rebuilds <room>.Décor.Decor_Pass (our own folder only) and parks what it
-- replaces in ServerStorage.Zone1_Parked_Decor.<room>_DecorPass_replaced.
-- Room frame: Sol top centre, +z towards the back wall, the doorway on -z (F).
local ServerStorage = game:GetService("ServerStorage")

local WHITE = Color3.new(1, 1, 1)
local TURQ = Color3.fromRGB(46, 214, 200)
local WOOD = Color3.fromRGB(80, 55, 38)
local LM, LV = Enum.Material.Limestone, "LimestoneBlockQuai"
local SP = Enum.Material.SmoothPlastic
local SL, SV = Enum.Material.Slate, "SlateTileQuaiIndigo"
local WD = Enum.Material.Wood
-- each kind of piece goes a different depth into its wall/floor/ceiling (rule 40)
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
local REPL = {
	["Nervure du quai"] = true,
	["Verre ambré"] = true,
	["Verre ambré haut"] = true,
	["Aisselier"] = true,
	["Entrait de charpente"] = true,
}

-- per room: inner faces (XW, ZF, ZB), ceiling underside H, doorway on F
-- (x0..x1, its lintel bottom), keep-out boxes {x0,x1,y0,y1,z0,z1} around the
-- interactables, and the room's own mix (5b)
local ROOMS = {}

-- the Ledger's workshop (registre): small, its walls already full of
-- furniture (Mobilier): tie beams on brackets, purlins, two lanterns, wheel
-- and oars over the seized boat, a net under the pulley; life on the door
-- pilasters only
ROOMS.E01 = {
	XW = 15,
	ZF = -16,
	ZB = 15.5,
	H = 18,
	door = { -5.69, 8.31 },
	lintel = 16,
	keep = {
		{ -15.2, -9.4, 8.7, 14.5, 11.4, 17 },
		{ -14.3, -8.3, 10.9, 16.9, 0.4, 6.4 }, -- lantern, pulley
		{ -9.5, -6.7, 0, 6, -15, -12.2 },
		{ 9.3, 12.1, 0, 6, -15.6, -12.8 }, -- mooring posts
		{ -15, -12.4, 1.5, 14.1, -15.3, -3.1 },
		{ 9.3, 15, 0, 5, 0.2, 5.2 },
		{ 8.5, 15, 0, 10, 5.2, 11.4 }, -- fresco, crates
		{ 5, 15, 0, 6, -16, -3.2 },
		{ 10.1, 15, 8.7, 14.5, 10.6, 16.4 }, -- seized boat, lantern
		{ -15, -10.7, 0, 4.2, -5.4, -1.2 },
		{ 9.8, 15, 0, 5.2, -4.1, 1.1 },
		{ -14.6, -9.4, 0, 5.2, 9.9, 15.1 }, -- barrels
		{ -15, -6, 0, 8.5, -1, 9.6 },
		{ 13, 15, 6, 14.5, -6, 2.5 }, -- winch, emblem
		{ -14.8, -5.8, 6.5, 11.5, -16, -14.5 },
		{ -9.4, 10.6, 3.3, 13.3, 12.8, 15.5 }, -- guide, room panel
	},
	frames = {},
	R = 4,
	ties = { -9, -1, 7 },
	purlins = { -8, 0, 8 },
	hanging = { { 0, -5 }, { 0, 3 } },
	wallLanterns = {},
	bays = { { "R", -10, "wheel_oars", 10.5 }, { "L", 8.3, "net", 11.5 } },
	pilasters = {},
	corners = {},
	life = {
		{ "pil", "F", 9.7 },
		{ "pil", "F", -7.1 },
		{ "pil", "R", 14.3 },
		{ "course", "R", -1.2 },
	},
	floorLife = { { "ShellCluster", 6.5, -14.2, 1.3 }, { "ShellCluster", -4.5, -14.6, 1.4 } },
}

-- the Smugglers' Den (chest room, QuaisWorldLayout "den"): a low vaulted
-- cellar: two arched frames (R 5.5), nets, barrels and crates stashed in two
-- corners (clones of the Ledger's own props), one banner
ROOMS.E02 = {
	XW = 25,
	ZF = -25.25,
	ZB = 24.75,
	H = 18,
	door = { -5.69, 8.31 },
	lintel = 16,
	keep = {
		{ -25, -21, 0, 9.5, -23.6, -12.8 },
		{ -25, -21, 2.5, 14, -9.6, 11.2 }, -- guide, room panel
		{ -17, 17, 0, 17, -17, 17 }, -- strike square, chest, both pages
		{ 17, 25, 0, 4, -9.5, 1.8 },
		{ 18.5, 25, 0, 10.5, 4.6, 15.8 }, -- boat, fresco
		{ -5, 5, 5.5, 15, 22.5, 24.75 },
		{ -14.6, -11.9, 9.5, 10.6, 23.5, 24.75 }, -- medallion, foam strips
	},
	frames = { { -11.2, { "L", "R" } }, { 18, { "L", "R" } } },
	R = 5.5,
	purlins = { -12.5, 0, 12.5 },
	hanging = { { 0, -9 }, { 0, 9 } },
	wallLanterns = {
		{ "B", -12, 8 },
		{ "B", 12, 8 },
		{ "L", 14.5, 9 },
		{ "R", 3.2, 9 },
		{ "F", -10.5, 9 },
		{ "F", 13, 9 },
	},
	bays = {
		{ "B", -18.6, "net", 8.6 },
		{ "B", 17, "banner", 9.8 },
		{ "R", -18, "wheel_oars", 9 },
		{ "R", -4, "net", 10 },
		{ "F", -15, "oars", 9.5 },
		{ "F", 18, "net", 10 },
	},
	pilasters = { { "B", -9 }, { "B", 9 } },
	corners = { BR = true },
	life = {
		{ "course", "B", -6.5 },
		{ "weed", "R", -14 },
		{ "pil", "L", -11.2 },
		{ "pil", "R", 18 },
		{ "course", "F", -18 },
		{ "weed", "F", 11.5 },
		{ "pil", "B", 9 },
	},
	barrels = {
		{ "Quais_Tonneau", -22, 22.2, 30 },
		{ "Quais_Caisse", -18.6, 22, -8 },
		{ "Quais_Tonneau", -21.8, 13.6, -12 },
		{ "Quais_Tonneau", 21.6, -21.6, 15 },
		{ "Quais_Caisse", 17.6, -22.2, 6 },
	},
	floorLife = { { "ShellCluster", -16, 19.8, 1.4 }, { "ShellCluster", 14.6, -22.8, 1.3 } },
}

-- the skill tree (QuaisWorldLayout "arbre"): an open pier: posts along the
-- walls, mooring posts and sagging ropes either side of the plates
-- (M.pierPosts), nets and oars, sea life, one banner
ROOMS.E05 = {
	XW = 25,
	ZF = -33.25,
	ZB = 32.75,
	H = 18,
	door = { -5.69, 8.31 },
	lintel = 16,
	keep = {
		{ -25, -21, 0, 9.5, -31.6, -20.8 },
		{ 21, 25, 2.5, 14, -25.6, -4.8 }, -- guide, room panel
		{ -17.5, 17.5, 0, 2, -25, 26.5 }, -- the plates
		{ -22, -11.5, 0, 10.5, 30.5, 32.75 },
		{ -5, 5, 5.5, 15, 30.5, 32.75 }, -- fresco, medallion
		{ 12, 15, 8.5, 9.5, 31.5, 32.75 },
		{ 15.5, 18, 0, 3.5, 30.5, 32.75 }, -- foam strips, pulley
	},
	frames = { { -16, { "L" } }, { 0, { "L", "R" } }, { 16, { "L", "R" } } },
	R = 4.5,
	purlins = { -12.5, 0, 12.5 },
	hanging = { { 0, -8 }, { 0, 8 }, { 0, 24 } },
	wallLanterns = "posts",
	postLanternY = 10,
	bays = {
		{ "L", -8, "net", 8.5 },
		{ "L", 8, "wheel_oars", 9 },
		{ "L", 24, "banner", 9.8 },
		{ "R", 8, "net", 8.5 },
		{ "R", 24, "oars", 9 },
		{ "B", 8, "net", 10 },
		{ "B", -8, "oars", 10 },
		{ "F", -15, "net", 10 },
		{ "F", 17, "wheel", 10 },
	},
	pilasters = {},
	corners = { BL = true, BR = true, FR = true },
	life = {
		{ "course", "L", -3.5 },
		{ "weed", "L", 3 },
		{ "course", "R", 3.2 },
		{ "weed", "R", 19.5 },
		{ "pil", "L", -16 },
		{ "pil", "R", 16 },
		{ "course", "F", 12.5 },
	},
	floorLife = {
		{ "CoralClump", -22.5, 4.2, 1 },
		{ "ShellCluster", -22.6, 6.4, 1.35 },
		{ "ShellCluster", 22.4, 12.5, 1.4 },
		{ "ShellCluster", 21.6, -2.6, 1.3 },
	},
	pier = { x = 20.5, zs = { -18, -6, 6, 18 }, sag = 1.1 },
}

-- the titles: a lighthouse room: corner squinches round the box into an
-- octagon, radial beams and a ring over the roll circle, lanterns on long
-- chains, bigger story groups (1.5x) for the 44-stud walls
ROOMS.E07 = {
	XW = 34,
	ZF = -29.25,
	ZB = 28.75,
	H = 44,
	door = { 10.31, 24.31 },
	lintel = 16,
	keep = {
		{ 30, 34, 0, 9, -28, -16.5 },
		{ 30, 34, 1.5, 13, -10.5, 10.5 },
		{ -15.5, 15.5, 1, 19, 26.5, 28.75 }, -- guide, panel, index
		{ 20.5, 30.5, 11.5, 22, 26.5, 28.75 },
		{ -34, -31, 0.5, 12.5, -8.5, 8.5 },
		{ -34, -24, 0, 8, 13.5, 23.5 }, -- medallion, upgrades, Robux spot
		{ -9, 9, 0, 1, -9.5, 9 },
		{ 28, 34, 0, 10.5, 13, 24 },
		{ -34, -28.5, 0, 5.5, -27, -14 }, -- roll circle, fresco, ship
	},
	frames = {},
	R = 7,
	purlins = {},
	radial = { cx = 0, cz = -0.25, r = 22, n = 8 },
	squinch = 11,
	bayScale = 1.5,
	hanging = {
		{ 0, -0.25, 14 },
		{ 15.5, -0.25, 18 },
		{ -15.5, -0.25, 18 },
		{ 0, -15.75, 18 },
		{ 0, 15.25, 18 },
	},
	wallLanterns = {
		{ "L", -12, 10.5 },
		{ "L", 12, 10.5 },
		{ "R", -14.6, 10.5 },
		{ "R", 24.8, 10.5 },
		{ "B", -20, 10.5 },
		{ "B", 20, 9 },
		{ "F", -14, 10.5 },
		{ "F", 4, 10.5 },
	},
	bays = {
		{ "L", -20, "banner", 22 },
		{ "L", 0, "wheel_oars", 20 },
		{ "L", 20, "net", 20 },
		{ "R", -20, "net", 20 },
		{ "R", 0, "banner", 22 },
		{ "R", 18.5, "wheel", 20 },
		{ "B", -26, "oars", 12 },
		{ "B", 0, "banner", 26 },
		{ "F", -21.5, "net", 12 },
		{ "F", 0, "banner", 22 },
	},
	pilasters = {
		{ "L", -10 },
		{ "L", 10 },
		{ "R", -12.2 },
		{ "R", 11.8 },
		{ "B", -17.5 },
		{ "B", 17.5 },
		{ "F", -10 },
	},
	corners = { BL = true, BR = true, FL = true },
	life = {
		{ "pil", "L", -10 },
		{ "pil", "L", 10 },
		{ "pil", "R", -12.2 },
		{ "pil", "B", -17.5 },
		{ "weed", "B", -24 },
		{ "course", "B", 23 },
		{ "course", "F", 0 },
		{ "pil", "F", -10 },
		{ "course", "F", -21 },
		{ "course", "L", 24.6 },
	},
	floorLife = {
		{ "ShellCluster", -14.5, -26.6, 1.35 },
		{ "ShellCluster", 3, -26.8, 1.3 },
		{ "CoralClump", -20.5, 25.6, 1 },
		{ "ShellCluster", -22.6, 26.2, 1.4 },
	},
}

-- the rebirth room: small and tall, quiet: one high frame, two banners, a
-- wheel and oars, two lanterns on chains
ROOMS.E06b = {
	XW = 12,
	ZF = -10.5,
	ZB = 9.5,
	H = 44,
	door = { -7, 7 },
	lintel = 16,
	noFrontCorners = true, -- its front wall is the arena's back wall, 5 studs each side of the doorway
	keep = { { -11, 11, 1.5, 13, 6.5, 9.5 }, { -6, 6, 0, 1, -7, 5 } }, -- rebirth panel, circle
	frames = { { 0, { "L", "R" } } },
	R = 5,
	purlins = { 0 },
	bayScale = 1.4,
	hanging = { { 0, -4.5, 20 }, { 0, 4.5, 20 } },
	wallLanterns = "posts",
	postLanternY = 10,
	bays = {
		{ "L", -4.5, "banner", 22 },
		{ "R", 4.5, "banner", 22 },
		{ "L", 3.9, "wheel", 15.5, 1 },
		{ "R", -4.8, "oars", 12, 1 },
	},
	pilasters = {},
	corners = { BL = true, BR = true },
	life = {
		{ "course", "L", -7.5 },
		{ "course", "R", 7.8 },
		{ "pil", "L", 0 },
		{ "pil", "F", 8.4 },
	},
	floorLife = {},
}

-- the boss arena: a harbour hall: decor only on the walls, the ceiling and
-- the edges; the fight floor keeps its material and nothing stands over it
-- (the keep-out box over the floor drops any bay or life piece in it)
ROOMS.E06 = {
	XW = 44,
	ZF = -44.25,
	ZB = 43.75,
	H = 80,
	door = { -5.69, 8.31 },
	lintel = 16,
	backDoor = { -19, -5 }, -- the rebirth room's doorway
	keepFloor = true,
	keep = {
		{ -44, -39.5, 0, 9.5, -44, -31.5 },
		{ -19.5, -4.5, 0, 17, 38, 43.75 },
		{ 18.5, 29.5, 0, 10.5, 40.5, 43.75 }, -- guide, rebirth door, fresco
		{ -39.5, -26.5, 0, 5.5, 37, 43.75 },
		{ -4.6, 4.6, 18, 27.2, 41.5, 43.75 },
		{ 11.8, 15, 20, 22, 41.5, 43.75 }, -- ship, medallion, foam
		{ -38, 38, 0, 60, -38, 38 }, -- the fight floor and the air over it
	},
	frames = {
		{ -30, { "L", "R" } },
		{ -15, { "L", "R" } },
		{ 0, { "L", "R" } },
		{ 15, { "L", "R" } },
		{ 30, { "L", "R" } },
	},
	R = 9,
	purlins = { -22, 0, 22 },
	beamLen = 15, -- longer beam pieces: the mesh budget
	bayScale = 1.8,
	hanging = { { -16, -22.5 }, { 16, -22.5 }, { -16, 22.5 }, { 16, 22.5 } },
	hangDrop = 40,
	wallLanterns = "posts",
	postLanternY = 12,
	bays = {
		{ "L", -36.5, "net", 14 },
		{ "L", -22.5, "banner", 28 },
		{ "L", -7.5, "wheel_oars", 13 },
		{ "L", 7.5, "net", 12 },
		{ "L", 22.5, "banner", 28 },
		{ "L", 36.2, "oars", 12 },
		{ "R", -36.5, "oars", 12 },
		{ "R", -22.5, "net", 12 },
		{ "R", -7.5, "banner", 28 },
		{ "R", 7.5, "wheel_oars", 13 },
		{ "R", 22.5, "net", 12 },
		{ "R", 36.2, "banner", 28 },
		{ "B", 0, "wheel", 34.5, 2.5 },
		{ "B", -26, "banner", 28 },
		{ "B", 35.5, "net", 15 },
		{ "F", -34, "net", 12 },
		{ "F", -15, "banner", 28 },
		{ "F", 17, "net", 12 },
		{ "F", 36, "oars", 12 },
	},
	pilasters = { { "B", -31.5 }, { "B", 17 }, { "F", -24 }, { "F", 26 } },
	corners = {},
	life = {
		{ "pil", "L", 42.55 },
		{ "pil", "R", 42.55 },
		{ "pil", "R", -43.05 },
		{ "pil", "L", -15 },
		{ "pil", "R", 15 },
		{ "course", "L", -26 },
		{ "course", "L", 11 },
		{ "weed", "L", 33 },
		{ "course", "R", -11 },
		{ "course", "R", 26 },
		{ "weed", "R", -33 },
		{ "course", "B", 33 },
		{ "pil", "B", 17 },
		{ "pil", "F", -24 },
		{ "course", "F", 16 },
		{ "weed", "F", -31 },
	},
	floorLife = {},
}

local M = {}
M.ROOMS = ROOMS

function M.build(key, cfg)
	local C = cfg or ROOMS[key]
	assert(C, "no config " .. key)
	local room
	for _, r in workspace["Piece carree"].Zone_01_Arlong.Salles:GetChildren() do
		if r.Name:sub(1, #key + 3) == key .. " - " then
			room = r
		end
	end
	assert(room, "room not found")
	local S = room.Structure
	local decor = room:FindFirstChild("Décor")
	local B = S.Sol.CFrame * CFrame.new(0, S.Sol.Size.Y / 2, 0)
	local XW, ZF, ZB, H = C.XW, C.ZF, C.ZB, C.H
	local test = workspace:FindFirstChild("_DecorTest")
		or ServerStorage:FindFirstChild("_DecorTest") -- the mesh templates (ServerStorage since 2026-12-04)
	local rng = Random.new(1204 + #key * 7 + math.floor(XW))
	local log = {}

	local old = decor:FindFirstChild("Decor_Pass")
	if old then
		old:Destroy()
	end -- our own folder only
	local F = Instance.new("Folder")
	F.Name = "Decor_Pass"
	local function sub(n)
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = F
		return f
	end
	local fWalls, fFrame, fCeil, fBays, fLife, fLights, fProps =
		sub("Walls"),
		sub("TimberFrame"),
		sub("Ceiling"),
		sub("WallBays"),
		sub("WallLife"),
		sub("Lanterns"),
		sub("Props")
	local nParts, nMesh = 0, 0

	-- keep-outs: local AABB of a part against the interactables' boxes
	local function aabb(lcf, size)
		local h = size / 2
		local r = lcf.Rotation
		local ex = Vector3.new(
			math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
			math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
			math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
		)
		return lcf.Position - ex, lcf.Position + ex
	end
	local function blocked(lo, hi)
		for _, k in C.keep do
			if
				lo.X < k[2]
				and hi.X > k[1]
				and lo.Y < k[4]
				and hi.Y > k[3]
				and lo.Z < k[6]
				and hi.Z > k[5]
			then
				return true
			end
		end
		return false
	end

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
		if parent ~= fWalls and blocked(aabb(lcf, size)) then
			table.insert(log, "part in keep-out: " .. name)
		end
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
	local function LIME(parent, name, x0, x1, y0, y1, z0, z1)
		return box(parent, name, x0, x1, y0, y1, z0, z1, LM, LV)
	end

	-- mesh clone from _DecorTest: pivot at lcf (room frame); dropped if it
	-- lands in a keep-out (unless force)
	local function mesh(parent, name, lcf, scale, shadow, force)
		local src = test[name]:FindFirstChildWhichIsA("MeshPart")
		local m = src:Clone()
		local sv = scale
				and (typeof(scale) == "Vector3" and scale or Vector3.new(scale, scale, scale))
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
		if not force and blocked(aabb(B:ToObjectSpace(m.CFrame), m.Size)) then
			table.insert(log, ("skipped %s (keep-out)"):format(name))
			m:Destroy()
			return nil
		end
		m.Parent = parent
		nMesh += 1
		return m
	end
	local function lamp(m, offset)
		if not m then
			return
		end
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

	-- 1. floor and ceiling surfaces (originals kept in attributes)
	for _, p in { S.Sol, S.Plafond } do
		if p:GetAttribute("DecorPassOrigMaterial") == nil then
			p:SetAttribute("DecorPassOrigMaterial", p.Material.Name)
			p:SetAttribute("DecorPassOrigVariant", p.MaterialVariant)
			p:SetAttribute("DecorPassOrigColor", p.Color)
		end
	end
	if not C.keepFloor then
		S.Sol.Material = Enum.Material.Pavement
		S.Sol.MaterialVariant = "PavementQuaiSand"
		S.Sol.Color = WHITE
	end
	S.Plafond.Material = Enum.Material.WoodPlanks
	S.Plafond.MaterialVariant = "WoodPlanksQuaiDeck"
	S.Plafond.Color = WHITE

	-- 2. walls: base course, turquoise cap line, frieze (indigo band + turquoise line)
	-- the frieze line 2 under the ceiling; if that is the lintel's underside
	-- (a low room), 0.1 under it, so no two faces share that plane (rule 40)
	local lineY0 = H - 2.0
	if math.abs(lineY0 - C.lintel) < 0.1 then
		lineY0 = C.lintel - 0.1
	end
	local lineY1, bandY0 = lineY0 + 0.3, lineY0 + 0.3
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
	-- a wall's runs between its openings (a0..a1 minus the gaps); `inset` keeps
	-- the ends off the jambs, a little more for each kind
	local function spans(w, a0, a1, inset)
		local gaps = {}
		if w == "F" and C.door then
			table.insert(gaps, C.door)
		end
		if w == "B" and C.backDoor then
			table.insert(gaps, C.backDoor)
		end
		local out, s = {}, a0
		table.sort(gaps, function(p, q)
			return p[1] < q[1]
		end)
		for _, g in gaps do
			if g[1] - inset > s then
				table.insert(out, { s, g[1] - inset })
			end
			s = g[2] + inset
		end
		if a1 > s then
			table.insert(out, { s, a1 })
		end
		return out
	end
	local function course(w, a0, a1)
		for i, s in spans(w, a0 + 0.0, a1, 0.31) do
			run("BaseCourse_" .. w .. i, w, s[1], s[2], 0.6, -E.course, 4, E.course, LM, LV)
		end
		for i, s in spans(w, a0 + 0.2, a1 - 0.2, 0.36) do
			run("CapLine_" .. w .. i, w, s[1], s[2], 0.8, 4, 4.3, E.cap, SP, "", TURQ)
		end
	end
	local function frieze(w, a0, a1)
		-- one run: over a doorway the lintel carries it (in a low room the
		-- line passes 0.1 under the lintel, a trim over the opening)
		run("FriezeBand_" .. w, w, a0, a1, 0.35, bandY0, H + E.band, E.band, SL, SV)
		run("FriezeLine_" .. w, w, a0 + 0.15, a1 - 0.15, 0.5, lineY0, lineY1, E.line, SP, "", TURQ)
	end
	for _, w in { "L", "R" } do
		course(w, ZF - E.course, ZB + E.course)
		frieze(w, ZF - E.band, ZB + E.band)
	end
	course("B", -XW + 0.6, XW - 0.6)
	frieze("B", -XW + 0.35, XW - 0.35)
	course("F", -XW + 0.6, XW - 0.6)
	frieze("F", -XW + 0.35, XW - 0.35)

	-- pilasters (limestone): shaft, plinth, cap
	local capY0 = math.min(H - 2.9, lineY0 - 0.9)
	local capY1 = capY0 + 0.8
	local pilFaces = {} -- for the wall life: { w, a, off }
	local function corner(name, sx, sz)
		local zw = sz > 0 and ZB or ZF
		local function xs(a, b)
			return math.min(sx * a, sx * b), math.max(sx * a, sx * b)
		end
		local function zs(a, b)
			return math.min(zw - sz * a, zw - sz * b), math.max(zw - sz * a, zw - sz * b)
		end
		local x0, x1 = xs(XW + E.shaft, XW - 2.4)
		local z0, z1 = zs(-E.shaft, 2.4)
		LIME(fWalls, name .. "_Shaft", x0, x1, -E.shaft + 0.05, H + E.shaft, z0, z1)
		x0, x1 = xs(XW + E.plinth, XW - 3.0)
		z0, z1 = zs(-E.plinth, 3.0)
		LIME(fWalls, name .. "_Plinth", x0, x1, -E.plinth, 4.6, z0, z1)
		x0, x1 = xs(XW + E.pcap, XW - 3.0)
		z0, z1 = zs(-E.pcap, 3.0)
		LIME(fWalls, name .. "_Cap", x0, x1, capY0, capY1, z0, z1)
	end
	corner("Pilaster_BL", -1, 1)
	corner("Pilaster_BR", 1, 1)
	if not C.noFrontCorners then
		corner("Pilaster_FL", -1, -1)
		corner("Pilaster_FR", 1, -1)
	end
	-- a flat pilaster on a wall at `a`: shaft 2.4 wide, 1.4 out
	local function pilaster(name, w, a, shaftHalf, out)
		shaftHalf, out = shaftHalf or 1.2, out or 1.4
		run(
			name .. "_Shaft",
			w,
			a - shaftHalf,
			a + shaftHalf,
			out,
			-E.shaft + 0.05,
			H + E.shaft,
			E.shaft,
			LM,
			LV
		)
		run(
			name .. "_Plinth",
			w,
			a - shaftHalf - 0.3,
			a + shaftHalf + 0.3,
			out + 0.4,
			-E.plinth,
			4.6,
			E.plinth,
			LM,
			LV
		)
		run(
			name .. "_Cap",
			w,
			a - shaftHalf - 0.3,
			a + shaftHalf + 0.3,
			out + 0.4,
			capY0,
			capY1,
			E.pcap,
			LM,
			LV
		)
		table.insert(pilFaces, { w, a, out, out + 0.4 })
	end
	-- doorway pilasters, inside the jambs (template offsets)
	local function doorPilasters(w, d)
		local D0, D1 = d[1], d[2]
		run(
			"Pilaster_DoorL_Shaft",
			w,
			D0 - 2.61,
			D0 - 0.21,
			1.4,
			-E.shaft + 0.05,
			H + E.shaft,
			E.shaft,
			LM,
			LV
		)
		run("Pilaster_DoorL_Plinth", w, D0 - 3.01, D0 - 0.11, 1.8, -E.plinth, 4.6, E.plinth, LM, LV)
		run("Pilaster_DoorL_Cap", w, D0 - 3.01, D0 - 0.11, 1.8, capY0, capY1, E.pcap, LM, LV)
		run(
			"Pilaster_DoorR_Shaft",
			w,
			D1 + 0.19,
			D1 + 2.59,
			1.4,
			-E.shaft + 0.05,
			H + E.shaft,
			E.shaft,
			LM,
			LV
		)
		run("Pilaster_DoorR_Plinth", w, D1 + 0.09, D1 + 2.99, 1.8, -E.plinth, 4.6, E.plinth, LM, LV)
		run("Pilaster_DoorR_Cap", w, D1 + 0.09, D1 + 2.99, 1.8, capY0, capY1, E.pcap, LM, LV)
		table.insert(pilFaces, { w, D0 - 1.41, 1.4, 1.8 })
		table.insert(pilFaces, { w, D1 + 1.39, 1.4, 1.8 })
	end
	if C.door then
		doorPilasters("F", C.door)
	end
	if C.backDoor then
		doorPilasters("B", C.backDoor)
	end
	for i, p in C.pilasters do
		pilaster("Pilaster_" .. p[1] .. i, p[1], p[2])
	end
	-- corner pilaster faces on the side walls
	for _, c in
		{
			{ "L", ZB - 1.2, "BL" },
			{ "R", ZB - 1.2, "BR" },
			{ "L", ZF + 1.2, "FL" },
			{ "R", ZF + 1.2, "FR" },
		}
	do
		table.insert(pilFaces, { c[1], c[2], 2.4, 3.0, c[3] })
	end

	-- 3/4. timber frames: plinth, post, curved knee brace, tie beam
	local TIE_TOP = H - 1.2
	local TIE_UNDER = TIE_TOP - 1.245
	local function tie(z, x0, x1, rotY)
		local span = x1 - x0
		local n = math.max(1, math.ceil(span / (C.beamLen or 8.6)))
		local len = span / n
		for i = 1, n do
			local x = x0 + (i - 0.5) * len
			mesh(
				fFrame,
				"CeilingBeam",
				CFrame.new(x, TIE_TOP, z),
				Vector3.new(len / 8, 1, 1),
				true,
				true
			)
		end
	end
	local postLanterns = {}
	for _, fr in C.frames do
		local z = fr[1]
		for _, side in fr[2] do
			local s = side == "L" and -1 or 1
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
			bx("PostPlinth", XW + E.pplinth, XW - 1.8, -E.pplinth, 4.6, z - 1.3, z + 1.3, LM, LV)
			bx(
				"Post",
				XW + E.post,
				XW - 1.55,
				4.55,
				TIE_UNDER + 0.05,
				z - 0.8,
				z + 0.8,
				WD,
				"",
				WOOD
			)
			table.insert(pilFaces, { side, z, 1.55, 1.8, "post" })
			table.insert(postLanterns, { side, z })
			local R = C.R
			local cx, cy = s * (XW - 1.55 - R), TIE_UNDER - R
			local depths = { 1.0, 0.8, 1.0 }
			for i = 1, 3 do
				local t0, t1 = math.rad((i - 1) * 30), math.rad(i * 30)
				local p0 = Vector3.new(cx + s * R * math.cos(t0), cy + R * math.sin(t0), z)
				local p1 = Vector3.new(cx + s * R * math.cos(t1), cy + R * math.sin(t1), z)
				local mid = (p0 + p1) / 2
				local dir = (p1 - p0).Unit
				local ang = math.atan2(dir.Y, dir.X)
				mid += Vector3.new(s * math.cos((t0 + t1) / 2), math.sin((t0 + t1) / 2), 0) * 0.45
				part(
					fFrame,
					"KneeBrace",
					Vector3.new((p1 - p0).Magnitude + 0.45, 0.9, depths[i]),
					CFrame.new(mid) * CFrame.Angles(0, 0, ang),
					WD,
					"",
					WOOD
				)
			end
		end
		tie(z, -XW + 0.1, XW - 0.1)
	end
	-- tie beams with no posts: bracketed on the side walls
	for _, z in C.ties or {} do
		tie(z, -XW + 0.1, XW - 0.1)
		mesh(fCeil, "BeamBracket", wallCF("L", z, TIE_UNDER - 0.86, 0), nil, true, true)
		mesh(fCeil, "BeamBracket", wallCF("R", z, TIE_UNDER - 0.86, 0), nil, true, true)
	end
	-- corner squinches: a tie beam across each corner, a bracket at each end
	if C.squinch then
		local d = C.squinch
		for _, c in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } do
			local zw = c[2] > 0 and ZB or ZF
			local pa = Vector3.new(c[1] * XW, TIE_TOP, zw - c[2] * d)
			local pb = Vector3.new(c[1] * (XW - d), TIE_TOP, zw)
			local mid = (pa + pb) / 2
			local len = (pb - pa).Magnitude
			local n = math.ceil(len / (C.beamLen or 8.6))
			local dir = (pb - pa).Unit
			local yaw = math.atan2(-dir.Z, dir.X)
			for i = 1, n do
				local p = pa + dir * ((i - 0.5) * len / n)
				mesh(
					fFrame,
					"CeilingBeam",
					CFrame.new(p) * CFrame.Angles(0, yaw, 0),
					Vector3.new(len / n / 8, 1, 1),
					true,
					true
				)
			end
			mesh(
				fCeil,
				"BeamBracket",
				wallCF(c[1] < 0 and "L" or "R", zw - c[2] * (d - 1.2), TIE_UNDER - 0.86, 0),
				nil,
				true,
				true
			)
			mesh(
				fCeil,
				"BeamBracket",
				wallCF(c[2] > 0 and "B" or "F", c[1] * (XW - d + 1.2), TIE_UNDER - 0.86, 0),
				nil,
				true,
				true
			)
		end
	end

	-- ceiling purlins along the room, brackets at the wall ends
	for _, x in C.purlins do
		local span = ZB - ZF
		local n = math.ceil(span / (C.beamLen or 8.6))
		local len = span / n
		for i = 1, n do
			local z = ZF + (i - 0.5) * len
			mesh(
				fCeil,
				"CeilingBeam",
				CFrame.new(x, H + 0.02, z) * CFrame.Angles(0, math.rad(90), 0),
				Vector3.new(len / 8, 1, 1),
				true,
				true
			)
		end
		local under = H + 0.02 - 1.245
		mesh(fCeil, "BeamBracket", wallCF("B", x, under - 0.86, 0.5), nil, true, true)
		mesh(fCeil, "BeamBracket", wallCF("F", x, under - 0.86, 0.5), nil, true, true)
	end
	-- radial beams and a ring (lighthouse lantern room), over the centre
	if C.radial then
		local R0 = C.radial
		local rr, nn = R0.r, R0.n
		for k = 0, nn - 1 do
			local a = (k + 0.5) * 2 * math.pi / nn
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local yaw = math.atan2(-dir.Z, dir.X)
			local nseg = math.ceil(rr / (C.beamLen or 8.6))
			for i = 1, nseg do
				local p = Vector3.new(R0.cx, H + 0.02, R0.cz) + dir * ((i - 0.5) * rr / nseg)
				mesh(
					fCeil,
					"CeilingBeam",
					CFrame.new(p) * CFrame.Angles(0, yaw, 0),
					Vector3.new(rr / nseg / 8, 1, 1),
					true,
					true
				)
			end
			-- ring chord to the next spoke, under the spokes
			local b2 = (k + 1.5) * 2 * math.pi / nn
			local pa = Vector3.new(R0.cx + rr * math.cos(a), H - 1.2, R0.cz + rr * math.sin(a))
			local pb = Vector3.new(R0.cx + rr * math.cos(b2), H - 1.2, R0.cz + rr * math.sin(b2))
			local cd = (pb - pa)
			local cyaw = math.atan2(-cd.Unit.Z, cd.Unit.X)
			local cn = math.ceil(cd.Magnitude / (C.beamLen or 8.6))
			for i = 1, cn do
				local p = pa + cd * ((i - 0.5) / cn)
				mesh(
					fCeil,
					"CeilingBeam",
					CFrame.new(p) * CFrame.Angles(0, cyaw, 0),
					Vector3.new(cd.Magnitude / cn / 8, 1, 1),
					true,
					true
				)
			end
		end
	end

	-- lanterns: hanging (chain from the ceiling or a beam), on the posts, on walls
	for _, h in C.hanging do
		local drop = h[3] or C.hangDrop or 1.225
		local m = mesh(
			fLights,
			"HangingLantern",
			CFrame.new(h[1], H + 0.02 - drop, h[2]),
			nil,
			true,
			true
		)
		lamp(m, Vector3.new(0, -0.804, 0))
		if drop > 2 then -- a chain (thin dark rod) from the ceiling down to it
			part(
				fLights,
				"Chain",
				Vector3.new(0.18, drop - 0.02, 0.18),
				CFrame.new(h[1], H + 0.02 - drop / 2, h[2]),
				Enum.Material.Metal,
				"",
				Color3.fromRGB(40, 36, 34)
			)
		end
	end
	if C.wallLanterns == "posts" then
		for _, pl in postLanterns do
			local m = mesh(
				fLights,
				"WallLantern",
				wallCF(pl[1], pl[2], C.postLanternY or 10.5, 1.55),
				nil,
				true
			)
			lamp(m, Vector3.new(0, -0.285, 0.145))
		end
	else
		for _, wl in C.wallLanterns do
			local m = mesh(fLights, "WallLantern", wallCF(wl[1], wl[2], wl[3], 0), nil, true)
			lamp(m, Vector3.new(0, -0.285, 0.145))
		end
	end

	-- 5. bays: one story group each, kinds alternate (banner / net / wheel + oars)
	for _, b in C.bays do
		local w, a, kind, y = b[1], b[2], b[3], b[4]
		local k = b[5] or C.bayScale or 1 -- bigger story groups in the tall rooms
		if kind == "banner" then
			mesh(fBays, "Banner_Wall", wallCF(w, a, y, 0), k)
		elseif kind == "net" then
			mesh(fBays, "FishingNet_Wall", wallCF(w, a, y, 0), k)
		elseif kind == "wheel_oars" then
			if mesh(fBays, "OarsCrossed", wallCF(w, a, y, 0), 1.25 * k) then
				mesh(fBays, "ShipWheel_Wall", wallCF(w, a, y, 0.35 * k), 1.05 * k, true, true)
			end
		elseif kind == "wheel" then
			mesh(fBays, "ShipWheel_Wall", wallCF(w, a, y, 0), 1.5 * k)
		elseif kind == "oars" then
			mesh(fBays, "OarsCrossed", wallCF(w, a, y, 0), 1.2 * k)
		end
	end

	-- scattered life, on the base course and the pilasters only (not the
	-- plain wall), barnacles 1.3x; clumps at the corners and the seams
	local function bscale()
		return 1.3 * rng:NextNumber(0.9, 1.15)
	end
	local function barn(w, a, y, off)
		local names = { "BarnacleCluster_A", "BarnacleCluster_B", "BarnacleCluster_C" }
		local m = mesh(
			fLife,
			names[rng:NextInteger(1, 3)],
			wallCF(w, a, y, off - 0.04, rng:NextNumber(-40, 40)),
			bscale(),
			false
		)
		return m
	end
	local function weed(w, a)
		return mesh(
			fLife,
			"SeaweedTuft",
			wallCF(w, a, 1.4, 0.56),
			rng:NextNumber(0.95, 1.15),
			false
		)
	end
	local function floorLife(name, x, z, scale)
		local y = name == "CoralClump" and 0.17 or 0
		return mesh(
			fLife,
			name,
			CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0),
			scale,
			false
		)
	end
	local CORNER = {
		BL = { -1, 1, "L" },
		BR = { 1, 1, "R" },
		FL = { -1, -1, "L" },
		FR = { 1, -1, "R" },
	}
	for _, cname in { "BL", "BR", "FL", "FR" } do
		if C.corners[cname] then
			local c = CORNER[cname]
			local zw = c[2] > 0 and ZB or ZF
			-- on the corner pilaster: plinth face and shaft face
			barn(c[3], zw - c[2] * 1.5, 3.0, 3.0)
			barn(c[3], zw - c[2] * 1.1, 5.6, 2.4)
			-- base course beside it, and a seaweed tuft
			barn(c[3], zw - c[2] * 4.6, 2.2, 0.6)
			weed(c[3], zw - c[2] * 5.8)
			-- floor: a coral and two shells in the corner
			floorLife("CoralClump", c[1] * (XW - 4.4), zw - c[2] * 4.6, rng:NextNumber(0.9, 1.1))
			floorLife("ShellCluster", c[1] * (XW - 2.6), zw - c[2] * 5.6, rng:NextNumber(1.25, 1.5))
			floorLife("ShellCluster", c[1] * (XW - 5.4), zw - c[2] * 2.8, rng:NextNumber(1.25, 1.5))
		end
	end
	for _, l in C.life do
		local kind, w, a = l[1], l[2], l[3]
		if kind == "course" then
			barn(w, a, 2.0, 0.6)
			barn(w, a + 1.3, 3.2, 0.6)
			barn(w, a - 1.0, 3.4, 0.6)
		elseif kind == "weed" then
			weed(w, a)
			barn(w, a + 1.4, 2.6, 0.6)
		elseif kind == "pil" then
			for _, f in pilFaces do
				if f[1] == w and math.abs(f[2] - a) < 1.6 then
					barn(w, f[2] - 0.3, 3.2, f[4])
					barn(w, f[2] + 0.2, 5.5, f[3])
					break
				end
			end
		end
	end
	for _, fl in C.floorLife do
		floorLife(fl[1], fl[2], fl[3], fl[4])
	end

	-- barrels and crates (the den): clones of the Ledger's own props
	if C.barrels then
		local ledger = workspace["Piece carree"].Zone_01_Arlong.Salles:FindFirstChild(
			"E01 - Atelier des quais"
		)
		local mob = ledger
			and ledger:FindFirstChild("Décor")
			and ledger["Décor"]:FindFirstChild("Mobilier")
		assert(mob, "the Ledger's Mobilier is missing")
		for _, b in C.barrels do
			local src = mob:FindFirstChild(b[1])
			local m = src:Clone()
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
				end
			end
			local cf, sz = m:GetBoundingBox()
			local bottom = cf.Position - Vector3.new(0, sz.Y / 2, 0)
			local pivotToBottom = m:GetPivot().Position - bottom
			m:PivotTo(
				B
					* CFrame.new(b[2], 0, b[3])
					* CFrame.Angles(0, math.rad(b[4]), 0)
					* CFrame.new(pivotToBottom)
					* m:GetPivot().Rotation
			)
			m.Parent = fProps
			for _, d in m:GetDescendants() do
				if d:IsA("MeshPart") then
					nMesh += 1
				elseif d:IsA("BasePart") then
					nParts += 1
				end
			end
		end
	end

	-- park what this pass replaces (old ribs, amber glass, old frame)
	local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
	local pname = key .. "_DecorPass_replaced"
	local pf = parked:FindFirstChild(pname)
	if not pf then
		pf = Instance.new("Folder")
		pf.Name = pname
		pf.Parent = parked
	end
	local nParked = 0
	for _, c in decor:GetChildren() do
		if REPL[c.Name] then
			c:SetAttribute("ParkedFrom", c:GetFullName())
			c.Parent = pf
			nParked += 1
		end
	end

	-- the pier's mooring posts (the Ledger's Quais_Poteau) and a sagging rope
	-- between each two, either side of the play zone (skill tree)
	if C.pier then
		local ledger = workspace["Piece carree"].Zone_01_Arlong.Salles:FindFirstChild(
			"E01 - Atelier des quais"
		)
		local mob = ledger
			and ledger:FindFirstChild("Décor")
			and ledger["Décor"]:FindFirstChild("Mobilier")
		local post = mob and mob:FindFirstChild("Quais_Poteau")
		assert(post, "the Ledger's Quais_Poteau is missing")
		for _, s in { -1, 1 } do
			local tops = {}
			for _, z in C.pier.zs do
				local m = post:Clone()
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
						if d:IsA("MeshPart") then
							nMesh += 1
						else
							nParts += 1
						end
					end
				end
				local cf, sz = m:GetBoundingBox()
				local rel = m:GetPivot().Position - (cf.Position - Vector3.new(0, sz.Y / 2, 0))
				m:PivotTo(
					B * CFrame.new(s * C.pier.x, 0, z) * CFrame.new(rel) * m:GetPivot().Rotation
				)
				m.Name = "PierPost"
				m.Parent = fProps
				table.insert(tops, Vector3.new(s * C.pier.x, sz.Y * 0.62, z))
			end
			for i = 1, #tops - 1 do
				local a, b = tops[i], tops[i + 1]
				local mid = (a + b) / 2 - Vector3.new(0, C.pier.sag, 0)
				for _, seg in { { a, mid }, { mid, b } } do
					local p0, p1 = seg[1], seg[2]
					local p = Instance.new("Part")
					p.Name = "Rope"
					p.Shape = Enum.PartType.Cylinder
					p.Size = Vector3.new((p1 - p0).Magnitude, 0.32, 0.32)
					p.CFrame = B
						* (CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0))
					p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
					p.Material = Enum.Material.Fabric
					p.Color = Color3.fromRGB(196, 158, 98)
					p.CastShadow = false
					p.Parent = fProps
					nParts += 1
				end
			end
		end
	end

	F.Parent = decor
	return ("%s parts=%d meshes=%d parked=%d | %s"):format(
		key,
		nParts,
		nMesh,
		nParked,
		table.concat(log, "; ")
	)
end

-- world point of a room-frame point (for the captures)
function M.world(key, x, y, z)
	for _, r in workspace["Piece carree"].Zone_01_Arlong.Salles:GetChildren() do
		if r.Name:sub(1, #key + 3) == key .. " - " then
			local B = r.Structure.Sol.CFrame * CFrame.new(0, 0.5, 0)
			local p = B * Vector3.new(x, y, z)
			return { p.X, p.Y, p.Z }
		end
	end
end

return M
