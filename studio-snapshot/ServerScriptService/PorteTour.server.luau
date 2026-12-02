-- Porte d'entree de la tour : un prompt devant la porte, qui envoie le joueur dans la salle
-- (construite a part, tres loin de la tour), comme s'il venait de traverser la porte.
local Players = game:GetService("Players")

local door = workspace:WaitForChild("Porte_entree_tour")
local room = workspace:WaitForChild("Piece carree")
local sol = room:WaitForChild("Sol")
local arrival = room:WaitForChild("Depart_salle")

local doorCFrame, doorSize = door:GetBoundingBox()
local trigger = Instance.new("Part")
trigger.Name = "DeclencheurPorte"
trigger.Anchored = true
trigger.CanCollide = false
trigger.CanQuery = false
trigger.Transparency = 1
trigger.Size = Vector3.new(30, 12, 2)
-- devant la porte, cote exterieur (+Z), au niveau du sol
trigger.Position = Vector3.new(doorCFrame.X, doorCFrame.Y - doorSize.Y / 2 + 6, doorCFrame.Z + doorSize.Z / 2 + 6)
trigger.Parent = door

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Entrer dans la tour"
prompt.ObjectText = "Porte"
prompt.HoldDuration = 0.4
prompt.MaxActivationDistance = 16
prompt.RequiresLineOfSight = false
prompt.Parent = trigger

local busy: { [Player]: boolean } = {}
prompt.Triggered:Connect(function(player: Player)
	local character = player.Character
	if not character or busy[player] then
		return
	end
	busy[player] = true
	local inward = sol.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local spot = arrival.Position + Vector3.new(0, 3.5, 0)
	character:PivotTo(CFrame.lookAt(spot, spot + inward))
	task.delay(1, function()
		busy[player] = nil
	end)
end)
