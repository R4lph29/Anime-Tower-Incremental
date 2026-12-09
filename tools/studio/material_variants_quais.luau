--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau).
-- Decor pass, zone 1 "Les Quais" (docs/reference/decor-direction.md, section 3).
--
-- Creates, or updates in place, the four tiled-surface MaterialVariants in
-- MaterialService from the textures in assets/textures/quais (made by
-- assets/textures/quais/_src/make_quais_textures.py; see textures.json).
-- SlateCellQuaiBlue is not here: the tower pass makes it from the tower's
-- existing blue image.
--
-- Rule 48: the maps were uploaded with the user's OK (2026-12-03, ids in
-- assets/textures/quais/asset_ids.json). For new maps: upload the maps (ColorMap, NormalMap, RoughnessMap of each texture,
-- as Image assets) only with the user's OK, then paste the ids below. A map
-- still at REPLACE_ME is not written and is listed at the end. A variant whose
-- colour map is still REPLACE_ME is skipped (not created), unless
-- CREATE_WITHOUT_COLOR is true.
--
-- Replayable: each variant is found by name, created if missing, and only its
-- own properties are overwritten. Other MaterialVariants (marbre_clair,
-- pierre_grise, bois_sombre, ...) are never read or written, nothing is
-- deleted, and no variant is applied to any part: the decor pass sets
-- Part.MaterialVariant itself.
--
-- Tiling (all four): StudsPerTile 16 = 64 px per stud on the 1024 px maps.
-- MaterialPattern Regular: Organic scrambles the tiling (it is for stone or
-- dirt) and would break the joint grid. Joints from the tile origin:
--   LimestoneBlockQuai   blocks 4 x 2 studs, running bond (odd rows offset 2 studs)
--   WoodPlanksQuaiDeck   planks 1 stud wide along the texture's X axis,
--                        end joints on whole studs, staggered >= 2 studs
--   PavementQuaiSand     pavers 4 x 4 studs
--   SlateTileQuaiIndigo  tiles 2 x 2 studs
-- Normal maps are tangent space, OpenGL convention (what Roblox expects).
--
-- Colour (rule 49): the colour maps are pre-graded for the place's
-- ColorCorrection, so they look soft in an image viewer and right in the
-- place. The part's Color tints the map: keep the parts white (255, 255, 255)
-- to show it as painted, and compare a close capture with
-- assets/textures/quais/<Name>/<Name>_graded.png.

local CREATE_WITHOUT_COLOR = false

-- a map not uploaded yet is written as "rbxassetid://REPLACE_ME"

type Maps = { color: string, normal: string, roughness: string }
type Spec = { name: string, base: Enum.Material, studsPerTile: number, maps: Maps }

local SPECS: { Spec } = {
	{
		name = "LimestoneBlockQuai",
		base = Enum.Material.Limestone,
		studsPerTile = 16,
		maps = {
			color = "rbxassetid://107989294484284",
			normal = "rbxassetid://133890480438353",
			roughness = "rbxassetid://105908174104435",
		},
	},
	{
		name = "WoodPlanksQuaiDeck",
		base = Enum.Material.WoodPlanks,
		studsPerTile = 16,
		maps = {
			color = "rbxassetid://82783865149459",
			normal = "rbxassetid://113897868843814",
			roughness = "rbxassetid://74646838071535",
		},
	},
	{
		name = "PavementQuaiSand",
		base = Enum.Material.Pavement,
		studsPerTile = 16,
		maps = {
			color = "rbxassetid://115283099942615",
			normal = "rbxassetid://76759364500046",
			roughness = "rbxassetid://76335519745535",
		},
	},
	{
		name = "SlateTileQuaiIndigo",
		base = Enum.Material.Slate,
		studsPerTile = 16,
		maps = {
			color = "rbxassetid://71422008585461",
			normal = "rbxassetid://90367030513148",
			roughness = "rbxassetid://138879645184066",
		},
	},
}

-- variants this script must never touch (and must never share a name with)
local PROTECTED: { [string]: boolean } = {
	marbre_clair = true,
	pierre_grise = true,
	bois_sombre = true,
}

local MaterialService = game:GetService("MaterialService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local function isSet(id: string): boolean
	return id ~= "" and string.find(id, "REPLACE_ME", 1, true) == nil
end

local missing: { string } = {}
local done: { string } = {}

local recording = ChangeHistoryService:TryBeginRecording("material variants quais")

for _, spec in SPECS do
	assert(not PROTECTED[spec.name], "refusing to write a protected variant: " .. spec.name)

	local existing = MaterialService:FindFirstChild(spec.name)
	local variant: MaterialVariant? = nil
	if existing and existing:IsA("MaterialVariant") then
		variant = existing
	elseif existing then
		warn(
			string.format(
				"[quais variants] %s exists in MaterialService as a %s: left alone, not written",
				spec.name,
				existing.ClassName
			)
		)
		continue
	end

	if not variant and not isSet(spec.maps.color) and not CREATE_WITHOUT_COLOR then
		table.insert(missing, spec.name .. " (not created: colour map id missing)")
		continue
	end

	local created = false
	local v: MaterialVariant
	if variant then
		v = variant
	else
		v = Instance.new("MaterialVariant")
		v.Name = spec.name
		created = true
	end

	v.BaseMaterial = spec.base
	v.StudsPerTile = spec.studsPerTile
	v.MaterialPattern = Enum.MaterialPattern.Regular

	if isSet(spec.maps.color) then
		v.ColorMap = spec.maps.color
	else
		table.insert(missing, spec.name .. ".ColorMap")
	end
	if isSet(spec.maps.normal) then
		v.NormalMap = spec.maps.normal
	else
		table.insert(missing, spec.name .. ".NormalMap")
	end
	if isSet(spec.maps.roughness) then
		v.RoughnessMap = spec.maps.roughness
	else
		table.insert(missing, spec.name .. ".RoughnessMap")
	end

	v:SetAttribute("DecorPass", "quais 2026-12-03")
	v:SetAttribute("SourceTextures", "assets/textures/quais/" .. spec.name)

	if created then
		v.Parent = MaterialService
	end
	table.insert(done, string.format("%s %s", if created then "created" else "updated", spec.name))
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

for _, line in done do
	print("[quais variants] " .. line)
end
if #missing > 0 then
	warn(
		string.format(
			"[quais variants] %d map(s) still REPLACE_ME (upload with the user's OK first): %s",
			#missing,
			table.concat(missing, ", ")
		)
	)
end
print(string.format("[quais variants] %d variant(s) written, %d missing", #done, #missing))
