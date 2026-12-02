--!strict
-- Les Quais, client: the HUD, top right, always visible. Money and its per
-- second, the jetons line (only when QuaisView.hud gives it: inside the
-- zone), the stair counter and the next-room line; under them the buttons
-- that open the Titres, Index and Téléportation windows (a red "!" on
-- Téléportation when a teleport entry has an alert).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui

local QuaisHudController = Knit.CreateController({
	Name = "QuaisHudController",
})

function QuaisHudController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local frame: Frame = Gui.make("Frame", {
		Name = "Hud",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.new(0.24, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Gui.colors.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, quais.Root)
	Gui.corner(frame, 8)
	Gui.padding(frame, 8)
	Gui.sizeLimits(frame, Vector2.new(230, 0), Vector2.new(360, math.huge))
	Gui.listLayout(frame, 3)

	local money = Gui.label(frame, { LayoutOrder = 1, Font = Enum.Font.GothamBold, TextSize = 17 })
	local jetons = Gui.label(frame, { LayoutOrder = 2, Visible = false })
	local stairs = Gui.label(frame, { LayoutOrder = 3 })
	local nextRoom = Gui.label(frame, {
		LayoutOrder = 4,
		TextColor3 = Gui.colors.muted,
		Visible = false,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	local waiting =
		Gui.label(frame, { LayoutOrder = 5, TextColor3 = Gui.colors.muted, Text = T.waiting })

	local buttons: Frame = Gui.make("Frame", {
		LayoutOrder = 6,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
	}, frame)
	Gui.listLayout(buttons, 4, true)

	local function open(controllerName: string)
		return function()
			Knit.GetController(controllerName):Toggle()
		end
	end
	local third = UDim2.new(1 / 3, -3, 1, 0)
	Gui.button(buttons, T.titles, open("QuaisTitlesController"), { LayoutOrder = 1, Size = third })
	Gui.button(buttons, T.index, open("QuaisIndexController"), { LayoutOrder = 2, Size = third })
	local teleport = Gui.button(
		buttons,
		T.teleport,
		open("QuaisTeleportController"),
		{ LayoutOrder = 3, Size = third, TextSize = 13 }
	)
	local alert = Gui.label(teleport, {
		Text = QuaisText.ui.alert,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = Gui.colors.text,
		BackgroundTransparency = 0,
		BackgroundColor3 = Gui.colors.alert,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -2, 0, 2),
		Size = UDim2.new(0, 18, 0, 18),
		Visible = false,
		ZIndex = 3,
	})
	Gui.corner(alert, 9)

	local function render(snap: any)
		local hud = QuaisView.hud(snap)
		Gui.setText(money, string.format(T.money, hud.money, hud.moneyPerSecond))
		if hud.jetons then
			Gui.setText(jetons, string.format(T.jetons, hud.jetons.text, hud.jetons.perSecond))
		end
		Gui.setVisible(jetons, hud.jetons ~= nil)
		Gui.setText(stairs, hud.stairs)
		Gui.setText(nextRoom, hud.nextRoom or "")
		Gui.setVisible(nextRoom, hud.nextRoom ~= nil)
		Gui.setVisible(waiting, snap == nil)
		Gui.setVisible(alert, QuaisClientLogic.anyAlert(QuaisView.teleport(snap)))
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisHudController
