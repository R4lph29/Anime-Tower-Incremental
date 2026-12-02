local tags=game:GetService("CollectionService")
local player=game.Players.LocalPlayer
local storage=game:GetService("ReplicatedStorage")
local config=require(storage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("DoorConfig"))
local action=storage:WaitForChild("UIPack"):WaitForChild("Remotes"):WaitForChild("Action")
local function setup(gate)
 local prompt=gate:WaitForChild("ProximityPrompt")
 local function refresh()
  local opened=player:GetAttribute("DoorOpen")==true
  gate.LocalTransparencyModifier=opened and 1 or 0
  gate.CanCollide=not opened
  prompt.Enabled=not opened
  prompt.ActionText=string.format("Ouvrir · $%d",config.Price)
 end
 local connection=player:GetAttributeChangedSignal("DoorOpen"):Connect(refresh)
 gate.Destroying:Once(function() connection:Disconnect() end)
 prompt.Triggered:Connect(function() action:InvokeServer("BuyDoor") end)
 refresh()
end
tags:GetInstanceAddedSignal("GrilleAtelierArlong"):Connect(setup)
for _,gate in tags:GetTagged("GrilleAtelierArlong") do task.spawn(setup,gate) end
