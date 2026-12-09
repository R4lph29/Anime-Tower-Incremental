--!strict
-- Les Quais, client: the veil of the tree annex's door (zone 2, E05b - Annexe
-- de l'arbre, Porte_arbre_zone2). It is shut until the first rebirth: while
-- snapshot.rebirth.count is at least 1, this client hides the veil and its
-- "Rebirth 1 required" SurfaceGui (Transparency 1, no collision, GUI off);
-- back at 0 (a new run), they come back. Local to each player; the geometry
-- is game design's and is not touched here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)

local WAIT = 30
local ANNEX = "E05b - Annexe de l'arbre"

local QuaisTreeDoorController = Knit.CreateController({
	Name = "QuaisTreeDoorController",
})

type Saved = { part: BasePart, transparency: number, collide: boolean }
type SavedGui = { gui: GuiBase, enabled: boolean }

function QuaisTreeDoorController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local stopped = false
	trove:Add(function()
		stopped = true
	end)

	local parts: { Saved } = {}
	local guis: { SavedGui } = {}
	local hidden = false

	local function collect(door: Instance)
		for _, d in door:GetDescendants() do
			if d.Name == "Voile" and d:IsA("BasePart") then
				table.insert(
					parts,
					{ part = d, transparency = d.Transparency, collide = d.CanCollide }
				)
			elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
				local parent = d.Parent
				local inLock = d.Name == "Texte_verrou"
					or d.Name == "Panneau_verrou"
					or (
						parent ~= nil
						and (parent.Name == "Panneau_verrou" or parent.Name == "Voile")
					)
				if inLock then
					table.insert(guis, { gui = d, enabled = d.Enabled })
				end
			end
		end
	end

	local function setHidden(on: boolean)
		if on == hidden then
			return
		end
		hidden = on
		for _, s in parts do
			if on then
				s.part.Transparency = 1
				s.part.CanCollide = false
			else
				s.part.Transparency = s.transparency
				s.part.CanCollide = s.collide
			end
		end
		for _, g in guis do
			g.gui.Enabled = if on then false else g.enabled
		end
	end

	task.spawn(function()
		local annex = nil
		local piece = Workspace:FindFirstChild("Piece carree")
		if piece then
			local zone = piece:FindFirstChild("Zone_02_Helion", true)
			local salles = zone and zone:FindFirstChild("Salles")
			annex = salles and salles:WaitForChild(ANNEX, WAIT)
		end
		if stopped or annex == nil then
			return
		end
		local door = annex:WaitForChild("Porte_arbre_zone2", WAIT)
		if stopped or door == nil then
			return
		end
		collect(door)
		local function render(snap: any)
			local rebirth = if type(snap) == "table" then snap.rebirth else nil
			local count = if type(rebirth) == "table" then rebirth.count else 0
			setHidden(type(count) == "number" and count >= 1)
		end
		render(quais:GetSnapshot())
		trove:Connect(quais.Changed, render)
	end)
end

return QuaisTreeDoorController
