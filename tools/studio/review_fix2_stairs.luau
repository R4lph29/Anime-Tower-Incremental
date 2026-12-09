-- Second Play review 2026-12-04 (rules 70 and 79), Edit mode only: the stair
-- templates in ReplicatedStorage.StairParts (the client StepsClient clones
-- them, the server reads each item's box for the fall rule).
--   * rule 79, one block per step: the lower block "Assise marche" (14 x 2.25
--     under the body mesh "Corps calcaire", 2.25 = one rise) drew a second
--     staircase one rise under the first. It stays where it is (it keeps the
--     step's box, so the fall rule reads the same box) but draws nothing:
--     Transparency 1, no shadow, and a SpecialMesh scaled to 0.001 so the
--     ghost step (StepsClient sets every part to 0.6) stays one block too.
--   * rule 79, neon on the edge: the neon "Liseré turquoise" sat 0.36 under
--     the cyan edge. It now covers the outer face of the cyan side nosing,
--     same height (top flush with the tread's edge); the side nosing and its
--     corner piece give up the neon's 0.12 on their outer side, so no two
--     faces share a plane (rule 40). The landings ("Bloc palier") get the same
--     move: their neon rises to the top edge, under nothing, flush with the
--     cyan border's top, 0.10 thick so it stops at the border's outer face.
--     Where a landing's two neons meet, one runs the corner and the other
--     stops at its inner face (they shared the corner: same colour, but rule 40).
-- Every item's box is checked before and after; an item whose box moved is
-- put back at once. First CFrame / size / transparency kept in R79_*
-- attributes; MODE "restore" puts them back. Never saves.
local MODE = "apply" -- "apply" or "restore"
local NOMESH = "Sans rendu (R79)"

local SP = game.ReplicatedStorage.StairParts

local function keep(p)
	if p:GetAttribute("R79_CF") == nil then
		p:SetAttribute("R79_CF", p.CFrame)
		p:SetAttribute("R79_Size", p.Size)
		p:SetAttribute("R79_T", p.Transparency)
		p:SetAttribute("R79_Shadow", p.CastShadow)
	end
end
local function restore(p)
	if p:GetAttribute("R79_CF") ~= nil then
		p.Size = p:GetAttribute("R79_Size")
		p.CFrame = p:GetAttribute("R79_CF")
		p.Transparency = p:GetAttribute("R79_T")
		p.CastShadow = p:GetAttribute("R79_Shadow")
		for _, a in { "R79_CF", "R79_Size", "R79_T", "R79_Shadow" } do
			p:SetAttribute(a, nil)
		end
	end
	local m = p:FindFirstChild(NOMESH)
	if m then
		m:Destroy() -- our own addition, not a place part
	end
end

-- set a part's extent along the box frame's x (or z) to [lo, hi], other axes kept
local function spanX(p, cf0, lo, hi)
	local l = cf0:ToObjectSpace(p.CFrame)
	local w = hi - lo
	p.Size = Vector3.new(w, p.Size.Y, p.Size.Z)
	p.CFrame = cf0 * (CFrame.new((lo + hi) / 2, l.Y, l.Z) * l.Rotation)
end
local function spanZ(p, cf0, lo, hi)
	local l = cf0:ToObjectSpace(p.CFrame)
	p.Size = Vector3.new(p.Size.X, p.Size.Y, hi - lo)
	p.CFrame = cf0 * (CFrame.new(l.X, l.Y, (lo + hi) / 2) * l.Rotation)
end
local function range(p, cf0, axis)
	-- the part's extent along the box frame's axis (parts here are axis-aligned with the box)
	local c = cf0:PointToObjectSpace(p.Position)
	local h = math.abs((cf0.Rotation:Inverse() * p.CFrame.Rotation):VectorToWorldSpace(p.Size)[axis]) / 2
	return c[axis] - h, c[axis] + h
end

local TOL = 0.005 -- studs: the most a box may move (none moved more than 0.001 on 2026-12-04)
local log = { mode = MODE, steps = 0, landings = 0, hidden = 0, neon = 0, corners = 0, boxErr = 0, skipped = 0, maxDev = 0 }
for _, item in SP:GetChildren() do
	local idx = item:GetAttribute("Idx")
	if idx and item:IsA("Model") then
		local cf0, sz0 = item:GetBoundingBox()
		local parts = {}
		for _, d in item:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
		if MODE == "restore" then
			for _, p in parts do
				restore(p)
			end
		else
			local assise = item:FindFirstChild("Assise marche", true)
			local bloc = item:FindFirstChild("Bloc palier", true)
			local neons = {}
			for _, p in parts do
				if p.Name == "Liseré turquoise" then
					table.insert(neons, p)
				end
			end
			if assise then
				-- a step
				keep(assise)
				assise.Transparency = 1
				assise.CastShadow = false
				if not assise:FindFirstChild(NOMESH) then
					local m = Instance.new("SpecialMesh")
					m.Name = NOMESH
					m.MeshType = Enum.MeshType.Brick
					m.Scale = Vector3.new(0.001, 0.001, 0.001)
					m.Parent = assise
				end
				log.hidden += 1
				local nez = item:FindFirstChild("Nez turquoise", true)
				local side = item:FindFirstChild("Nez latéral turquoise", true)
				local corner = item:FindFirstChild("Nez coin turquoise", true)
				local neon = neons[1]
				if nez and side and neon and #neons == 1 then
					local nx0, nx1 = range(neon, cf0, "X")
					local out = (nx0 + nx1) / 2 < 0 and -1 or 1
					local sx0, sx1 = range(side, cf0, "X")
					local sOut = (sx0 + sx1) / 2 < 0 and -1 or 1
					if out == sOut then
						local inner = out < 0 and nx1 or nx0 -- the neon's inner face
						local y0, y1 = range(nez, cf0, "Y")
						-- the neon: same x and z, the nosing's height
						keep(neon)
						local l = cf0:ToObjectSpace(neon.CFrame)
						neon.Size = Vector3.new(neon.Size.X, y1 - y0, neon.Size.Z)
						neon.CFrame = cf0 * (CFrame.new(l.X, (y0 + y1) / 2, l.Z) * l.Rotation)
						-- the side nosing and the corner stop at the neon's inner face
						for _, p in { side, corner } do
							if p then
								local a, b = range(p, cf0, "X")
								keep(p)
								if out < 0 then
									spanX(p, cf0, math.max(a, inner), b)
								else
									spanX(p, cf0, a, math.min(b, inner))
								end
							end
						end
						log.neon += 1
					else
						log.skipped += 1
					end
				else
					log.skipped += 1
				end
				log.steps += 1
			elseif bloc then
				-- a landing: each neon rises to the top edge, 0.10 thick, stopping at the border's outer face
				local by0, by1 = range(bloc, cf0, "Y")
				local top = by1
				for _, p in parts do
					if p.Name == "Bordure turquoise" then
						local _, t = range(p, cf0, "Y")
						top = math.max(top, t)
					end
				end
				for _, neon in neons do
					keep(neon)
					local l = cf0:ToObjectSpace(neon.CFrame)
					local h = neon.Size.Y
					-- which box axis the neon is thin along
					local ax0, ax1 = range(neon, cf0, "X")
					local thinX = (ax1 - ax0) < 1
					local a, b
					if thinX then
						a, b = ax0, ax1
					else
						a, b = range(neon, cf0, "Z")
					end
					local out = (a + b) / 2 < 0 and -1 or 1
					local outer = out < 0 and a or b
					local inner = outer - out * 0.10
					local lo, hi = math.min(outer, inner), math.max(outer, inner)
					neon.Size = Vector3.new(neon.Size.X, h, neon.Size.Z)
					neon.CFrame = cf0 * (CFrame.new(l.X, top - h / 2, l.Z) * l.Rotation)
					if thinX then
						spanX(neon, cf0, lo, hi)
					else
						spanZ(neon, cf0, lo, hi)
					end
					log.neon += 1
				end
				-- two neons meeting at a corner shared it (coplanar overlap, rule 40):
				-- the one thin along x now runs the whole corner, the other stops at its inner face
				if #neons == 2 then
					local A, B = neons[1], neons[2]
					local a0, a1 = range(A, cf0, "X")
					if a1 - a0 >= 1 then
						A, B = B, A
						a0, a1 = range(A, cf0, "X")
					end
					local b0, b1 = range(B, cf0, "X")
					if a1 - a0 < 1 and b1 - b0 >= 1 then
						if b0 < a1 and b1 > a1 then
							spanX(B, cf0, a1, b1)
						elseif b1 > a0 and b0 < a0 then
							spanX(B, cf0, b0, a0)
						end
						local az0, az1 = range(A, cf0, "Z")
						local bz0, bz1 = range(B, cf0, "Z")
						spanZ(A, cf0, math.min(az0, bz0), math.max(az1, bz1))
						log.corners += 1
					end
				end
				log.landings += 1
			end
		end
		local cf1, sz1 = item:GetBoundingBox()
		local dev = math.max((cf1.Position - cf0.Position).Magnitude, (sz1 - sz0).Magnitude)
		log.maxDev = math.max(log.maxDev, dev)
		-- TOL: float32 near x = 5000 has a step of 0.0005, so a part put back at
		-- the same place can move the box by that much
		if dev > TOL then
			log.boxErr += 1
			for _, p in parts do
				restore(p)
			end
		end
	end
end
return ("%s: %d steps (%d lower blocks hidden), %d landings, %d neons on the edge, %d neon corners unshared, %d skipped, %d boxes moved (put back), largest box change %.4f"):format(
	log.mode,
	log.steps,
	log.hidden,
	log.landings,
	log.neon,
	log.corners,
	log.skipped,
	log.boxErr,
	log.maxDev
)
