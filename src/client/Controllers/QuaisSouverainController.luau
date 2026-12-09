--!strict
-- Les Quais, client: the Dune Sovereign's fight (zone 2, landing 176, the Sun
-- Palace), drawn by this client alone (each player has their own fight):
--
--  * the Sovereign: Game design's placeholder model (Workspace."Piece carree"
--    .Zone_02_Helion.Salles."E16 - Palais du soleil".Jeu.BossSpot_Souverain)
--    is moved LOCALLY to `snap.world.souverain` (eased between snapshots,
--    turned to where he faces), hidden while he is under the sand (`hidden`)
--    and once he is beaten; out of a fight it goes back to its spot. He plays
--    the clips baked in SouverainClips (arret, marche, lame_des_dunes,
--    sables_mouvants, plongee, oeil_du_cyclone) as `snap.world.souverain.clip`
--    and `.clipTime` name them.
--  * his zones: `snap.world.souverain.zones`, red on the palace floor until
--    they land (landsIn 0), then orange while they hit (`lasts`): a disc for
--    a circle, tiles round a ring, a fan for a cone (Zone2View.zonePieces).
--  * the veil of light across the throne's apse: shut (glowing, solid for
--    this client) until the Sovereign is beaten (snapshot.boss2.defeated);
--    the server still checks the apse for rebirth 2.
--
-- The fight HUD, the Fight button and the hit numbers are QuaisBossController's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local RonceAnim = require(ReplicatedStorage.Shared.Core.RonceAnim)
local SouverainClips = require(ReplicatedStorage.Shared.Config.SouverainClips)

local MODEL_PATH = {
	"Piece carree",
	"Zone_02_Helion",
	"Salles",
	"E16 - Palais du soleil",
	"Jeu",
	"BossSpot_Souverain",
	"Souverain des Dunes (placeholder)",
}
local DRAW_DISTANCE = 220 -- studs: farther, he is not animated
local FOLLOW = 12 -- easing rate towards the snapshot's spot, per second
local ZONE_LIFT = 0.12 -- studs over the floor
local ZONE_THICK = 0.1
local AIM_RED = Color3.fromRGB(235, 40, 40)
local HIT_ORANGE = Color3.fromRGB(255, 150, 30)
local AIM_ALPHA = 0.55
local HIT_ALPHA = 0.3
-- the veil: across the palace at the apse's front (`apseFrom` 68 along; the
-- arena's centre is at 40, the rebirth spot further on the same axis)
local APSE_FROM = 68
local ARENA_ALONG = 40
local VEIL_WIDTH = 64
local VEIL_HEIGHT = 30
local VEIL_COLOR = Color3.fromRGB(255, 214, 110)

local QuaisSouverainController = Knit.CreateController({
	Name = "QuaisSouverainController",
})

-- The part the boss HUD hangs the Sovereign's hit numbers over.
QuaisSouverainController.Anchor = nil :: BasePart?

local function findModel(): Model?
	local node: Instance? = Workspace
	for _, name in MODEL_PATH do
		node = if node then node:FindFirstChild(name) else nil
	end
	return if node and node:IsA("Model") then node else nil
end

local function flatPart(parent: Instance, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Parent = parent
	return p
end

function QuaisSouverainController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "QuaisSouverain"
	folder.Parent = Workspace

	local arena = QuaisWorld.palaisArena()
	local floorY = arena.center.y
	local center = Vector3.new(arena.center.x, floorY, arena.center.z)
	local rebirth = QuaisWorld.zone2Spot("rebirth")
	-- the palace's axis, from the door to the throne
	local axis = if rebirth
		then (Vector3.new(rebirth.x, floorY, rebirth.z) - center).Unit
		else Vector3.new(0, 0, 1)
	local toDoor = Vector3.new(arena.exit.x, floorY, arena.exit.z) - center
	if toDoor.Magnitude > 1e-3 then
		toDoor = toDoor.Unit
	else
		toDoor = -axis
	end

	-- the veil -----------------------------------------------------------------------

	local veil = flatPart(folder, "VoileTrone")
	veil.Size = Vector3.new(VEIL_WIDTH, VEIL_HEIGHT, 0.4)
	veil.Color = VEIL_COLOR
	veil.Transparency = 0.45
	veil.CanCollide = true
	local veilAt = center + axis * (APSE_FROM - ARENA_ALONG) + Vector3.new(0, VEIL_HEIGHT / 2, 0)
	veil.CFrame = CFrame.lookAlong(veilAt, axis)

	-- the Sovereign ------------------------------------------------------------------
	-- The placeholder's 153 parts follow the bones of the clip baked in
	-- SouverainClips (as Ronce, rule 66): part = spot * bone delta(t) * the
	-- part's rest offset from the model's pivot (at his feet, facing -Z),
	-- moved in one BulkMoveTo a frame, only while the camera is near.

	local model: Model? = nil
	local home: CFrame? = nil
	local parts: { BasePart } = {}
	local rest: { CFrame } = {}
	local bones: { number } = {}
	local frames: { CFrame } = {}
	local shown = true
	local clock = RonceAnim.newClock(RonceAnim.IDLE, 0, os.clock())
	local anchor = flatPart(folder, "SouverainAncre")
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(center)
	QuaisSouverainController.Anchor = anchor

	local function grab(): Model?
		if model and model.Parent then
			return model
		end
		local found = findModel()
		if found == nil then
			return nil
		end
		model = found
		local pivot = found:GetPivot()
		home = pivot
		table.clear(parts)
		table.clear(rest)
		table.clear(bones)
		table.clear(frames)
		for _, d in found:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				table.insert(parts, d)
				table.insert(rest, pivot:ToObjectSpace(d.CFrame))
				table.insert(bones, (SouverainClips.parts :: any)[d.Name] or 1)
				table.insert(frames, d.CFrame)
			end
		end
		shown = true
		return found
	end

	local function setShown(on: boolean)
		if shown == on then
			return
		end
		shown = on
		for _, p in parts do
			p.LocalTransparencyModifier = if on then 0 else 1
		end
	end

	-- the bone deltas of the clip at clip time `t`
	local boneFrames: { [number]: CFrame } = {}
	local STRIDE = RonceAnim.STRIDE
	local function poseBones(clip: RonceAnim.Clip, t: number)
		table.clear(boneFrames)
		local j, k = RonceAnim.sample(clip, t)
		for bone, flat in clip.tracks do
			local a, b = j * STRIDE, (j + 1) * STRIDE
			local from = CFrame.new(
				flat[a + 1],
				flat[a + 2],
				flat[a + 3],
				flat[a + 4],
				flat[a + 5],
				flat[a + 6],
				flat[a + 7]
			)
			local to = CFrame.new(
				flat[b + 1],
				flat[b + 2],
				flat[b + 3],
				flat[b + 4],
				flat[b + 5],
				flat[b + 6],
				flat[b + 7]
			)
			boneFrames[bone] = from:Lerp(to, k)
		end
	end

	local function draw(spot: CFrame)
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - spot.Position).Magnitude > DRAW_DISTANCE then
			return -- too far to see him move
		end
		local clips = SouverainClips.clips
		local clip = clips[clock.clip] or clips[RonceAnim.IDLE]
		poseBones(clip, RonceAnim.time(clock, os.clock()))
		for i = 1, #parts do
			frames[i] = spot * (boneFrames[bones[i]] or CFrame.identity) * rest[i]
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local target: Vector3? = nil -- where the fight puts him (nil: at home)
	local facing = toDoor
	local hidden = false
	local beaten = false
	local current: Vector3? = nil

	trove:Connect(RunService.RenderStepped, function(dt: number)
		if grab() == nil or home == nil then
			return
		end
		local base = home :: CFrame
		if target == nil then
			current = nil
			setShown(not beaten)
			anchor.CFrame = base + Vector3.new(0, 4, 0)
			if not beaten then
				draw(base)
			end
			return
		end
		local goal = Vector3.new(target.X, base.Y, target.Z)
		local now = if current then current:Lerp(goal, 1 - math.exp(-FOLLOW * dt)) else goal
		current = now
		setShown(not hidden)
		anchor.CFrame = CFrame.new(now + Vector3.new(0, 4, 0))
		if not hidden then
			draw(CFrame.lookAlong(now, facing))
		end
	end)

	-- the zones ------------------------------------------------------------------------

	type Zone = { model: Model, hitting: boolean }
	local zones: { [string]: Zone } = {}

	local function paint(zone: Zone, hitting: boolean)
		zone.hitting = hitting
		for _, p in zone.model:GetChildren() do
			if p:IsA("BasePart") then
				p.Color = if hitting then HIT_ORANGE else AIM_RED
				p.Transparency = if hitting then HIT_ALPHA else AIM_ALPHA
			end
		end
	end

	local function buildZone(entry: any): Zone
		local holder = Instance.new("Model")
		holder.Name = `Zone_{entry.id}`
		local y = floorY + ZONE_LIFT
		for i, pc in Zone2View.zonePieces(entry) do
			local p = flatPart(holder, `Morceau{i}`)
			if pc.disc then
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(ZONE_THICK, pc.length, pc.length)
				p.CFrame = CFrame.new(pc.x, y, pc.z) * CFrame.Angles(0, 0, math.pi / 2)
			else
				p.Size = Vector3.new(pc.width, ZONE_THICK, pc.length)
				p.CFrame = CFrame.new(pc.x, y, pc.z) * CFrame.Angles(0, pc.yaw, 0)
			end
		end
		holder.Parent = folder
		local zone = { model = holder, hitting = false }
		paint(zone, false)
		return zone
	end

	local function render(snap: any)
		local s = if type(snap) == "table" then snap else {}
		local b2 = if type(s.boss2) == "table" then s.boss2 else {}
		beaten = b2.defeated == true
		-- the veil: shut for this client until he is beaten
		veil.Transparency = if beaten then 1 else 0.45
		veil.CanCollide = not beaten

		local world = if type(s.world) == "table" then s.world else {}
		local sv = world.souverain
		if type(sv) ~= "table" or type(sv.x) ~= "number" or type(sv.z) ~= "number" then
			target = nil
			if clock.clip ~= RonceAnim.IDLE then
				clock = RonceAnim.newClock(RonceAnim.IDLE, 0, os.clock())
			end
			for id, zone in zones do
				zone.model:Destroy()
				zones[id] = nil
			end
			return
		end
		target = Vector3.new(sv.x, floorY, sv.z)
		hidden = sv.hidden == true
		if type(sv.clip) == "string" and type(sv.clipTime) == "number" then
			RonceAnim.sync(clock, sv.clip, sv.clipTime, os.clock())
		end
		if type(sv.dirX) == "number" and type(sv.dirZ) == "number" then
			local d = Vector3.new(sv.dirX, 0, sv.dirZ)
			if d.Magnitude > 1e-3 then
				facing = d.Unit
			end
		end
		local seen: { [string]: boolean } = {}
		for _, entry in (if type(sv.zones) == "table" then sv.zones else {}) do
			if type(entry) ~= "table" then
				continue
			end
			local id = tostring(entry.id)
			seen[id] = true
			local zone = zones[id]
			if zone == nil then
				zone = buildZone(entry)
				zones[id] = zone
			end
			local hitting = type(entry.landsIn) == "number" and entry.landsIn <= 0
			if hitting ~= zone.hitting then
				paint(zone, hitting)
			end
		end
		for id, zone in zones do
			if not seen[id] then
				zone.model:Destroy()
				zones[id] = nil
			end
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
	trove:Add(function()
		local m = model
		if m and home then
			m:PivotTo(home)
		end
		for _, p in parts do
			p.LocalTransparencyModifier = 0
		end
	end)
end

return QuaisSouverainController
