--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau).
-- Rule 49: the imported Blender props look as in their renders.
--
-- The place grades every colour (Lighting.ColorCorrection: saturation +0.2,
-- contrast +0.08, warm tint; Brightness 2.5), so the raw wood textures came
-- out bright orange. The wood was pre-graded by
-- assets/models/quais_props/_src/studio_grade.py (hue kept; luminance x0.75,
-- chroma x0.46; the gold crate x0.88 / x0.70; teal, indigo and limestone left
-- as painted). The graded images were uploaded with the user's OK (2026-12-03).
--
-- This swaps each raw texture for its graded one on every MeshPart of the
-- place (the templates in ServerStorage.Quais_PropImports, the crates in
-- ReplicatedStorage.QuaisProps, the placed props of the Crate Pier). Each
-- swapped part keeps its raw id in the attribute TexRaw. MODE "restore" puts
-- the raw ids back. Replayable.

local MODE: "apply" | "restore" = "apply"

-- raw id -> graded id, per prop
local GRADED: { [string]: { raw: string, graded: string } } = {
	PierBorderPost = {
		raw = "rbxassetid://129123145642211",
		graded = "rbxassetid://108799287463713",
	},
	PierBorderPost_End = {
		raw = "rbxassetid://76798520143512",
		graded = "rbxassetid://122779832332915",
	},
	Crate_Wood = { raw = "rbxassetid://108216275686480", graded = "rbxassetid://90746560864370" },
	Crate_Gold = { raw = "rbxassetid://86240190450878", graded = "rbxassetid://119036186934557" },
	CrateStack = { raw = "rbxassetid://129756620542437", graded = "rbxassetid://85966074911084" },
	Barrel = { raw = "rbxassetid://130627801449390", graded = "rbxassetid://91931904738374" },
	RopeCoil = { raw = "rbxassetid://86428333010254", graded = "rbxassetid://86184936414631" },
}

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local swap: { [string]: string } = {}
for _, ids in GRADED do
	if MODE == "apply" then
		swap[ids.raw] = ids.graded
	else
		swap[ids.graded] = ids.raw
	end
end

local recording = ChangeHistoryService:TryBeginRecording("prop textures graded: " .. MODE)
local count = 0
for _, root in { workspace, game:GetService("ServerStorage"), game:GetService("ReplicatedStorage") } do
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			local to = swap[d.TextureID]
			if to then
				if MODE == "apply" then
					d:SetAttribute("TexRaw", d.TextureID)
				else
					d:SetAttribute("TexRaw", nil)
				end
				d.TextureID = to
				count += 1
			end
		end
	end
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(string.format("prop textures %s: %d MeshParts", MODE, count))
