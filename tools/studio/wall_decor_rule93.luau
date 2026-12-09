-- Rule 93 (user, 2026-12-04): the things stuck on the walls of zone 1 were too
-- random. Edit mode only (command bar, or the Studio MCP's execute_luau with
-- this file's source in a ModuleScript). Never saves.
--   * emblems, banners, ship wheels: straight (no tilt), one height per kind
--     and room, centred on the wall's bays, mirrored left and right (ROOMS
--     below: every target is a wall, a distance along it, a height). The
--     items already in the room move to the nearest target; a missing one is
--     a clone of one of them (attribute R93Clone), a spare one is parked
--     (Zone1_Parked_Decor.Rule93_Surplus);
--   * oars and fishing nets on walls (rooms and tower) are parked in
--     ServerStorage.Zone1_Parked_Decor.Oars / .Nets (never deleted);
--   * lanterns: symmetric, 1.5 x their size around their wall anchor (the
--     mesh pivot is its back face), a warm PointLight each (LIGHT). Rooms
--     over the mobile budget (8 to 12 local lights) light only the lanterns
--     marked lit; the others keep their light, switched off;
--   * sea growths (barnacles, seaweed): stay where they are, a random scale
--     (GROW) and their back GAP in front of the surface behind them (found by
--     a ray against the room's own parts: decor parts have CanQuery off, so
--     the test is done on the boxes here); a growth that would clip at its
--     scale is shrunk until it does not.
-- Every changed instance keeps its first state in R93_* attributes; MODE
-- "restore" puts everything back, destroys the clones and unparks. "apply"
-- restores first, so it can be run again. Room frame: Sol top centre, +z
-- towards the back wall (B), the doorway on -z (F), as in decor_pass_rooms.
local MODE = _G.R93_MODE or "apply" -- "apply" or "restore" (or "report": counts only)
local SEED = 93
local GAP = 0.07 -- free space between a growth and its wall (0.05 to 0.1)
local FLUSH = 0.03 -- a ship wheel left in front of its parked oars goes back to its wall
local GROW = { 0.6, 1.6 } -- growth scale range (times its current size)
local LANTERN = 1.5
local LIGHT = { color = Color3.fromRGB(255, 190, 120), brightness = 1.2, range = 16 }
local TEMPLATE = { WallLantern = 1.0, Banner_Wall = 1.0, ShipWheel_Wall = 1.0 }
local LAMP = Vector3.new(0, -0.285, 0.145) -- the light point of a 1 x WallLantern

-- targets: { wall, along, height[, off from the wall face][, lit] }
local ROOMS = {
	E01 = { -- the Ledger: walls full of furniture; the wheel stays over the seized ship
		XW = 15,
		ZF = -16,
		ZB = 15.5,
		wheels = { { "R", -10, 10.26 } },
		wheelScale = 1.05,
		mobLanterns = { x = 13.95, y = 10.5, zBack = 13.1 }, -- its two Quais_Lanterne (Mobilier): on the corner pilasters' front faces, mirrored, 1.5 x, lit
	},
	E02 = { -- the chest room
		XW = 25,
		ZF = -25.25,
		ZB = 24.75,
		banners = { { "B", -16.4, 9.8 }, { "B", 16.4, 9.8 } },
		wheels = { { "F", -15, 9 }, { "F", 17.62, 9 } },
		wheelScale = 1.05,
		lanterns = {
			{ "B", -12, 9, 0, true },
			{ "B", 12, 9, 0, true },
			{ "F", -10.44, 9, 0, true },
			{ "F", 13.06, 9, 0, true },
			{ "L", 20.5, 9, 0, true },
			{ "R", 20.5, 9, 0, true },
		},
	},
	E04 = { -- the crate pier: lanterns over the boards (guide and panel on R)
		XW = 34,
		ZF = -40.5,
		ZB = 40,
		banners = {
			{ "L", -33.45, 18 },
			{ "L", -21, 18 },
			{ "L", -7, 18 },
			{ "L", 7, 18 },
			{ "L", 21, 18 },
			{ "L", 33.2, 18 },
			{ "R", -33.45, 18 },
			{ "R", -21, 18 },
			{ "R", -7, 18 },
			{ "R", 7, 18 },
			{ "R", 21, 18 },
			{ "R", 33.2, 18 },
			{ "B", -27, 18 },
			{ "B", 27, 18 },
		},
		wheels = { { "L", 7, 9.5 }, { "R", 7, 9.5 }, { "L", 33.2, 9.5 }, { "R", 33.2, 9.5 } },
		wheelScale = 1.0,
		lanterns = {
			{ "L", -28, 17.9, 1.55 },
			{ "L", -14, 17.9, 1.55, true },
			{ "L", 0, 17.9, 1.55 },
			{ "L", 14, 17.9, 1.55, true },
			{ "L", 28, 17.9, 1.55 },
			{ "R", -28, 17.9, 1.55 },
			{ "R", -14, 17.9, 1.55, true },
			{ "R", 0, 17.9, 1.55 },
			{ "R", 14, 17.9, 1.55, true },
			{ "R", 28, 17.9, 1.55 },
			{ "B", -20, 17.9, 0 },
			{ "B", 20, 17.9, 0 },
		},
	},
	E05 = { -- the upgrade tree
		XW = 25,
		ZF = -33.25,
		ZB = 32.75,
		banners = { { "L", 24, 9.8 }, { "R", 24, 9.8 } },
		wheels = { { "F", -14.38, 10 }, { "F", 17, 10 } },
		wheelScale = 1.5,
		lanterns = {
			{ "L", 0, 8.7, 1.55, true },
			{ "L", 16, 8.7, 1.55, true },
			{ "R", 0, 8.7, 1.55, true },
			{ "R", 16, 8.7, 1.55, true },
			{ "F", -7.1, 8.7, 1.4, true },
			{ "F", 9.7, 8.7, 1.4, true },
		},
	},
	E06 = { -- the boss arena
		XW = 44,
		ZF = -44.25,
		ZB = 43.75,
		banners = {
			{ "L", -22.5, 28 },
			{ "L", 22.5, 28 },
			{ "R", -22.5, 28 },
			{ "R", 22.5, 28 },
			{ "B", -25.95, 28 },
			{ "B", 25.95, 28 },
			{ "F", -15.55, 28 },
			{ "F", 17.85, 28 },
		},
		wheels = {
			{ "L", -7.5, 13 },
			{ "L", 7.5, 13 },
			{ "R", -7.5, 13 },
			{ "R", 7.5, 13 },
			{ "B", 6.7, 34.5, 0, false, 3.75 }, -- the big one, over the medallion
		},
		wheelScale = 1.89,
		lanterns = {
			{ "L", -30, 12, 1.55, true },
			{ "L", -15, 12, 1.55 },
			{ "L", 0, 12, 1.55, true },
			{ "L", 15, 12, 1.55 },
			{ "L", 30, 12, 1.55, true },
			{ "R", -30, 12, 1.55, true },
			{ "R", -15, 12, 1.55 },
			{ "R", 0, 12, 1.55, true },
			{ "R", 15, 12, 1.55 },
			{ "R", 30, 12, 1.55, true },
		},
		-- the medallion centred on its bay (pilasters' faces -2.41 and 15.8),
		-- its four foam strokes mirrored two by two around it
		emblem = { "B", 6.7, 22.54 },
		waves = { { 4.6, -1.1, 20.63 }, { 7.3, -0.42, 6.5 } },
	},
	E06b = { -- the rebirth room
		XW = 12,
		ZF = -10.5,
		ZB = 9.5,
		banners = { { "L", -4.5, 22 }, { "R", -4.5, 22 } },
		wheels = { { "L", 4.5, 22 }, { "R", 4.5, 22 } },
		wheelScale = 1.5,
		lanterns = { { "L", 0, 10, 1.55, true }, { "R", 0, 10, 1.55, true } },
	},
	E07 = { -- the titles: index board on B (x -15..15, up to y 18.35)
		XW = 34,
		ZF = -29.25,
		ZB = 28.75,
		banners = {
			{ "L", -20, 22 },
			{ "L", 20, 22 },
			{ "R", -20, 22 },
			{ "R", 20, 22 },
			{ "B", -25.15, 22 },
			{ "B", 25.15, 22 },
			{ "F", -0.55, 22 },
		},
		wheels = { { "L", 0, 20 }, { "R", 0, 20 } },
		wheelScale = 2.25,
		lanterns = {
			{ "L", -14.5, 12.5, 0, true },
			{ "L", 14.5, 12.5, 0, true },
			{ "R", -14.5, 12.5, 0, true },
			{ "R", 14.5, 12.5, 0, true },
			{ "B", -20, 12.5, 0 },
			{ "B", 20, 12.5, 0 },
			{ "F", 6.31, 12.5, 0 },
			{ "F", 28.31, 12.5, 0 },
		},
		emblem = { "B", 0, 22 },
	},
}

local ServerStorage = game:GetService("ServerStorage")
local root = workspace["Piece carree"]
local Salles = root.Zone_01_Arlong.Salles
local Tower = root:FindFirstChild("Tour_DecorPass")
local Templates = ServerStorage:FindFirstChild("_DecorTest")
local parkedRoot = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if not parkedRoot then
	parkedRoot = Instance.new("Folder")
	parkedRoot.Name = "Zone1_Parked_Decor"
	parkedRoot.Parent = ServerStorage
end
local function parkFolder(name)
	local f = parkedRoot:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parkedRoot
	end
	return f
end

local function roomOf(key)
	for _, r in Salles:GetChildren() do
		if r.Name:sub(1, #key + 3) == key .. " - " then
			return r
		end
	end
	return nil
end

-- ---------------------------------------------------------------- restore
local function remember(inst: Instance)
	if inst:GetAttribute("R93_CF") ~= nil then
		return
	end
	if inst:IsA("Model") then
		inst:SetAttribute("R93_CF", inst:GetPivot())
		inst:SetAttribute("R93_Scale", inst:GetScale())
	else
		local p = inst :: BasePart
		inst:SetAttribute("R93_CF", p.CFrame)
		inst:SetAttribute("R93_Size", p.Size)
		if p:IsA("MeshPart") then
			inst:SetAttribute("R93_PivotOffset", p.PivotOffset)
		end
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("Attachment") and d:GetAttribute("R93_Pos") == nil then
			d:SetAttribute("R93_Pos", d.Position)
		elseif d:IsA("PointLight") and d:GetAttribute("R93_Light") == nil then
			d:SetAttribute(
				"R93_Light",
				("%s|%f|%f|%f|%f|%f|%s"):format(
					tostring(d.Enabled),
					d.Brightness,
					d.Range,
					d.Color.R,
					d.Color.G,
					d.Color.B,
					tostring(d.Shadows)
				)
			)
		end
	end
end

local function restoreOne(inst: Instance)
	local cf = inst:GetAttribute("R93_CF")
	if cf == nil then
		return false
	end
	if inst:IsA("Model") then
		inst:ScaleTo(inst:GetAttribute("R93_Scale"))
		inst:PivotTo(cf)
		inst:SetAttribute("R93_Scale", nil)
	else
		local p = inst :: BasePart
		p.Size = inst:GetAttribute("R93_Size")
		if p:IsA("MeshPart") and inst:GetAttribute("R93_PivotOffset") then
			p.PivotOffset = inst:GetAttribute("R93_PivotOffset")
		end
		p.CFrame = cf
		inst:SetAttribute("R93_Size", nil)
		inst:SetAttribute("R93_PivotOffset", nil)
	end
	inst:SetAttribute("R93_CF", nil)
	for _, d in inst:GetDescendants() do
		if d:IsA("Attachment") and d:GetAttribute("R93_Pos") then
			d.Position = d:GetAttribute("R93_Pos")
			d:SetAttribute("R93_Pos", nil)
		elseif d:IsA("PointLight") and d:GetAttribute("R93_Light") then
			local t = string.split(d:GetAttribute("R93_Light"), "|")
			d.Enabled = t[1] == "true"
			d.Brightness = tonumber(t[2]) :: number
			d.Range = tonumber(t[3]) :: number
			d.Color = Color3.new(tonumber(t[4]) :: number, tonumber(t[5]) :: number, tonumber(t[6]) :: number)
			d.Shadows = t[7] == "true"
			d:SetAttribute("R93_Light", nil)
		end
	end
	return true
end

local function restoreAll()
	local n = { clones = 0, moved = 0, unparked = 0 }
	local scopes = { Salles }
	if Tower then
		table.insert(scopes, Tower)
	end
	for _, scope in scopes do
		for _, d in scope:GetDescendants() do
			if d:GetAttribute("R93Clone") then
				d:Destroy()
				n.clones += 1
			end
		end
	end
	for _, f in parkedRoot:GetChildren() do
		if f.Name == "Oars" or f.Name == "Nets" or f.Name == "Rule93_Surplus" then
			for _, p in f:GetChildren() do
				local ov = p:FindFirstChild("R93Parent")
				if ov and ov.Value then
					p.Parent = ov.Value
					ov:Destroy()
					n.unparked += 1
				end
			end
		end
	end
	for _, scope in scopes do
		for _, d in scope:GetDescendants() do
			if d:GetAttribute("R93_CF") ~= nil and restoreOne(d) then
				n.moved += 1
			end
		end
	end
	return n
end

local function park(inst: Instance, folder: string)
	remember(inst)
	local ov = Instance.new("ObjectValue")
	ov.Name = "R93Parent"
	ov.Value = inst.Parent
	ov.Parent = inst
	inst.Parent = parkFolder(folder)
end

-- ---------------------------------------------------------------- geometry
-- the entry distance of a ray into a box (nil if it misses or starts inside)
local function rayBox(o: Vector3, d: Vector3, cf: CFrame, size: Vector3)
	local lo = cf:PointToObjectSpace(o)
	local ld = cf:VectorToObjectSpace(d)
	local h = size / 2
	local tmin, tmax = -math.huge, math.huge
	for _, a in { "X", "Y", "Z" } do
		local oo, dd, hh = (lo :: any)[a], (ld :: any)[a], (h :: any)[a]
		if math.abs(dd) < 1e-9 then
			if oo < -hh or oo > hh then
				return nil
			end
		else
			local t1, t2 = (-hh - oo) / dd, (hh - oo) / dd
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	if tmin < 0 then
		return nil
	end
	return tmin
end

-- exact overlap of two boxes (separating axes), touching within 0.02 is no clip
local function clips(acf: CFrame, asz: Vector3, bcf: CFrame, bsz: Vector3)
	local A = { acf.XVector, acf.YVector, acf.ZVector }
	local B = { bcf.XVector, bcf.YVector, bcf.ZVector }
	local ha, hb = asz / 2, bsz / 2
	local ea, eb = { ha.X, ha.Y, ha.Z }, { hb.X, hb.Y, hb.Z }
	local d = bcf.Position - acf.Position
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
		local ra = ea[1] * math.abs(A[1]:Dot(ax)) + ea[2] * math.abs(A[2]:Dot(ax)) + ea[3] * math.abs(A[3]:Dot(ax))
		local rb = eb[1] * math.abs(B[1]:Dot(ax)) + eb[2] * math.abs(B[2]:Dot(ax)) + eb[3] * math.abs(B[3]:Dot(ax))
		if ra + rb - math.abs(d:Dot(ax)) <= 0.02 then
			return false
		end
	end
	return true
end

-- boxes: { cf, size, name, part? }
local function boxOf(p: BasePart)
	return { cf = p.CFrame, size = p.Size, name = p:GetFullName(), part = p }
end

-- the runtime boards (they only exist in Play), as boxes
local function runtimeBoxes()
	local out = {}
	local ok, QW = pcall(require, game.ReplicatedStorage.Shared.Core.QuaisWorld)
	local ok2, QL = pcall(require, game.ReplicatedStorage.Shared.Config.QuaisWorldLayout)
	if not (ok and ok2) then
		return out
	end
	local function v3(t)
		return Vector3.new(t.x, t.y, t.z)
	end
	local function board(name, s)
		local c = v3(s.center)
		local cf = CFrame.lookAt(c, c + v3(s.facing))
		table.insert(out, { cf = cf, size = v3(s.size), name = name })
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
					local off =
						CFrame.new((g.size.x / 2 - side / 2) * edge, top - h / 2 - g.center.y, g.size.z / 2 + side / 2)
					table.insert(
						out,
						{ cf = cf * off, size = Vector3.new(side, h, side), name = "GuidePost_" .. room.id }
					)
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
	return out
end

-- ---------------------------------------------------------------- growths
local rng = Random.new(SEED)
local GROWTH = { BarnacleCluster_A = true, BarnacleCluster_B = true, BarnacleCluster_C = true, SeaweedTuft = true }

-- surfaces near a point, from a list of boxes
local function near(boxes, pos: Vector3, r: number)
	local out = {}
	for _, b in boxes do
		local reach = b.size.Magnitude / 2 + r
		if (b.cf.Position - pos).Magnitude <= reach then
			table.insert(out, b)
		end
	end
	return out
end

local function growths(list, surfaces, log)
	for _, m in list do
		remember(m)
		local cf0: CFrame = m:GetAttribute("R93_CF")
		local size0: Vector3 = m:GetAttribute("R93_Size")
		local po0: CFrame = m:GetAttribute("R93_PivotOffset")
		local look = cf0.LookVector -- into the wall
		local o = cf0.Position - look * 2.5
		local cands = near(surfaces, cf0.Position, 6)
		local best, bt = nil, nil
		for _, b in cands do
			local t = rayBox(o, look, b.cf, b.size)
			if t and t > 1.0 and t < 2.5 + size0.Z / 2 + 1.2 and (not bt or t < bt) then
				best, bt = b, t
			end
		end
		if not best then
			log.noWall += 1
			continue
		end
		local want = rng:NextNumber(GROW[1], GROW[2])
		local placed = false
		local k = want
		while k >= 0.45 do
			local size = size0 * k
			local centre = o + look * (bt - GAP - size.Z / 2)
			local cf = CFrame.fromMatrix(centre, cf0.XVector, cf0.YVector, cf0.ZVector)
			local hit = false
			for _, b in cands do
				if clips(cf, size, b.cf, b.size) then
					hit = true
					break
				end
			end
			if not hit then
				m.Size = size
				m.PivotOffset = CFrame.new(po0.Position * k)
				m.CFrame = cf
				placed = true
				break
			end
			k *= 0.85
		end
		if placed then
			log.grown += 1
			if k < want then
				log.shrunk += 1
			end
			log.minK = math.min(log.minK, k)
			log.maxK = math.max(log.maxK, k)
		else
			-- even small it clips: back on its wall at its first size
			local centre = o + look * (bt - GAP - size0.Z / 2)
			m.CFrame = CFrame.fromMatrix(centre, cf0.XVector, cf0.YVector, cf0.ZVector)
			log.clipKept += 1
		end
	end
end

-- ---------------------------------------------------------------- rooms
local function placeRoom(key, C, runtime, log)
	local room = roomOf(key)
	if not room then
		table.insert(log.notes, key .. ": room not found")
		return
	end
	local S = room.Structure
	local decor = room["Décor"]
	local dp = decor:FindFirstChild("Decor_Pass")
	local B = S.Sol.CFrame * CFrame.new(0, S.Sol.Size.Y / 2, 0)
	local XW, ZF, ZB = C.XW, C.ZF, C.ZB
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
	local function wallCF(w, a, y, off)
		local p, d = WALL[w](a, y, off or 0)
		return B * CFrame.lookAt(p, p + d)
	end
	local R = { name = key, parked = 0, clones = 0, moved = 0, surplus = 0, lights = 0, lit = 0, clips = {} }
	log.rooms[key] = R

	-- oars and nets: parked
	if dp and dp:FindFirstChild("WallBays") then
		for _, m in dp.WallBays:GetChildren() do
			if m.Name == "OarsCrossed" then
				park(m, "Oars")
				R.parked += 1
			elseif m.Name == "FishingNet_Wall" then
				park(m, "Nets")
				R.parked += 1
			end
		end
	end

	-- a kind's items to their targets
	local placed = {}
	local function assign(kind, folder, targets, sizeOf, extra)
		if not targets or not folder then
			return
		end
		local pool = {}
		for _, m in folder:GetChildren() do
			if m.Name == kind and m:IsA("MeshPart") then
				table.insert(pool, m)
			end
		end
		if #pool == 0 then
			table.insert(log.notes, key .. ": no " .. kind .. " to clone")
			return
		end
		local src = pool[1]
		local tmpl = Templates and Templates:FindFirstChild(kind) and Templates[kind]:FindFirstChildWhichIsA("MeshPart")
		for _, t in targets do
			local tcf = wallCF(t[1], t[2], t[3], t[4])
			local bi, bd = nil, nil
			for i, m in pool do
				local d = (m:GetPivot().Position - tcf.Position).Magnitude
				if not bd or d < bd then
					bi, bd = i, d
				end
			end
			local m
			if bi then
				m = table.remove(pool, bi)
				remember(m)
				R.moved += 1
			else
				m = src:Clone()
				for _, d in m:GetDescendants() do
					d:SetAttribute("R93_Pos", nil)
					d:SetAttribute("R93_Light", nil)
				end
				m:SetAttribute("R93_CF", nil)
				m:SetAttribute("R93_Size", nil)
				m:SetAttribute("R93_PivotOffset", nil)
				m:SetAttribute("R93Clone", true)
				m.Parent = folder
				R.clones += 1
			end
			local k = sizeOf(t)
			local baseSize = tmpl and tmpl.Size or (m:GetAttribute("R93_Size") or m.Size)
			local basePO = tmpl and tmpl.PivotOffset or CFrame.new(0, 0, -baseSize.Z / 2)
			m.Size = baseSize * k
			m.PivotOffset = CFrame.new(basePO.Position * k)
			m:PivotTo(tcf)
			if extra then
				extra(m, t, k)
			end
			table.insert(placed, m)
		end
		for _, m in pool do
			park(m, "Rule93_Surplus")
			R.surplus += 1
		end
	end

	local bays = dp and dp:FindFirstChild("WallBays")
	-- banners keep their room's own size (one size per room): the biggest one's
	local bannerK = 1
	if bays and Templates then
		local tmpl = Templates.Banner_Wall:FindFirstChildWhichIsA("MeshPart")
		for _, m in bays:GetChildren() do
			if m.Name == "Banner_Wall" and m:IsA("MeshPart") then
				bannerK = math.max(bannerK, m.Size.Y / tmpl.Size.Y)
			end
		end
	end
	assign("Banner_Wall", bays, C.banners, function()
		return bannerK
	end)
	assign("ShipWheel_Wall", bays, C.wheels, function(t)
		return t[6] or C.wheelScale or 1
	end)
	local lamps = dp and dp:FindFirstChild("Lanterns")
	assign("WallLantern", lamps, C.lanterns, function()
		return LANTERN
	end, function(m, t, k)
		local a = m:FindFirstChild("LightPoint")
		if a then
			a.Position = LAMP * k
			local l = a:FindFirstChildWhichIsA("PointLight")
			if l then
				l.Color = LIGHT.color
				l.Brightness = LIGHT.brightness
				l.Range = LIGHT.range
				l.Shadows = false
				l.Enabled = t[5] == true
				R.lights += 1
				if l.Enabled then
					R.lit += 1
				end
			end
		end
	end)

	-- the Ledger's two furniture lanterns: mirrored on x = 0, 1.5 x around
	-- their wall anchor (the back of their box), lit
	if C.mobLanterns and decor:FindFirstChild("Mobilier") then
		local ls = {}
		for _, m in decor.Mobilier:GetChildren() do
			if m.Name == "Quais_Lanterne" then
				table.insert(ls, m)
			end
		end
		table.sort(ls, function(a, b)
			return B:PointToObjectSpace(a:GetPivot().Position).X < B:PointToObjectSpace(b:GetPivot().Position).X
		end)
		if #ls == 2 then
			for _, m in ls do
				remember(m)
				-- square with the room (they stood square with the world, 1.9 degrees off)
				local bcf = m:GetBoundingBox()
				local want = B.Rotation * CFrame.Angles(0, math.pi, 0)
				local fix = want * bcf.Rotation:Inverse()
				local c0 = bcf.Position
				m:PivotTo(CFrame.new(c0) * fix * CFrame.new(-c0) * m:GetPivot())
			end
			-- at 1.5 x they no longer fit between the corner pilasters and the Ledger board:
			-- they hang on the pilasters' front faces (z = zBack), mirrored on x = 0
			local A = C.mobLanterns
			for i, m in ls do
				local s0 = m:GetAttribute("R93_Scale")
				m:ScaleTo(s0 * LANTERN)
				local cf, sz = m:GetBoundingBox()
				local want = B:PointToWorldSpace(Vector3.new(i == 1 and -A.x or A.x, A.y, A.zBack - sz.Z / 2))
				m:PivotTo(m:GetPivot() + (want - cf.Position))
				for _, l in m:GetDescendants() do
					if l:IsA("PointLight") then
						l.Color = LIGHT.color
						l.Brightness = LIGHT.brightness
						l.Range = LIGHT.range
						l.Shadows = false
						l.Enabled = true
						R.lights += 1
						R.lit += 1
					end
				end
				R.moved += 1
			end
		else
			table.insert(log.notes, key .. ": expected 2 Quais_Lanterne, found " .. #ls)
		end
	end

	-- the medallion (Emblème, its discs, its brass anchor) to its bay, and its foam strokes
	if C.emblem then
		local e = decor:FindFirstChild("Emblème")
		if e then
			local set = { e }
			for _, q in decor:GetChildren() do
				if q:IsA("BasePart") and q.Name:find("Médaillon") and (q.Position - e.Position).Magnitude < 4 then
					table.insert(set, q)
				end
			end
			local anchor = decor:FindFirstChild("Emblème - ancre")
			local p, d = WALL[C.emblem[1]](C.emblem[2], C.emblem[3], 0)
			local le = B:PointToObjectSpace(e.Position)
			-- keep its depth, change along and height
			local target = Vector3.new(p.X, p.Y, p.Z)
			if C.emblem[1] == "B" or C.emblem[1] == "F" then
				target = Vector3.new(p.X, p.Y, le.Z)
			else
				target = Vector3.new(le.X, p.Y, p.Z)
			end
			local delta = B:VectorToWorldSpace(target - le)
			for _, q in set do
				remember(q)
				q.CFrame = q.CFrame + delta
			end
			if anchor then
				remember(anchor)
				anchor:PivotTo(anchor:GetPivot() + delta)
			end
			R.moved += #set
			-- foam strokes: two on each side, mirrored
			if C.waves then
				local strokes = {}
				for _, q in decor:GetChildren() do
					if q.Name == "Écume incrustée" and q:IsA("BasePart") then
						local l = B:PointToObjectSpace(q.Position)
						if math.abs(l.Z - le.Z) < 1.5 and math.abs(l.Y - le.Y) < 4 then
							table.insert(strokes, q)
						end
					end
				end
				table.sort(strokes, function(a, b)
					return B:PointToObjectSpace(a.Position).X < B:PointToObjectSpace(b.Position).X
				end)
				local slots = {}
				for _, wv in C.waves do
					table.insert(slots, { -wv[1], wv[2], -wv[3] })
					table.insert(slots, { wv[1], wv[2], wv[3] })
				end
				table.sort(slots, function(a, b)
					return a[1] < b[1]
				end)
				if #strokes == #slots then
					local n = B:VectorToObjectSpace(e.CFrame.LookVector) -- out of the wall
					for i, q in strokes do
						remember(q)
						local s = slots[i]
						local lq = B:PointToObjectSpace(q.Position)
						local pos = Vector3.new(target.X + s[1], target.Y + s[2], lq.Z)
						-- flat on the wall, turned s[3] degrees in the wall's plane
						local back = -n
						local right = Vector3.new(0, 1, 0):Cross(back).Unit
						local ang = math.rad(s[3])
						local rr = right * math.cos(ang) + Vector3.new(0, 1, 0) * math.sin(ang)
						local uu = -right * math.sin(ang) + Vector3.new(0, 1, 0) * math.cos(ang)
						q.CFrame = B * CFrame.fromMatrix(pos, rr, uu)
						-- keep it facing the room as before (its look out of the wall)
						if q.CFrame.LookVector:Dot(e.CFrame.LookVector) < 0 then
							q.CFrame = q.CFrame * CFrame.Angles(0, math.pi, 0)
						end
						R.moved += 1
					end
				else
					table.insert(
						log.notes,
						("%s: %d foam strokes for %d slots, left alone"):format(key, #strokes, #slots)
					)
				end
			end
		end
	end

	-- clips of what moved, against the room's parts and the runtime boards
	local obstacles = {}
	for _, b in runtime do
		table.insert(obstacles, b)
	end
	local skip = {}
	for _, m in placed do
		skip[m] = true
	end
	for _, q in room:GetDescendants() do
		if
			q:IsA("BasePart")
			and not skip[q]
			and q.Transparency < 0.95
			and math.min(q.Size.X, q.Size.Y, q.Size.Z) >= 0.25
			and not (q.Parent and (q.Parent.Name == "WallLife"))
			and q.Name ~= "Sol"
			and q.Name ~= "Plafond"
		then
			table.insert(obstacles, boxOf(q))
		end
	end
	for i, m in placed do
		for _, b in obstacles do
			if (b.cf.Position - m.Position).Magnitude < b.size.Magnitude / 2 + m.Size.Magnitude / 2 then
				if b.part ~= m and clips(m.CFrame, m.Size, b.cf, b.size) then
					table.insert(R.clips, m.Name .. " x " .. b.name:gsub("^.*Salles%.", ""))
				end
			end
		end
		for j = i + 1, #placed do
			local o = placed[j]
			if clips(m.CFrame, m.Size, o.CFrame, o.Size) then
				table.insert(R.clips, m.Name .. " x " .. o.Name)
			end
		end
	end

	-- growths on this room's walls
	if dp and dp:FindFirstChild("WallLife") then
		local list = {}
		for _, m in dp.WallLife:GetChildren() do
			if GROWTH[m.Name] and m:IsA("MeshPart") then
				table.insert(list, m)
			end
		end
		local surfaces = {}
		for _, q in room:GetDescendants() do
			if
				q:IsA("BasePart")
				and q.Transparency < 0.95
				and not (q.Parent and q.Parent.Name == "WallLife")
				and not skip[q]
			then
				table.insert(surfaces, boxOf(q))
			end
		end
		growths(list, surfaces, log.growth)
	end
end

-- ---------------------------------------------------------------- tower
local function placeTower(log)
	if not Tower then
		return
	end
	local T = { parked = 0, wheels = 0, lights = 0, lit = 0 }
	log.tower = T
	-- the surfaces of the shaft: every part of the tower outside the rooms and
	-- outside the dressing that moves
	local surfaces = {}
	for _, q in root:GetDescendants() do
		if
			q:IsA("BasePart")
			and q.Transparency < 0.95
			and not q:IsDescendantOf(Salles)
			and not (Tower:FindFirstChild("WallLife") and q:IsDescendantOf(Tower.WallLife))
			and not (Tower:FindFirstChild("Banners") and q:IsDescendantOf(Tower.Banners))
			and not (Tower:FindFirstChild("Lanterns") and q:IsDescendantOf(Tower.Lanterns))
		then
			table.insert(surfaces, boxOf(q))
		end
	end
	log.towerSurfaces = #surfaces
	local wheels = {}
	if Tower:FindFirstChild("Banners") then
		for _, m in Tower.Banners:GetChildren() do
			if m.Name == "OarsCrossed" then
				park(m, "Oars")
				T.parked += 1
			elseif m.Name == "FishingNet_Wall" then
				park(m, "Nets")
				T.parked += 1
			elseif m.Name == "ShipWheel_Wall" then
				table.insert(wheels, m)
			end
		end
	end
	-- a wheel that hung in front of its oars goes back to its wall
	for _, m in wheels do
		remember(m)
		local cf0 = m:GetAttribute("R93_CF")
		local look = cf0.LookVector
		local o = cf0.Position - look * 2.5
		local bt
		for _, b in near(surfaces, cf0.Position, 8) do
			local t = rayBox(o, look, b.cf, b.size)
			if t and t > 1.0 and (not bt or t < bt) then
				bt = t
			end
		end
		if bt then
			m.CFrame = CFrame.fromMatrix(o + look * (bt - FLUSH - m.Size.Z / 2), cf0.XVector, cf0.YVector, cf0.ZVector)
			T.wheels += 1
		end
	end
	-- lanterns: 1.5 x around their back, one lit in two (by height)
	if Tower:FindFirstChild("Lanterns") then
		local ls = {}
		for _, m in Tower.Lanterns:GetChildren() do
			if m.Name == "WallLantern" and m:IsA("MeshPart") then
				table.insert(ls, m)
			end
		end
		table.sort(ls, function(a, b)
			if math.abs(a.Position.Y - b.Position.Y) > 0.5 then
				return a.Position.Y < b.Position.Y
			end
			return a.Position.X < b.Position.X
		end)
		for i, m in ls do
			remember(m)
			local pv = m:GetPivot()
			local s0 = m:GetAttribute("R93_Size")
			local po0 = m:GetAttribute("R93_PivotOffset")
			m.Size = s0 * LANTERN
			m.PivotOffset = CFrame.new(po0.Position * LANTERN)
			m:PivotTo(pv)
			local a = m:FindFirstChild("LightPoint")
			if a then
				a.Position = a:GetAttribute("R93_Pos") * LANTERN
				local l = a:FindFirstChildWhichIsA("PointLight")
				if l then
					l.Color = LIGHT.color
					l.Brightness = LIGHT.brightness
					l.Range = 18
					l.Shadows = false
					l.Enabled = i % 2 == 1
					T.lights += 1
					if l.Enabled then
						T.lit += 1
					end
				end
			end
		end
	end
	if Tower:FindFirstChild("WallLife") then
		local list = {}
		for _, m in Tower.WallLife:GetChildren() do
			if GROWTH[m.Name] and m:IsA("MeshPart") then
				table.insert(list, m)
			end
		end
		growths(list, surfaces, log.growthTower)
	end
end

-- ---------------------------------------------------------------- report
local function inventory()
	local KIND = {
		Banner_Wall = "banner",
		ShipWheel_Wall = "wheel",
		OarsCrossed = "oars",
		FishingNet_Wall = "net",
		WallLantern = "lantern",
		BarnacleCluster_A = "barnacles",
		BarnacleCluster_B = "barnacles",
		BarnacleCluster_C = "barnacles",
		SeaweedTuft = "seaweed",
		["Emblème"] = "medallion",
		Enseigne = "door sign",
		Quais_Fresque = "fresco",
		Quais_Lanterne = "lantern (furniture)",
	}
	local lines = {}
	local function count(name, scope)
		local c = {}
		for _, d in scope:GetDescendants() do
			local k = KIND[d.Name]
			if k and (d:IsA("BasePart") or d:IsA("Model")) and not (d.Parent and KIND[d.Parent.Name]) then
				c[k] = (c[k] or 0) + 1
			end
		end
		local s = {}
		for k, v in c do
			table.insert(s, k .. " " .. v)
		end
		table.sort(s)
		table.insert(lines, name .. ": " .. table.concat(s, ", "))
	end
	for _, r in Salles:GetChildren() do
		count(r.Name:match("^(%S+)"), r)
	end
	if Tower then
		count("Tower", Tower)
	end
	return table.concat(lines, "\n")
end

if MODE == "report" then
	return inventory()
end
local undone = restoreAll()
if MODE == "restore" then
	return ("restore: %d moved back, %d clones removed, %d unparked"):format(
		undone.moved,
		undone.clones,
		undone.unparked
	)
end

local log = {
	rooms = {},
	notes = {},
	growth = { grown = 0, shrunk = 0, clipKept = 0, noWall = 0, minK = 9, maxK = 0 },
	growthTower = { grown = 0, shrunk = 0, clipKept = 0, noWall = 0, minK = 9, maxK = 0 },
}
local runtime = runtimeBoxes()
for _, key in { "E01", "E02", "E04", "E05", "E06", "E06b", "E07" } do
	placeRoom(key, ROOMS[key], runtime, log)
	task.wait()
end
placeTower(log)

local out =
	{ ("apply (first restored %d, %d clones, %d unparked)"):format(undone.moved, undone.clones, undone.unparked) }
for _, key in { "E01", "E02", "E04", "E05", "E06", "E06b", "E07" } do
	local R = log.rooms[key]
	if R then
		table.insert(
			out,
			("%s: parked %d, moved %d, clones %d, surplus %d, wall lights %d (lit %d), clips %d%s"):format(
				key,
				R.parked,
				R.moved,
				R.clones,
				R.surplus,
				R.lights,
				R.lit,
				#R.clips,
				#R.clips > 0 and (" [" .. table.concat(R.clips, "; ") .. "]") or ""
			)
		)
	end
end
if log.tower then
	table.insert(
		out,
		("Tower: parked %d, wheels flush %d, lanterns %d (lit %d), surfaces %d"):format(
			log.tower.parked,
			log.tower.wheels,
			log.tower.lights,
			log.tower.lit,
			log.towerSurfaces or 0
		)
	)
end
for name, g in { rooms = log.growth, tower = log.growthTower } do
	table.insert(
		out,
		("growths %s: %d scaled (%.2f..%.2f, %d shrunk to fit), %d kept small, %d with no wall found"):format(
			name,
			g.grown,
			g.minK,
			g.maxK,
			g.shrunk,
			g.clipKept,
			g.noWall
		)
	)
end
for _, n in log.notes do
	table.insert(out, "note: " .. n)
end
table.insert(out, inventory())
return table.concat(out, "\n")
