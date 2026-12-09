--!strict
-- Les Quais, client: the chest Index window (button "Index" of the left menu,
-- rules 94, 110, 111), built from the Stud UI kit on the owner's concept
-- ui/concepts/chest_index_window_v2.png: a cyan stud header with a jewel
-- sticker (INDEX_HEADER_ICON), "Index" and the red X; LEFT one tab per chest
-- room by name (QuaisWindows.chestTabs, one today) and the "7/10 found" box;
-- in the middle 3 columns of TEXT-ONLY cards (no item pictures, rule 111,
-- QuaisUi/WindowCard): the item's name in its rarity colour, "1 in N", its
-- count over its cap, what it gives now ("x1.08 Money/s"), a soft spinning
-- sunburst in its colour behind; an item never found is a grey card with "?".
--
-- The owner's layer art (QuaisUi/Layers) draws the "n/N found" box, the cards
-- (tinted in their colour, grey when never found) and the red X.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWindows = require(ReplicatedStorage.Shared.Core.QuaisWindows)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Layers = require(script.Parent.Parent.QuaisUi.Layers)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)
local WindowCard = require(script.Parent.Parent.QuaisUi.WindowCard)

local UI = Stud.UI
local Motion = Stud.Motion

-- The header sticker: the kit's blue diamond until the owner's jewel pile
-- (ui/concepts/layers/index_header_icon.png) is uploaded with his OK; then
-- only this id changes.
local INDEX_HEADER_ICON = "rbxassetid://109780730002745" -- the jewel pile (ui/icons/raw/index_jewels.png)

local SIZE = Vector2.new(860, 570)
local CARD = Vector2.new(206, 106)
local TAB = Vector2.new(172, 54)
-- the concept's cyan header (the kit's 3-stop vertical gradient, same light range)
local HEADER = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 240, 255)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(30, 196, 232)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 136, 190)),
})
local GOLD = Color3.fromRGB(255, 210, 63)

local QuaisIndexController = Knit.CreateController({
	Name = "QuaisIndexController",
})

local menu: Stud.Menu? = nil

--- Opens or closes the window.
function QuaisIndexController:Toggle()
	if menu then
		menu.motion.Toggle()
	end
end

type Card = {
	slot: any,
	layer: ImageLabel,
	name: TextLabel,
	odds: TextLabel,
	count: TextLabel,
	bonus: TextLabel,
	unknown: TextLabel,
}

function QuaisIndexController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local m = Stud.menu("MenuIndex", 12, {
		Size = SIZE,
		Title = QuaisText.ui.index,
		TitleWidth = 300,
		Header = HEADER,
		Icon = INDEX_HEADER_ICON,
	})
	menu = m
	trove:Add(m.gui)
	local win = m.win
	local bodyW = SIZE.X - 5
	local bodyH = SIZE.Y - win.HeaderHeight - 2

	-- the red X: the close layer in place of the kit's face and "X" label
	local close = win.Fermer
	close.BackgroundTransparency = 1
	for _, name in { "Face", "Biseau", "X", "X_Ombre" } do
		local part = close:FindFirstChild(name)
		if part then
			part.Visible = false
		end
	end
	local closeArt = UI.Image(close, "", {
		Name = "FondCouche",
		Size = UDim2.fromScale(1, 1),
		ZIndex = close.ZIndex + 1,
	})
	Layers.fit(closeArt, "index_close_x")

	local chest: string? = nil
	local lastSnap: any = nil
	local render: (snap: any) -> ()

	-- LEFT: the chest rooms by name, and the found box under them
	local tabs = QuaisWindows.chestTabs()
	local names = {}
	for _, tab in tabs do
		table.insert(names, tab.name)
	end
	chest = if tabs[1] then tabs[1].id else nil
	local left = WindowCard.tabs(win.Corps, m, names, TAB, 12, 16, 10, function(i: number)
		chest = tabs[i].id
		render(lastSnap)
	end)
	left.select(1)
	local box = UI.InsetBox(win.Corps, {
		Name = "Trouves",
		Size = UDim2.fromOffset(TAB.X, 62),
		Position = UDim2.fromOffset(12, bodyH - 74),
		ZIndex = 4,
	})
	-- the count box layer in place of the kit's inset look
	box.BackgroundTransparency = 1
	for _, child in box:GetChildren() do
		if child:IsA("UIStroke") then
			child.Enabled = false
		elseif child.Name == "Lisere" and child:IsA("GuiObject") then
			child.Visible = false
		end
	end
	Layers.fill(box, "index_count_box", { Corner = 22, ZIndex = 1 })
	local foundText: TextLabel = UI.Text(box, "", {
		Name = "Texte",
		Size = UDim2.new(1, -16, 1, -14),
		Max = 30,
		Color = GOLD,
		ZIndex = 7,
	})
	-- TODO (rule 105): the title-index luck line ("Title luck x1 + 2.5 % per
	-- title found") goes under the box once the snapshot carries it.

	-- the grid of cards
	local gridX = 12 + TAB.X + 14
	local grid = UI.ScrollList(win.Corps, {
		Name = "Grille",
		Size = UDim2.fromOffset(bodyW - gridX - 8, bodyH - 12),
		Position = UDim2.fromOffset(gridX, 6),
		Grid = CARD,
		GridGap = 9,
		PadTop = 6,
		PadLeft = 4,
		PadRight = 8,
		ZIndex = 3,
	})

	local cards: { [string]: Card } = {}

	local function makeCard(id: string, order: number): Card
		local slot = WindowCard.card(grid, {
			Name = `Carte_{id}`,
			Size = CARD,
			LayoutOrder = order,
			Color = Color3.new(1, 1, 1),
			Button = false,
		})
		local function line(name: string, y: number, max: number, font: string?): TextLabel
			return WindowCard.text(slot, "", {
				Name = name,
				Size = UDim2.new(1, -18, 0, max + 4),
				Position = UDim2.new(0.5, 0, 0, y),
				AnchorPoint = Vector2.new(0.5, 0.5),
				AlignX = Enum.TextXAlignment.Center,
				Max = max,
				Font = font,
			})
		end
		local card: Card = {
			slot = slot,
			layer = Layers.card(slot, "titles_card_small", 16),
			name = line("Nom_Objet", 21, 27),
			odds = line("Chance", 45, 21, "Bold"),
			count = line("Compte", 66, 21, "Bold"),
			bonus = line("Bonus", 87, 21),
			unknown = line("Inconnu", 53, 60),
		}
		card.bonus.TextColor3 = Color3.fromRGB(190, 255, 120)
		Motion.Spin(slot.Rayons.Soleil, 18, order % 2 == 0)
		return card
	end

	function render(snap: any)
		lastSnap = snap
		local page = QuaisWindows.chestPage(snap, chest)
		foundText.Text = page.found
		for i, data in page.cards do
			local card = cards[data.id]
			if card == nil then
				card = makeCard(data.id, i)
				cards[data.id] = card
			end
			local color = Color3.fromRGB(data.color.r, data.color.g, data.color.b)
			WindowCard.tint(card.slot, color, data.found)
			Layers.tintCard(card.slot, card.layer, color, data.found)
			card.name.Text = data.name
			card.name.TextColor3 = color
			card.odds.Text = data.odds
			card.count.Text = data.count
			card.bonus.Text = data.bonus
			for _, label in { card.name, card.odds, card.count, card.bonus } do
				label.Visible = data.found
			end
			card.unknown.Text = data.name
			card.unknown.Visible = not data.found
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, function(snap: any)
		if m.motion.IsOpen then
			render(snap)
		else
			lastSnap = snap
		end
	end)
	trove:Add(win.Fenetre:GetPropertyChangedSignal("Visible"):Connect(function()
		if win.Fenetre.Visible then
			render(quais:GetSnapshot())
		end
	end))
end

return QuaisIndexController
