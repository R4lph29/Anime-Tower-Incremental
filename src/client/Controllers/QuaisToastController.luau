--!strict
-- Les Quais, client: the toast. One line at the bottom of the screen for the
-- notices (QuaisView.notice) and the refusals of the player's own clicks
-- (QuaisView.refusal, through QuaisController), shown 3 seconds; a newer one
-- replaces the old.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local SHOW_TIME = 3 -- seconds

local QuaisToastController = Knit.CreateController({
	Name = "QuaisToastController",
})

function QuaisToastController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local frame: Frame = Gui.make("Frame", {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.new(0.5, 0, 0, 40),
		BackgroundColor3 = Gui.colors.body,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
	}, quais.Root)
	Gui.corner(frame, 8)
	Gui.stroke(frame, Gui.colors.edge, 2)
	Gui.sizeLimits(frame, Vector2.new(260, 40), Vector2.new(640, 40))
	local label = Gui.label(frame, {
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.new(0, 10, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 17,
	})

	local shown = 0 -- the number of the toast on screen
	trove:Connect(quais.Toast, function(text: string)
		shown += 1
		local mine = shown
		label.Text = text
		frame.Visible = true
		task.delay(SHOW_TIME, function()
			if shown == mine and frame.Parent then
				frame.Visible = false
			end
		end)
	end)
end

return QuaisToastController
