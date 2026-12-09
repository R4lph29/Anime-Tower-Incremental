-- Review fixes 2026-12-04 (rules 57, 58 and 60), Edit mode only. Then run
-- tools/studio/tower_walls_seamless.luau (MODE "apply", OPTION "a") so the new
-- panels get the walls' one image with world offsets, and
-- tools/studio/decor_pass_tower.luau (M.build) for the trims, pillars and
-- the entrance frame.
--   * rule 58: the blue cell walls go on over the white upper shell from the
--     top of the zone 1 panels (local y 172.22) up to BAND_BOT, above the last
--     zone 1 door (the boss door, step 88, top 214.18, its sign 216.83), with
--     the door of step 77 and the boss door kept open. Then a band in zone 2
--     colours (zone 2 is "Helion Sands": rust-red brick with two brass
--     lines) all round the shaft, BAND_BOT to BAND_TOP. The new panels are
--     "Travée calcaire" parts cloned from the zone 1 panels, in the same planes,
--     in Murs_verticaux.<side>, so tower_walls_seamless treats them like the
--     others.
--     What stood there is parked, never deleted: the white cladding of floors
--     E08 and E09 (Murs_etages) and their indigo posts (Piliers_bois) go to
--     ServerStorage.Zone1_Parked_Decor.Upper_shell_E08_E09; the zone 2 shell
--     (Enceinte_fermee) now starts at BAND_TOP (a part wholly under it is
--     parked; the others keep their first CFrame and Size in RFW_* attributes).
--   * rule 60: the doorway of step 33 (no room behind it) is closed with the
--     same wall; the tower entrance door (Porte_traversee) is moved back flush
--     against the Sud wall.
-- MODE "restore" undoes all of it. Never saves.
local MODE = "apply"
local BAND_BOT, BAND_TOP = 217.2, 220.2 -- local y (tower frame T), world + 163.4
local TOP0 = 172.22 -- top of the zone 1 panels
local BRICK = Color3.fromRGB(150, 52, 40)
local BRASS = Color3.fromRGB(214, 160, 62)
local TAG = "ReviewFix_20261204"

local root = workspace["Piece carree"]
local MV = root.Zone_01_Arlong.Murs_verticaux
local SS = game:GetService("ServerStorage")
local P = SS:FindFirstChild("Zone1_Parked_Decor")
if not P then
	P = Instance.new("Folder")
	P.Name = "Zone1_Parked_Decor"
	P.Parent = SS
end
local function parkFolder(n)
	local f = P:FindFirstChild(n) or Instance.new("Folder")
	f.Name = n
	f.Parent = P
	return f
end
local sudPanel = MV.Sud:FindFirstChildWhichIsA("BasePart", true)
assert(sudPanel, "no Sud panel")
local R = sudPanel.CFrame.Rotation
local T = CFrame.new(4987.9, 163.4, -87.2) * R
-- inner planes (tower frame): Est x, Ouest x, Nord z, Sud z
local XL, XR, ZN, ZS = -41.99, 42.05, -42.03, 42.01
local log = {}

local function lbox(cf, sz)
	local l = T:ToObjectSpace(cf)
	local h, r = sz / 2, l.Rotation
	local ex = Vector3.new(
		math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
		math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
		math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
	)
	return l.Position - ex, l.Position + ex
end

local function park(inst, folder)
	inst:SetAttribute("RFW_From", inst.Parent:GetFullName())
	inst.Parent = parkFolder(folder)
end
local function unpark(folder)
	local f = P:FindFirstChild(folder)
	if not f then
		return 0
	end
	local n = 0
	for _, c in f:GetChildren() do
		local from = c:GetAttribute("RFW_From")
		if from then
			local cur = game
			for seg in from:gmatch("[^%.]+") do
				cur = cur and cur:FindFirstChild(seg)
			end
			if cur then
				c:SetAttribute("RFW_From", nil)
				c.Parent = cur
				n += 1
			end
		end
	end
	return n
end

-- the new pieces of this script, found by their tag: parked on a re-run
local function parkOurs()
	local n = 0
	for _, d in root:GetDescendants() do
		if d:GetAttribute(TAG) then
			d:SetAttribute(TAG, nil)
			d:SetAttribute("ParkedFrom", d.Parent:GetFullName())
			d.Parent = parkFolder("ReviewFix_walls_replaced")
			n += 1
		end
	end
	return n
end

-- 1. undo a previous run (also the whole of MODE "restore")
log.unparked = unpark("Upper_shell_E08_E09") + unpark("Enceinte_below_band")
for _, p in root.Enceinte_fermee:GetDescendants() do
	if p:IsA("BasePart") and p:GetAttribute("RFW_CFrame") then
		p.CFrame = p:GetAttribute("RFW_CFrame")
		p.Size = p:GetAttribute("RFW_Size")
	end
end
local door = root.Porte_traversee
if door:GetAttribute("RFW_Pivot") then
	door:PivotTo(door:GetAttribute("RFW_Pivot"))
end
log.ours = parkOurs()
if MODE == "restore" then
	return "restore: "
		.. log.unparked
		.. " parked pieces back, "
		.. log.ours
		.. " new pieces parked"
end

-- 2. park the white cladding and posts of floors E08 and E09
local nPark = 0
for _, m in root.Murs_etages:GetChildren() do
	if m.Name:match("^E0[89]_") then
		park(m, "Upper_shell_E08_E09")
		nPark += 1
	end
end
for _, m in root.Piliers_bois:GetChildren() do
	if m.Name:match("_E0[89]$") then
		park(m, "Upper_shell_E08_E09")
		nPark += 1
	end
end
log.parked = nPark

-- 3. the zone 2 shell starts at BAND_TOP
local nCut, nOut = 0, 0
for _, p in root.Enceinte_fermee:GetChildren() do
	if p:IsA("BasePart") then
		local lo, hi = lbox(p.CFrame, p.Size)
		if hi.Y <= BAND_TOP + 0.01 then
			park(p, "Enceinte_below_band")
			nOut += 1
		elseif lo.Y < BAND_TOP - 0.01 then
			if not p:GetAttribute("RFW_CFrame") then
				p:SetAttribute("RFW_CFrame", p.CFrame)
				p:SetAttribute("RFW_Size", p.Size)
			end
			local cut = BAND_TOP - lo.Y
			-- grow down along the part's own up axis: its Y is world up here
			p.Size -= Vector3.new(0, cut, 0)
			p.CFrame += Vector3.new(0, cut / 2, 0)
			nCut += 1
		end
	end
end
log.shell = ("%d cut, %d parked"):format(nCut, nOut)

-- 4. new wall pieces in the planes of the zone 1 panels
local src = {}
for _, s in MV:GetChildren() do
	for _, p in s:GetChildren() do
		if
			p:IsA("Part")
			and p.Name == "Travée calcaire"
			and p:FindFirstChildOfClass("Texture")
		then
			src[s.Name] = src[s.Name] or p
		end
	end
end
-- a piece of wall `side` over along-wall a0..a1, y0..y1, 2 studs thick
local function piece(side, a0, a1, y0, y1)
	local s = src[side]
	local p = s:Clone()
	for _, k in { "TWS_CFrame", "TWS_Size", "TWS_Material", "TWS_Variant", "TWS_Color" } do
		p:SetAttribute(k, nil)
	end
	local t = p:FindFirstChildOfClass("Texture")
	for _, k in { "TWS_Image", "TWS_U", "TWS_V", "TWS_TileU", "TWS_TileV", "TWS_Transparency" } do
		t:SetAttribute(k, nil)
	end
	local lo, hi
	if side == "Nord" then
		lo, hi = Vector3.new(a0, y0, ZN - 2), Vector3.new(a1, y1, ZN)
	elseif side == "Sud" then
		lo, hi = Vector3.new(a0, y0, ZS), Vector3.new(a1, y1, ZS + 2)
	elseif side == "Est" then
		lo, hi = Vector3.new(XL - 2, y0, a0), Vector3.new(XL, y1, a1)
	else
		lo, hi = Vector3.new(XR, y0, a0), Vector3.new(XR + 2, y1, a1)
	end
	-- the panel's own axes: X along the wall, Y up, Z through it (Front = inner face)
	local size = hi - lo
	local along = (side == "Nord" or side == "Sud") and size.X or size.Z
	p.Size = Vector3.new(along, size.Y, 2)
	p.CFrame = CFrame.new((T * CFrame.new((lo + hi) / 2)).Position) * s.CFrame.Rotation
	p:SetAttribute(TAG, "upper blue wall")
	p.Parent = s.Parent
	return p
end
local n = 0
-- Nord, Est: whole
piece("Nord", XL, XR, TOP0, BAND_BOT)
piece("Est", ZN, ZS, TOP0, BAND_BOT)
-- Sud: the door of step 77 (x XL..-28.0, y 173.43..189.43)
piece("Sud", -28.0, XR, TOP0, BAND_BOT)
piece("Sud", XL, -28.0, TOP0, 173.43)
piece("Sud", XL, -28.0, 189.43, BAND_BOT)
-- Ouest: the boss door (z 28.0..ZS, y 198.18..214.18)
piece("Ouest", ZN, 28.0, TOP0, BAND_BOT)
piece("Ouest", 28.0, ZS, TOP0, 198.18)
piece("Ouest", 28.0, ZS, 214.18, BAND_BOT)
-- rule 60: the doorway of step 33 closed with the same wall
piece("Sud", XL, -27.97, 74.43, 90.43):SetAttribute(TAG, "step 33 doorway closed")
n = 9

-- 5. the zone 2 band, in the wall planes, and its two brass lines
local F = root:FindFirstChild("Tour_Zone2Band") or Instance.new("Folder")
F.Name = "Tour_Zone2Band"
F:SetAttribute(TAG, nil)
F.Parent = root
local function box(name, lo, hi, mat, col)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanQuery = false
	p.CanCollide = false
	p.Material = mat
	p.Color = col
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = hi - lo
	p.CFrame = T * CFrame.new((lo + hi) / 2)
	p:SetAttribute(TAG, "zone 2 band")
	p.Parent = F
	return p
end
-- rule 40 (no flicker): the zone 2 shell above (Enceinte_fermee) sits in
-- the same planes and reaches 0.06 into the band, so the band's outer faces
-- stop OX inside the shell's, its inner faces stand IN in front of the
-- shell's, and the four pieces butt at the corners (no shared top face)
local OX, IN = 1.9, 0.15
box(
	"Band_Nord",
	Vector3.new(XL - OX, BAND_BOT, ZN - OX),
	Vector3.new(XR + OX, BAND_TOP, ZN + IN),
	Enum.Material.Brick,
	BRICK
)
box(
	"Band_Sud",
	Vector3.new(XL - OX, BAND_BOT, ZS - IN),
	Vector3.new(XR + OX, BAND_TOP, ZS + OX),
	Enum.Material.Brick,
	BRICK
)
box(
	"Band_Est",
	Vector3.new(XL - OX, BAND_BOT, ZN + IN),
	Vector3.new(XL + IN, BAND_TOP, ZS - IN),
	Enum.Material.Brick,
	BRICK
)
box(
	"Band_Ouest",
	Vector3.new(XR - IN, BAND_BOT, ZN + IN),
	Vector3.new(XR + OX, BAND_TOP, ZS - IN),
	Enum.Material.Brick,
	BRICK
)
local LO = IN + 0.14 -- brass proud of the band
for i, y in { BAND_BOT + 0.3, BAND_TOP - 0.6 } do
	local y1 = y + 0.3
	box(
		"Brass" .. i .. "_Nord",
		Vector3.new(XL + LO, y, ZN - 0.1),
		Vector3.new(XR - LO, y1, ZN + LO),
		Enum.Material.Metal,
		BRASS
	)
	box(
		"Brass" .. i .. "_Sud",
		Vector3.new(XL + LO, y, ZS - LO),
		Vector3.new(XR - LO, y1, ZS + 0.1),
		Enum.Material.Metal,
		BRASS
	)
	box(
		"Brass" .. i .. "_Est",
		Vector3.new(XL - 0.1, y, ZN),
		Vector3.new(XL + LO, y1, ZS),
		Enum.Material.Metal,
		BRASS
	)
	box(
		"Brass" .. i .. "_Ouest",
		Vector3.new(XR - LO, y, ZN),
		Vector3.new(XR + 0.1, y1, ZS),
		Enum.Material.Metal,
		BRASS
	)
end

-- 6. rule 60: the tower entrance door flush against the Sud wall
local dhi = -Vector3.one * 1e9
for _, d in door:GetDescendants() do
	if d:IsA("BasePart") then
		local _, h = lbox(d.CFrame, d.Size)
		dhi = dhi:Max(h)
	end
end
if not door:GetAttribute("RFW_Pivot") then
	door:SetAttribute("RFW_Pivot", door:GetPivot())
end
local shift = ZS - dhi.Z
door:PivotTo(door:GetPivot() + T:VectorToWorldSpace(Vector3.new(0, 0, shift)))
log.door = ("entrance moved %.2f studs back"):format(shift)

return ("apply: parked %d (E08/E09 cladding and posts), shell %s, %d wall pieces, band of %d parts, %s, unparked first %d, re-parked %d"):format(
	log.parked,
	log.shell,
	n,
	#F:GetChildren(),
	log.door,
	log.unparked,
	log.ours
)
