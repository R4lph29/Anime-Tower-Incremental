--!strict
-- Les Quais, client: what the client draws in the world, locally, under its
-- own folder `Workspace.QuaisClient` (client-made parts never replicate; the
-- user's models and the server's `Workspace.Quais` are never touched, except
-- the tree plates' texts and rims, written locally).
--
-- - crates: one part per `snap.world.crates` entry (QuaisClientLogic.crates),
--   gold when golden, removed when it leaves the list; touching it with the
--   local character or clicking it sends CollectCrate(id), one pending
--   request per crate id, silent on refusal. When the place holds the crate
--   props (`ReplicatedStorage.QuaisProps.QuaisCrate` / `QuaisCrateGolden`,
--   the Blender crates since round 14), the part turns invisible and a clone
--   of the prop, with no collision, touch or query, sits on it as its look:
--   the part stays the hitbox (same size, touch and click as before);
-- - boss attack telegraphs: a red translucent circle or rectangle on the boss
--   floor (QuaisWorld.room("boss").floorY) per `snap.world.attacks` entry,
--   removed when it leaves the list;
-- - the tree plates under `Workspace.Quais.Arbre` (attribute NodeId): the
--   texts of their top-face SurfaceGui (Name, Effect, Price) and the colour of
--   their rim (`<id>_Rim`) from QuaisView.plate(snap, id): green owned, gold
--   buyable now, grey locked or too expensive; the price is red when too poor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

type Key = QuaisClientLogic.Key

local CRATE_SIZE = QuaisWorldLayout.crate.size
local CRATE_COLOR = Color3.fromRGB(150, 105, 60)
local GOLD_COLOR = Color3.fromRGB(240, 195, 40)
local ATTACK_COLOR = Color3.fromRGB(230, 30, 30)
local ATTACK_THICKNESS = 0.2
local ATTACK_LIFT = 0.15 -- studs above the boss floor (no z-fighting)

local QuaisWorldController = Knit.CreateController({
	Name = "QuaisWorldController",
})

function QuaisWorldController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local player = Players.LocalPlayer

	local old = Workspace:FindFirstChild("QuaisClient")
	if old then
		old:Destroy()
	end
	local folder: Folder = trove:Add(Gui.make("Folder", { Name = "QuaisClient" }, Workspace))
	local crateFolder: Folder = Gui.make("Folder", { Name = "Crates" }, folder)
	local attackFolder: Folder = Gui.make("Folder", { Name = "Attacks" }, folder)

	local bossRoom = QuaisWorld.room("boss")
	local bossFloorY = if bossRoom then bossRoom.floorY else 0

	-- Crates -----------------------------------------------------------------------

	local crates = Gui.keyedList()
	local collected: { [Key]: boolean } = {} -- answered ok, gone at the next snapshot

	local function collect(id: number)
		if collected[id] then
			return
		end
		quais:RequestQuiet(`crate:{id}`, function(ok: boolean)
			if ok then
				collected[id] = true
			end
		end, "CollectCrate", id)
	end

	-- the crate's look: a clone of the place's prop (none in a place without
	-- it: the plain coloured part is the look then)
	local function crateLook(golden: boolean, on: BasePart): Model?
		local props = ReplicatedStorage:FindFirstChild("QuaisProps")
		if props == nil then
			return nil
		end
		local template = props:FindFirstChild(if golden then "QuaisCrateGolden" else "QuaisCrate")
		if template == nil or not template:IsA("Model") then
			return nil
		end
		local look = template:Clone()
		look.Name = "Look"
		for _, d in look:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
		look:PivotTo(on.CFrame)
		look.Parent = on
		return look
	end

	local function createCrate(item: QuaisClientLogic.Crate): any
		local id = item.id
		local part: Part = Gui.make("Part", {
			Name = `Crate_{id}`,
			Anchored = true,
			CanCollide = false,
			CanTouch = true,
			CanQuery = true,
			CastShadow = false,
			Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(CRATE_SIZE, CRATE_SIZE, CRATE_SIZE),
			Position = Vector3.new(item.x, item.y, item.z),
		}, crateFolder)
		part.Touched:Connect(function(hit: BasePart)
			local character = player.Character
			if character and hit:IsDescendantOf(character) then
				collect(id)
			end
		end)
		local detector: ClickDetector =
			Gui.make("ClickDetector", { MaxActivationDistance = 64 }, part)
		detector.MouseClick:Connect(function(who: Player)
			if who == player then
				collect(id)
			end
		end)
		local look = crateLook(item.golden, part)
		if look then
			part.Transparency = 1
		end
		return { frame = part, part = part, look = look, golden = item.golden }
	end

	local function updateCrate(row: any, item: QuaisClientLogic.Crate)
		local part: Part = row.part
		local at = Vector3.new(item.x, item.y, item.z)
		if part.Position ~= at then
			part.Position = at
			if row.look then
				row.look:PivotTo(part.CFrame)
			end
		end
		if row.golden ~= item.golden then
			row.golden = item.golden
			if row.look then
				row.look:Destroy()
			end
			row.look = crateLook(item.golden, part)
			part.Transparency = if row.look then 1 else 0
		end
		local color = if item.golden then GOLD_COLOR else CRATE_COLOR
		if part.Color ~= color then
			part.Color = color
			part.Material = if item.golden then Enum.Material.Neon else Enum.Material.WoodPlanks
		end
	end

	-- Attacks ----------------------------------------------------------------------

	local attacks = Gui.keyedList()

	local function createAttack(item: QuaisClientLogic.Attack): any
		local part: Part = Gui.make("Part", {
			Name = `Attack_{item.id}`,
			Anchored = true,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = ATTACK_COLOR,
			Transparency = 0.55,
		}, attackFolder)
		if item.shape == "circle" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(ATTACK_THICKNESS, item.radius * 2, item.radius * 2)
			-- a cylinder's axis is its x: turn it upright
			part.CFrame = CFrame.new(item.x, bossFloorY + ATTACK_LIFT, item.z)
				* CFrame.Angles(0, 0, math.pi / 2)
		else
			part.Size = Vector3.new(item.sizeX, ATTACK_THICKNESS, item.sizeZ)
			part.CFrame = CFrame.new(item.x, bossFloorY + ATTACK_LIFT, item.z)
				* CFrame.Angles(0, item.yaw, 0)
		end
		return { frame = part }
	end

	local function updateAttack(_row: any, _item: QuaisClientLogic.Attack)
		-- an attack never moves: drawn once, removed when it leaves the list
	end

	-- Tree plates ------------------------------------------------------------------

	local Look = QuaisWorldLayout.look
	local RIMS = {
		owned = Look.rimOwned,
		buy = Look.rimBuyable,
		poor = Look.rimLocked,
		locked = Look.rimLocked,
	}
	local PRICE_COLORS = {
		owned = Color3.fromRGB(110, 230, 140),
		buy = Color3.fromRGB(255, 215, 90),
		poor = Color3.fromRGB(255, 110, 110),
		locked = Color3.fromRGB(170, 176, 188),
	}

	local function setText(parent: Instance, name: string, text: string, color: Color3?)
		local label = parent:FindFirstChild(name)
		if label and label:IsA("TextLabel") then
			if label.Text ~= text then
				label.Text = text
			end
			if color and label.TextColor3 ~= color then
				label.TextColor3 = color
			end
		end
	end

	local function relabelTree(snap: any)
		local quaisFolder = Workspace:FindFirstChild("Quais")
		local arbre = if quaisFolder then quaisFolder:FindFirstChild("Arbre") else nil
		if arbre == nil then
			return
		end
		for _, plate in arbre:GetChildren() do
			local nodeId = plate:GetAttribute("NodeId")
			local view = if nodeId then QuaisView.plate(snap, nodeId) else nil
			if view and plate:IsA("BasePart") then
				local face = plate:FindFirstChild("Face")
				if face then
					setText(face, "Name", view.name)
					setText(face, "Effect", view.effect)
					setText(face, "Price", view.price, PRICE_COLORS[view.state])
				end
				local rim = arbre:FindFirstChild(plate.Name .. "_Rim")
				local rgb = RIMS[view.state]
				if rim and rim:IsA("BasePart") then
					local rimColor = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
					if rim.Color ~= rimColor then
						rim.Color = rimColor
					end
				end
			end
		end
	end

	-- Render -----------------------------------------------------------------------

	local function render(snap: any)
		local crateList = QuaisClientLogic.crates(snap)
		Gui.sync(crates, crateList, "id", createCrate, updateCrate)
		-- forget the collected ids that are gone
		for id in collected do
			if crates.rows[id] == nil then
				collected[id] = nil
			end
		end
		Gui.sync(attacks, QuaisClientLogic.attacks(snap), "id", createAttack, updateAttack)
		if snap ~= nil then
			relabelTree(snap)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisWorldController
