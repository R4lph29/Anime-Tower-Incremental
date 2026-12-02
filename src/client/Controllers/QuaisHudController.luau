--!strict
-- Les Quais, client: the HUD, top right, always visible, in the look of the
-- UI kit's money block: a dark rounded bar with the banknote icon on its
-- left (a CLONE of the kit's icon, waited for in a spawned task; a plain
-- image of the same banknote when the kit is absent) and the money in big
-- bold white outlined text on its right, a green pill "+10/s" (the money per
-- second) on its top edge. Under it, a smaller dark panel with the jetons
-- line (only when QuaisView.hud gives it: inside the zone), the stair
-- counter, the next-room line and "Connexion au serveur..." before the first
-- snapshot. The buttons that open the windows are the left menu
-- (QuaisMenuController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Kit = require(script.Parent.Parent.QuaisUi.Kit)

local T = QuaisText.ui

local PILL_HEIGHT = 24 -- pixels; the pill overlaps the bar by half of it
local BAR_HEIGHT = 54

local QuaisHudController = Knit.CreateController({
	Name = "QuaisHudController",
})

function QuaisHudController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local frame: Frame = Gui.make("Frame", {
		Name = "Hud",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.new(0.22, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, quais.Root)
	Gui.sizeLimits(frame, Vector2.new(210, 0), Vector2.new(320, math.huge))
	Gui.listLayout(frame, 6)

	-- Money ------------------------------------------------------------------------

	local moneyBlock: Frame = Gui.make("Frame", {
		Name = "Money",
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT + PILL_HEIGHT / 2),
	}, frame)

	local bar: Frame = Gui.make("Frame", {
		Name = "Bar",
		BackgroundColor3 = Gui.colors.hudBar,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, PILL_HEIGHT / 2),
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
	}, moneyBlock)
	Gui.corner(bar, 14)
	Gui.stroke(bar, Gui.colors.outline, 2)

	local iconSlot: Frame = Gui.make("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.new(0, BAR_HEIGHT - 6, 0, BAR_HEIGHT - 6),
		ZIndex = 2,
	}, bar)

	local money = Gui.label(bar, {
		Name = "Amount",
		Font = Gui.FONT_TITLE,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		-- below the half of the pill that overlaps the bar
		Position = UDim2.new(0, BAR_HEIGHT + 4, 0, PILL_HEIGHT / 2),
		Size = UDim2.new(1, -(BAR_HEIGHT + 16), 1, -(PILL_HEIGHT / 2 + 4)),
		ZIndex = 2,
	})
	Gui.scaleText(money, 34, 12)
	Gui.textStroke(money, 2.5)

	local pill: Frame = Gui.make("Frame", {
		Name = "PerSecond",
		BackgroundColor3 = Gui.colors.pill,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 0, 0, PILL_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 3,
	}, moneyBlock)
	Gui.corner(pill, PILL_HEIGHT // 2)
	Gui.stroke(pill, Gui.colors.outline, 2)
	Gui.make("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, pill)
	local perSecond = Gui.label(pill, {
		Font = Gui.FONT_TITLE,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 3,
	})
	Gui.textStroke(perSecond, 1.5)

	-- the banknote: the kit's own icon when it shows up in time, else a plain
	-- image of it
	local function placeIcon(icon: GuiObject)
		for _, child in iconSlot:GetChildren() do
			child:Destroy()
		end
		icon.ZIndex = 2
		icon.Parent = iconSlot
	end
	placeIcon(Gui.make("ImageLabel", {
		Name = "Banknote",
		BackgroundTransparency = 1,
		Image = Kit.MONEY_ICON,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(1, 1),
	}))
	trove:Add(task.spawn(function()
		-- bounded wait; then the search looks at every HUD "Frame" for the
		-- banknote, so a wrong first "Frame" costs only the wait
		Kit.waitPath({ "UIPack", "Root", "HUD", "Frame", "ImageLabel" })
		local ok, icon = pcall(Kit.icon, "money")
		if ok and icon then
			trove:Add(icon)
			placeIcon(icon)
		end
	end))

	-- The small lines ------------------------------------------------------------------

	local info: Frame = Gui.make("Frame", {
		Name = "Info",
		LayoutOrder = 2,
		BackgroundColor3 = Gui.colors.hudBar,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, frame)
	Gui.corner(info, 10)
	Gui.stroke(info, Gui.colors.outline, 2)
	Gui.make("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, info)
	Gui.listLayout(info, 2)

	-- a line that grows with its text: it wraps, never clips
	local function line(order: number, props: { [string]: any }?): TextLabel
		local label = Gui.label(info, {
			LayoutOrder = order,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		})
		if props then
			for key, value in props do
				(label :: any)[key] = value
			end
		end
		return label
	end
	local jetons = line(1, { Visible = false, TextColor3 = Gui.colors.gold })
	local stairs = line(2)
	local nextRoom = line(3, { TextColor3 = Gui.colors.muted, Visible = false })
	local waiting = line(4, { TextColor3 = Gui.colors.muted, Text = T.waiting })

	local function render(snap: any)
		local hud = QuaisView.hud(snap)
		Gui.setText(money, hud.money)
		Gui.setText(perSecond, hud.moneyPerSecond)
		if hud.jetons then
			Gui.setText(jetons, string.format(T.jetons, hud.jetons.text, hud.jetons.perSecond))
		end
		Gui.setVisible(jetons, hud.jetons ~= nil)
		Gui.setText(stairs, hud.stairs)
		Gui.setText(nextRoom, hud.nextRoom or "")
		Gui.setVisible(nextRoom, hud.nextRoom ~= nil)
		Gui.setVisible(waiting, snap == nil)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisHudController
