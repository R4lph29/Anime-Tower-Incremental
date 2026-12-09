-- Review fixes 2026-12-04 (rule 56), Edit mode only: the last white and cream
-- in the tower shaft under the zone 2 band, found by a scan of every visible
-- part inside the shaft (light value, low saturation).
--   * the wall panels ("Travée calcaire" in Murs_verticaux): their front face
--     carries the blue cell image (opaque, so the part colour does not show
--     there), but their edges, the reveals of every door, were cream
--     limestone. They take the blue block stone of the pillars and frames.
--   * the room thresholds ("Seuil" in each room's Structure): same stone.
--   * the shaft floor ("Sol", 88 x 88, the tower only): a quiet blue-grey
--     pavement, less saturated than the walls (the ground stays calm).
-- Run it after tower_walls_seamless.luau. First values are kept in RFC_*
-- attributes; MODE "restore" puts them back. Never saves.
local MODE = "apply" -- "apply" or "restore"
local STONE = Color3.fromRGB(96, 140, 210)
local STONE_MAT, STONE_MV = Enum.Material.Limestone, "LimestoneBlockQuai"
local FLOOR = Color3.fromRGB(128, 142, 182)

local root = workspace["Piece carree"]
local Z1 = root.Zone_01_Arlong

local function keep(p)
	if p:GetAttribute("RFC_Color") == nil then
		p:SetAttribute("RFC_Color", p.Color)
		p:SetAttribute("RFC_Material", p.Material.Name)
		p:SetAttribute("RFC_Variant", p.MaterialVariant)
	end
end
local function set(p, col, mat, mv)
	if MODE == "restore" then
		local c = p:GetAttribute("RFC_Color")
		if c ~= nil then
			p.Color = c
			p.Material = Enum.Material[p:GetAttribute("RFC_Material")]
			p.MaterialVariant = p:GetAttribute("RFC_Variant") or ""
		end
		return
	end
	keep(p)
	p.Color = col
	p.Material = mat
	p.MaterialVariant = mv
end

local n = { panels = 0, sills = 0, floor = 0 }
for _, p in Z1.Murs_verticaux:GetDescendants() do
	if p:IsA("BasePart") and p.Name == "Travée calcaire" then
		set(p, STONE, STONE_MAT, STONE_MV)
		n.panels += 1
	end
end
for _, room in Z1.Salles:GetChildren() do
	local s = room:FindFirstChild("Structure")
	local sill = s and s:FindFirstChild("Seuil")
	if sill and sill:IsA("BasePart") then
		set(sill, STONE, STONE_MAT, STONE_MV)
		n.sills += 1
	end
end
local sol = root:FindFirstChild("Sol")
if sol and sol:IsA("BasePart") then
	set(sol, FLOOR, Enum.Material.Pavement, "")
	n.floor += 1
end
return ("%s: %d wall panels, %d thresholds, %d floor"):format(MODE, n.panels, n.sills, n.floor)
