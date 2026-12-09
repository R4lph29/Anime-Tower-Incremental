--!strict
-- Les Quais, client: the Titles window (button "Titles" of the left menu,
-- rules 84, 90b, 94, 103, 110), built from the Stud UI kit on the owner's
-- concept ui/concepts/titles_window.png: a blue stud header with the kit's
-- tilted crown sticker, "Titles", the yellow Roll button and the red X; the
-- worn title's strip ("No title worn" / "Worn: ..."); LEFT the title rooms by
-- name (QuaisWindows.titleTabs, one today); RIGHT the rarity filters; in the
-- middle a scroll grid of 3 columns of SMALL cards (QuaisUi/WindowCard): the
-- name in its rarity look (TitleLook), the bonus line, "1 in N" bottom left, a
-- bar of the rarity colour on the left and a soft spinning sunburst behind; a
-- title not rolled is greyed "???" with its odds only, no bonus line (rule
-- 114). No medals, no detail bar.
-- The cards run Common first (QuaisWindows.titleCards).
--
-- A tap on an owned card wears it (EquipTitle) or takes it off when worn
-- (UnequipTitle): ONE title worn (rule 84). The Roll button opens the roll
-- HUD (QuaisReelController).
--
-- Buttons (rule 114): the Roll button is the kit's gold Chunky button (the
-- concept's yellow); the filters are kit Chunky buttons in their rarity's own
-- bright colour ("All" blue), the chosen one in full colour with a pulsing
-- white outline, slid toward the cards (WindowCard.select). The owner's layer
-- art (QuaisUi/Layers) draws the cards (tinted in their rarity's colour, grey
-- when not rolled) and their left bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWindows = require(ReplicatedStorage.Shared.Core.QuaisWindows)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local TitleRarities = require(ReplicatedStorage.Shared.Config.TitleRarities)
local Layers = require(script.Parent.Parent.QuaisUi.Layers)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)
local TitleLook = require(script.Parent.Parent.QuaisUi.TitleLook)
local WindowCard = require(script.Parent.Parent.QuaisUi.WindowCard)

local T = QuaisText.ui
local W = QuaisText.ui.titlesWindow
local UI = Stud.UI
local Motion = Stud.Motion

local SIZE = Vector2.new(880, 570)
local CARD = Vector2.new(160, 104)
local TAB = Vector2.new(164, 54)
local FILTER = Vector2.new(150, 44)
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Cosmic" }

local QuaisTitlesController = Knit.CreateController({
	Name = "QuaisTitlesController",
})

local menu: Stud.Menu? = nil

function QuaisTitlesController:IsOpen(): boolean
	return menu ~= nil and menu.motion.IsOpen
end

--- Opens or closes the window.
function QuaisTitlesController:Toggle()
	if menu then
		menu.motion.Toggle()
	end
end

local function rarityColor(rarity: string): Color3
	local r = TitleRarities.byName[rarity] or TitleRarities.ladder[1]
	return Color3.fromRGB(r.to.r, r.to.g, r.to.b)
end

type Card = {
	slot: any,
	layer: ImageLabel,
	bar: ImageLabel,
	name: TextLabel,
	bonus: TextLabel,
	odds: TextLabel,
	data: QuaisWindows.TitleCard?,
}

function QuaisTitlesController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local m = Stud.menu("MenuTitres", 12, {
		Size = SIZE,
		Title = T.titles,
		TitleWidth = 300,
		Header = "blue",
		Icon = Stud.icon("Item/Crown/Crown 1st Outline"),
	})
	menu = m
	trove:Add(m.gui)
	local win = m.win
	local bodyW = SIZE.X - 5
	local bodyH = SIZE.Y - win.HeaderHeight - 2

	-- header: Roll, the kit's gold Chunky button (the concept's yellow), left of the X
	local roll = UI.Button(win.Entete, {
		Name = "Lancer",
		Style = "Chunky",
		Theme = "yellow",
		Size = Vector2.new(196, 60),
		Position = UDim2.fromOffset(SIZE.X - 178, 37),
		Text = W.roll,
		FixedTextSize = 36,
		ZIndex = 9,
	})
	Stud.bind(roll, m, function()
		m.motion.Close()
		Knit.GetController("QuaisReelController"):Open()
	end)

	-- the worn title's strip, at the top of the body
	local strip = UI.Pill(win.Corps, "", {
		Name = "Porte",
		Width = 400,
		Height = 36,
		TextSize = 22,
		Position = UDim2.fromOffset(bodyW / 2, 24),
		ZIndex = 6,
	})
	local stripText: TextLabel = strip:FindFirstChild("Texte")

	-- the grid of cards, between the tabs and the filters
	local gridX = 12 + TAB.X + 12
	local gridW = bodyW - gridX - FILTER.X - 20
	local grid = UI.ScrollList(win.Corps, {
		Name = "Grille",
		Size = UDim2.fromOffset(gridW, bodyH - 56),
		Position = UDim2.fromOffset(gridX, 48),
		Grid = CARD,
		GridGap = 8,
		PadTop = 6,
		PadLeft = 4,
		PadRight = 8,
		ZIndex = 3,
	})

	local zone: string? = nil
	local filter: string? = nil
	local cards: { [string]: Card } = {}
	local lastSnap: any = nil
	local render: (snap: any) -> ()

	-- LEFT: the title rooms by name
	local zoneTabs = QuaisWindows.titleTabs()
	local zoneNames = {}
	for _, tab in zoneTabs do
		table.insert(zoneNames, tab.name)
	end
	zone = if zoneTabs[1] then zoneTabs[1].id else nil
	local left = WindowCard.tabs(win.Corps, m, zoneNames, TAB, 12, 56, 10, function(i: number)
		zone = zoneTabs[i].id
		render(lastSnap)
	end)
	left.select(1)

	-- RIGHT: the rarity filters (All, then Common to Cosmic)
	local filterX = bodyW - FILTER.X - 12
	local filters: { any } = {}
	local homes: { UDim2 } = {}
	local function filterTab(i: number, text: string, theme: string, rarity: string?)
		-- the kit's Chunky button in the rarity's own bright tab colours
		local tab = UI.Button(win.Corps, {
			Name = `Filtre_{i}`,
			Style = "Chunky",
			Theme = theme,
			Size = FILTER,
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.fromOffset(filterX, 10 + (i - 1) * (FILTER.Y + 5)),
			Text = text,
			TextSize = 24,
			ZIndex = 4,
		})
		WindowCard.ring(tab)
		table.insert(filters, tab)
		table.insert(homes, tab.Position)
		Stud.bind(tab, m, function()
			WindowCard.select(filters, tab, -6, homes)
			filter = rarity
			render(lastSnap)
		end)
	end
	filterTab(1, W.all, "blue", nil)
	for i, rarity in RARITIES do
		filterTab(i + 1, rarity, rarity, rarity)
	end
	WindowCard.select(filters, filters[1], -6, homes)

	local function makeCard(id: string): Card
		local slot = WindowCard.card(grid, {
			Name = `Carte_{id}`,
			Size = CARD,
			Color = Color3.new(1, 1, 1),
			Bar = true,
		})
		slot.Coche.Size = UDim2.fromOffset(30, 30)
		slot.Coche.Position = UDim2.new(1, -18, 0, 18)
		local layer = Layers.card(slot, "titles_card_small", 16)
		-- the left bar: the rarity bar layer in place of the kit's flat bar
		slot.Barre.BackgroundTransparency = 1
		local bar = Layers.fill(slot.Barre, "titles_rarity_bar", {
			Name = "BarreCouche",
			Corner = 2.8,
			ZIndex = slot.Barre.ZIndex,
		})
		local name = WindowCard.text(slot, "", {
			Name = "Titre",
			Size = UDim2.new(1, -32, 0, 28),
			Position = UDim2.fromOffset(24, 24),
			Max = 24,
		})
		local bonus = WindowCard.text(slot, "", {
			Name = "Bonus",
			Size = UDim2.new(1, -32, 0, 22),
			Position = UDim2.fromOffset(24, 53),
			Max = 19,
			Font = "Bold",
		})
		local odds = WindowCard.text(slot, "", {
			Name = "Chance",
			Size = UDim2.new(1, -24, 0, 22),
			Position = UDim2.fromOffset(12, CARD.Y - 18),
			Max = 19,
			Color = UI.Colors.TagGold,
		})
		local card: Card = {
			slot = slot,
			layer = layer,
			bar = bar,
			name = name,
			bonus = bonus,
			odds = odds,
			data = nil,
		}
		Stud.bind(slot, m, function()
			local data = card.data
			if data == nil or not data.owned then
				Motion.Play(m.sounds, "Refus")
				Motion.Shake(slot)
				return
			end
			local method = if data.equipped then "UnequipTitle" else "EquipTitle"
			quais:Request(`Title:{data.id}`, function(ok: boolean)
				if ok then
					Motion.Play(m.sounds, "Achat", 1)
				else
					Motion.Play(m.sounds, "Refus")
					Motion.Shake(slot)
				end
			end, method, data.id)
		end)
		return card
	end

	local function updateCard(card: Card, data: QuaisWindows.TitleCard, order: number)
		card.data = data
		local slot = card.slot
		slot.LayoutOrder = order
		slot.Visible = true
		WindowCard.tint(slot, rarityColor(data.rarity), data.owned)
		Layers.tintCard(slot, card.layer, rarityColor(data.rarity), data.owned)
		card.bar.ImageColor3 = card.layer.ImageColor3
		card.name.Text = data.name
		-- a title not rolled: a big "???" in the middle of the card, its odds
		-- below, no bonus line (rule 114); a rolled one: name top left, bonus
		if data.owned then
			card.name.Position = UDim2.fromOffset(24, 24)
			card.name.Size = UDim2.new(1, -32, 0, 28)
			card.name.TextXAlignment = Enum.TextXAlignment.Left
		else
			card.name.Position = UDim2.fromOffset(24, CARD.Y / 2 - 8)
			card.name.Size = UDim2.new(1, -40, 0, 40)
			card.name.TextXAlignment = Enum.TextXAlignment.Center
		end
		local constraint = card.name:FindFirstChildOfClass("UITextSizeConstraint")
		if constraint then
			constraint.MaxTextSize = if data.owned then 24 else 36
		end
		TitleLook.apply(
			card.name,
			data.rarity,
			{ dim = not data.owned, keepFont = true, thickness = 2.6 }
		)
		card.bonus.Text = data.bonus[1] or ""
		card.bonus.TextTransparency = if data.owned then 0 else 0.45
		card.odds.Text = data.odds
		slot.Coche.Visible = data.equipped
		local selection = slot.Lisere:FindFirstChild("Selection")
		if selection then
			if data.equipped and not selection.Enabled then
				selection.Enabled = true
				Motion.PulseStroke(selection)
			elseif not data.equipped and selection.Enabled then
				selection.Enabled = false
				Motion.StopIdle(selection)
			end
		end
	end

	function render(snap: any)
		lastSnap = snap
		stripText.Text = QuaisView.titles(snap).header
		local shown: { [string]: boolean } = {}
		for i, data in QuaisWindows.titleCards(snap, zone, filter) do
			local card = cards[data.id]
			if card == nil then
				card = makeCard(data.id)
				cards[data.id] = card
				Motion.Spin(card.slot.Rayons.Soleil, 18, i % 2 == 0)
			end
			updateCard(card, data, i)
			shown[data.id] = true
		end
		for id, card in cards do
			if not shown[id] then
				card.slot.Visible = false
			end
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, function(snap: any)
		-- only while the window shows: hidden, the cards need no work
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

return QuaisTitlesController
