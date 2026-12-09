--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- widens the six floor entries of the tower (the passages of the rooms E01 to
-- E06 of Zone_01_Arlong) from 11.38 x 13.2 to 14 x 16 studs, as wide as the
-- rebuilt steps and landings (tools/studio/stairs_187.luau) and taller in
-- proportion, so that they still read as doors.
--
-- Each opening sits at the corner end of a tower wall, over a landing. Its
-- corner-side edge stays; its other edge moves GROW studs away from the
-- corner; its top goes up RAISE studs. Changed, per room: the tower wall
-- piece beside the opening (shorter, taller), the wall piece above it (its
-- bottom raised), the room's Seuil, Dessus du passage, the Retour du seuil on
-- the far side, the two Montant indigo and the Enseigne. The registre's grille
-- (Grille de l'atelier) goes to ServerStorage: the game's own door replaces it.
--
-- Run once: every changed part gets the attribute Entree14x16 and is skipped
-- by a second run. One undo step.

local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local OLD_WIDTH, WIDTH = 11.38, 14
local OLD_HEIGHT, HEIGHT = 13.2, 16
local GROW = WIDTH - OLD_WIDTH
local RAISE = HEIGHT - OLD_HEIGHT
local MARK = "Entree14x16"

local zone = workspace:WaitForChild("Piece carree"):WaitForChild("Zone_01_Arlong")
local walls = zone:WaitForChild("Murs_verticaux")
local rooms = zone:WaitForChild("Salles")

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function along(part: BasePart, u: Vector3): number
	return flat(part.Position):Dot(u)
end

-- Moves `part` by `shift` (world) and changes its size by `dx` along its own
-- X axis and `dy` in height (keeping its bottom), once.
local function edit(part: BasePart, shift: Vector3, dx: number, dy: number, changed: { string })
	if part:GetAttribute(MARK) then
		return
	end
	part.Size = part.Size + Vector3.new(dx, dy, 0)
	part.CFrame = part.CFrame + shift + Vector3.new(0, dy / 2, 0)
	part:SetAttribute(MARK, true)
	table.insert(changed, part:GetFullName())
end

local wallPieces: { BasePart } = {}
for _, d in walls:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(wallPieces, d)
	end
end

local recording = ChangeHistoryService:TryBeginRecording("Entrées des étages 14 x 16")
local changed: { string } = {}
for _, room in rooms:GetChildren() do
	local structure = room:FindFirstChild("Structure")
	local decor = room:FindFirstChild("Décor")
	local seuil = structure and structure:FindFirstChild("Seuil")
	if not (seuil and seuil:IsA("BasePart") and decor) then
		continue
	end
	local bottom = seuil.Position.Y + seuil.Size.Y / 2 -- the landing's top
	-- the wall piece beside the opening: 84 - 11.38 long, from the landing's
	-- top up OLD_HEIGHT, on the same wall as the threshold
	local beside: BasePart? = nil
	for _, piece in wallPieces do
		local pieceBottom = piece.Position.Y - piece.Size.Y / 2
		local done = piece:GetAttribute(MARK) == true
		local length = if done then piece.Size.X + GROW else piece.Size.X
		local onWall = math.abs(
			flat(piece.Position - seuil.Position):Dot(flat(seuil.CFrame.LookVector).Unit)
		) < 3
		if
			math.abs(pieceBottom - bottom) < 0.05
			and math.abs(length - (84 - OLD_WIDTH)) < 0.1
			and onWall
		then
			beside = piece
		end
	end
	assert(beside, `{room.Name}: no wall piece beside its opening`)
	-- u: along the wall, from the wall piece towards the corner (the opening)
	local u = flat(seuil.CFrame.RightVector).Unit
	if along(seuil, u) < along(beside, u) then
		u = -u
	end
	local top = bottom + (if beside:GetAttribute(MARK) then HEIGHT else OLD_HEIGHT)

	edit(beside, -u * (GROW / 2), -GROW, RAISE, changed)
	for _, piece in wallPieces do
		local pieceBottom = piece.Position.Y - piece.Size.Y / 2
		local onWall = math.abs(
			flat(piece.Position - beside.Position):Dot(flat(beside.CFrame.LookVector).Unit)
		) < 0.5
		if onWall and math.abs(pieceBottom - top) < 0.05 then
			-- the piece above the opening: its bottom goes up, its top stays
			if not piece:GetAttribute(MARK) then
				piece.Size = piece.Size - Vector3.new(0, RAISE, 0)
				piece.CFrame = piece.CFrame + Vector3.new(0, RAISE / 2, 0)
				piece:SetAttribute(MARK, true)
				table.insert(changed, piece:GetFullName())
			end
		end
	end

	edit(seuil, -u * (GROW / 2), GROW, 0, changed)
	local lintel = structure:FindFirstChild("Dessus du passage")
	if lintel and lintel:IsA("BasePart") then
		-- the lintel spans from the opening's top to the room's ceiling
		edit(lintel, -u * (GROW / 2) + Vector3.new(0, RAISE, 0), GROW, -RAISE, changed)
	end
	local center = along(seuil, u) -- the new opening's middle (the threshold is done)
	for _, part in structure:GetChildren() do
		if part.Name == "Retour du seuil" and part:IsA("BasePart") and along(part, u) < center then
			-- the room's front wall on the far side of the opening: shorter
			edit(part, -u * (GROW / 2), -GROW, 0, changed)
		end
	end
	for _, part in decor:GetChildren() do
		if part.Name == "Montant indigo" and part:IsA("BasePart") then
			local far = along(part, u) < center
			edit(part, if far then -u * GROW else Vector3.zero, 0, RAISE, changed)
		elseif part.Name == "Enseigne" and part:IsA("BasePart") then
			edit(part, -u * (GROW / 2) + Vector3.new(0, RAISE, 0), GROW, 0, changed)
		end
	end
	local grille = structure:FindFirstChild("Grille de l'atelier")
	if grille then
		grille.Parent = ServerStorage
		table.insert(changed, "ServerStorage." .. grille.Name)
	end
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return `{#changed} changes\n` .. table.concat(changed, "\n")
