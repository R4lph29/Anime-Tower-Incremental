--!strict
-- Les Quais, client: the boss window, top centre, shown in the boss room
-- (QuaisView.boss().visible). Hp bar, lives, status, "Combattre" (StartBoss,
-- enabled from canStart) and "Frapper" (BossHit, enabled from canHit). The
-- close button hides it until the player enters the boss room again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui

local QuaisBossController = Knit.CreateController({
	Name = "QuaisBossController",
})

function QuaisBossController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "Boss", QuaisText.panel.boss, {
		-- 184 px: the navy title bar is 44 px (was 28), the body keeps its room
		size = UDim2.new(0.36, 0, 0, 184),
		position = UDim2.new(0.5, 0, 0, 10),
		anchor = Vector2.new(0.5, 0),
		min = Vector2.new(270, 184),
		max = Vector2.new(480, 184),
	})
	w.body.ScrollingEnabled = false

	local closed = false
	w.onClose(function()
		closed = true
	end)

	local bar: Frame = Gui.make("Frame", {
		LayoutOrder = 1,
		BackgroundColor3 = Gui.colors.barBack,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 18),
	}, w.body)
	Gui.corner(bar, 4)
	local fill: Frame = Gui.make("Frame", {
		BackgroundColor3 = Gui.colors.bar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
	}, bar)
	Gui.corner(fill, 4)

	local lives = Gui.label(w.body, { LayoutOrder = 2 })
	local status = Gui.label(w.body, { LayoutOrder = 3, TextColor3 = Gui.colors.muted })

	local buttons: Frame = Gui.make("Frame", {
		LayoutOrder = 4,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, 32),
	}, w.body)
	Gui.listLayout(buttons, 6, true)
	local half = UDim2.new(0.5, -3, 1, 0)
	local start = Gui.button(buttons, T.start, function()
		quais:Request("StartBoss", nil, "StartBoss")
	end, { LayoutOrder = 1, Size = half })
	local hit = Gui.button(buttons, T.hit, function()
		quais:Request("BossHit", nil, "BossHit")
	end, { LayoutOrder = 2, Size = half, BackgroundColor3 = Gui.colors.close })

	local wasVisible = false
	local function render(snap: any)
		local view = QuaisView.boss(snap)
		if view.visible and not wasVisible then
			closed = false
		end
		wasVisible = view.visible
		w:setOpen(view.visible and not closed)
		if not view.visible then
			return
		end
		fill.Size = UDim2.new(view.hpFraction, 0, 1, 0)
		Gui.setText(lives, string.format(T.lives, view.lives))
		Gui.setText(status, view.status)
		Gui.setEnabled(start, view.canStart)
		Gui.setEnabled(hit, view.canHit, Gui.colors.close)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisBossController
