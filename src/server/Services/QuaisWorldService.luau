--!strict
-- Les Quais, server: the shared parts of the zone, built once at start under
-- Workspace.Quais from QuaisWorld (geometry) and QuaisWorldLayout (look):
-- the boss dummy, the tree's walk-on plates and walkways (a Touched plate
-- runs BuyNodeFor; QuaisWorldController writes the text on its top face and
-- colours its rim), an invisible touch part in front of each room's door on
-- its tower landing (`Workspace.Quais.Portes.Porte_<room>`,
-- QuaisWorld.doorTouch: walking into it buys the door); and the room panel's
-- signs, `Workspace.Quais.Signs.Sign_<room>` (QuaisWorld.sign), one per room,
-- the client draws the panel on. Glue only. The doors themselves (frame,
-- leaves, name, price) are drawn by each client: QuaisDoorController.
--
-- Every room is played in a real room of the tower (the registre at step 11,
-- the Smugglers' Den at 22, the crates at 44, the upgrade tree at 55, the
-- titles at 77, the boss at 88): nothing is built away from the tower, no
-- floor, no ground, no exit prompt; the player walks in through the open
-- door, and nothing teleports into a room. Only their signs stand inside
-- (parts of Workspace.Quais.Signs, off the walls, not of the tower). The
-- rebirth room behind the boss room gets its panel too, `Sign_rebirth`
-- (QuaisWorld.rebirthSign); its door is drawn by the client. The den
-- also gets, in Workspace.Quais.Den, the placeholders the client dresses: the
-- strike square (a floor marking and a border; the character standing on it
-- strikes, QuaisServerLogic.step reads the position, no touch part), the
-- anchor of the floating chest and the support of the loot board (an
-- invisible anchor too, floating beside the chest).
--
-- Every lantern of the zone is lit at start (rule 116, lightLanterns): the
-- place's lantern lights are switched on and set alike, and a Neon glow over
-- each wall or hanging lantern's glass lives in Workspace.Quais.Lanterns.
--
-- No staircase and no SpawnLocation: the stairs are the tower's own (drawn by
-- the place's scripts) and the place keeps its spawn. Zone 2's steps (89 to
-- 176) wait in ServerStorage.Zone2_Stairs_Helion: at start, before any
-- client reads the staircase, they join ReplicatedStorage.StairParts for this
-- run (openZone2Stairs; the place is not changed). The observatory of zone 2
-- (landing 165) gets one prompt part per special upgrade, on its button of
-- the map table (Workspace.Quais.Speciales, QuaisWorld.specialButton). Every
-- instance made here lives under Workspace.Quais, the door touch parts on the
-- landings included: nothing is edited in, or parented to, the user's models.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local HelionSands = require(ReplicatedStorage.Shared.Core.HelionSands)
local Bazaar = require(ReplicatedStorage.Shared.Core.Bazaar)
local Zone2WorldLayout = require(ReplicatedStorage.Shared.Config.Zone2WorldLayout)
local ArbreLayout = require(ReplicatedStorage.Shared.Config.ArbreLayout)

type Box = QuaisWorld.Box
type Pos = QuaisWorld.Pos

local Look = QuaisWorldLayout.look
-- the UI kit's font (Montserrat Heavy), as on the client (QuaisUi/Gui)
local LABEL_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local QuaisWorldService = Knit.CreateService({
	Name = "QuaisWorldService",
	Client = {},
})

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makePart(parent: Instance, name: string, b: Box, rgb: { number }): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = Vector3.new(b.size.x, b.size.y, b.size.z)
	part.CFrame = CFrame.new(b.center.x, b.center.y, b.center.z)
	part.Color = color(rgb)
	part.Parent = parent
	return part
end

local function addLabel(part: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(Look.labelWidth, Look.labelTextHeight)
	gui.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + Look.labelHeight, 0)
	gui.MaxDistance = Look.labelMaxDistance
	gui.Adornee = part
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.TextScaled = true
	textLabel.FontFace = LABEL_FONT
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0
	textLabel.Text = text
	textLabel.Parent = gui
	gui.Parent = part
end

-- An anchored, invisible part that nothing touches or collides with: it only
-- carries a prompt.
local function doorPart(parent: Instance, name: string, b: Box): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.new(b.size.x, b.size.y, b.size.z)
	part.CFrame = CFrame.new(b.center.x, b.center.y, b.center.z)
	part.Parent = parent
	return part
end

-- The touch part in front of a door: anchored, invisible, nothing collides with
-- it or queries it; only touched. Its local z runs from the wall to the
-- landing (CFrame.lookAt along `facing`).
local function touchPart(parent: Instance, name: string, touch: QuaisWorld.Sign): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = true
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.new(touch.size.x, touch.size.y, touch.size.z)
	local c, f = touch.center, touch.facing
	local at = Vector3.new(c.x, c.y, c.z)
	part.CFrame = CFrame.lookAt(at, at + Vector3.new(f.x, f.y, f.z))
	part.Parent = parent
	return part
end

-- The room panel's sign of `room`: a dark board nothing touches or collides
-- with, its Front face (local -Z, where the client's SurfaceGui draws,
-- QuaisPanelController) looking along the layout's `facing`. CanQuery stays
-- TRUE: the mouse reaches a SurfaceGui's buttons through a ray against its
-- part (measured in Studio: with CanQuery false no click ever arrives).
local function signPart(parent: Instance, room: string, sign: QuaisWorld.Sign): Part
	local part = Instance.new("Part")
	part.Name = `Sign_{room}`
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color(QuaisWorldLayout.signColor)
	part.Size = Vector3.new(sign.size.x, sign.size.y, sign.size.z)
	local c, f = sign.center, sign.facing
	local at = Vector3.new(c.x, c.y, c.z)
	part.CFrame = CFrame.lookAt(at, at + Vector3.new(f.x, f.y, f.z))
	part.Parent = parent
	return part
end

-- A flat, non-colliding marking on the floor: a visibly placeholder part.
local function markingPart(parent: Instance, name: string, b: Box, rgb: { number }): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color(rgb)
	part.Transparency = 0.35
	part.Size = Vector3.new(b.size.x, b.size.y, b.size.z)
	part.CFrame = CFrame.new(b.center.x, b.center.y, b.center.z)
	part.Parent = parent
	return part
end

-- The strike square of chest room `id` on its floor: a marking and its
-- border, square with the floor tiles (the den's, and zone 2's chest rooms).
local function buildStrikeSquare(parent: Instance, id: string)
	local square = QuaisWorld.strikeSquare(id)
	local along = QuaisWorld.strikeSquareAlong(id)
	if square and along then
		local size = Look.squareBorder
		local floorY = square.center.y - square.size.y / 2
		local sx, sz = square.size.x, square.size.z
		-- the square's own frame, square with the floor tiles (rule 86): its
		-- local -z runs along `along` (size.x), its local x across (size.z)
		local c = square.center
		local origin = Vector3.new(c.x, floorY + Look.squareThickness / 2, c.z)
		local frame = CFrame.lookAt(origin, origin + Vector3.new(along.x, 0, along.z))
		-- `u` along, `v` across, `w` x `d` the part's extent along and across
		local function flat(
			name: string,
			u: number,
			v: number,
			w: number,
			d: number,
			rgb: { number }
		)
			local part = markingPart(parent, name, {
				center = { x = 0, y = 0, z = 0 },
				size = { x = d, y = Look.squareThickness, z = w },
			}, rgb)
			part.CFrame = frame * CFrame.new(v, 0, -u)
		end
		flat("StrikeSquare", 0, 0, sx - 2 * size, sz - 2 * size, Look.squareColor)
		flat("StrikeSquareBorder_N", 0, -(sz - size) / 2, sx, size, Look.squareBorderColor)
		flat("StrikeSquareBorder_S", 0, (sz - size) / 2, sx, size, Look.squareBorderColor)
		flat(
			"StrikeSquareBorder_W",
			-(sx - size) / 2,
			0,
			size,
			sz - 2 * size,
			Look.squareBorderColor
		)
		flat(
			"StrikeSquareBorder_E",
			(sx - size) / 2,
			0,
			size,
			sz - 2 * size,
			Look.squareBorderColor
		)
	end
end

-- The den's placeholders: the strike square's marking and border on the floor,
-- the floating chest's anchor (an invisible part the client hangs the chest
-- on) and the loot board's support (an invisible board the client draws on).
local function buildDen(folder: Folder)
	-- A Model, not a Folder: StreamingEnabled would otherwise keep these parts
	-- away from a player 5000 studs off. Persistent sends them at join and never
	-- streams them out (the client waits for them, and the SurfaceGui adornee stays).
	local den = Instance.new("Model")
	den.Name = "Den"
	den.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	den.Parent = folder
	buildStrikeSquare(den, "den")
	local chest = QuaisWorld.chestCenter("den")
	if chest then
		doorPart(den, "ChestAnchor", {
			center = chest,
			size = { x = Look.chestAnchorSize, y = Look.chestAnchorSize, z = Look.chestAnchorSize },
		})
	end
	-- the two pages' supports: upright and invisible (the client draws a
	-- SurfaceGui on each); nothing collides with, touches or ray-casts them
	for id, name in { den = "BoardSupport_den", denBonus = "BonusSupport_den" } do
		local board = QuaisWorld.board(id)
		if board then
			local part = signPart(den, "den", board)
			part.Name = name
			part.Transparency = 1
			part.CanQuery = false
		end
	end
end

-- Zone 2's placeholders, in Workspace.Quais.Zone2 (Persistent, as the
-- den's): the strike squares of the two chest rooms (sables, profonds), the
-- anchors of their floating chests (`ChestAnchor_<room>`) and the supports
-- the client draws each room's page on (`BoardSupport_<room>`: the finds'
-- registers of 99 and 154, the incubators' upgrade board of 110; they keep
-- CanQuery for the board's buttons).
local function buildZone2(folder: Folder)
	local zone2 = Instance.new("Model")
	zone2.Name = "Zone2"
	zone2.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	zone2.Parent = folder
	for _, id in { "sables", "profonds" } do
		buildStrikeSquare(zone2, id)
		local chest = QuaisWorld.chestCenter(id)
		if chest then
			doorPart(zone2, `ChestAnchor_{id}`, {
				center = chest,
				size = {
					x = Look.chestAnchorSize,
					y = Look.chestAnchorSize,
					z = Look.chestAnchorSize,
				},
			})
		end
	end
	for _, id in { "sables", "profonds", "incubateurs" } do
		local board = QuaisWorld.board(id)
		if board then
			local part = signPart(zone2, id, board)
			part.Name = `BoardSupport_{id}`
			part.Transparency = 1
		end
	end
end

-- The wall boards of QuaisWorldLayout.boards other than the den's pages
-- (the titres' index and upgrades): invisible supports flat on their wall,
-- `BoardSupport_<id>`, the client draws a SurfaceGui on the Front face. They
-- keep CanQuery for the upgrades' buttons.
local function buildBoards(folder: Folder)
	local boards = Instance.new("Model")
	boards.Name = "Boards"
	boards.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	boards.Parent = folder
	for id in QuaisWorldLayout.boards do
		local board = QuaisWorld.board(id)
		if board and id ~= "den" and id ~= "denBonus" then
			local part = signPart(boards, id, board)
			part.Name = `BoardSupport_{id}`
			part.Transparency = 1
		end
	end
end

-- The GUIDE sign of each room (QuaisWorldLayout.guides): a dark wooden board
-- `GuideSupport_<room>` (the client draws the guide on its Front face) on two
-- posts down to the floor, a little behind it, but for the guides that hang
-- from a place gantry (QuaisWorldLayout.hungGuides). Nothing collides with
-- them.
local function buildGuides(folder: Folder)
	local guides = Instance.new("Model")
	guides.Name = "Guides"
	guides.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	guides.Parent = folder
	local wood = color(QuaisWorldLayout.guideColor)
	local side = QuaisWorldLayout.guidePost
	for _, room in QuaisWorld.rooms() do
		local guide = QuaisWorld.guide(room.id)
		if guide then
			local board = signPart(guides, room.id, guide)
			board.Name = `GuideSupport_{room.id}`
			board.Material = Enum.Material.Wood
			board.Color = wood
			if QuaisWorldLayout.hungGuides[room.id] then
				continue
			end
			-- the posts: from the floor to half a post over the board, at its
			-- two edges, behind its face
			local top = guide.center.y + guide.size.y / 2 + side / 2
			local height = top - room.floorY
			for _, edge in { -1, 1 } do
				local post = Instance.new("Part")
				post.Name = `GuidePost_{room.id}`
				post.Anchored = true
				post.CanCollide = false
				post.CanTouch = false
				post.CanQuery = false
				post.Material = Enum.Material.Wood
				post.Color = wood
				post.Size = Vector3.new(side, height, side)
				local across = (guide.size.x / 2 - side / 2) * edge
				post.CFrame = board.CFrame
					* CFrame.new(
						across,
						top - height / 2 - guide.center.y,
						guide.size.z / 2 + side / 2
					)
				post.Parent = guides
			end
		end
	end
end

-- The titres' roll circle is the place's own floor disc (`rollCircle.part`,
-- a flat cylinder, 16 across in the place file): the server tests a circle
-- 24 across since rule 74, so while the place still has the OLD disc (16
-- across) it is widened to the layout's radius at run time (never saved).
-- A disc already rebuilt (rule 81: a carved floor piece made in Studio) is
-- left as it is; a warning says when its size and the layout disagree.
local OLD_DISC = 16 -- studs across, the place's first disc
local function fitRollCircle()
	local circle = QuaisWorld.rollCircle()
	local name = QuaisWorldLayout.rollCircle.part
	local disc = Workspace:FindFirstChild(name, true)
	if disc == nil or not disc:IsA("Part") or disc.Shape ~= Enum.PartType.Cylinder then
		warn(`[Quais] the roll circle's disc {name} is missing: its size is not fitted`)
		return
	end
	local c = circle.center
	local flat = Vector3.new(disc.Position.X - c.x, 0, disc.Position.Z - c.z)
	if flat.Magnitude > 0.5 then
		warn(`[Quais] the disc {name} is {flat.Magnitude} studs off the roll circle: left alone`)
		return
	end
	local across = math.max(disc.Size.Y, disc.Size.Z)
	if math.abs(across - OLD_DISC) < 0.1 then
		disc.Size = Vector3.new(disc.Size.X, circle.radius * 2, circle.radius * 2)
	elseif math.abs(across - circle.radius * 2) > 0.5 then
		warn(`[Quais] the disc {name} is {across} across, the roll circle {circle.radius * 2}`)
	end
end

-- Every lantern of the zone lit (rule 116, QuaisWorldLayout.lanterns): the
-- place's decor pass left every other wall lantern's light switched off (a
-- phone light budget), so half the lanterns read as dead. Each lantern part
-- of Workspace["Piece carree"] whose name is a known kind gets its own
-- PointLight switched on, without shadow, at the kind's brightness and range
-- (a lantern with no light of its own gets one on a small invisible part in
-- `parent`), and the wall and hanging ones a translucent Neon glow over their
-- glass, also in `parent`. Only the lights' own properties are changed in the
-- place: nothing is parented to its models. Returns the lanterns lit.
local function lightLanterns(parent: Instance): number
	local map = Workspace:FindFirstChild("Piece carree")
	if map == nil then
		warn("[Quais] Workspace.Piece carree is missing: no lantern lit")
		return 0
	end
	local L = QuaisWorldLayout.lanterns
	local folder = Instance.new("Folder")
	folder.Name = "Lanterns"
	folder.Parent = parent
	local function loosePart(name: string, cf: CFrame, size: Vector3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Size = size
		part.CFrame = cf
		part.Parent = folder
		return part
	end
	local count = 0
	for _, d in map:GetDescendants() do
		local kind = if d:IsA("BasePart") then (L.kinds :: any)[d.Name] else nil
		if kind == nil then
			continue
		end
		local part = d :: BasePart
		local attachment = if kind.at then part:FindFirstChild(kind.at) else nil
		local spot = if attachment and attachment:IsA("Attachment")
			then part.CFrame * attachment.CFrame
			else part.CFrame
		local light = part:FindFirstChildWhichIsA("PointLight", true)
		if light == nil and kind.brightness then
			local holder = loosePart(`{part.Name}_Light`, spot, Vector3.one * 0.2)
			holder.Transparency = 1
			local made = Instance.new("PointLight")
			made.Parent = holder
			light = made
		end
		if light == nil then
			continue
		end
		local lamp = light :: PointLight
		lamp.Enabled = true
		lamp.Shadows = false
		if kind.brightness then
			lamp.Brightness = kind.brightness
			lamp.Range = kind.range
			lamp.Color = color(L.color)
		end
		if kind.glow then
			local g = kind.glow
			local glow = loosePart(
				`{part.Name}_Glow`,
				spot,
				Vector3.new(part.Size.X * g.x, part.Size.Y * g.y, part.Size.Z * g.z)
			)
			glow.Material = Enum.Material.Neon
			glow.Color = color(L.glowColor)
			glow.Transparency = L.glowTransparency
		end
		count += 1
	end
	return count
end

local function build(): Folder
	fitRollCircle()
	local old = Workspace:FindFirstChild("Quais")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Quais"
	lightLanterns(folder)

	local doors = Instance.new("Folder")
	doors.Name = "Portes"
	doors.Parent = folder
	-- each room's door: walking into it buys it, then the player walks
	-- through; the door itself is drawn by each client
	local doorRooms = table.clone(QuaisWorld.rooms())
	-- zone 2's doors too (Helion Sands): the same touch, once the room is built
	for _, room in QuaisWorld.zone2Rooms() do
		table.insert(doorRooms, room)
	end
	for _, room in doorRooms do
		local touch = QuaisWorld.doorTouch(room.id)
		if touch then
			local id = room.id
			touchPart(doors, `Porte_{id}`, touch).Touched:Connect(function(hit: BasePart)
				local character = hit.Parent
				local player = character and Players:GetPlayerFromCharacter(character)
				if player then
					Knit.GetService("QuaisService"):TouchDoorFor(player, id)
				end
			end)
		end
	end

	-- the room panel's signs, one per room (the registre's in the real room,
	-- standing off its wall: nothing is parented to the tower)
	local signs = Instance.new("Folder")
	signs.Name = "Signs"
	signs.Parent = folder
	for _, room in QuaisWorld.rooms() do
		local sign = QuaisWorld.sign(room.id)
		if sign then
			signPart(signs, room.id, sign)
		end
	end
	-- the rebirth room's panel (the client draws the rebirth button on it)
	signPart(signs, "rebirth", QuaisWorld.rebirthSign())

	buildBoards(folder)
	buildGuides(folder)

	buildDen(folder)

	local boss = makePart(folder, "CapitaineRonce", QuaisWorld.bossPart(), Look.bossColor)
	addLabel(boss, QuaisWorldLayout.boss.name)

	local tree = Instance.new("Folder")
	tree.Name = "Arbre"
	tree.Parent = folder
	local T = QuaisWorldLayout.tree
	for i, strip in QuaisWorld.treeWalks() do
		makePart(tree, "Walk" .. i, strip, Look.walkColor)
	end
	for _, node in ArbreLayout do
		local tile = QuaisWorld.treeTile(node.id) :: Box
		-- the plate turns so the top face's text reads upright for a player
		-- walking in from the arbre's door (a quarter turn for a way in towards
		-- +z, checked in Play; QuaisWorld.treeYaw follows the door)
		local plate = makePart(tree, node.id, tile, Look.plateColor)
		plate.CFrame = CFrame.new(tile.center.x, tile.center.y, tile.center.z)
			* CFrame.Angles(0, QuaisWorld.treeYaw(), 0)
		plate:SetAttribute("NodeId", node.id)
		-- the coloured rim, a slab a little wider under the plate; the client
		-- colours it by state (owned, buyable now, locked or too poor)
		local rim = makePart(tree, node.id .. "_Rim", {
			center = {
				x = tile.center.x,
				y = tile.center.y - T.plateHeight / 2 + T.rimHeight / 2,
				z = tile.center.z,
			},
			size = {
				x = T.plateSize + 2 * T.rimOutset,
				y = T.rimHeight,
				z = T.plateSize + 2 * T.rimOutset,
			},
		}, Look.rimLocked)
		rim.Material = Enum.Material.Neon
		rim.CanCollide = false
		rim.Name = node.id .. "_Rim"
		-- the top face's gui: name, effect line, price; the client fills the text
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Face"
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.MaxDistance = 80
		gui.Parent = plate
		local function line(name: string, y: number, h: number)
			local label = Instance.new("TextLabel")
			label.Name = name
			label.Position = UDim2.fromScale(0.06, y)
			label.Size = UDim2.fromScale(0.88, h)
			label.BackgroundTransparency = 1
			label.TextScaled = true
			label.FontFace = LABEL_FONT
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.3
			label.Text = ""
			label.Parent = gui
		end
		line("Name", 0.08, 0.3)
		line("Effect", 0.42, 0.2)
		line("Price", 0.68, 0.24)
		local nodeId = node.id
		plate.Touched:Connect(function(hit: BasePart)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				-- same path as the BuyNode remote: rate limit, range, session
				Knit.GetService("QuaisService"):BuyNodeFor(player, nodeId)
			end
		end)
	end

	folder.Parent = Workspace
	return folder
end

-- Zone 2's steps join the staircase the clients draw. Each step of
-- ServerStorage.Zone2_Stairs_Helion is a model "Marche_089" .. "Marche_176"
-- (its Idx attribute, or the number of its name, which then becomes its
-- Idx); one whose Idx StairParts already holds stays put. Anything else
-- moves only with a Need attribute (a landing piece drawn from that step
-- on): without one the client would draw it from the start. Runs once.
local function openZone2Stairs()
	local source = ServerStorage:FindFirstChild("Zone2_Stairs_Helion")
	local stairs = ReplicatedStorage:FindFirstChild("StairParts")
	if source == nil or stairs == nil then
		warn(
			"[Quais] ServerStorage.Zone2_Stairs_Helion or ReplicatedStorage.StairParts is missing: zone 2 has no steps"
		)
		return
	end
	local taken: { [number]: boolean } = {}
	for _, item in stairs:GetChildren() do
		local idx = item:GetAttribute("Idx")
		if type(idx) == "number" then
			taken[idx] = true
		end
	end
	local moved, skipped = 0, 0
	for _, item in source:GetChildren() do
		local idx = item:GetAttribute("Idx")
		if type(idx) ~= "number" then
			idx = tonumber(string.match(item.Name, "^Marche_(%d+)$"))
		end
		if
			type(idx) == "number"
			and idx >= HelionSands.FIRST_STAIR
			and idx <= HelionSands.LAST_STAIR
		then
			if taken[idx] then
				skipped += 1
			else
				item:SetAttribute("Idx", idx)
				item.Parent = stairs
				taken[idx] = true
				moved += 1
			end
		elseif type(item:GetAttribute("Need")) == "number" then
			item.Parent = stairs
			moved += 1
		else
			skipped += 1
		end
	end
	for index = HelionSands.FIRST_STAIR, HelionSands.LAST_STAIR do
		if not taken[index] then
			warn(
				`[Quais] zone 2 step {index} is missing: the staircase the client draws stops before it`
			)
			break
		end
	end
	if skipped > 0 then
		warn(
			`[Quais] {skipped} items of Zone2_Stairs_Helion left in ServerStorage (no step number, no Need)`
		)
	end
	print(`[Quais] zone 2 stairs: {moved} items joined StairParts`)
end

-- The words of the observatory's prompts (game text is English).
local SPECIAL_TEXT: { [string]: string } = {
	garderZone1 = "Keep Zone 1",
	ramassage = "Auto Pickup",
	grandBoost = "Grand Boost",
}

-- One invisible prompt part per special upgrade, on its button of the map
-- table (landing 165): Triggered buys the next level (the session checks
-- the room and the money).
local function buildSpecials(folder: Folder)
	local specials = Instance.new("Folder")
	specials.Name = "Speciales"
	specials.Parent = folder
	for _, key in HelionSands.SPECIALS do
		local at = QuaisWorld.specialButton(key)
		if at then
			local part = Instance.new("Part")
			part.Name = `Speciale_{key}`
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Transparency = 1
			part.Size = Vector3.new(1, 1, 1)
			part.CFrame = CFrame.new(at.x, at.y, at.z)
			part:SetAttribute("Speciale", key)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Buy"
			prompt.ObjectText = SPECIAL_TEXT[key] or key
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = part
			prompt.Triggered:Connect(function(player: Player)
				Knit.GetService("QuaisService"):BuySpecialFor(player, key)
			end)
			part.Parent = specials
		end
	end
end

-- An invisible anchored part holding a "Trade" prompt: Triggered on the
-- client opens the merchant's window (the attribute Bazaar names the item,
-- "" for the merchant himself); nothing happens on the server.
local function tradePrompt(parent: Instance, name: string, at: Pos, item: string)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(at.x, at.y, at.z)
	part:SetAttribute("Bazaar", item)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Trade"
	prompt.ActionText = "Trade"
	prompt.ObjectText = if item == "" then "Merchant" else ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Bazaar", item)
	prompt.Parent = part
	part.Parent = parent
end

-- The Desert Merchant on his spot (landing 132), facing his door: the model
-- of ReplicatedStorage.HelionProps whose AssetId is his (or named
-- DesertMerchant), else loaded from Roblox. Anchored, nothing collides.
local function placeMerchant(parent: Instance)
	local id = (Zone2WorldLayout.rooms :: any).marchand.merchantModel
	local source: Instance? = nil
	local props = ReplicatedStorage:FindFirstChild("HelionProps")
	if props then
		for _, child in props:GetChildren() do
			if child:GetAttribute("AssetId") == id or child.Name == "DesertMerchant" then
				source = child
				break
			end
		end
	end
	local model: Model? = nil
	if source and source:IsA("Model") then
		model = source:Clone()
	else
		local ok, loaded = pcall(function()
			return InsertService:LoadAsset(id)
		end)
		if ok and loaded then
			model = loaded:FindFirstChildWhichIsA("Model") or loaded
		else
			warn(`[Quais] the Desert Merchant (asset {id}) could not be loaded: {loaded}`)
		end
	end
	local spot = QuaisWorld.zone2Spot("merchant")
	if model == nil or spot == nil then
		return
	end
	model.Name = "DesertMerchant"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
	local facing = QuaisWorld.merchantFacing()
	local at = Vector3.new(spot.x, spot.y, spot.z)
	-- his feet on the spot: the box's bottom on the floor
	local box, size = model:GetBoundingBox()
	local lift = model:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
	local base = at + Vector3.new(0, lift, 0)
	model:PivotTo(CFrame.lookAt(base, base + Vector3.new(facing.x, 0, facing.z)))
	model.Parent = parent
end

-- The bazaar (landing 132): the merchant and a "Trade" prompt on him and on
-- each item's stall.
local function buildBazaar(folder: Folder)
	local bazaar = Instance.new("Model")
	bazaar.Name = "Bazaar"
	bazaar.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	bazaar.Parent = folder
	local spot = QuaisWorld.zone2Spot("merchant")
	if spot then
		tradePrompt(bazaar, "Trade_merchant", { x = spot.x, y = spot.y + 4, z = spot.z }, "")
	end
	for _, item in Bazaar.ITEMS do
		local at = QuaisWorld.bazaarStall(item.id)
		if at then
			tradePrompt(bazaar, `Trade_{item.id}`, at, item.id)
		end
	end
	task.spawn(placeMerchant, bazaar)
end

function QuaisWorldService:KnitInit()
	-- before KnitStart, so the fall rule (QuaisService) and the clients'
	-- staircase read the full stairs
	openZone2Stairs()
end

function QuaisWorldService:KnitStart()
	local folder = build()
	buildSpecials(folder)
	buildZone2(folder)
	buildBazaar(folder)
end

--- Where the character's root part is, as a plain { x, y, z }; nil without a
--- living character.
function QuaisWorldService:CharacterPosition(player: Player): Pos?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	local p = root.Position
	return { x = p.X, y = p.Y, z = p.Z }
end

return QuaisWorldService
