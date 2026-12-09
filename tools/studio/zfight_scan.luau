--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- round 13, rule 40. Finds the z-fighting faces of zone 1 (the tower "Piece
-- carree" up to the top of the boss arena): two faces of block parts that
-- look the same way, lie less than PLANE studs apart and share an area. They
-- flicker on screen. With FIX on it mends them:
--   * two copies of one part (same size, same place): the later one is
--     parked (rule 13: ServerStorage.Zone1_Parked_Decor, ParkedFrom);
--   * otherwise, where the shared face can be seen (a point just in front of
--     it lies in no other block part: faces buried in a floor, a ceiling or
--     a wall do not flicker and are left alone), the faces of one plane are
--     put in layers: the biggest part stays, the face of each smaller one
--     overlapping it comes out along the normal to stand GAP, 2 x GAP... in
--     front of it. The part grows on that side only: its other faces stay
--     (a wall keeps its inner face, a rib stays against its wall).
-- Every part it changes keeps its first CFrame and size in R13ZOrig /
-- R13ZOrigSize. Replayable: a mended pair is GAP apart and is not found
-- again (run it again after tools/studio/crate_pier.luau; it runs itself up
-- to PASSES times, a grown face can meet a new one). Prints the count and
-- where, room by room, seen and buried. Left out: the prop slots of the
-- crates' pier (the placeholders the Blender kit replaces: their crates are
-- clones of ReplicatedStorage.QuaisProps, whose battens overlap), mesh
-- parts, unions, cylinders and wedges (no flat box faces to compare).

local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local FIX = true
local PLANE = 0.05 -- faces nearer than this flicker
local GAP = 0.06 -- the distance a mended face stands in front
local SHARE = 0.05 -- studs both ways of shared face to count
local TOP = 446 -- zone 1: parts whose bottom is under this height
local PASSES = 3

local root = workspace:WaitForChild("Piece carree")
local zone = root:WaitForChild("Zone_01_Arlong")
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor") or Instance.new("Folder")
parked.Name = "Zone1_Parked_Decor"
parked.Parent = ServerStorage

type Face = {
	part: Part,
	axis: number, -- 1..3: the part's own x, y, z
	side: number, -- 1: the + face, 0: the - face
	n: Vector3,
	d: number,
	c: Vector3,
	u: Vector3,
	v: Vector3,
	hu: number,
	hv: number,
}
type Hit = { f: Face, g: Face, gap: number }

-- where a part is, for the report: its room, else its top folder
local function place(p: Instance): string
	local salles = zone:FindFirstChild("Salles")
	local node: Instance? = p
	while node and node.Parent do
		if node.Parent == salles or node.Parent == root then
			return node.Name
		end
		node = node.Parent
	end
	return p:GetFullName()
end

local function inSlots(p: Instance): boolean
	local node = p.Parent
	while node and node ~= root do
		if node.Name == "PropSlots" then
			return true
		end
		node = node.Parent
	end
	return false
end

local function key(n: Vector3, slot: number): string
	return string.format(
		"%d,%d,%d|%d",
		math.round(n.X * 1000),
		math.round(n.Y * 1000),
		math.round(n.Z * 1000),
		slot
	)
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

-- every pair of faces that look the same way, less than PLANE apart, and
-- share more than SHARE studs both ways
local function scan(): ({ Hit }, number)
	local parts: { Part } = {}
	for _, d in root:GetDescendants() do
		if
			d:IsA("Part")
			and d.Shape == Enum.PartType.Block
			and d.Transparency < 1
			and d.Position.Y - d.Size.Y / 2 < TOP
			and not inSlots(d)
		then
			table.insert(parts, d)
		end
	end
	local buckets: { [string]: { Face } } = {}
	local faces: { Face } = {}
	for _, p in parts do
		local cf, size = p.CFrame, p.Size
		local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
		local half = { size.X / 2, size.Y / 2, size.Z / 2 }
		for a = 1, 3 do
			local u, v = a % 3 + 1, (a + 1) % 3 + 1
			for _, side in { 0, 1 } do
				local n = if side == 1 then axes[a] else -axes[a]
				local f: Face = {
					part = p,
					axis = a,
					side = side,
					n = n,
					d = n:Dot(cf.Position) + half[a],
					c = cf.Position + n * half[a],
					u = axes[u],
					v = axes[v],
					hu = half[u],
					hv = half[v],
				}
				table.insert(faces, f)
				local k = key(n, math.floor(f.d / 0.1))
				buckets[k] = buckets[k] or {}
				table.insert(buckets[k], f)
			end
		end
	end
	local hits: { Hit } = {}
	local seen: { [Face]: { [Face]: boolean } } = {}
	for _, f in faces do
		local slot = math.floor(f.d / 0.1)
		for s = slot - 1, slot + 1 do
			for _, g in buckets[key(f.n, s)] or {} do
				if
					g.part ~= f.part
					and f.n:Dot(g.n) > 0.9999
					and math.abs(f.d - g.d) < PLANE
					and not (seen[g] and seen[g][f])
				then
					local least = math.huge
					for _, axis in { f.u, f.v, g.u, g.v } do
						least = math.min(least, shared(f, g, axis))
					end
					if least > SHARE then
						seen[f] = seen[f] or {}
						seen[f][g] = true
						table.insert(hits, { f = f, g = g, gap = math.abs(f.d - g.d) })
					end
				end
			end
		end
	end
	return hits, #parts
end

local function volume(p: Part): number
	return p.Size.X * p.Size.Y * p.Size.Z
end
local function keep(p: Part)
	if p:GetAttribute("R13ZOrig") == nil then
		p:SetAttribute("R13ZOrig", p.CFrame)
		p:SetAttribute("R13ZOrigSize", p.Size)
	end
end
local function twins(a: Part, b: Part): boolean
	return (a.Position - b.Position).Magnitude < 1e-3
		and (a.Size - b.Size).Magnitude < 1e-3
		and a.CFrame.RightVector:Dot(b.CFrame.RightVector) > 0.9999
		and a.CFrame.UpVector:Dot(b.CFrame.UpVector) > 0.9999
end

-- is `q` inside a visible block part other than `a` and `b`
local probe = OverlapParams.new()
local function covered(q: Vector3, a: Part, b: Part): boolean
	for _, other in workspace:GetPartBoundsInBox(CFrame.new(q), Vector3.one * 0.01, probe) do
		if
			other ~= a
			and other ~= b
			and other:IsA("Part")
			and other.Shape == Enum.PartType.Block
			and other.Transparency < 0.5
		then
			local l = other.CFrame:PointToObjectSpace(q)
			local h = other.Size / 2
			if math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end

-- can the shared face of `h` be seen: five points of it (its middle and
-- near its corners), each just in front of the front one of the two faces
local function seen(h: Hit): boolean
	local f, g = h.f, h.g
	local front = math.max(f.d, g.d) + 0.03
	local mid: { number } = {}
	local wide: { number } = {}
	for i, axis in { f.u, f.v } do
		local function span(x: Face): (number, number)
			local c = x.c:Dot(axis)
			local r = math.abs(x.u:Dot(axis)) * x.hu + math.abs(x.v:Dot(axis)) * x.hv
			return c - r, c + r
		end
		local a1, a2 = span(f)
		local b1, b2 = span(g)
		local lo, hi = math.max(a1, b1), math.min(a2, b2)
		mid[i], wide[i] = (lo + hi) / 2, (hi - lo) / 2 * 0.8
	end
	local base = f.c + f.u * (mid[1] - f.c:Dot(f.u)) + f.v * (mid[2] - f.c:Dot(f.v))
	for _, k in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local s = base + f.u * k[1] * wide[1] + f.v * k[2] * wide[2]
		local q = s + f.n * (front - f.n:Dot(s))
		if not covered(q, f.part, g.part) then
			return true
		end
	end
	return false
end

-- mends the seen hits: parks copies, then layers each plane's faces
local function mend(hits: { Hit }): (number, number)
	local parkedCount, moved = 0, 0
	local gone: { [Part]: boolean } = {}
	for _, h in hits do
		local a, b = h.f.part, h.g.part
		if not gone[a] and not gone[b] and twins(a, b) then
			gone[b] = true
			b:SetAttribute("ParkedFrom", b.Parent and b.Parent:GetFullName() or "")
			b:SetAttribute("R13ZTwinOf", a:GetFullName())
			b.Parent = parked
			parkedCount += 1
		end
	end
	-- the planes: faces joined by a hit
	local links: { [Face]: { Face } } = {}
	for _, h in hits do
		if not gone[h.f.part] and not gone[h.g.part] then
			links[h.f] = links[h.f] or {}
			links[h.g] = links[h.g] or {}
			table.insert(links[h.f], h.g)
			table.insert(links[h.g], h.f)
		end
	end
	-- per part, per own axis, per side: how far it must go out
	local want: { [Part]: { [number]: { [number]: number } } } = {}
	local done: { [Face]: boolean } = {}
	for start in links do
		if not done[start] then
			local plane: { Face } = {}
			local stack = { start }
			done[start] = true
			while #stack > 0 do
				local x = table.remove(stack) :: Face
				table.insert(plane, x)
				for _, y in links[x] do
					if not done[y] then
						done[y] = true
						table.insert(stack, y)
					end
				end
			end
			-- biggest first; each takes the lowest layer none of its
			-- overlapping neighbours already has
			table.sort(plane, function(x: Face, y: Face): boolean
				local vx, vy = volume(x.part), volume(y.part)
				if vx ~= vy then
					return vx > vy
				end
				return x.part:GetFullName() < y.part:GetFullName()
			end)
			local layer: { [Face]: number } = {}
			local top0 = -math.huge
			for _, x in plane do
				local taken: { [number]: boolean } = {}
				for _, y in links[x] do
					if layer[y] then
						taken[layer[y]] = true
					end
				end
				local k = 0
				while taken[k] do
					k += 1
				end
				layer[x] = k
				if k == 0 then
					top0 = math.max(top0, x.d)
				end
			end
			for _, x in plane do
				if layer[x] > 0 then
					local need = top0 + layer[x] * GAP - x.d
					local p = x.part
					want[p] = want[p] or {}
					want[p][x.axis] = want[p][x.axis] or {}
					want[p][x.axis][x.side] = math.max(want[p][x.axis][x.side] or 0, need)
				end
			end
		end
	end
	for p, axes in want do
		keep(p)
		local grow, shift = Vector3.zero, Vector3.zero
		for axis, sides in axes do
			local unit = if axis == 1
				then Vector3.xAxis
				elseif axis == 2 then Vector3.yAxis
				else Vector3.zAxis
			local plus, minus = sides[1] or 0, sides[0] or 0
			grow += unit * (plus + minus)
			shift += unit * (plus - minus) / 2
		end
		-- the part's own +z is -LookVector: CFrame.new(shift) is in its frame
		p.Size += grow
		p.CFrame = p.CFrame * CFrame.new(shift)
		moved += 1
	end
	return parkedCount, moved
end

local function split(hits: { Hit }): ({ Hit }, number)
	local visible: { Hit } = {}
	for _, h in hits do
		if seen(h) then
			table.insert(visible, h)
		end
	end
	return visible, #hits - #visible
end

local hits, count = scan()
local found = #hits
local visible, buried = split(hits)
local byPlace: { [string]: number } = {}
local byPair: { [string]: number } = {}
for _, h in visible do
	local where = place(h.f.part)
	byPlace[where] = (byPlace[where] or 0) + 1
	local names = { h.f.part.Name, h.g.part.Name }
	table.sort(names)
	local k = `{where}: {names[1]} / {names[2]}`
	byPair[k] = (byPair[k] or 0) + 1
end

local parkedTotal, movedTotal, passes = 0, 0, 0
local left = #visible
if FIX then
	local recording = ChangeHistoryService:TryBeginRecording("zfight_scan")
	while #visible > 0 and passes < PASSES do
		passes += 1
		local p, m = mend(visible)
		parkedTotal += p
		movedTotal += m
		visible = split((scan()))
	end
	left = #visible
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
end

local places: { string } = {}
for where, n in byPlace do
	table.insert(places, `{where} {n}`)
end
table.sort(places)
local pairsList: { string } = {}
for k, n in byPair do
	table.insert(pairsList, `{n} {k}`)
end
table.sort(pairsList)
local summary =
	`[zfight_scan] {count} block parts, {found} coplanar overlapping face pairs, {buried} buried (not seen), {found - buried} seen: {table.concat(
		places,
		"; "
	)}`
if FIX then
	summary ..= `; mended in {passes} passes: {parkedTotal} copies parked, {movedTotal} parts grown on a face; seen pairs left {left}`
end
print(summary)
for _, line in pairsList do
	print("  " .. line)
end
return summary
