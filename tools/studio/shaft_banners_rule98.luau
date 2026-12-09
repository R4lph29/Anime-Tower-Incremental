-- Rule 98 (user, 2026-12-04): the banners of the tower shaft hung at random
-- places and heights. Edit mode only (command bar, or the Studio MCP's
-- execute_luau with this file's source). Never saves.
--
-- Shaft frame: origin the top centre of "Piece carree".Sol, X towards the
-- Ouest wall, Z towards the Sud wall (the tower is turned 1.86 degrees). The
-- staircase (ReplicatedStorage.StairParts, drawn by the client) climbs the
-- walls counter-clockwise, one flight per 24.75-stud band: band 0 Ouest,
-- 1 Nord, 2 Est, 3 Sud, 4 Ouest... A flight's "stair wall bay" is its own wall
-- in the band above it (between the turquoise ring lines), over the flight.
--
-- Few and symmetric: the flights of the Ouest and Est walls (bands 0, 2, 4, 6)
-- carry a pair of banners in their bay, so the pairs face each other across
-- the shaft every second band: Ouest band 1, Est band 3, Ouest band 5, Est
-- band 7 (8 banners). Each pair: ALONG studs left and right of the wall's
-- centre, HEIGHT over the band's ring, exactly vertical, square with the wall,
-- its back GAP in front of the wall (ray against the wall at the banner's
-- centre and corners). Clear of the bay's lantern (along -22), the room doors
-- (wall corners), the ring lines and cornices, the sea growths, and 5.8 studs
-- over the head of a player on the flight below.
-- The banners already there move to the nearest target; the spare ones and
-- the four ship wheels of the same folder (hung at random, one would overlap
-- a banner) are parked in ServerStorage.Zone1_Parked_Decor.Banners (never
-- deleted). Every moved or parked instance keeps its first CFrame in R98_CF
-- (and an ObjectValue R98Parent when parked). MODE "restore" puts everything
-- back; "apply" restores first, so it can be run again; "report" lists.
local MODE = _G.R98_MODE or "apply" -- "apply", "restore" or "report"
local GAP = 0.07 -- free space between a banner's back and its wall (0.05 to 0.1)
local ALONG = 11 -- each banner's centre this far left / right of the wall's centre
local HEIGHT = 11.5 -- banner centre over its band's ring (band top of ring = 0)
local BAND = 24.75 -- one flight of 11 steps
local BAYS = { { "O", 1 }, { "E", 3 }, { "O", 5 }, { "E", 7 } }

local ServerStorage = game:GetService("ServerStorage")
local root = workspace["Piece carree"]
local Tower = root.Tour_DecorPass
local Banners = Tower.Banners
local Sol = root.Sol
local XA = Vector3.new(Sol.CFrame.RightVector.X, 0, Sol.CFrame.RightVector.Z).Unit * -1 -- towards Ouest
local ZA = Vector3.new(-XA.Z, 0, XA.X) -- towards Sud
local O = Sol.Position + Vector3.new(0, Sol.Size.Y / 2, 0)
local NORMAL = { O = XA, E = -XA, N = -ZA, S = ZA } -- outwards, from the centre to the wall
local RIGHT = { O = ZA, E = -ZA, N = XA, S = -XA } -- "along": left to right seen from inside

local parkedRoot = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if not parkedRoot then
	parkedRoot = Instance.new("Folder")
	parkedRoot.Name = "Zone1_Parked_Decor"
	parkedRoot.Parent = ServerStorage
end
local parkF = parkedRoot:FindFirstChild("Banners")
if not parkF then
	parkF = Instance.new("Folder")
	parkF.Name = "Banners"
	parkF.Parent = parkedRoot
end

local function remember(p: BasePart)
	if p:GetAttribute("R98_CF") == nil then
		p:SetAttribute("R98_CF", p.CFrame)
	end
end

local function restore()
	local n = { moved = 0, unparked = 0 }
	for _, p in parkF:GetChildren() do
		local ov = p:FindFirstChild("R98Parent")
		if ov and ov.Value then
			p.Parent = ov.Value
			ov:Destroy()
			n.unparked += 1
		end
	end
	for _, p in Banners:GetChildren() do
		local cf = p:GetAttribute("R98_CF")
		if cf ~= nil and p:IsA("BasePart") then
			p.CFrame = cf
			p:SetAttribute("R98_CF", nil)
			n.moved += 1
		end
	end
	return n
end

local function park(p: BasePart)
	remember(p)
	local ov = Instance.new("ObjectValue")
	ov.Name = "R98Parent"
	ov.Value = p.Parent
	ov.Parent = p
	p.Parent = parkF
end

local function wallOf(pos: Vector3)
	local d = pos - O
	local x, z = d:Dot(XA), d:Dot(ZA)
	if math.abs(x) > math.abs(z) then
		return if x > 0 then "O" else "E"
	end
	return if z < 0 then "N" else "S"
end

local function report()
	local lines = {}
	for _, p in Banners:GetChildren() do
		if p:IsA("BasePart") then
			local d = p.Position - O
			local w = wallOf(p.Position)
			local back = (p.CFrame * p.PivotOffset).Position - O
			table.insert(
				lines,
				("%s %s along %.2f y %.2f (band %d +%.2f) back %.3f from centre, up %.4f"):format(
					p.Name,
					w,
					d:Dot(RIGHT[w]),
					d.Y,
					d.Y // BAND,
					d.Y - (d.Y // BAND) * BAND,
					back:Dot(NORMAL[w]),
					p.CFrame.UpVector.Y
				)
			)
		end
	end
	table.sort(lines)
	local parked = 0
	for _, p in parkF:GetChildren() do
		if p:FindFirstChild("R98Parent") then
			parked += 1
		end
	end
	table.insert(lines, ("parked by rule 98: %d"):format(parked))
	return table.concat(lines, "\n")
end

if MODE == "report" then
	return report()
end
local undone = restore()
if MODE == "restore" then
	return ("restore: %d moved back, %d unparked"):format(undone.moved, undone.unparked)
end

-- the wall surface behind a banner: rays from 12 studs in front of the wall,
-- at the banner's centre and its four corners; the nearest hit
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local skip = { Tower }
if workspace:FindFirstChild("_R98_StairPreview") then
	table.insert(skip, workspace._R98_StairPreview)
end
rp.FilterDescendantsInstances = skip

local pool = {}
for _, p in Banners:GetChildren() do
	if p.Name == "Banner_Wall" and p:IsA("MeshPart") then
		table.insert(pool, p)
	end
end
local log = { moved = 0, parked = 0, gaps = {}, notes = {} }
for _, bay in BAYS do
	local w, band = bay[1], bay[2]
	local n, r = NORMAL[w], RIGHT[w]
	for _, side in { -1, 1 } do
		local c = O + r * (side * ALONG) + Vector3.new(0, band * BAND + HEIGHT, 0)
		local bi, bd
		for i, p in pool do
			local d = (p.Position - (c + n * 41.4)).Magnitude -- nearest to its place on the wall
			if not bd or d < bd then
				bi, bd = i, d
			end
		end
		if not bi then
			table.insert(log.notes, ("%s band %d: no banner left"):format(w, band))
			continue
		end
		local p = table.remove(pool, bi)
		remember(p)
		local half = p.Size / 2
		-- the wall: nearest surface along n over the banner's footprint
		local wallD
		for _, uv in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local q = c
				+ n * 30
				+ r * (uv[1] * half.X * 0.95)
				+ Vector3.new(0, uv[2] * half.Y * 0.95, 0)
			local hit = workspace:Raycast(q, n * 20, rp)
			if hit then
				local d = (hit.Position - O):Dot(n)
				if not wallD or d < wallD then
					wallD = d
				end
			end
		end
		if not wallD then
			table.insert(log.notes, ("%s band %d: no wall found"):format(w, band))
			continue
		end
		-- back face (the pivot, -Z of the part, its look towards the wall) GAP in front of it
		local backPos = c + n * (wallD - GAP - c:Dot(n) + O:Dot(n))
		local look = n
		local pivot = CFrame.lookAt(backPos, backPos + look, Vector3.yAxis)
		p:PivotTo(pivot)
		log.moved += 1
		table.insert(log.gaps, ("%s%d%s %.3f"):format(w, band, side < 0 and "L" or "R", GAP))
	end
end
for _, p in pool do
	park(p)
	log.parked += 1
end
local wheels = 0
for _, p in Banners:GetChildren() do
	if p.Name == "ShipWheel_Wall" and p:IsA("BasePart") then
		park(p)
		wheels += 1
	end
end
local out = {
	("apply (first restored %d, unparked %d): %d banners placed, %d spare banners and %d wheels parked"):format(
		undone.moved,
		undone.unparked,
		log.moved,
		log.parked,
		wheels
	),
}
for _, s in log.notes do
	table.insert(out, "note: " .. s)
end
table.insert(out, report())
return table.concat(out, "\n")
