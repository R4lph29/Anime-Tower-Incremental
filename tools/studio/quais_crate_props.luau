--!strict
-- Studio script, Edit mode: builds the crates of the caisses in the zone's
-- look (round 10) into ReplicatedStorage.QuaisProps, for the server or the
-- client to clone: `QuaisCrate` (plain) and `QuaisCrateGolden` (the golden
-- crate). Each is a 3 x 3 x 3 cube (QuaisWorldLayout.crate.size): a plank
-- body (PrimaryPart `Body`, the only part with CanQuery), 12 edge battens, a
-- seam plank across each side, 8 corner brackets, two rope bands crossing on
-- the lid and a small tag on the front. 28 parts, all anchored, none
-- colliding or touching (the game sets what it needs on the clone).
-- No two parts share a face (round 13b, z-fighting): the 4 battens along x
-- run the full side and hold the corners, the 8 others stop at them, and the
-- seams sink 0.02 into the body, and the second rope band rides over the
-- first.
-- Replayable: an existing model of the same name is replaced, and so is
-- every clone of it placed in the Workspace (the crate pier's PropSlots,
-- tools/studio/crate_pier.luau), at the same pivot.
-- Since round 14 the templates are the Blender crates (attribute R14Gen,
-- tools/studio/pier_blender_props.luau): this script then stops without a
-- change, unless FORCE is set to true (back to the part-built crates).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FORCE = false

local folder = ReplicatedStorage:FindFirstChild("QuaisProps") or Instance.new("Folder")
folder.Name = "QuaisProps"
folder.Parent = ReplicatedStorage

for _, c in folder:GetChildren() do
	if c:GetAttribute("R14Gen") and not FORCE then
		print(
			"[quais_crate_props] the Blender crates (round 14) are in place: nothing changed (FORCE = true to rebuild)"
		)
		return
	end
end

type Look = {
	plank: Color3,
	plankMat: Enum.Material,
	batten: Color3,
	battenMat: Enum.Material,
	bracket: Color3,
	bracketMat: Enum.Material,
	rope: Color3,
	tag: Color3,
}

local SIZE = 3
local BATTEN = 0.38

local function build(name: string, look: Look): Model
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = name
	local function part(
		n: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material
	): Part
		local p = Instance.new("Part")
		p.Name = n
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local h, t = SIZE / 2, BATTEN
	local body = part("Body", Vector3.one * (SIZE - 0.3), CFrame.new(), look.plank, look.plankMat)
	body.CanQuery = true
	for _, axis in { "X", "Y", "Z" } do
		for _, s1 in { -1, 1 } do
			for _, s2 in { -1, 1 } do
				-- along x the full side (the corners); along y and z between
				-- the x battens' ends, so no two battens overlap
				local size, at
				if axis == "X" then
					size, at =
						Vector3.new(SIZE, t, t), Vector3.new(0, s1 * (h - t / 2), s2 * (h - t / 2))
				elseif axis == "Y" then
					size, at =
						Vector3.new(t, SIZE - 2 * t, t),
						Vector3.new(s1 * (h - t / 2), 0, s2 * (h - t / 2))
				else
					size, at =
						Vector3.new(t, t, SIZE - 2 * t),
						Vector3.new(s1 * (h - t / 2), s2 * (h - t / 2), 0)
				end
				part("Batten", size, CFrame.new(at), look.batten, look.battenMat)
			end
		end
	end
	for _, f in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		-- from 0.02 inside the body's face (h - 0.15) to 0.12 out of it
		local size = if f.X ~= 0
			then Vector3.new(0.14, 0.22, SIZE - 2 * t)
			else Vector3.new(SIZE - 2 * t, 0.22, 0.14)
		part("Seam", size, CFrame.new(f * (h - 0.1)), look.batten, look.battenMat)
	end
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				part(
					"Bracket",
					Vector3.one * 0.55,
					CFrame.new(x * (h - 0.25), y * (h - 0.25), z * (h - 0.25)),
					look.bracket,
					look.bracketMat
				)
			end
		end
	end
	part(
		"Rope",
		Vector3.new(SIZE + 0.06, SIZE + 0.06, 0.24),
		CFrame.new(0, 0, 0.55),
		look.rope,
		Enum.Material.Fabric
	)
	-- the second band rides 0.02 over the first where they cross on the lid
	part(
		"Rope",
		Vector3.new(0.24, SIZE + 0.1, SIZE + 0.06),
		CFrame.new(-0.55, 0, 0),
		look.rope,
		Enum.Material.Fabric
	)
	part(
		"Tag",
		Vector3.new(0.9, 0.5, 0.08),
		CFrame.new(0.45, -0.35, -(h + 0.02)),
		look.tag,
		Enum.Material.SmoothPlastic
	)
	model.PrimaryPart = body
	model:SetAttribute("CrateSize", SIZE)
	model.Parent = folder
	return model
end

build("QuaisCrate", {
	plank = Color3.fromRGB(150, 104, 62),
	plankMat = Enum.Material.WoodPlanks,
	batten = Color3.fromRGB(98, 64, 38),
	battenMat = Enum.Material.Wood,
	bracket = Color3.fromRGB(58, 54, 104), -- the zone's indigo iron
	bracketMat = Enum.Material.Metal,
	rope = Color3.fromRGB(196, 164, 112),
	tag = Color3.fromRGB(52, 170, 168), -- the Quais turquoise
})
build("QuaisCrateGolden", {
	plank = Color3.fromRGB(240, 186, 64),
	plankMat = Enum.Material.Foil,
	batten = Color3.fromRGB(176, 118, 34),
	battenMat = Enum.Material.Metal,
	bracket = Color3.fromRGB(150, 92, 30),
	bracketMat = Enum.Material.Metal,
	rope = Color3.fromRGB(120, 64, 30),
	tag = Color3.fromRGB(120, 60, 24),
})

-- the clones placed in the Workspace take the new look, at the same pivot
local refreshed = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("Model") and (d.Name == "QuaisCrate" or d.Name == "QuaisCrateGolden") then
		local src = folder:FindFirstChild(d.Name) :: Model
		local c = src:Clone()
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanQuery = false
				p.CanTouch = false
			end
		end
		c:PivotTo(d:GetPivot())
		c.Parent = d.Parent
		d:Destroy()
		refreshed += 1
	end
end
print(
	`[quais_crate_props] QuaisCrate and QuaisCrateGolden in ReplicatedStorage.QuaisProps; {refreshed} placed clones refreshed`
)
