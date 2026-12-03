--!strict
-- Les Quais, client: the money HUD, against the right edge, always visible.
-- Its look is the screen MoneyHud built by the roblox-ui skill
-- (ui/MoneyHud.json -> QuaisUi/Screens/MoneyHud.model.json, mounted by
-- QuaisUi/Screen): the green money bar with the game's note sticking out of
-- its left end and the amount on its right, the "+X/s" pill hanging on its
-- bottom edge and, under them, the jetons pill (only when QuaisView.hud gives
-- jetons: inside the zone, once the Caisses are unlocked). The money bar and
-- the jetons pill each scale shortly on their own gain (Gui.proc). This controller only writes the labels the screen ships as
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
	local moneyBar = find("Money") :: GuiObject

	-- the small rebirth line, top centre, only once a rebirth is done
	local rebirthLine = Gui.label(quais.Root, {
		Name = "RebirthLine",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(320, 24),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		TextColor3 = Gui.colors.gold,
		Visible = false,
	})
	Gui.textStroke(rebirthLine, 3)

	local function render(snap: any)
		local view = QuaisView.hud(snap)
		if view.rebirth then
			Gui.setText(rebirthLine, view.rebirth)
		end
		Gui.setVisible(rebirthLine, view.rebirth ~= nil)
		-- each currency pops on its own gain only
		if amount.Text ~= view.money and amount.Text ~= UNBOUND then
			Gui.proc(moneyBar, 1.08)
		end
		if view.jetons then
			local text = string.format(T.jetons, view.jetons.text, view.jetons.perSecond)
			if jetonsText.Text ~= text and jetonsText.Text ~= UNBOUND then
				Gui.proc(jetons, 1.08)
			end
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
