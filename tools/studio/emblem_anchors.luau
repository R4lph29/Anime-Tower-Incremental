-- Second Play review 2026-12-04 (coordinator, after rule 81), Edit mode only:
-- the round wall medallions of zone 1 (each room's "Médaillon du quai" discs
-- with the transparent part "Emblème" in front, its SurfaceGui TextLabel
-- holding one symbol: ⚓ ✷ ≈ ◇ ✥). GothamSSm has none of these glyphs, so
-- the owner saw an empty rectangle. And the 4 stacked discs of each medallion
-- stood only 0.04 to 0.07 apart (they flicker at a distance, rule 40).
-- For every Emblème under "Piece carree":
--   * its label is hidden (Visible false, kept: R83_Label);
--   * the discs are spread along the wall's normal: the biggest stays, each
--     smaller one stands 0.10 in front of the next bigger one;
--   * a brass anchor built from parts goes on the front disc (Model
--     "Emblème - ancre" next to the Emblème): ring, stock, shank, crown, arms
--     and flukes; parts that overlap have their front AND back faces 0.06
--     apart at least (the flicker scan sees faces buried in a cylinder).
--   * SHIFT slides a whole medallion along its wall (studs along the
--     Emblème's RightVector): the arena's disc ran 1.8 into the door
--     pilaster (Pilaster_DoorR_Shaft, its side at u -2.41).
-- First CFrames (discs and Emblème) in R83_CF; MODE "restore" puts everything
-- back and removes the anchors (our own parts). Never saves.
local MODE = "apply" -- "apply" or "restore"
local STEP = 0.10 -- between the front faces of two stacked discs
local MODEL = "Emblème - ancre"
local BRASS = Color3.fromRGB(255, 214, 120)
local SHIFT = { ["E06 - Arène de Ronce"] = 2.4 }

local root = workspace["Piece carree"]
local emblems = {}
for _, d in root:GetDescendants() do
	if d.Name == "Emblème" and d:IsA("BasePart") then
		table.insert(emblems, d)
	end
end

local log = { emblems = #emblems, discs = 0, anchors = 0 }
for _, e in emblems do
	local decor = e.Parent
	local old = decor:FindFirstChild(MODEL)
	if old then
		old:Destroy()
	end
	local gui = e:FindFirstChildWhichIsA("SurfaceGui")
	local label = gui and gui:FindFirstChildWhichIsA("TextLabel")
	local discs = {}
	for _, q in decor:GetChildren() do
		if
			q:IsA("BasePart")
			and q.Name:find("Médaillon")
			and (q.Position - e.Position).Magnitude < 3
		then
			table.insert(discs, q)
		end
	end
	if e:GetAttribute("R83_CF") == nil then
		e:SetAttribute("R83_CF", e.CFrame)
	end
	local e0: CFrame = e:GetAttribute("R83_CF")
	if MODE == "restore" then
		e.CFrame = e0
		e:SetAttribute("R83_CF", nil)
		for _, q in discs do
			if q:GetAttribute("R83_CF") then
				q.CFrame = q:GetAttribute("R83_CF")
				q:SetAttribute("R83_CF", nil)
			end
		end
		if label and label:GetAttribute("R83_Label") ~= nil then
			label.Visible = label:GetAttribute("R83_Label")
			label:SetAttribute("R83_Label", nil)
		end
	else
		local slide = e0.RightVector * (SHIFT[decor.Parent.Name] or 0)
		e.CFrame = e0 + slide
		local n = e.CFrame.LookVector -- out of the wall, toward the room
		local R, U = e.CFrame.RightVector, e.CFrame.UpVector
		-- the discs, biggest first, from their first place
		table.sort(discs, function(a, b)
			return a.Size.Y > b.Size.Y
		end)
		local front0 = nil
		for i, q in discs do
			if q:GetAttribute("R83_CF") == nil then
				q:SetAttribute("R83_CF", q.CFrame)
			end
			local cf = q:GetAttribute("R83_CF")
			local half = q.Size.X / 2
			local front = (cf.Position - e0.Position):Dot(n) + half
			if i == 1 then
				front0 = front
			end
			local want = front0 + (i - 1) * STEP
			q.CFrame = cf + slide + n * (want - front)
			log.discs += 1
		end
		if label then
			if label:GetAttribute("R83_Label") == nil then
				label:SetAttribute("R83_Label", label.Visible)
			end
			label.Visible = false
		end
		-- the anchor, on the front disc
		local base = (front0 or 0) + (#discs - 1) * STEP -- the front disc's face, along n from e
		local hole = discs[#discs] and discs[#discs].Color or Color3.fromRGB(35, 77, 97)
		local model = Instance.new("Model")
		model.Name = MODEL
		local function finish(p: BasePart, name: string, color: Color3)
			p.Name = name
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Metal
			p.Color = color
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Parent = model
		end
		-- a block w x h in the medallion's plane at (u, v), turned `deg`, from
		-- n0 to n1 over the front disc
		local function block(
			name: string,
			u: number,
			v: number,
			w: number,
			h: number,
			deg: number,
			n0: number,
			n1: number
		)
			local a = math.rad(deg)
			local right = R * math.cos(a) + U * math.sin(a)
			local up = -R * math.sin(a) + U * math.cos(a)
			local p = Instance.new("Part")
			p.Size = Vector3.new(w, h, n1 - n0)
			local pos = e.Position + R * u + U * v + n * (base + (n0 + n1) / 2)
			p.CFrame = CFrame.fromMatrix(pos, right, up) -- its back (right x up) is -n
			finish(p, name, BRASS)
		end
		local function disc(
			name: string,
			u: number,
			v: number,
			r: number,
			n0: number,
			n1: number,
			color: Color3
		)
			local p = Instance.new("Part")
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(n1 - n0, r * 2, r * 2)
			p.CFrame =
				CFrame.fromMatrix(e.Position + R * u + U * v + n * (base + (n0 + n1) / 2), n, U)
			finish(p, name, color)
		end
		block("Verge", 0, -0.05, 0.38, 2.75, 0, -0.02, 0.1)
		block("Jas", 0, 1.05, 2.0, 0.34, 0, 0.04, 0.16)
		block("Diamant", 0, -1.45, 1.0, 0.34, 0, 0.04, 0.16)
		block("Bras gauche", -0.9, -1.0, 1.35, 0.34, -45, 0.1, 0.22)
		block("Bras droit", 0.9, -1.0, 1.35, 0.34, 45, 0.1, 0.22)
		block("Patte gauche", -1.4, -0.5, 0.55, 0.55, 45, 0.16, 0.28)
		block("Patte droite", 1.4, -0.5, 0.55, 0.55, 45, 0.16, 0.28)
		disc("Organeau", 0, 1.8, 0.5, 0.04, 0.16, BRASS)
		disc("Organeau creux", 0, 1.8, 0.27, 0.1, 0.22, hole)
		model.Parent = decor
		log.anchors += 1
	end
end
return ("%s: %d emblems, %d discs spread, %d anchors built"):format(
	MODE,
	log.emblems,
	log.discs,
	log.anchors
)
