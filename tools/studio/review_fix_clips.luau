-- Review fixes 2026-12-04 (rule 61), Edit mode only: no decor of a room's
-- Décor.Decor_Pass (built by decor_pass_rooms.luau / decor_pass_crates.luau)
-- goes into
--   * the runtime boards, which only exist in Play: each room's panel sign,
--     guide board and the guide's two posts (QuaisWorld.sign / guide, posts as
--     QuaisWorldService builds them), the den's two chest boards, the titres
--     index board, the rebirth sign;
--   * the room's place props: everything in its Décor outside Decor_Pass
--     thicker than 0.25 (mooring posts, the seized ships, the door posts, the
--     pier props...).
-- A box part that clips is cut where it clips: the slice beside the obstacle
-- is pulled back along the axis that loses least (so a pilaster gets a notch
-- behind a guide post or beside a ship, a course a notch behind a post), the
-- rest keeps its shape. A slice thinner than 0.25 goes. A mesh that clips is
-- parked. Originals are parked in ServerStorage.Zone1_Parked_Decor.Clip_fixed
-- (an ObjectValue "ClipParent" keeps where they were); the cut pieces carry
-- the attribute ClipPiece. Run it after any rebuild of a room's Decor_Pass;
-- MODE "restore" puts the originals back. Never saves.
-- Then rule 40 (no flicker): a cut face can land on the plane of another
-- face turned the same way (what tools/studio/zfight_scan.luau finds). Each
-- such pair in a room whose shared face can be seen (the scan's own test: a
-- point just in front of it lies in no other queryable block part) is
-- opened: the face of the room's Decor_Pass piece (a cut piece first, else
-- the one that moves least) goes back to GAP behind the other one. Parts only shrink, so nothing new can clip. A
-- Decor_Pass part that is not a cut piece keeps its first CFrame and Size in
-- ClipDeflickCF / ClipDeflickSize (restore puts them back).
local MODE = "apply" -- "apply" or "restore"
local CLEAR = 0.08 -- free space left between a cut face and the obstacle
local MINT = 0.25 -- the thinnest slice kept
local THIN = 0.25 -- place props thinner than this (inlays, liners) are no obstacle
-- each kind of piece stops a different distance short of the obstacle, so two
-- pieces cut by one obstacle never end on one plane (rule 40: no flicker)
local KIND = { -- first match wins (CapLine before Cap); steps of 0.07 > the scan's 0.05
	{ "CapLine", 0.21 },
	{ "BaseCourse", 0.07 },
	{ "Shaft", 0 },
	{ "Plinth", 0.14 },
	{ "Cap", 0.28 },
	{ "Frieze", 0.35 },
}
local function clearOf(name)
	for _, k in KIND do
		if name:find(k[1], 1, true) then
			return CLEAR + k[2]
		end
	end
	return CLEAR + 0.42
end
local SLICE = 0.2 -- a slice thinner than this is left out (no sliver on a floor or a wall)

local ServerStorage = game:GetService("ServerStorage")
local QW = require(game.ReplicatedStorage.Shared.Core.QuaisWorld)
local QL = require(game.ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local Salles = workspace["Piece carree"].Zone_01_Arlong.Salles
local parkedRoot = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if not parkedRoot then
	parkedRoot = Instance.new("Folder")
	parkedRoot.Name = "Zone1_Parked_Decor"
	parkedRoot.Parent = ServerStorage
end
local pk = parkedRoot:FindFirstChild("Clip_fixed")
if not pk then
	pk = Instance.new("Folder")
	pk.Name = "Clip_fixed"
	pk.Parent = parkedRoot
end

if MODE == "restore" then
	local n = 0
	for _, room in Salles:GetChildren() do
		local dp = room:FindFirstChild("Décor") and room["Décor"]:FindFirstChild("Decor_Pass")
		for _, p in dp and dp:GetDescendants() or {} do
			if p:GetAttribute("ClipPiece") then
				p:Destroy()
			elseif p:GetAttribute("ClipDeflickCF") then
				p.CFrame = p:GetAttribute("ClipDeflickCF")
				p.Size = p:GetAttribute("ClipDeflickSize")
				p:SetAttribute("ClipDeflickCF", nil)
				p:SetAttribute("ClipDeflickSize", nil)
			end
		end
	end
	for _, p in pk:GetChildren() do
		local ov = p:FindFirstChild("ClipParent")
		if ov and ov.Value then
			p.Parent = ov.Value
			ov:Destroy()
			n += 1
		end
	end
	return ("restore: %d originals back"):format(n)
end

-- obstacles: { cf, size, name }
local obstacles = {}
local function add(name, cf, size)
	table.insert(obstacles, { cf = cf, size = size, name = name })
end
local function v3(t)
	return Vector3.new(t.x, t.y, t.z)
end
local function board(name, s)
	local c = v3(s.center)
	local cf = CFrame.lookAt(c, c + v3(s.facing))
	add(name, cf, v3(s.size))
	return cf
end
for _, room in QW.rooms() do
	local s = QW.sign(room.id)
	if s then
		board("Sign_" .. room.id, s)
	end
	local g = QW.guide(room.id)
	if g then
		local cf = board("Guide_" .. room.id, g)
		if not QL.hungGuides[room.id] then
			local side = QL.guidePost
			local top = g.center.y + g.size.y / 2 + side / 2
			local h = top - room.floorY
			for _, edge in { -1, 1 } do
				local off = CFrame.new(
					(g.size.x / 2 - side / 2) * edge,
					top - h / 2 - g.center.y,
					g.size.z / 2 + side / 2
				)
				add("GuidePost_" .. room.id, cf * off, Vector3.new(side, h, side))
			end
		end
	end
end
for name, b in QL.boards or {} do
	board("Board_" .. name, b)
end
if QW.rebirthSign then
	local rs = QW.rebirthSign()
	if rs then
		board("Sign_rebirth", rs)
	end
end
local nRuntime = #obstacles

-- the cut: p's box minus o's box, in p's frame (o's box seen in p's frame,
-- grown by CLEAR); returns the new boxes {lo, hi} or nil when no clip
local AX = { "X", "Y", "Z" }
local function vset(v, a, x)
	local t = { X = v.X, Y = v.Y, Z = v.Z }
	t[a] = x
	return Vector3.new(t.X, t.Y, t.Z)
end
local function obbInFrame(frame, o, clear)
	local l = frame:ToObjectSpace(o.cf)
	local h = o.size / 2
	local ex = Vector3.new(
		math.abs(l.XVector.X) * h.X + math.abs(l.YVector.X) * h.Y + math.abs(l.ZVector.X) * h.Z,
		math.abs(l.XVector.Y) * h.X + math.abs(l.YVector.Y) * h.Y + math.abs(l.ZVector.Y) * h.Z,
		math.abs(l.XVector.Z) * h.X + math.abs(l.YVector.Z) * h.Y + math.abs(l.ZVector.Z) * h.Z
	) + Vector3.one * clear
	return l.Position - ex, l.Position + ex
end
-- exact overlap test (separating axes) between a part and an obstacle box
local function clips(p, o)
	local A = { p.CFrame.XVector, p.CFrame.YVector, p.CFrame.ZVector }
	local B = { o.cf.XVector, o.cf.YVector, o.cf.ZVector }
	local ha, hb = p.Size / 2, o.size / 2
	local ea, eb = { ha.X, ha.Y, ha.Z }, { hb.X, hb.Y, hb.Z }
	local d = o.cf.Position - p.Position
	local axes = {}
	for i = 1, 3 do
		table.insert(axes, A[i])
		table.insert(axes, B[i])
	end
	for i = 1, 3 do
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-4 then
				table.insert(axes, c.Unit)
			end
		end
	end
	for _, ax in axes do
		local ra = ea[1] * math.abs(A[1]:Dot(ax))
			+ ea[2] * math.abs(A[2]:Dot(ax))
			+ ea[3] * math.abs(A[3]:Dot(ax))
		local rb = eb[1] * math.abs(B[1]:Dot(ax))
			+ eb[2] * math.abs(B[2]:Dot(ax))
			+ eb[3] * math.abs(B[3]:Dot(ax))
		if ra + rb - math.abs(d:Dot(ax)) <= 0.02 then
			return false
		end
	end
	return true
end
local function cut(lo, hi, olo, ohi)
	-- the pull-back that loses least: axis a, from its + or - side
	local best
	for _, a in AX do
		local up = hi[a] - olo[a] -- remove from the + side down to olo
		local dn = ohi[a] - lo[a] -- remove from the - side up to ohi
		if hi[a] - lo[a] - up >= MINT and (not best or up < best.amt) then
			best = { a = a, amt = up, side = 1 }
		end
		if hi[a] - lo[a] - dn >= MINT and (not best or dn < best.amt) then
			best = { a = a, amt = dn, side = -1 }
		end
	end
	local boxes = {}
	-- the slices outside the obstacle across the two other axes keep their shape
	local cl, ch = lo, hi
	for _, a in AX do
		if not best or a ~= best.a then
			if olo[a] > cl[a] then
				table.insert(boxes, { cl, vset(ch, a, olo[a]) })
				cl = vset(cl, a, olo[a])
			end
			if ohi[a] < ch[a] then
				table.insert(boxes, { vset(cl, a, ohi[a]), ch })
				ch = vset(ch, a, ohi[a])
			end
		end
	end
	if best then
		local a = best.a
		if best.side > 0 then
			ch = vset(ch, a, olo[a])
		else
			cl = vset(cl, a, ohi[a])
		end
		table.insert(boxes, { cl, ch })
	end
	local keep = {}
	for _, b in boxes do
		local s = b[2] - b[1]
		if s.X >= SLICE and s.Y >= SLICE and s.Z >= SLICE then
			table.insert(keep, b)
		end
	end
	return keep
end

local log = { cut = 0, pieces = 0, parked = 0, meshes = 0 }
local where = {}
local function park(p)
	local ov = Instance.new("ObjectValue")
	ov.Name = "ClipParent"
	ov.Value = p.Parent
	ov.Parent = p
	p.Parent = pk
end
for _, room in Salles:GetChildren() do
	local decor = room:FindFirstChild("Décor")
	local dp = decor and decor:FindFirstChild("Decor_Pass")
	if dp then
		local obs = table.clone(obstacles)
		for _, q in decor:GetDescendants() do
			if
				q:IsA("BasePart")
				and not q:IsDescendantOf(dp)
				and q.Transparency < 0.95
				and math.min(q.Size.X, q.Size.Y, q.Size.Z) >= THIN
			then
				table.insert(obs, { cf = q.CFrame, size = q.Size, name = q.Name })
			end
		end
		-- a part may clip several obstacles: cut again until none is left
		local queue = {}
		for _, p in dp:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(queue, p)
			end
		end
		local guard = 0
		while #queue > 0 and guard < 5000 do
			guard += 1
			local p = table.remove(queue)
			for _, o in obs do
				if
					(o.cf.Position - p.Position).Magnitude
						< (o.size.Magnitude + p.Size.Magnitude) / 2
					and clips(p, o)
				then
					local tag = room.Name:sub(1, 4) .. " " .. p.Name .. " x " .. o.name
					where[tag] = true
					if p:IsA("Part") and p.Shape == Enum.PartType.Block then
						local h = p.Size / 2
						local olo, ohi = obbInFrame(p.CFrame, o, clearOf(p.Name))
						local frame = p.CFrame
						for i, b in cut(-h, h, olo, ohi) do
							local n = p:Clone()
							for _, c in n:GetChildren() do
								if c.Name == "ClipParent" then
									c:Destroy()
								end
							end
							n.Name = p.Name
							n.Size = b[2] - b[1]
							n.CFrame = frame * CFrame.new((b[1] + b[2]) / 2)
							n:SetAttribute("ClipPiece", i)
							n.Parent = p.Parent
							table.insert(queue, n)
							log.pieces += 1
						end
						log.cut += 1
					else
						log.meshes += 1
					end
					if p:GetAttribute("ClipPiece") then
						p:Destroy() -- a piece of ours, cut again
					else
						park(p)
						log.parked += 1
					end
					break
				end
			end
		end
	end
end

-- rule 40: open the coplanar pairs the cuts made (see the header)
local PLANE, SHARE, GAP = 0.05, 0.05, 0.06
local function facesOf(p)
	local cf, size = p.CFrame, p.Size
	local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local half = { size.X / 2, size.Y / 2, size.Z / 2 }
	local out = {}
	for a = 1, 3 do
		local u, v = a % 3 + 1, (a + 1) % 3 + 1
		for _, side in { 0, 1 } do
			local n = side == 1 and axes[a] or -axes[a]
			table.insert(out, {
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
			})
		end
	end
	return out
end
local function span(x, axis)
	local c = x.c:Dot(axis)
	local r = math.abs(x.u:Dot(axis)) * x.hu + math.abs(x.v:Dot(axis)) * x.hv
	return c - r, c + r
end
local function shared(f, g, axis)
	local a1, a2 = span(f, axis)
	local b1, b2 = span(g, axis)
	return math.min(a2, b2) - math.max(a1, b1)
end
local probe = OverlapParams.new()
local function covered(q, a, b)
	for _, o in workspace:GetPartBoundsInBox(CFrame.new(q), Vector3.one * 0.01, probe) do
		if
			o ~= a
			and o ~= b
			and o:IsA("Part")
			and o.Shape == Enum.PartType.Block
			and o.Transparency < 0.5
		then
			local l = o.CFrame:PointToObjectSpace(q)
			local h = o.Size / 2
			if math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end
local deflick = { opened = 0, kept = 0 }
for _, room in Salles:GetChildren() do
	local dp = room:FindFirstChild("Décor") and room["Décor"]:FindFirstChild("Decor_Pass")
	if dp then
		local parts = {}
		for _, q in room:GetDescendants() do
			if q:IsA("Part") and q.Shape == Enum.PartType.Block and q.Transparency < 1 then
				table.insert(parts, q)
			end
		end
		local function seen(f, g)
			local front = math.max(f.d, g.d) + 0.03
			local mid, wide = {}, {}
			for i, axis in { f.u, f.v } do
				local a1, a2 = span(f, axis)
				local b1, b2 = span(g, axis)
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
		local function rank(p)
			if not p:IsDescendantOf(dp) then
				return 0
			end
			return p:GetAttribute("ClipPiece") and 2 or 1
		end
		for _ = 1, 8 do
			local faces, buckets = {}, {}
			for _, p in parts do
				if p.Parent then
					for _, f in facesOf(p) do
						table.insert(faces, f)
						local k = ("%d,%d,%d|%d"):format(
							math.round(f.n.X * 1000),
							math.round(f.n.Y * 1000),
							math.round(f.n.Z * 1000),
							math.floor(f.d / 0.1)
						)
						buckets[k] = buckets[k] or {}
						table.insert(buckets[k], f)
						f.key = k:match("^[^|]+")
					end
				end
			end
			local moved, changed = {}, 0
			for _, f in faces do
				local slot = math.floor(f.d / 0.1)
				for s = slot - 1, slot + 1 do
					for _, g in buckets[f.key .. "|" .. s] or {} do
						if
							g.part ~= f.part
							and not moved[f.part]
							and not moved[g.part]
							and (rank(f.part) > 0 or rank(g.part) > 0)
							and f.n:Dot(g.n) > 0.9999
							and math.abs(f.d - g.d) < PLANE
						then
							local least = math.huge
							for _, axis in { f.u, f.v, g.u, g.v } do
								least = math.min(least, shared(f, g, axis))
							end
							if least > SHARE and seen(f, g) then
								-- the mover: a cut piece first, then the thicker one
								local cands = {}
								for _, x in { f, g } do
									if rank(x.part) > 0 then
										local o = x == f and g or f
										table.insert(cands, { m = x, k = x.d - o.d + GAP })
									end
								end
								table.sort(cands, function(a, b)
									if rank(a.m.part) ~= rank(b.m.part) then
										return rank(a.m.part) > rank(b.m.part)
									end
									return a.k < b.k
								end)
								local done = false
								for _, c in cands do
									local m, k = c.m, c.k
									local p = m.part
									local sz = ({ p.Size.X, p.Size.Y, p.Size.Z })[m.axis]
									if not done and sz - k >= 0.05 then
										if
											not p:GetAttribute("ClipPiece")
											and not p:GetAttribute("ClipDeflickCF")
										then
											p:SetAttribute("ClipDeflickCF", p.CFrame)
											p:SetAttribute("ClipDeflickSize", p.Size)
										end
										local unit = m.axis == 1 and Vector3.xAxis
											or m.axis == 2 and Vector3.yAxis
											or Vector3.zAxis
										p.Size -= unit * k
										p.CFrame = p.CFrame
											* CFrame.new(unit * (m.side == 1 and -k / 2 or k / 2))
										moved[p] = true
										changed += 1
										done = true
									end
								end
								if not done then
									deflick.kept += 1
								end
							end
						end
					end
				end
			end
			deflick.opened += changed
			if changed == 0 then
				break
			end
		end
	end
end

local list = {}
for k in where do
	table.insert(list, k)
end
table.sort(list)
return ("apply: %d runtime boxes; %d parts cut into %d pieces, %d meshes parked, %d originals parked; rule 40: %d faces moved back, %d pairs left (too thin)\n%s"):format(
	nRuntime,
	log.cut,
	log.pieces,
	log.meshes,
	log.parked,
	deflick.opened,
	deflick.kept,
	table.concat(list, "\n")
)
