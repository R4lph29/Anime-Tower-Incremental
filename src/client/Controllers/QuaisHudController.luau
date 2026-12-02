--!strict
-- Les Quais, client: the money HUD, against the right edge, always visible.
-- Its look is the screen MoneyHud built by the roblox-ui skill
-- (ui/MoneyHud.json -> QuaisUi/Screens/MoneyHud.model.json, mounted by
-- QuaisUi/Screen): the green money bar with the game's note sticking out of
-- its left end and the amount on its right, the "+X/s" pill hanging on its
-- bottom edge and, under them, the jetons pill (only when QuaisView.hud gives
-- jetons: inside the zone). The whole HUD scales shortly at each money proc
-- (Gui.proc). This controller only writes the labels the screen ships as
-- "<unbound>": Amount, Rate and JetonsText. The buttons that open the
-- windows are the left menu (QuaisMenuController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)

local T = QuaisText.ui

-- what the screen ships in a label nothing has written yet (the skill's rule)
local UNBOUND = "<unbound>"

local QuaisHudController = Knit.CreateController({
	Name = "QuaisHudController",
})

function QuaisHudController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local screen = Screen.mount("MoneyHud", trove)
	local hud = if screen then screen:FindFirstChild("Hud", true) else nil
	if hud == nil or not hud:IsA("GuiObject") then
		warn("[Quais] the money HUD is missing")
		return
	end
	local function find(name: string): Instance
		local found = (hud :: GuiObject):FindFirstChild(name, true)
		assert(found, `MoneyHud has no {name}`)
		return found
	end
	local amount = find("Amount") :: TextLabel
	local rate = find("Rate") :: TextLabel
	local jetonsText = find("JetonsText") :: TextLabel
	local jetons = find("Jetons") :: GuiObject

	local function render(snap: any)
		local view = QuaisView.hud(snap)
		if amount.Text ~= view.money and amount.Text ~= UNBOUND then
			Gui.proc(hud :: GuiObject, 1.08)
		end
		Gui.setText(amount, view.money)
		Gui.setText(rate, view.moneyPerSecond)
		if view.jetons then
			Gui.setText(
				jetonsText,
				string.format(T.jetons, view.jetons.text, view.jetons.perSecond)
			)
		end
		Gui.setVisible(jetons, view.jetons ~= nil)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisHudController
