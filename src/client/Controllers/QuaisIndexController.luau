--!strict
-- Les Quais, client: the Chest Index (button "Index" of the left menu), from
-- QuaisView.chestIndex. One card per rarity, from the most common to the
-- rarest: name (in the colour of its rarity), odds, what it gives at MAX
-- ("???" while not found), the bar "7/30" then "MAX 30/30" (how many are held
-- of the cap) and the Shiny count.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local ROW_HEIGHT = 92
local BAR_HEIGHT = 20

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
		size = UDim2.new(0.42, 0, 0.7, 0),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(340, 300),
		max = Vector2.new(520, 640),
	})
	window = w

	local cards = Gui.keyedList()

	local function createCard(_item: QuaisView.ChestIndexRow): any
		local frame = Gui.row(w.body, ROW_HEIGHT)
		Gui.padding(frame, 6)
		local name = Gui.label(frame, {
			Size = UDim2.new(0.6, 0, 0, 24),
			TextSize = 17,
			TextWrapped = false,
		})
		local odds = Gui.label(frame, {
			FontFace = Gui.fontBold,
			TextSize = 14,
			TextColor3 = Gui.colors.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0.4, 0, 0, 24),
		})
		local buff = Gui.label(frame, {
			TextSize = 14,
			Position = UDim2.new(0, 0, 0, 26),
			Size = UDim2.new(1, 0, 0, 20),
			TextWrapped = false,
		})
		-- the bar of the cap: the count over the cap, the text on it
		local back = Gui.make("Frame", {
			BackgroundColor3 = Gui.colors.barBack,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0, 52),
			Size = UDim2.new(0.62, 0, 0, BAR_HEIGHT),
		}, frame)
		Gui.corner(back, 6)
		local fill = Gui.make("Frame", {
			BackgroundColor3 = Gui.colors.pill,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 0, 1, 0),
		}, back)
		Gui.corner(fill, 6)
		local progress = Gui.label(back, {
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		})
		local shiny = Gui.label(frame, {
			TextSize = 14,
			TextColor3 = Gui.colors.gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 52),
			Size = UDim2.new(0.36, 0, 0, BAR_HEIGHT),
			TextWrapped = false,
		})
		return {
			frame = frame,
			name = name,
			odds = odds,
			buff = buff,
			fill = fill,
			progress = progress,
			shiny = shiny,
		}
	end

	-- the rarity colours of the loot board, by item id
	local colors: { [string]: Color3 } = {}

	local function updateCard(card: any, item: QuaisView.ChestIndexRow)
		Gui.setText(card.name, item.name)
		card.name.TextColor3 = colors[item.id] or Gui.colors.text
		Gui.setText(card.odds, item.odds)
		Gui.setText(card.buff, item.buff)
		card.buff.TextColor3 = if item.found then Gui.colors.gold else Gui.colors.muted
		Gui.setText(card.progress, item.progress)
		local share = if item.cap > 0 then math.clamp(item.count / item.cap, 0, 1) else 0
		card.fill.Size = UDim2.new(share, 0, 1, 0)
		card.fill.BackgroundColor3 = if item.maxed then Gui.colors.gold else Gui.colors.pill
		Gui.setText(card.shiny, item.shiny)
	end

	local function render(snap: any)
		local board = QuaisView.lootBoard(snap)
		if board then
			for _, row in board.rows do
				colors[row.id] = Color3.fromRGB(row.color.r, row.color.g, row.color.b)
			end
		end
		Gui.sync(cards, QuaisView.chestIndex(snap), "id", createCard, updateCard)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisIndexController
