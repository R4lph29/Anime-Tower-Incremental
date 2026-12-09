-- Decor pass, the zone 1 tower shaft (ground floor to the zone 2 band, local
-- y 217.2 = world 380.6, since the review of 2026-12-04: the blue walls now
-- go up to the boss arena, tools/studio/review_fix_walls.luau). Review fixes
-- 2026-12-04: rule 56, the pillars, cornices and the entrance frame are a
-- blue block stone (the limestone block variant tinted STONE), no cream;
-- rule 57, the landing rings run from corner to corner (they go into the
-- step and landing bodies, which close them) and stop only against a door
-- frame; a pillar's cap meets what stops it, and a pillar that starts in
-- the air sits on a corbel; rule 60, the doorway of step 33 is closed (no
-- longer a door here) and the tower entrance gets a frame (two jambs and a
-- lintel) that the rings meet. Edit mode only. Paste in the command bar (or the MCP's
-- execute_luau) followed by `return M.build()`, or require it as a
-- ModuleScript. Rebuilds Workspace."Piece carree".Tour_DecorPass (our own
-- folder only); replaces nothing, deletes nothing.
--
-- Tower frame T: origin in the middle of the shaft at the ground (world y
-- 163.4), axes turned like the wall panels (-1.86 deg about Y). Inner wall
-- planes: Est x -41.99, Ouest x 42.05, Nord z -42.03, Sud z 42.01.
-- The climb is ReplicatedStorage.StairParts (drawn by the client at run
-- time): every piece built here is tested against each step's and landing's
-- box (and 8 studs of air above it), the runtime pillars and supports, the
-- doorways and the tower entrance, and dropped (or raised) if it touches.
local WHITE = Color3.new(1, 1, 1)
local TURQ = Color3.fromRGB(46, 214, 200)
local LM, LV = Enum.Material.Limestone, "LimestoneBlockQuai"
local STONE = Color3.fromRGB(96, 140, 210) -- tints LV: a blue block stone, darker than the walls (rule 56)
local SP = Enum.Material.SmoothPlastic

-- each kind of piece goes a different depth into the wall (rule 40)
local E = { cornice = 0.12, line = 0.22, shaft = 0.3, plinth = 0.36, cap = 0.42, corbel = 0.27 }
local XL, XR, ZN, ZS = -41.99, 42.05, -42.03, 42.01
local FLOOR, TOP = 0.2, 217.2 -- TOP: the bottom of the zone 2 band
local CLEAR = 8 -- air kept free over every step and landing (the fall rule)
local LANDINGS =
	{ -- top of each zone 1 landing, its corner, and the wall of the flight that reaches it
		{ L = 24.93, c = { 1, -1 }, A = "O" },
		{ L = 49.68, c = { -1, -1 }, A = "N" },
		{ L = 74.43, c = { -1, 1 }, A = "E" },
		{ L = 99.18, c = { 1, 1 }, A = "S" },
		{ L = 123.93, c = { 1, -1 }, A = "O" },
		{ L = 148.68, c = { -1, -1 }, A = "N" },
		{ L = 173.43, c = { -1, 1 }, A = "E" },
		{ L = 198.18, c = { 1, 1 }, A = "S" },
	}
-- doorways (gaps in the wall panels), wall, along-wall range, y range (the
-- doorway of step 33 is closed since 2026-12-04, rule 60)
local DOORS = {
	{ "N", 27.9, 43.2, 24.93, 40.93 },
	{ "N", 27.9, 43.2, 123.93, 139.93 },
	{ "E", -43.2, -27.9, 49.68, 65.68 },
	{ "O", 27.9, 43.2, 99.18, 115.18 },
	{ "S", -43.2, -27.9, 173.43, 189.43 },
	{ "O", 27.9, 43.2, 198.18, 214.18 },
}
-- the tower entrance on Sud (Porte_traversee, flush on the wall since
-- 2026-12-04): its door spans x -13.2..13.3, y 0.2..47.2, 2.5 deep; the frame
-- (jambs and lintel) stands round it, a little prouder than the door
local ENT = { x0 = -13.3, x1 = 13.4, top = 47.2, jamb = 2, depth = 2.9, lintel = 49.9 }

local M = {}

function M.build()
	local root = workspace["Piece carree"]
	local MV = root.Zone_01_Arlong.Murs_verticaux
	local sud = MV.Sud:FindFirstChildWhichIsA("BasePart", true)
	local T = CFrame.new(4987.9, 163.4, -87.2) * sud.CFrame.Rotation
	local test = workspace:FindFirstChild("_DecorTest") or game.ServerStorage._DecorTest -- the mesh templates (ServerStorage since 2026-12-04)
	local rng = Random.new(20261204)
	local log = {}

	local old = root:FindFirstChild("Tour_DecorPass")
	if old then
		if old:GetAttribute("ReviewBuild") then
			old:Destroy() -- a folder this version built: our own output only
		else
			-- the first build before the review fixes: parked once, never deleted
			local pk = game.ServerStorage:FindFirstChild("Zone1_Parked_Decor")
			if pk and not pk:FindFirstChild("Tour_DecorPass_before_review") then
				old.Name = "Tour_DecorPass_before_review"
				old.Parent = pk
			else
				old:Destroy()
			end
		end
	end
	local F = Instance.new("Folder")
	F.Name = "Tour_DecorPass"
	F:SetAttribute("ReviewBuild", "20261204")
	local function sub(n)
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = F
		return f
	end
	local fPil, fRing, fBays, fLights, fLife =
		sub("Pillars"), sub("LandingRings"), sub("Banners"), sub("Lanterns"), sub("WallLife")
	local nParts, nMesh = 0, 0

	-- local axis-aligned box of a world CFrame + size
	local function aabb(cf, size)
		local l = T:ToObjectSpace(cf)
		local h = size / 2
		local r = l.Rotation
		local ex = Vector3.new(
			math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
			math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
			math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
		)
		return l.Position - ex, l.Position + ex
	end

	-- keep-out boxes { lo, hi, why, kind, margin }: lo/hi the thing itself
	-- (a step's box carries its CLEAR studs of air), margin added for props
	local keep = {}
	local function addKeep(lo, hi, why, kind, m)
		table.insert(keep, { lo, hi, why, kind, m or 0 })
	end
	for _, c in game.ReplicatedStorage.StairParts:GetChildren() do
		local cf, sz
		if c:IsA("Model") then
			cf, sz = c:GetBoundingBox()
		elseif c:IsA("BasePart") then
			cf, sz = c.CFrame, c.Size
		end
		if cf then
			local lo, hi = aabb(cf, sz)
			if c.Name:sub(1, 7) == "Marche_" then
				addKeep(lo, hi + Vector3.new(0, CLEAR, 0), c.Name, "step", 0.05)
			else
				addKeep(lo, hi, c.Name, "stair", 0.3)
			end
		end
	end
	for _, d in DOORS do
		local w, a0, a1, y0, y1 = d[1], d[2], d[3], d[4], d[5]
		local lo, hi
		if w == "N" then
			lo, hi = Vector3.new(a0, y0, ZN - 3), Vector3.new(a1, y1 + 0.3, ZN + 6)
		elseif w == "S" then
			lo, hi = Vector3.new(a0, y0, ZS - 6), Vector3.new(a1, y1 + 0.3, ZS + 3)
		elseif w == "E" then
			lo, hi = Vector3.new(XL - 3, y0, a0), Vector3.new(XL + 6, y1 + 0.3, a1)
		else
			lo, hi = Vector3.new(XR - 6, y0, a0), Vector3.new(XR + 3, y1 + 0.3, a1)
		end
		addKeep(lo, hi, "door " .. w .. " " .. y0, "door")
	end
	-- the tower entrance (double door on Sud) and the spawn in front of it:
	-- no prop there; its frame is what the rings meet
	addKeep(Vector3.new(-16, -1, 28), Vector3.new(16, 50.5, 43), "entrance", "entrance")
	local entFrameLo = Vector3.new(ENT.x0 - ENT.jamb, FLOOR, ZS - ENT.depth)
	local entFrameHi = Vector3.new(ENT.x1 + ENT.jamb, ENT.lintel, ZS + 0.3)
	addKeep(entFrameLo, entFrameHi, "entrance frame", "frame")
	-- nothing of zone 1 at or above the zone 2 band
	addKeep(Vector3.new(-60, TOP, -60), Vector3.new(60, 1000, 60), "zone 2 band", "zone2")
	-- the ground-floor kit line and anything else a script may use
	for _, n in { "Kit_quais", "Porte_traversee" } do
		for _, m in root[n]:GetChildren() do
			local cf, sz
			if m:IsA("Model") then
				cf, sz = m:GetBoundingBox()
			elseif m:IsA("BasePart") then
				cf, sz = m.CFrame, m.Size
			end
			if cf then
				local lo, hi = aabb(cf, sz)
				addKeep(lo, hi, n .. "." .. m.Name, n == "Kit_quais" and "kit" or "entrance", 1)
			end
		end
	end
	-- any room part that pokes into the shaft (the door signs over each
	-- doorway, thresholds, frames): kept clear by 0.3
	for _, d in root.Zone_01_Arlong.Salles:GetDescendants() do
		if d:IsA("BasePart") then
			local lo, hi = aabb(d.CFrame, d.Size)
			if
				hi.X > XL + 0.01
				and lo.X < XR - 0.01
				and hi.Z > ZN + 0.01
				and lo.Z < ZS - 0.01
				and lo.Y < TOP + 2
			then
				addKeep(lo, hi, d:GetFullName(), "room", 0.3)
			end
		end
	end
	-- the first keep-out a box touches (each with its margin; `skip` kinds ignored)
	local function blockedBy(lo, hi, skip)
		for _, k in keep do
			if not (skip and skip[k[4]]) then
				local m = k[5]
				if
					lo.X < k[2].X + m
					and hi.X > k[1].X - m
					and lo.Y < k[2].Y + m
					and hi.Y > k[1].Y - m
					and lo.Z < k[2].Z + m
					and hi.Z > k[1].Z - m
				then
					return k[3], k
				end
			end
		end
		return nil
	end

	-- a box of decor; `force`: its place is computed against the keep-outs
	-- already (rings, pillars, frames), so no keep-out test
	local function part(parent, name, lo, hi, mat, mv, col, force)
		local why = not force and blockedBy(lo, hi)
		if why then
			table.insert(log, name .. " dropped (" .. why .. ")")
			return nil
		end
		-- later props keep clear of it (rule 61)
		addKeep(lo, hi, name, "decor", 0.05)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = hi - lo
		p.CFrame = T * CFrame.new((lo + hi) / 2)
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

	-- mesh clone from _DecorTest (scaled 0.01 already; pivot on its back face
	-- or bottom): pivot at local lcf; nil if it touches a keep-out
	local function mesh(parent, name, lcf, scale, shadow)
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
		m:PivotTo(T * lcf)
		local lo, hi = aabb(m.CFrame, m.Size)
		if blockedBy(lo, hi) then
			m:Destroy()
			return nil
		end
		m.Parent = parent
		nMesh += 1
		return m
	end
	local function lamp(m, k)
		if not m then
			return
		end
		local a = Instance.new("Attachment")
		a.Name = "LightPoint"
		a.Position = Vector3.new(0, -0.285, 0.145) * k
		a.Parent = m
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 190, 110)
		l.Range = 18
		l.Brightness = 0.4
		l.Shadows = false
		l.Parent = a
	end

	-- a point on a wall's inner face, `off` into the shaft, looking into the wall
	local WALL = {
		E = function(a, y, off)
			return Vector3.new(XL + off, y, a), Vector3.new(-1, 0, 0)
		end,
		O = function(a, y, off)
			return Vector3.new(XR - off, y, a), Vector3.new(1, 0, 0)
		end,
		N = function(a, y, off)
			return Vector3.new(a, y, ZN + off), Vector3.new(0, 0, -1)
		end,
		S = function(a, y, off)
			return Vector3.new(a, y, ZS - off), Vector3.new(0, 0, 1)
		end,
	}
	local function wallCF(w, a, y, off, rotDeg)
		local p, d = WALL[w](a, y, off or 0)
		return CFrame.lookAt(p, p + d) * CFrame.Angles(0, 0, math.rad(rotDeg or 0))
	end
	-- a wall-side box: along-wall a0..a1, out of the wall `out`, buried `e`
	local function runBox(w, a0, a1, y0, y1, out, e)
		if w == "E" then
			return Vector3.new(XL - e, y0, a0), Vector3.new(XL + out, y1, a1)
		elseif w == "O" then
			return Vector3.new(XR - out, y0, a0), Vector3.new(XR + e, y1, a1)
		elseif w == "N" then
			return Vector3.new(a0, y0, ZN - e), Vector3.new(a1, y1, ZN + out)
		end
		return Vector3.new(a0, y0, ZS - out), Vector3.new(a1, y1, ZS + e)
	end
	local function run(parent, name, w, a0, a1, y0, y1, out, e, mat, mv, col, force)
		local lo, hi = runBox(w, a0, a1, y0, y1, out, e)
		return part(parent, name, lo, hi, mat, mv, col, force)
	end
	-- along-wall corner coordinate of a wall for a corner sign
	local function cornerA(w, c)
		if w == "E" or w == "O" then
			return c[2] < 0 and ZN or ZS
		end
		return c[1] < 0 and XL or XR
	end

	-- 1. corner pillars: limestone shaft, plinth, cap, in every free stretch
	-- of each corner between the landings, doorways and their air
	local feet = {} -- { c, y } bottom of each segment, for the wall life
	local tops = {}
	for _, c in { { 1, -1 }, { -1, -1 }, { -1, 1 }, { 1, 1 } } do
		local xw = c[1] < 0 and XL or XR
		local zw = c[2] < 0 and ZN or ZS
		local function cbox(w, e, y0, y1)
			-- a square in the corner, w studs out of each wall, e studs into them
			local x0, x1 =
				math.min(xw - c[1] * w, xw + c[1] * e), math.max(xw - c[1] * w, xw + c[1] * e)
			local z0, z1 =
				math.min(zw - c[2] * w, zw + c[2] * e), math.max(zw - c[2] * w, zw + c[2] * e)
			return Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)
		end
		-- free vertical stretches of the widest piece's column: the y ranges of
		-- the keep-outs over its footprint (exact boxes: a cap meets what stops
		-- it), the rest from the floor to the zone 2 band
		local flo, fhi = cbox(3.9, 0.5, 0, 0)
		local busy = {}
		for _, k in keep do
			if
				k[4] ~= "zone2"
				and k[4] ~= "decor"
				and flo.X < k[2].X
				and fhi.X > k[1].X
				and flo.Z < k[2].Z
				and fhi.Z > k[1].Z
			then
				table.insert(busy, { k[1].Y, k[2].Y })
			end
		end
		table.sort(busy, function(a, b)
			return a[1] < b[1]
		end)
		local free, y = {}, FLOOR - 0.36
		for _, b in busy do
			if b[1] > y then
				table.insert(free, { y, math.min(b[1], TOP) })
			end
			y = math.max(y, b[2])
		end
		if y < TOP then
			table.insert(free, { y, TOP })
		end
		for i, s in free do
			-- a pillar under the band stops 0.1 short of it, off the plane of the
			-- wall panels' tops (rule 40: no flicker)
			local y0, y1 = s[1], math.min(s[2], TOP - 0.1)
			local onFloor = y0 < 1
			if y1 - y0 >= (onFloor and 6 or 7.6) then
				local nm = ("Pillar_%s%s_%d"):format(
					c[1] > 0 and "O" or "E",
					c[2] > 0 and "S" or "N",
					i
				)
				local p0 = onFloor and -0.36 or y0 + 1.6
				local lo, hi = cbox(3.2, E.shaft, p0 + 0.15, y1 - 0.2)
				part(fPil, nm .. "_Shaft", lo, hi, LM, LV, STONE, true)
				lo, hi = cbox(3.9, E.plinth, p0, p0 + 2.4 + (onFloor and 0.36 or 0))
				part(fPil, nm .. "_Plinth", lo, hi, LM, LV, STONE, true)
				lo, hi = cbox(3.9, E.cap, y1 - 1.1, y1)
				part(fPil, nm .. "_Cap", lo, hi, LM, LV, STONE, true)
				if not onFloor then
					-- a pillar that starts in the air sits on a corbel (rule 57)
					lo, hi = cbox(3.0, E.corbel, y0 + 0.8, p0)
					part(fPil, nm .. "_Corbel1", lo, hi, LM, LV, STONE, true)
					lo, hi = cbox(2.0, E.corbel + 0.06, y0, y0 + 0.8)
					part(fPil, nm .. "_Corbel2", lo, hi, LM, LV, STONE, true)
				end
				table.insert(feet, { c, onFloor and FLOOR or p0, onFloor })
				table.insert(tops, { c, y1 })
			end
		end
	end

	-- 2. a turquoise ring at each landing level: a blue stone cornice under a
	-- turquoise line, all round the shaft, from corner to corner. It runs on
	-- into the steps and landings (their bodies close it: rule 57) and stops
	-- only against a door frame or a room part standing in the shaft.
	local WALLS = {
		{ "N", XL, XR },
		{ "O", ZN, ZS },
		{ "S", XL, XR },
		{ "E", ZN, ZS },
	}
	local CUTS = { frame = true, room = true, door = true }
	local function ringRun(w, a0, a1, y0, y1, out, e, name, mat, mv, col)
		local lo, hi = runBox(w, a0, a1, y0, y1, out, e)
		local alongX = w == "N" or w == "S"
		local cuts = {}
		for _, k in keep do
			if CUTS[k[4]] then
				local m = k[4] == "frame" and 0 or k[5]
				if
					lo.X < k[2].X + m
					and hi.X > k[1].X - m
					and lo.Y < k[2].Y + m
					and hi.Y > k[1].Y - m
					and lo.Z < k[2].Z + m
					and hi.Z > k[1].Z - m
				then
					if alongX then
						table.insert(cuts, { k[1].X - m, k[2].X + m })
					else
						table.insert(cuts, { k[1].Z - m, k[2].Z + m })
					end
				end
			end
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local a, k = a0, 0
		local function seg(s, t)
			if t - s >= 0.3 then
				k += 1
				run(fRing, name .. k, w, s, t, y0, y1, out, e, mat, mv, col, true)
			end
		end
		for _, cut in cuts do
			if cut[1] > a then
				seg(a, math.min(cut[1], a1))
			end
			a = math.max(a, cut[2])
		end
		if a < a1 then
			seg(a, a1)
		end
	end
	for i, ld in LANDINGS do
		for _, wl in WALLS do
			local w, a0, a1 = wl[1], wl[2], wl[3]
			-- Nord and Sud runs go into the side walls; Est and Ouest runs butt
			-- against their front faces, so no two top faces share a corner (rule 40)
			local side = w == "E" or w == "O"
			ringRun(
				w,
				side and a0 + 0.5 or a0 - 0.12,
				side and a1 - 0.5 or a1 + 0.12,
				ld.L - 1.9,
				ld.L - 0.6,
				0.5,
				E.cornice,
				("Ring%d_Cornice_%s"):format(i, w),
				LM,
				LV,
				STONE
			)
			ringRun(
				w,
				side and a0 + 0.72 or a0 - 0.22,
				side and a1 - 0.72 or a1 + 0.22,
				ld.L - 0.6,
				ld.L - 0.1,
				0.72,
				E.line,
				("Ring%d_Line_%s"):format(i, w),
				SP,
				"",
				TURQ
			)
		end
	end

	-- 2b. the tower entrance frame (rule 60): two jambs and a lintel in the blue
	-- stone round the door, which the rings of the first two landings meet,
	-- and a turquoise line along the lintel
	local fEnt = sub("EntranceFrame")
	local jz0, jz1 = ZS - ENT.depth, ZS + 0.3
	part(
		fEnt,
		"Jamb_W",
		Vector3.new(ENT.x0 - ENT.jamb, FLOOR - 0.42, jz0), -- under the Sol bottom (rule 40)
		Vector3.new(ENT.x0, ENT.top, jz1),
		LM,
		LV,
		STONE,
		true
	)
	part(
		fEnt,
		"Jamb_E",
		Vector3.new(ENT.x1, FLOOR - 0.42, jz0), -- under the Sol bottom (rule 40)
		Vector3.new(ENT.x1 + ENT.jamb, ENT.top, jz1),
		LM,
		LV,
		STONE,
		true
	)
	part(
		fEnt,
		"Lintel",
		Vector3.new(ENT.x0 - ENT.jamb, ENT.top, jz0 - 0.1),
		Vector3.new(ENT.x1 + ENT.jamb, ENT.lintel, jz1),
		LM,
		LV,
		STONE,
		true
	)
	part(
		fEnt,
		"Lintel_Line",
		Vector3.new(ENT.x0 - ENT.jamb + 0.2, ENT.lintel - 0.6, jz0 - 0.22),
		Vector3.new(ENT.x1 + ENT.jamb - 0.2, ENT.lintel - 0.2, jz0 - 0.05),
		SP,
		"",
		TURQ,
		true
	)

	-- place a wall prop; if it touches the climb, try it a little higher
	local function wallProp(parent, name, w, a, y, off, scale, rot, shadow, tries)
		for t = 0, tries or 0 do
			local m = mesh(parent, name, wallCF(w, a, y + t, off, rot), scale, shadow)
			if m then
				return m, y + t
			end
		end
		table.insert(log, ("%s on %s a=%.1f y=%.1f dropped"):format(name, w, a, y))
		return nil
	end
	local OPP = { N = "S", S = "N", E = "O", O = "E" }
	-- along-wall coordinate `d` studs from corner c on wall w
	local function fromCorner(w, c, d)
		local a = cornerA(w, c)
		return a > 0 and a - d or a + d
	end

	-- 3. story groups and lanterns at each landing, on the wall the flight
	-- comes up along (a banner, then a net / wheel and oars / oars in turn),
	-- and a lantern on the facing wall, so the light climbs evenly
	local KINDS = { "net", "wheel_oars", "oars" }
	local BK = 2.0 -- the shaft is tall: story groups at 2x
	local LK = 1.4
	local function story(kind, w, a, y)
		if kind == "banner" then
			return wallProp(fBays, "Banner_Wall", w, a, y, -0.03, BK, 0, true, 4)
		elseif kind == "net" then
			return wallProp(fBays, "FishingNet_Wall", w, a, y, -0.03, 1.8, 0, true, 4)
		elseif kind == "wheel_oars" then
			local m, yy = wallProp(fBays, "OarsCrossed", w, a, y, -0.03, 2.2, 0, true, 4)
			if m then
				mesh(fBays, "ShipWheel_Wall", wallCF(w, a, yy, 0.6, 0), 1.9)
			end
			return m
		else
			return wallProp(fBays, "OarsCrossed", w, a, y, -0.03, 2.4, 0, true, 4)
		end
	end
	local storySpots = {}
	for i, ld in LANDINGS do
		local A = ld.A
		-- banner where the last steps no longer need their air
		local aB = fromCorner(A, ld.c, 30)
		if story("banner", A, aB, ld.L + 9) then
			table.insert(storySpots, { A, aB, ld.L + 2.5 })
		end
		local aS = fromCorner(A, ld.c, 62)
		if story(KINDS[(i - 1) % 3 + 1], A, aS, ld.L + 7) then
			table.insert(storySpots, { A, aS, ld.L + 4 })
		end
		lamp(
			wallProp(
				fLights,
				"WallLantern",
				A,
				fromCorner(A, ld.c, 20),
				ld.L + 8,
				-0.03,
				LK,
				0,
				true,
				5
			),
			LK
		)
		lamp(wallProp(fLights, "WallLantern", OPP[A], 0, ld.L + 8, -0.03, LK, 0, true, 5), LK)
	end
	-- the ground floor: a banner and a wheel with oars, four lanterns
	story("banner", "E", 10, 11)
	story("wheel_oars", "N", -8, 10)
	table.insert(storySpots, { "E", 10, 4 })
	for _, g in { { "N", 14 }, { "E", -14 }, { "S", -27 }, { "O", 35 } } do
		lamp(wallProp(fLights, "WallLantern", g[1], g[2], 9, -0.03, LK, 0, true, 3), LK)
	end

	-- 4. wall life, in clumps (odd numbers, seeded): barnacles x1.3 and
	-- shells at the pillar feet, under the landings, round the story groups
	-- and along the doorway seams; seaweed, coral and shells on the ground
	local BARN = { "BarnacleCluster_A", "BarnacleCluster_B", "BarnacleCluster_C" }
	local function barn(w, a, y, off)
		return mesh(
			fLife,
			BARN[rng:NextInteger(1, 3)],
			wallCF(w, a, y, off - 0.04, rng:NextNumber(-40, 40)),
			1.3 * rng:NextNumber(0.9, 1.2),
			false
		)
	end
	local function shellWall(w, a, y, off)
		-- a shell cluster stuck flat on the wall (its bottom into the wall: +90 about X)
		return mesh(
			fLife,
			"ShellCluster",
			wallCF(w, a, y, off - 0.12, 0)
				* CFrame.Angles(math.rad(90), math.rad(rng:NextNumber(0, 360)), 0),
			rng:NextNumber(1.25, 1.5),
			false
		)
	end
	local function clump(w, a, y, off, n, spread)
		spread = spread or 2.2
		for k = 1, n do
			local da, dy =
				rng:NextNumber(-spread, spread), rng:NextNumber(-spread * 0.7, spread * 0.7)
			if k == n and n >= 3 and rng:NextNumber() < 0.5 then
				shellWall(w, a + da, y + dy, off)
			else
				barn(w, a + da, y + dy, off)
			end
		end
	end
	local function floorProp(name, x, z, scale, y)
		return mesh(
			fLife,
			name,
			CFrame.new(x, (y or FLOOR) - 0.02, z)
				* CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0),
			scale,
			false
		)
	end
	local function wallsOf(c)
		return (c[1] > 0 and "O" or "E"), (c[2] > 0 and "S" or "N")
	end
	for _, f in feet do
		local c, y0, onFloor = f[1], f[2], f[3]
		local wx, wz = wallsOf(c)
		-- on the plinth faces and the wall beside it
		local n = onFloor and 5 or 3
		clump(wx, fromCorner(wx, c, 5.4), y0 + 1.4, 0, n, 1.6)
		if onFloor or rng:NextNumber() < 0.5 then
			clump(wz, fromCorner(wz, c, 5.6), y0 + 1.8, 0, 3, 1.4)
		end
		if onFloor then
			local xw, zw = c[1] < 0 and XL or XR, c[2] < 0 and ZN or ZS
			mesh(
				fLife,
				"SeaweedTuft",
				wallCF(wx, fromCorner(wx, c, 4.6), FLOOR + 1.3, -0.04),
				rng:NextNumber(1.1, 1.4),
				false
			)
			mesh(
				fLife,
				"SeaweedTuft",
				wallCF(wz, fromCorner(wz, c, 7.2), FLOOR + 1.3, -0.04),
				rng:NextNumber(1.1, 1.4),
				false
			)
			floorProp(
				"CoralClump",
				xw - c[1] * 6.2,
				zw - c[2] * 5.0,
				rng:NextNumber(1.0, 1.25),
				FLOOR + 0.17
			)
			floorProp("ShellCluster", xw - c[1] * 4.6, zw - c[2] * 7.4, rng:NextNumber(1.25, 1.5))
			floorProp("ShellCluster", xw - c[1] * 7.6, zw - c[2] * 4.4, rng:NextNumber(1.25, 1.5))
		end
	end
	-- under each landing: the wall beside the pillar's cap (one wall, in turn)
	for _, t in tops do
		local c, y1 = t[1], t[2]
		if y1 < TOP - 1 then
			local wx, wz = wallsOf(c)
			if rng:NextNumber() < 0.5 then
				clump(wx, fromCorner(wx, c, 5.2), y1 - 2.6, 0, 3, 1.4)
			else
				clump(wz, fromCorner(wz, c, 5.2), y1 - 3.4, 0, 3, 1.4)
			end
		end
	end
	-- round the story groups (one low corner of each, not all of them)
	for _, s in storySpots do
		if rng:NextNumber() < 0.75 then
			local side = rng:NextNumber() < 0.5 and -1 or 1
			clump(
				s[1],
				s[2] + side * rng:NextNumber(3.5, 5.5),
				s[3] - 0.6,
				0,
				rng:NextNumber() < 0.5 and 3 or 5,
				1.8
			)
		end
	end
	-- along the doorway seams (the panel joints at the lintel), beside the opening
	for _, d in DOORS do
		local w, a0, a1, y1 = d[1], d[2], d[3], d[5]
		local aOut = a0 > 0 and a0 - 4.5 or a1 + 4.5
		clump(w, aOut, y1 + 0.6, 0, 3, 1.8)
	end
	-- the ground floor: weed and shells along the foot of the walls, in two clumps
	for _, g in { { "N", -24 }, { "E", 22 } } do
		mesh(fLife, "SeaweedTuft", wallCF(g[1], g[2], FLOOR + 1.3, -0.04), 1.3, false)
		mesh(fLife, "SeaweedTuft", wallCF(g[1], g[2] + 1.6, FLOOR + 1.1, -0.04), 1.1, false)
		clump(g[1], g[2] - 1.2, 3.2, 0, 3, 1.4)
	end

	F.Parent = root
	return ("parts=%d meshes=%d | dropped %d: %s"):format(
		nParts,
		nMesh,
		#log,
		table.concat(log, "; ")
	)
end

return M
