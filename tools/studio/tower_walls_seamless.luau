--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau).
-- Decor pass 2026-12-03, rules 40 and 47, docs/reference/decor-direction.md
-- section 5: the tower shaft's blue inner walls (zone 1, y 163.4 to 335.6),
-- the 17 "Travée calcaire" panels of
-- Workspace."Piece carree".Zone_01_Arlong.Murs_verticaux.{Nord,Ouest,Sud,Est}.
--
-- What it mends:
--   * the corners were open: every panel stopped 0.02 stud short of the
--     other wall's inner face, so a slit showed the white outside in each
--     corner. Each panel end that lies within NEAR of a neighbouring wall's
--     inner plane runs through: it is pushed EXTEND studs into that wall,
--     and the two walls cross inside each other (no slit).
--     Except where running through would lay the end's outer face or end
--     face less than PLANE from a face of another part looking the same way
--     (the same test as tools/studio/zfight_scan.luau, rule 40). At the top
--     of the shaft, the zone-2 shell Enceinte_fermee comes 0.06 down into
--     the top panels with its corner faces 0.02 to 0.04 off their outer
--     faces. Such an end only grows to meet the other wall's inner face, and
--     the other wall runs through. Where both ends of one corner, at one
--     height, would clash, the smaller panel loses THIN off its outer side
--     (its inner, textured face stays) and then runs through.
--   * side by side or stacked joints of one wall: a gap under NEAR is
--     closed exactly (the panels then touch, they never overlap: an overlap
--     would put two front faces in one plane and they would flicker).
--   * the seams: one image (IMAGE, the one already on Nord and Ouest) on the
--     four sides, the pattern running on across every joint, floor and
--     corner.
--       OPTION "a": the panels keep their Texture (face Front), all get IMAGE,
--         OffsetStudsU from the panel's place along the unrolled inner
--         perimeter (StudsPerTileU = perimeter / 13 = 25.86, so the pattern
--         closes at all four corners) and OffsetStudsV from its top
--         (StudsPerTileV 26).
--       OPTION "b": a MaterialVariant VARIANT (base Slate, ColorMap IMAGE,
--         26 studs) on the panels, Color white; the Textures are parked
--         (Transparency 1, kept on their part, not deleted).
--     Tried both on 2026-12-03 (captures in docs/reference/checks/
--     tower_seams_after_a_* and _after_b_*): "a" is seamless and is the one
--     kept; "b" restarts the pattern on every part, so a seam stays at every
--     joint. "b" is left here only to show the test.
-- Every panel and Texture it touches keeps its first values in TWS_*
-- attributes. MODE "restore" puts them all back and parks the variant in
-- ServerStorage.Zone1_Parked_Decor (rule 13, never deleted). "apply" first
-- restores, then applies: it can be run again at will. One
-- ChangeHistoryService recording per run (Ctrl+Z undoes it).
-- Never saves the place, never starts Play, uploads nothing (rule 48).

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local MODE: string = "apply" -- "apply" or "restore"
local OPTION: string = "a" -- "a" (aligned Textures) or "b" (MaterialVariant): see the report
local IMAGE = "rbxassetid://92441838342976" -- the existing Nord/Ouest image, no upload
local TILE = 26 -- studs per tile (the walls' scale)
local EXTEND = 1.0 -- studs a corner end goes into the other wall
local NEAR = 0.05 -- an end or a gap nearer than this is mended
local PLANE = 0.05 -- two faces nearer than this flicker (as zfight_scan)
local SHARE = 0.05 -- ... when they share more than this both ways
local THIN = 0.1 -- studs off the outer side of a panel whose two corner ends clash
local VARIANT = "SlateCellQuaiBlue"
-- option a: Texture mapping measured in Studio on 2026-12-03 (U from the
-- face's left edge as seen from the shaft, V from its top edge, offset added)
local SIGN_U, SIGN_V = 1, 1
local C_U = 0 -- U phase at the Nord/Est corner
local K_V = 7.417 -- V phase: V = K_V - y (the value Sud#1 and Sud#2 already had)

local root = workspace:WaitForChild("Piece carree")
local walls = root:WaitForChild("Zone_01_Arlong"):WaitForChild("Murs_verticaux")
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor") or Instance.new("Folder")
parked.Name = "Zone1_Parked_Decor"
parked.Parent = ServerStorage

type Side = {
	name: string,
	panels: { Part },
	n: Vector3, -- inner face normal (into the shaft)
	r: Vector3, -- to the right of someone in the shaft facing the wall
	d: number, -- inner plane: n:Dot(x) == d
	c: Vector3, -- left corner (horizontal)
	cr: Vector3, -- right corner
	left: string, -- the wall at the left corner
	right: string, -- the wall at the right corner
	s0: number, -- perimeter coordinate of the left corner
	len: number,
}

-- a panel end at a corner
type End = {
	p: Part,
	sign: number, -- 1: the panel's +X end (the left one seen from the shaft), -1: its -X end
	gap: number, -- how far it stops short of the other wall's inner plane
	corner: string,
	y0: number,
	y1: number,
}

type Face = { n: Vector3, d: number, c: Vector3, u: Vector3, v: Vector3, hu: number, hv: number }

local function texOf(p: Part): Texture?
	return p:FindFirstChildOfClass("Texture")
end

local function panels(): { [string]: { Part } }
	local bySide: { [string]: { Part } } = {}
	for _, side in walls:GetChildren() do
		local list: { Part } = {}
		for _, p in side:GetChildren() do
			if p:IsA("Part") and p.Name == "Travée calcaire" then
				table.insert(list, p)
			end
		end
		bySide[side.Name] = list
	end
	return bySide
end

-- first values, kept once
local function keep(p: Part)
	if p:GetAttribute("TWS_CFrame") == nil then
		p:SetAttribute("TWS_CFrame", p.CFrame)
		p:SetAttribute("TWS_Size", p.Size)
		p:SetAttribute("TWS_Material", p.Material.Name)
		p:SetAttribute("TWS_Variant", p.MaterialVariant)
		p:SetAttribute("TWS_Color", p.Color)
	end
	local t = texOf(p)
	if t and t:GetAttribute("TWS_Image") == nil then
		t:SetAttribute("TWS_Image", t.ColorMapContent.Uri or t.Texture)
		t:SetAttribute("TWS_U", t.OffsetStudsU)
		t:SetAttribute("TWS_V", t.OffsetStudsV)
		t:SetAttribute("TWS_TileU", t.StudsPerTileU)
		t:SetAttribute("TWS_TileV", t.StudsPerTileV)
		t:SetAttribute("TWS_Transparency", t.Transparency)
	end
end

local function restorePart(p: Part): boolean
	local cf = p:GetAttribute("TWS_CFrame")
	if cf == nil then
		return false
	end
	p.CFrame = cf :: CFrame
	p.Size = p:GetAttribute("TWS_Size") :: Vector3
	p.Material = (Enum.Material :: any)[p:GetAttribute("TWS_Material") :: string]
	p.MaterialVariant = p:GetAttribute("TWS_Variant") :: string
	p.Color = p:GetAttribute("TWS_Color") :: Color3
	local t = texOf(p)
	if t and t:GetAttribute("TWS_Image") ~= nil then
		t.ColorMapContent = Content.fromUri(t:GetAttribute("TWS_Image") :: string)
		t.OffsetStudsU = t:GetAttribute("TWS_U") :: number
		t.OffsetStudsV = t:GetAttribute("TWS_V") :: number
		t.StudsPerTileU = t:GetAttribute("TWS_TileU") :: number
		t.StudsPerTileV = t:GetAttribute("TWS_TileV") :: number
		t.Transparency = t:GetAttribute("TWS_Transparency") :: number
	end
	return true
end

local function clearAttributes(p: Part)
	for _, k in { "TWS_CFrame", "TWS_Size", "TWS_Material", "TWS_Variant", "TWS_Color" } do
		p:SetAttribute(k, nil)
	end
	local t = texOf(p)
	if t then
		for _, k in { "TWS_Image", "TWS_U", "TWS_V", "TWS_TileU", "TWS_TileV", "TWS_Transparency" } do
			t:SetAttribute(k, nil)
		end
	end
end

-- the four inner planes, their corners and the unrolled perimeter
local function sides(bySide: { [string]: { Part } }): ({ Side }, number)
	local list: { Side } = {}
	for name, ps in bySide do
		local p = ps[1]
		local n = p.CFrame.LookVector -- the Texture's face, Front, looks into the shaft
		table.insert(list, {
			name = name,
			panels = ps,
			n = n,
			r = -p.CFrame.RightVector,
			d = n:Dot(p.Position) + p.Size.Z / 2,
			c = Vector3.zero,
			cr = Vector3.zero,
			left = "",
			right = "",
			s0 = 0,
			len = 0,
		})
	end
	local function find(dir: Vector3): Side
		for _, s in list do
			if s.n:Dot(dir) > 0.99 then
				return s
			end
		end
		error("[tower_walls_seamless] no wall facing " .. tostring(dir))
	end
	for _, s in list do
		local left, right = find(s.r), find(-s.r)
		s.c = s.n * s.d + left.n * left.d
		s.cr = s.n * s.d + right.n * right.d
		s.left, s.right = left.name, right.name
		s.len = (s.cr - s.c):Dot(s.r)
	end
	-- walk the shaft to the right, from Nord
	local ordered: { Side } = {}
	local cur: Side? = nil
	for _, s in list do
		if s.name == "Nord" then
			cur = s
		end
	end
	local total = 0
	while cur and #ordered < #list do
		local s = cur :: Side
		s.s0 = total
		total += s.len
		table.insert(ordered, s)
		cur = find(-s.r)
	end
	return ordered, total
end

local function sAt(s: Side, x: Vector3): number
	return s.s0 + (x - s.c):Dot(s.r)
end

-- grows a panel at one end along its own X (+1: its +X end, the left one
-- seen from the shaft; -1: its -X end)
local function grow(p: Part, sign: number, by: number)
	p.Size += Vector3.new(by, 0, 0)
	p.CFrame = p.CFrame * CFrame.new(sign * by / 2, 0, 0)
end

local function volume(p: Part): number
	return p.Size.X * p.Size.Y * p.Size.Z
end

local function cornerName(a: string, b: string): string
	return if a < b then a .. "/" .. b else b .. "/" .. a
end

-- the six faces of a box: 1 +X, 2 -X, 3 +Y, 4 -Y, 5 +Z (Back: a panel's
-- outer face), 6 -Z (Front: its inner, textured face)
local function facesOf(cf: CFrame, size: Vector3): { Face }
	local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local half = { size.X / 2, size.Y / 2, size.Z / 2 }
	local list: { Face } = {}
	for a = 1, 3 do
		local u, v = a % 3 + 1, (a + 1) % 3 + 1
		for _, sg in { 1, -1 } do
			local n = axes[a] * sg
			table.insert(list, {
				n = n,
				d = n:Dot(cf.Position) + half[a],
				c = cf.Position + n * half[a],
				u = axes[u],
				v = axes[v],
				hu = half[u],
				hv = half[v],
			})
		end
	end
	return list
end

-- the shared extent of two face rectangles along `axis` (in their plane)
local function shared(f: Face, g: Face, axis: Vector3): number
	local function reach(h: Face): number
		return math.abs(h.u:Dot(axis)) * h.hu + math.abs(h.v:Dot(axis)) * h.hv
	end
	local a, b = f.c:Dot(axis), g.c:Dot(axis)
	local ra, rb = reach(f), reach(g)
	return math.min(a + ra, b + rb) - math.max(a - ra, b - rb)
end

-- would running `e` through (with `thin` off its panel's outer side) lay its
-- outer face or its end face less than PLANE from a face of another part
-- looking the same way, sharing more than SHARE both ways? (Its inner face
-- runs inside the other wall: buried, it cannot flicker.)
local probe = OverlapParams.new()
local function clashes(e: End, thin: number): boolean
	local by = EXTEND + e.gap
	local cf = e.p.CFrame * CFrame.new(e.sign * by / 2, 0, -thin / 2)
	local size = e.p.Size + Vector3.new(by, 0, -thin)
	local mine = facesOf(cf, size)
	local check = { mine[5], mine[if e.sign == 1 then 1 else 2] }
	for _, q in workspace:GetPartBoundsInBox(cf, size + Vector3.one * 0.2, probe) do
		if q ~= e.p and q:IsA("Part") and q.Shape == Enum.PartType.Block and q.Transparency < 1 then
			for _, g in facesOf(q.CFrame, q.Size) do
				for _, f in check do
					if f.n:Dot(g.n) > 0.9999 and math.abs(f.d - g.d) < PLANE then
						local least = math.huge
						for _, axis in { f.u, f.v, g.u, g.v } do
							least = math.min(least, shared(f, g, axis))
						end
						if least > SHARE then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

local function variant(): MaterialVariant
	local v = MaterialService:FindFirstChild(VARIANT) or parked:FindFirstChild(VARIANT)
	if v == nil then
		local made = Instance.new("MaterialVariant")
		made.Name = VARIANT
		v = made
	end
	local mv = v :: MaterialVariant
	mv.BaseMaterial = Enum.Material.Slate
	mv.ColorMapContent = Content.fromUri(IMAGE)
	mv.StudsPerTile = TILE
	mv.MaterialPattern = Enum.MaterialPattern.Regular
	mv:SetAttribute(
		"TowerWallsSeamless",
		"decor pass 2026-12-03: tower shaft walls, image " .. IMAGE
	)
	mv.Parent = MaterialService
	return mv
end

local recording =
	ChangeHistoryService:TryBeginRecording("tower_walls_seamless " .. MODE .. " " .. OPTION)
local bySide = panels()
local count, restored = 0, 0
for _, ps in bySide do
	for _, p in ps do
		count += 1
		if restorePart(p) then
			restored += 1
		end
	end
end

-- the variant of option b, when it is not in use: parked, never deleted
local function parkVariant()
	local v = MaterialService:FindFirstChild(VARIANT)
	if v then
		v:SetAttribute("ParkedFrom", "MaterialService")
		v.Parent = parked
	end
end

local summary: string
if MODE == "restore" then
	for _, ps in bySide do
		for _, p in ps do
			clearAttributes(p)
		end
	end
	parkVariant()
	summary =
		`[tower_walls_seamless] restore: {restored} of {count} panels back to their first values`
else
	for _, ps in bySide do
		for _, p in ps do
			keep(p)
		end
	end
	local ordered, perimeter = sides(bySide)
	local tileU = perimeter / math.round(perimeter / TILE)

	-- 1. corners: ends within NEAR of a neighbouring wall's inner plane
	local ends: { End } = {}
	for _, s in ordered do
		for _, p in s.panels do
			local hx = p.Size.X / 2
			local y0, y1 = p.Position.Y - p.Size.Y / 2, p.Position.Y + p.Size.Y / 2
			local gl = (p.Position + p.CFrame.RightVector * hx - s.c):Dot(s.r) -- its +X end
			local gr = (s.cr - (p.Position - p.CFrame.RightVector * hx)):Dot(s.r)
			if math.abs(gl) <= NEAR then
				table.insert(
					ends,
					{
						p = p,
						sign = 1,
						gap = gl,
						corner = cornerName(s.name, s.left),
						y0 = y0,
						y1 = y1,
					}
				)
			end
			if math.abs(gr) <= NEAR then
				table.insert(
					ends,
					{
						p = p,
						sign = -1,
						gap = gr,
						corner = cornerName(s.name, s.right),
						y0 = y0,
						y1 = y1,
					}
				)
			end
		end
	end
	local clash: { [End]: boolean } = {}
	for _, e in ends do
		clash[e] = clashes(e, 0)
	end
	-- both ends of one corner, at one height, would clash: the smaller panel
	-- loses THIN off its outer side, then runs through
	local thin: { [Part]: boolean } = {}
	for _, e in ends do
		for _, f in ends do
			if
				e.p ~= f.p
				and e.corner == f.corner
				and clash[e]
				and clash[f]
				and math.min(e.y1, f.y1) - math.max(e.y0, f.y0) > NEAR
			then
				local small = if volume(e.p) <= volume(f.p) then e.p else f.p
				if not thin[small] then
					thin[small] = true
					for _, g in ends do
						if g.p == small then
							clash[g] = clashes(g, THIN)
						end
					end
				end
			end
		end
	end
	local through, touch = 0, 0
	for _, e in ends do
		if clash[e] then
			grow(e.p, e.sign, e.gap) -- meets the other wall's inner face; that wall runs through
			touch += 1
		else
			grow(e.p, e.sign, EXTEND + e.gap)
			through += 1
		end
	end
	local thinned = 0
	for p in thin do
		p.Size -= Vector3.new(0, 0, THIN)
		p.CFrame = p.CFrame * CFrame.new(0, 0, -THIN / 2) -- the Front (inner) face stays
		thinned += 1
	end

	-- 2. joints of one wall: close a gap under NEAR so the panels just touch
	local joints = 0
	for _, s in ordered do
		for _, a in s.panels do
			for _, b in s.panels do
				if a ~= b then
					local ay0, ay1 = a.Position.Y - a.Size.Y / 2, a.Position.Y + a.Size.Y / 2
					local by0, by1 = b.Position.Y - b.Size.Y / 2, b.Position.Y + b.Size.Y / 2
					local aRight = sAt(s, a.Position - a.CFrame.RightVector * a.Size.X / 2)
					local aLeft = sAt(s, a.Position + a.CFrame.RightVector * a.Size.X / 2)
					local bLeft = sAt(s, b.Position + b.CFrame.RightVector * b.Size.X / 2)
					local bRight = sAt(s, b.Position - b.CFrame.RightVector * b.Size.X / 2)
					-- side by side: a's right end, then b's left end
					local gapS = bLeft - aRight
					if
						math.min(ay1, by1) - math.max(ay0, by0) > NEAR
						and gapS > 1e-4
						and gapS < NEAR
					then
						grow(a, -1, gapS)
						joints += 1
					end
					-- stacked: a below b, sharing some width
					local gapY = by0 - ay1
					local overlapS = math.min(aRight, bRight) - math.max(aLeft, bLeft)
					if overlapS > NEAR and gapY > 1e-4 and gapY < NEAR then
						a.Size += Vector3.new(0, gapY, 0)
						a.CFrame = a.CFrame * CFrame.new(0, gapY / 2, 0)
						joints += 1
					end
				end
			end
		end
	end

	-- 3. one image, one pattern
	local v: MaterialVariant? = if OPTION == "b" then variant() else nil
	if OPTION == "a" then
		parkVariant()
	end
	for _, s in ordered do
		for _, p in s.panels do
			local t = texOf(p)
			if OPTION == "a" then
				if t then
					local hx, hy = p.Size.X / 2, p.Size.Y / 2
					local sLeft = sAt(s, p.Position + p.CFrame.RightVector * hx)
					local top = p.Position.Y + hy
					t.ColorMapContent = Content.fromUri(IMAGE)
					t.StudsPerTileU = tileU
					t.StudsPerTileV = TILE
					t.OffsetStudsU = (SIGN_U * (sLeft + C_U)) % tileU
					t.OffsetStudsV = (SIGN_V * (K_V - top)) % TILE
					t.Transparency = 0
				end
			else
				p.Material = Enum.Material.Slate
				p.MaterialVariant = (v :: MaterialVariant).Name
				p.Color = Color3.new(1, 1, 1)
				if t then
					t.Transparency = 1 -- parked on its part, not deleted
				end
			end
		end
	end
	local lens: { string } = {}
	for _, s in ordered do
		table.insert(lens, string.format("%s %.3f", s.name, s.len))
	end
	summary = string.format(
		"[tower_walls_seamless] apply option %s: %d panels (%d restored first), %d corner ends run %.2f into the next wall, %d meet its inner face, %d panels %.2f thinner outside, %d joint gaps closed; perimeter %.3f (%s), tile U %.4f V %d",
		OPTION,
		count,
		restored,
		through,
		EXTEND,
		touch,
		thinned,
		THIN,
		joints,
		perimeter,
		table.concat(lens, ", "),
		if OPTION == "a" then tileU else TILE,
		TILE
	)
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(summary)
return summary
