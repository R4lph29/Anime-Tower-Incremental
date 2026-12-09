-- The round arena of the boss room (rule 66, 2026-12-04), Edit mode only:
-- builds `E06 - Arène de Ronce > Décor > Arena_Round` from
-- QuaisWorldLayout.arena: a low round wall of the room's limestone courses
-- (LimestoneBlockQuai) with the room's cyan cap line, a ring of short pillars
-- on its joints, and at each gate two limestone posts under a dark timber
-- lintel (the room's TimberFrame wood). The floor inside stays flat and
-- empty. The gates' bars, the invisible collider and the front gate's status
-- plate are drawn by the client during a fight (QuaisWorldController).
--
-- MODE "build" replaces an Arena_Round built before (only this script's own
-- folder: the room's other decor is never touched; nothing was replaced, so
-- nothing is parked) and prints every part of the room or runtime board the
-- new parts clip (rule 61: must be none). MODE "remove" takes it away.
-- Never saves.
local MODE = "build" -- "build" or "remove"

-- a fresh copy: Studio keeps a required module cached after Rojo changes it
local QL = require(game.ReplicatedStorage.Shared.Config.QuaisWorldLayout:Clone())
local QW = require(game.ReplicatedStorage.Shared.Core.QuaisWorld)

local A = QL.arena
local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E06 - Arène de Ronce"]
local decor = room["Décor"]
local floorY = QW.room("boss").floorY

local old = decor:FindFirstChild("Arena_Round")
if old then
	old:Destroy()
end
if MODE == "remove" then
	return "Arena_Round removed"
end

local LIMESTONE_VARIANT = "LimestoneBlockQuai"
local CYAN = Color3.new(0.180392, 0.839216, 0.784314) -- the room's CapLine
local TIMBER = Color3.new(0.313726, 0.215686, 0.14902) -- the room's posts
local SEGMENT = math.rad(7.5) -- the longest wall piece, as an angle
local PILLAR_EVERY = 3 -- a pillar on every third joint
local CAP = 0.3 -- the cyan cap line's height

local cx, cz = A.center.x, A.center.z
local R, T = A.radius, A.wallThickness
local RM = R + T / 2 -- the wall's middle line

local folder = Instance.new("Model")
folder.Name = "Arena_Round"
folder:SetAttribute("Source", "tools/studio/boss_arena_round.luau (rule 66)")

local function part(name: string, parent: Instance, cf: CFrame, size: Vector3, kind: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = cf
	p.Size = size
	if kind == "stone" then
		p.Material = Enum.Material.Limestone
		p.MaterialVariant = LIMESTONE_VARIANT
		p.Color = Color3.new(1, 1, 1)
	elseif kind == "cap" then
		p.Material = Enum.Material.SmoothPlastic
		p.Color = CYAN
		p.CanCollide = false
		p.CastShadow = false
	else
		p.Material = Enum.Material.Wood
		p.Color = TIMBER
	end
	p.Parent = parent
	return p
end

-- the frame at angle `a` on radius `r`, height `y`: its -z looks out of the
-- arena, its x runs along the wall
local function at(a: number, r: number, y: number): CFrame
	local p = Vector3.new(cx + math.cos(a) * r, y, cz + math.sin(a) * r)
	return CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a)))
end

-- gates in angle order, each with the angle its posts' middles stand at
local gates = {}
for id, degrees in A.gates do
	table.insert(gates, { id = id, a = math.rad(degrees) })
end
table.sort(gates, function(g1, g2)
	return g1.a < g2.a
end)
local postOffset = A.gateWidth / 2 + A.gatePost / 2 -- along the tangent
local postAngle = math.atan(postOffset / RM)

local walls = Instance.new("Folder")
walls.Name = "Wall"
walls.Parent = folder
local pillars = Instance.new("Folder")
pillars.Name = "Pillars"
pillars.Parent = folder
local gateFolder = Instance.new("Folder")
gateFolder.Name = "Gates"
gateFolder.Parent = folder

local wallH = A.wallHeight - CAP
local count, pillarCount = 0, 0
for i, g in gates do
	local nextGate = gates[i % #gates + 1]
	local from = g.a + postAngle
	local to = nextGate.a - postAngle
	if to <= from then
		to += 2 * math.pi
	end
	local n = math.ceil((to - from) / SEGMENT)
	local step = (to - from) / n
	-- a piece as long as the outer face's chord needs, so no gap shows outside
	local length = 2 * (R + T) * math.tan(step / 2)
	for k = 0, n - 1 do
		local a = from + (k + 0.5) * step
		count += 1
		part(`Course_{count}`, walls, at(a, RM, floorY + wallH / 2), Vector3.new(length, wallH, T), "stone")
		part(
			`CapLine_{count}`,
			walls,
			at(a, RM, floorY + wallH + CAP / 2),
			Vector3.new(length + 0.02, CAP, T + 0.35),
			"cap"
		)
		if k > 0 and k % PILLAR_EVERY == 0 then
			local j = from + k * step
			pillarCount += 1
			local h = 6.5
			part(`Pillar_{pillarCount}`, pillars, at(j, RM, floorY + h / 2), Vector3.new(2.2, h, 2.2), "stone")
			part(`PillarLine_{pillarCount}`, pillars, at(j, RM, floorY + h + CAP / 2), Vector3.new(2.5, CAP, 2.5), "cap")
			part(`PillarCap_{pillarCount}`, pillars, at(j, RM, floorY + h + CAP + 0.3), Vector3.new(2.7, 0.6, 2.7), "stone")
		end
	end
end

for _, g in gates do
	local gm = Instance.new("Model")
	gm.Name = "Gate_" .. g.id
	gm.Parent = gateFolder
	local centre = at(g.a, RM, floorY)
	for side, sign in { L = -1, R = 1 } do
		local cf = centre * CFrame.new(sign * postOffset, A.gateHeight / 2, 0)
		part("Post_" .. side, gm, cf, Vector3.new(A.gatePost, A.gateHeight, A.gatePost), "stone")
		part(
			"PostLine_" .. side,
			gm,
			centre * CFrame.new(sign * postOffset, A.wallHeight - CAP / 2, 0),
			Vector3.new(A.gatePost + 0.3, CAP, A.gatePost + 0.3),
			"cap"
		)
	end
	part(
		"Lintel",
		gm,
		centre * CFrame.new(0, A.gateHeight + A.lintelHeight / 2, 0),
		Vector3.new(A.gateWidth + 2 * A.gatePost + 0.6, A.lintelHeight, A.lintelDepth),
		"wood"
	)
end

folder.Parent = decor

-- rule 61: nothing of the room clips the new parts, nor the runtime boards
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { folder, room.Structure:FindFirstChild("Sol") }
local clips = {}
for _, p in folder:GetDescendants() do
	if p:IsA("BasePart") then
		for _, other in workspace:GetPartBoundsInBox(p.CFrame, p.Size - Vector3.new(0.04, 0.04, 0.04), params) do
			if other.Transparency < 1 then
				table.insert(clips, p.Name .. " x " .. other:GetFullName())
			end
		end
	end
end
local boards = {
	sign = QW.signBox("boss"),
	guide = QW.guide("boss"),
}
for name, b in boards do
	if b == nil then
		continue -- the boss room has no room panel
	end
	local d = math.sqrt((b.center.x - cx) ^ 2 + (b.center.z - cz) ^ 2)
	if d > R - 3 and d < R + T + 3 then
		table.insert(clips, `runtime {name} at {math.floor(d * 10) / 10} studs from the middle`)
	end
end
return `Arena_Round: {count} wall pieces, {pillarCount} pillars, {#gates} gates; clips: {#clips}\n`
	.. table.concat(clips, "\n")
