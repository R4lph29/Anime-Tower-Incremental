--!strict
-- Les Quais, client: the GUIDE sign of each room (reference 42): a GUIDE tag,
-- the room's name and three numbered lines saying what to do, built with the
-- roblox-ui skill (ui/GuideSign.json -> Screens/GuideSign.model.json) and drawn
-- on a SurfaceGui. One per room, mounted on the layout part `guides.<room>`
-- (the part GuideSupport_<room>) once the world has it; texts are
-- QuaisText.guides. Nothing is drawn for a room whose part is missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local WallMount = require(script.Parent.Parent.QuaisUi.WallMount)

local QuaisGuideController = Knit.CreateController({
	Name = "QuaisGuideController",
})

function QuaisGuideController:KnitStart()
	local trove = Knit.GetController("QuaisController").Trove

	for room, guide in QuaisText.guides do
		local current: SurfaceGui? = nil
		trove:Add(
			WallMount.watch({ `GuideSupport_{room}`, `Guide_{room}` }, function(part: BasePart)
				if current then
					current:Destroy()
				end
				local made = Screen.mountSurface(
					"GuideSign",
					trove,
					part,
					Enum.NormalId.Front,
					`GuideSign_{room}`
				)
				if made == nil then
					return
				end
				made.MaxDistance = 120
				Gui.setText(made:FindFirstChild("GuideTitle", true) :: TextLabel, guide.title)
				for i, line in guide.lines do
					Gui.setText(made:FindFirstChild(`Line{i}`, true) :: TextLabel, line)
				end
				current = made
			end)
		)
	end
end

return QuaisGuideController
