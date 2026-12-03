--!strict
-- Studio script, Edit mode: builds the crates of the caisses in the zone's
-- look (round 10) into ReplicatedStorage.QuaisProps, for the server or the
-- client to clone: `QuaisCrate` (plain) and `QuaisCrateGolden` (the golden
-- crate). Each is a 3 x 3 x 3 cube (QuaisWorldLayout.crate.size): a plank
-- body (PrimaryPart `Body`, the only part with CanQuery), 12 edge battens, a
-- seam plank across each side, 8 corner brackets, two rope bands crossing on
-- the lid and a small tag on the front. 28 parts, all anchored, none
-- colliding or touching (the game sets what it needs on the clone).
-- Replayable: an existing model of the same name is replaced.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:FindFirstChild("QuaisProps") or Instance.new("Folder")
folder.Name = "QuaisProps"
folder.Parent = ReplicatedStorage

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
				local size, at
				if axis == "X" then
					size, at =
						Vector3.new(SIZE, t, t), Vector3.new(0, s1 * (h - t / 2), s2 * (h - t / 2))
				elseif axis == "Y" then
					size, at =
						Vector3.new(t, SIZE, t), Vector3.new(s1 * (h - t / 2), 0, s2 * (h - t / 2))
				else
					size, at =
						Vector3.new(t, t, SIZE), Vector3.new(s1 * (h - t / 2), s2 * (h - t / 2), 0)
				end
				part("Batten", size, CFrame.new(at), look.batten, look.battenMat)
			end
		end
	end
	for _, f in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local size = if f.X ~= 0
			then Vector3.new(0.12, 0.22, SIZE - 2 * t)
			else Vector3.new(SIZE - 2 * t, 0.22, 0.12)
		part("Seam", size, CFrame.new(f * (h - 0.09)), look.batten, look.battenMat)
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
	part(
		"Rope",
		Vector3.new(0.24, SIZE + 0.06, SIZE + 0.06),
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
print("[quais_crate_props] QuaisCrate and QuaisCrateGolden in ReplicatedStorage.QuaisProps")
