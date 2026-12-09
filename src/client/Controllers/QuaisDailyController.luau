--!strict
-- Les Quais, client: the daily reward (button "Daily" of the left menu, rule
-- 95), built from the Stud UI kit's reward calendar (example 04): a blue stud
-- header with the calendar, a 3 x 2 grid of coloured stud tiles and the
-- rainbow day 7 hero tile, each with its spinning sunburst, its reward and a
-- state button (CLAIMED gray, CLAIM green, the countdown or LOCKED red).
--
-- Server-authoritative: the CLAIM button only sends ClaimDaily (no argument);
-- the server's clock and session decide (Core/Daily). What each day pays, the
-- day due and the countdown come from the snapshot (QuaisView.daily). The kit's
-- CLAIM ALL with a Robux badge is left out (rule 26: no Robux yet); a pill on
-- the header seam says when the next day comes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local D = QuaisText.ui.daily
local UI = Stud.UI
local Motion = Stud.Motion

local SIZE = Vector2.new(800, 470)
local COLORS = { "cyan", "cyan", "cyan", "violet", "violet", "amber" }
local THEMES: { [string]: string } =
	{ claimed = "gray", claim = "green", wait = "gray", locked = "red" }
local DAY7_GOLD = Color3.fromRGB(255, 236, 120)

local QuaisDailyController = Knit.CreateController({
	Name = "QuaisDailyController",
})

local menu: Stud.Menu? = nil

--- Opens or closes the window.
function QuaisDailyController:Toggle()
	if menu then
		menu.motion.Toggle()
	end
end

type Tile = { money: TextLabel, jetons: TextLabel, button: any, state: string? }

function QuaisDailyController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local m = Stud.menu("MenuQuotidien", 12, {
		Size = SIZE,
		Title = D.title,
		Header = "blue",
		Icon = Stud.icon("Item/Calendar/Calendar 1st Outline"),
	})
	menu = m
	trove:Add(m.gui)
	local win = m.win

	local pill = UI.Pill(win.Fenetre, "", {
		Width = 300,
		Height = 30,
		Position = UDim2.new(0.5, 0, 0, win.HeaderHeight),
		ZIndex = 20,
	})
	local pillText: TextLabel = pill:FindFirstChild("Texte")

	local grid = UI.new("Frame", {
		Name = "Jours",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(782, 378),
		Position = UDim2.fromOffset(6, 6),
		ZIndex = 2,
	}, win.Corps)

	local moneyIcon = Stud.icon("Currency/Cash/Green Cash 1st Outline")
	local tiles: { Tile } = {}

	local function claim(button: any)
		quais:Request("ClaimDaily", function(ok: boolean, _reason: string?, day: any)
			if ok then
				Motion.Play(m.sounds, "Achat", 1)
				local text = if type(day) == "number"
					then string.format(D.claimedToast, day)
					else D.claimed
				Motion.Float(button, text, UI.Colors.FloatSuccess)
			else
				Motion.Play(m.sounds, "Refus")
				Motion.Shake(button)
			end
		end, "ClaimDaily")
	end

	for d = 1, 7 do
		local hero = d == 7
		local col, row = (d - 1) % 3, (d - 1) // 3
		local tile = UI.StudPanel(grid, {
			Name = `Jour_{d}`,
			ZIndex = 3,
			Size = if hero then UDim2.fromOffset(198, 378) else UDim2.fromOffset(184, 184),
			Position = if hero
				then UDim2.fromOffset(584, 0)
				else UDim2.fromOffset(col * 194, row * 194),
			Gradient = if hero then "rainbow" else COLORS[d],
			Rotation = if hero then 45 else 90,
		})
		UI.Text(tile, string.format(D.day, d), {
			Name = "Jour",
			Size = UDim2.new(1, -12, 0, if hero then 52 else 34),
			Position = UDim2.new(0.5, 0, 0, if hero then 34 else 22),
			Max = if hero then 46 else 30,
			Thickness = 3,
			ZIndex = 7,
			Color = if hero then DAY7_GOLD else Color3.new(1, 1, 1),
		})
		local sun = UI.Sunburst(tile, if hero then 230 else 130, {
			Position = UDim2.fromScale(0.5, if hero then 0.4 else 0.37),
			ZIndex = 4,
		})
		Motion.Spin(sun, 20, d % 2 == 0)
		UI.Image(tile, moneyIcon, {
			Name = "Icone",
			Size = UDim2.fromOffset(if hero then 130 else 54, if hero then 130 else 54),
			Position = UDim2.fromScale(0.5, if hero then 0.4 else 0.37),
			Rotation = -8,
			ZIndex = 6,
		})
		local money = UI.Text(tile, "", {
			Name = "Nom",
			Size = UDim2.new(1, -14, 0, if hero then 40 else 20),
			Position = UDim2.new(0.5, 0, 1, if hero then -132 else -77),
			Max = if hero then 34 else 20,
			Gradient = UI.TextGradients.Money,
			Stroke = Color3.fromRGB(15, 51, 0),
			ZIndex = 7,
		})
		local jetons = UI.Text(tile, "", {
			Name = "Jetons",
			Size = UDim2.new(1, -14, 0, if hero then 30 else 16),
			Position = UDim2.new(0.5, 0, 1, if hero then -98 else -58),
			Max = if hero then 26 else 16,
			Color = UI.Colors.Highlight,
			ZIndex = 7,
		})
		local button = UI.Button(tile, {
			Name = "Bouton",
			ZIndex = 8,
			Theme = "red",
			Text = D.locked,
			Size = if hero then Vector2.new(174, 52) else Vector2.new(162, 42),
			Position = UDim2.new(0.5, 0, 1, if hero then -36 else -28),
			TextSize = if hero then 28 else 22,
		})
		Stud.bind(button, m, function()
			local t = tiles[d]
			if t and t.state == "claim" then
				claim(button)
			else
				Motion.Play(m.sounds, "Refus")
				Motion.Shake(button)
			end
		end)
		if hero then
			UI.Text(tile, "OP", {
				Name = "OP",
				Size = UDim2.fromOffset(80, 50),
				-- inside the tile, by the icon's corner: the window body clips the tile's top corner
				Position = UDim2.new(1, -30, 0, 84),
				Rotation = 18,
				Max = 44,
				Color = Color3.fromRGB(255, 120, 150),
				Thickness = 3.5,
				ZIndex = 10,
			})
		end
		tiles[d] = { money = money, jetons = jetons, button = button, state = nil }
	end

	local function render(snap: any)
		local view = QuaisView.daily(snap)
		pillText.Text = view.pill
		for d, info in view.tiles do
			local t = tiles[d]
			t.money.Text = info.money
			t.jetons.Text = info.jetons
			if t.state ~= info.state then
				t.state = info.state
				UI.Recolor(t.button, THEMES[info.state] or "red")
			end
			UI.SetButtonText(t.button, info.button)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisDailyController
