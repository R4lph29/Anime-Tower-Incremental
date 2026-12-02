--!strict
-- Les Quais, client: the Chest Index (button "Index" of the left menu), from
-- QuaisView.chestIndex. One card per rarity, from the most common to the
-- rarest: name, odds, progress and buff ("???" while not found).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local ROW_HEIGHT = 58

local QuaisIndexController = Knit.CreateController({
	Name = "QuaisIndexController",
})

local window: Gui.Window? = nil

--- Opens or closes the window.
function QuaisIndexController:Toggle()
	if window then
		window:toggle()
	end
end

function QuaisIndexController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "Index", QuaisText.panel.chestIndex, {
		size = UDim2.new(0.4, 0, 0.55, 0),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(320, 240),
		max = Vector2.new(500, 480),
	})
	window = w

	local cards = Gui.keyedList()

	local function createCard(_item: QuaisView.ChestIndexRow): any
		local frame = Gui.row(w.body, ROW_HEIGHT)
		Gui.padding(frame, 6)
		local name = Gui.label(frame, {
			Size = UDim2.new(0.5, 0, 0, 20),
		})
		local odds = Gui.label(frame, {
			FontFace = Gui.fontBold,
			TextSize = 13,
			TextColor3 = Gui.colors.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0.5, 0, 0, 20),
		})
		local progress = Gui.label(frame, {
			TextSize = 13,
			Position = UDim2.new(0, 0, 0, 24),
			Size = UDim2.new(0.3, 0, 0, 20),
		})
		local buff = Gui.label(frame, {
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 24),
			Size = UDim2.new(0.7, 0, 0, 20),
		})
		return { frame = frame, name = name, odds = odds, progress = progress, buff = buff }
	end

	local function updateCard(card: any, item: QuaisView.ChestIndexRow)
		Gui.setText(card.name, item.name)
		Gui.setText(card.odds, item.odds)
		Gui.setText(card.progress, item.progress)
		Gui.setText(card.buff, item.buff)
		card.buff.TextColor3 = if item.found then Gui.colors.gold else Gui.colors.muted
	end

	local function render(snap: any)
		Gui.sync(cards, QuaisView.chestIndex(snap), "id", createCard, updateCard)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisIndexController
