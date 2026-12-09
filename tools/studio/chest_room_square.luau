-- Chest room (rules 86, 87, 101; 2026-12-04), Edit mode only, replayable:
-- measures the room "E02 - Galerie des prises" against the data that builds
-- its strike square, its two floating pages and its upgrades board
-- (QuaisWorldLayout.strikeSquares.den, boards.den / denBonus, signs.den, read
-- from ReplicatedStorage as Rojo syncs it), and shows them in Edit.
--
-- The strike square is built at run time by the server (QuaisWorldService
-- buildDen) from that data; this script does not build the game's square. It
--   * prints the yaw of the floor (the Sol) and of the square's `along`, and
--     the angle between them (0 when the square is square with the tiles; it
--     was 1.86 degrees when the square was built on the world axes);
--   * prints where the square's centre sits in the Sol's tile grid (16-stud
--     MaterialVariant, 4 x 4 tiles of 4 studs drawn in it): its offset from
--     the Sol's centre in the Sol's own frame, modulo 4;
--   * raycasts the right (-z) wall behind the upgrades board: the board's back
--     must sit 0.05 off the wall's face (rule 40);
--   * lists every place part inside each page's volume and the board's (none
--     allowed, rule 61);
--   * MODE "preview": draws the square (marking and border, as the server
--     does), the two pages and the board as thin neon outlines in
--     Workspace._chest6_preview, for a top-down capture against the tiles.
--     MODE "clear" removes them. MODE "measure" only prints. Never saves.
local MODE = "preview" -- "measure", "preview" or "clear"

local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- a clone: the command bar caches a required module, an edited layout would not show
local L = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout:Clone()) :: any

local PREVIEW = "_chest6_preview"
local old = workspace:FindFirstChild(PREVIEW)
if old then
	old:Destroy()
end
if MODE == "clear" then
	return "preview cleared"
end

local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E02 - Galerie des prises"]
local sol = room.Structure.Sol :: BasePart
local log = {}
local function say(text: string)
	table.insert(log, text)
end

-- the floor's frame and its tiles
local look = sol.CFrame.LookVector
local _, solYaw = sol.CFrame:ToOrientation()
local sq = L.strikeSquares.den
local along = Vector3.new(sq.along.x, 0, sq.along.z).Unit
local angle = math.deg(math.acos(math.clamp(math.abs(along:Dot(look)), -1, 1)))
say(string.format("Sol yaw %.4f deg, LookVector (%.7f, %.7f)", math.deg(solYaw), look.X, look.Z))
say(
	string.format("square along (%.7f, %.7f): %.4f deg off the Sol's grid", along.X, along.Z, angle)
)
local variant = game:GetService("MaterialService"):FindFirstChild(sol.MaterialVariant, true)
say(
	string.format(
		"Sol MaterialVariant %s, %s studs a tile",
		sol.MaterialVariant,
		if variant then tostring((variant :: any).StudsPerTile) else "?"
	)
)
local top = sol.Position.Y + sol.Size.Y / 2
local centre = Vector3.new(sq.center.x, top, sq.center.z)
local offset = sol.CFrame:PointToObjectSpace(centre)
say(
	string.format(
		"square centre in the Sol's frame: x %.3f, z %.3f (mod 4: %.3f, %.3f)",
		offset.X,
		offset.Z,
		offset.X % 4,
		offset.Z % 4
	)
)

-- the right wall behind the upgrades board
local sign = L.signs.den
local signCentre = Vector3.new(sign.center.x, sign.center.y, sign.center.z)
local facing = Vector3.new(sign.facing.x, 0, sign.facing.z).Unit
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local quais = workspace:FindFirstChild("Quais")
params.FilterDescendantsInstances = if quais then { quais } else {}
local across = Vector3.new(facing.Z, 0, -facing.X)
for _, du in { -9, 0, 9 } do
	for _, dv in { -4, 0, 4 } do
		local from = signCentre + across * du + Vector3.yAxis * dv + facing * 2
		local hit = workspace:Raycast(from, -facing * 6, params)
		if hit then
			local gap = (hit.Position - signCentre):Dot(facing) * -1 - sign.size.z / 2
			say(
				string.format(
					"board back to %s at (%d, %d): %.3f studs",
					hit.Instance.Name,
					du,
					dv,
					gap
				)
			)
		else
			say(string.format("board at (%d, %d): no wall within 4 studs", du, dv))
		end
	end
end

-- nothing of the place inside the pages or the board
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = if quais then { quais, sol } else { sol }
local function clear(name: string, b: any, thickness: number)
	local c = Vector3.new(b.center.x, b.center.y, b.center.z)
	local f = Vector3.new(b.facing.x, 0, b.facing.z)
	local frame = CFrame.lookAt(c, c + f)
	local hits =
		workspace:GetPartBoundsInBox(frame, Vector3.new(b.size.x, b.size.y, thickness), overlap)
	local names = {}
	for _, part in hits do
		if part.Transparency < 1 then
			table.insert(names, part:GetFullName())
		end
	end
	say(
		`{name}: {#names} place part(s) inside`
			.. (if #names > 0 then ": " .. table.concat(names, ", ") else "")
	)
	return frame
end
local lootFrame = clear("loot page", L.boards.den, 2)
local bonusFrame = clear("bonus page", L.boards.denBonus, 2)
local boardFrame = clear("upgrades board", sign, sign.size.z)

if MODE ~= "preview" then
	return table.concat(log, "\n")
end

-- the preview: thin neon outlines, nothing collides or is queried
local folder = Instance.new("Folder")
folder.Name = PREVIEW
local function bar(name: string, cf: CFrame, size: Vector3, colour: Color3, transparency: number?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = colour
	p.Transparency = transparency or 0
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
end
-- the square as QuaisWorldService builds it (marking 0.2 high, border 0.6)
local border, thick = L.look.squareBorder, L.look.squareThickness
local sx, sz = sq.size.x, sq.size.z
local origin = Vector3.new(sq.center.x, top + thick / 2, sq.center.z)
local frame = CFrame.lookAt(origin, origin + along)
local function flat(
	name: string,
	u: number,
	v: number,
	w: number,
	d: number,
	colour: Color3,
	t: number
)
	bar(name, frame * CFrame.new(v, 0, -u), Vector3.new(d, thick, w), colour, t)
end
local blue = Color3.fromRGB(60, 120, 200)
local gold = Color3.fromRGB(255, 200, 60)
flat("Square", 0, 0, sx - 2 * border, sz - 2 * border, blue, 0.35)
flat("Border_N", 0, -(sz - border) / 2, sx, border, gold, 0.35)
flat("Border_S", 0, (sz - border) / 2, sx, border, gold, 0.35)
flat("Border_W", -(sx - border) / 2, 0, border, sz - 2 * border, gold, 0.35)
flat("Border_E", (sx - border) / 2, 0, border, sz - 2 * border, gold, 0.35)
-- each page and the board: a translucent face
local function face(name: string, cf: CFrame, b: any, colour: Color3)
	bar(name, cf, Vector3.new(b.size.x, b.size.y, 0.05), colour, 0.3)
end
face("LootPage", lootFrame, L.boards.den, Color3.fromRGB(30, 30, 40))
face("BonusPage", bonusFrame, L.boards.denBonus, Color3.fromRGB(30, 30, 40))
face("UpgradesBoard", boardFrame, sign, Color3.fromRGB(14, 22, 48))
folder.Parent = workspace
say(`preview drawn in Workspace.{PREVIEW} (MODE "clear" removes it)`)
return table.concat(log, "\n")
