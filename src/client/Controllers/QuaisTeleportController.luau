--!strict
-- Les Quais, client: the Teleport window (button "Teleport" of the left
-- menu, rules 94, 110, 111, 119), built from the Stud UI kit on the owner's
-- concept ui/concepts/teleport_window_v2.png: a blue stud header with the
-- kit's location pin sticker (TELEPORT_HEADER_ICON), "Teleport" and the red X.
--
-- LEFT the WORLDS as tabs (QuaisWindows.teleportTabs: "World 1" today), with a
-- small white down-arrow button that folds the tab column away. RIGHT one
-- vertical scroll: each zone of the chosen world has a header with its name
-- (QuaisWindows.teleportSections), then its places in 4 columns; the next
-- zone's header and its 4 columns follow below, and so on (one zone today,
-- The Docks, six places). Data-driven: a new zone or world adds a section or
-- a tab, nothing here changes.
--
-- Each place is a card (QuaisUi/WindowCard): a place not reached shows "???",
-- the kit's padlock and "Reach N m"; a reached place shows its name, its
-- picture (Layers.PLACE_PICTURES, made with Codex image from the room; while
-- its id is "" the coloured card shows instead), its height and % done and a
-- green Go, or the door's hint and the padlock while its door is shut. A red
-- "!" on a place with something to buy.
--
-- Same logic as before (QuaisView.teleport through QuaisWindows.places): a
-- tap on an open card or its Go sends Teleport(room); the window closes once
-- the server moved the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWindows = require(ReplicatedStorage.Shared.Core.QuaisWindows)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Layers = require(script.Parent.Parent.QuaisUi.Layers)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)
local WindowCard = require(script.Parent.Parent.QuaisUi.WindowCard)

local T = QuaisText.windows
local UI = Stud.UI
local Motion = Stud.Motion

-- The header sticker: the kit's location pin until the owner's own
-- (ui/concepts/layers/teleport_header_icon.png) is uploaded with his OK.
local TELEPORT_HEADER_ICON = Stud.icon("Item/Location Pin/Location Pin 1st Outline")

local SIZE = Vector2.new(760, 500)
local CARD = Vector2.new(136, 168)
local TAB = Vector2.new(132, 56)
local COLUMNS = 4
local GAP = 8
local HEADER_H = 40
local PAD_LEFT, PAD_RIGHT = 4, 14
-- each place's colour, in its zone's order (the card while it has no picture)
local COLORS = {
	Color3.fromRGB(70, 190, 255),
	Color3.fromRGB(255, 120, 190),
	Color3.fromRGB(255, 170, 60),
	Color3.fromRGB(110, 225, 90),
	Color3.fromRGB(190, 120, 255),
	Color3.fromRGB(255, 90, 90),
}
local FOLD = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local QuaisTeleportController = Knit.CreateController({
	Name = "QuaisTeleportController",
})

local menu: Stud.Menu? = nil

--- Opens or closes the window.
function QuaisTeleportController:Toggle()
	if menu then
		menu.motion.Toggle()
	end
end

type Card = {
	slot: any,
	layer: ImageLabel,
	picture: ImageLabel,
	name: TextLabel,
	height: TextLabel,
	percent: TextLabel,
	locked: TextLabel,
	go: any,
	alert: any,
	color: Color3,
	room: string,
	enabled: boolean,
}

-- the y of each line of a card: with the place's picture on top (height and
-- % done on one line, above Go), or without (the coloured card, the height
-- big in the middle)
local PICTURE_H = 76
local WITH_PICTURE = { name = 96, height = 115, percent = 115, locked = 126, padlock = 46 }
local NO_PICTURE = { name = 22, height = 58, percent = 86, locked = 128, padlock = 72 }

function QuaisTeleportController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local m = Stud.menu("MenuTeleport", 12, {
		Size = SIZE,
		Title = QuaisText.ui.teleport,
		TitleWidth = 320,
		Header = "blue",
		Icon = TELEPORT_HEADER_ICON,
	})
	menu = m
	trove:Add(m.gui)
	local win = m.win
	local bodyW = SIZE.X - 5
	local bodyH = SIZE.Y - win.HeaderHeight - 2

	local world: string? = nil
	local lastSnap: any = nil
	local render: (snap: any) -> ()

	-- LEFT: the worlds by name, in a column that folds away
	local column = UI.new("Frame", {
		Name = "Mondes",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Size = UDim2.fromOffset(TAB.X + 18, bodyH - 64),
		Position = UDim2.fromOffset(4, 4),
		ZIndex = 3,
	}, win.Corps)
	local tabs = QuaisWindows.teleportTabs()
	local names = {}
	for _, tab in tabs do
		table.insert(names, tab.name)
	end
	world = if tabs[1] then tabs[1].id else nil
	local left = WindowCard.tabs(column, m, names, TAB, 6, 10, 10, function(i: number)
		world = tabs[i].id
		render(lastSnap)
	end)
	left.select(1)

	-- the small white down-arrow: folds the column up, and back
	local arrow = UI.Button(win.Corps, {
		Name = "Plier",
		Style = "Chunky",
		Theme = "blue",
		Size = Vector2.new(60, 44),
		Position = UDim2.fromOffset(4 + (TAB.X + 18) / 2, bodyH - 32),
		ZIndex = 5,
	})
	local chevron = UI.new("Frame", {
		Name = "Chevron",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(26, 26),
		Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 30,
	}, arrow)
	for i, angle in { 45, -45 } do
		local leg = UI.new("Frame", {
			Name = `Trait{i}`,
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Size = UDim2.fromOffset(16, 5),
			Position = UDim2.new(0.5, if i == 1 then -5 else 5, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = angle,
			ZIndex = 30,
		}, chevron)
		UI.Corner(leg, 2)
	end
	local folded = false
	Stud.bind(arrow, m, function()
		folded = not folded
		TweenService:Create(column, FOLD, {
			Size = UDim2.fromOffset(TAB.X + 18, if folded then 0 else bodyH - 64),
		}):Play()
		TweenService:Create(chevron, FOLD, { Rotation = if folded then 180 else 0 }):Play()
	end)

	-- RIGHT: one vertical scroll of zone sections (a header, then 4 columns)
	local scrollX = 4 + TAB.X + 18 + 8
	local sectionW = COLUMNS * CARD.X + (COLUMNS - 1) * GAP
	local scroll = UI.ScrollList(win.Corps, {
		Name = "Lieux",
		Size = UDim2.fromOffset(
			math.min(sectionW + PAD_LEFT + PAD_RIGHT, bodyW - scrollX - 4),
			bodyH - 10
		),
		Position = UDim2.fromOffset(scrollX, 5),
		Padding = 10,
		PadTop = 6,
		PadLeft = PAD_LEFT,
		PadRight = PAD_RIGHT,
		PadBottom = 10,
		ZIndex = 3,
	})

	local cards: { [string]: Card } = {}
	local built = "" -- the world and zones the scroll holds now

	local function teleport(card: Card)
		if not card.enabled then
			Motion.Play(m.sounds, "Refus")
			Motion.Shake(card.slot)
			return
		end
		quais:Request("Teleport", function(ok: boolean)
			if ok then
				m.motion.Close()
			else
				Motion.Play(m.sounds, "Refus")
				Motion.Shake(card.slot)
			end
		end, "Teleport", card.room)
	end

	local function makeCard(parent: Instance, room: string, order: number): Card
		local color = COLORS[(order - 1) % #COLORS + 1]
		local slot = WindowCard.card(parent, {
			Name = `Lieu_{room}`,
			Size = CARD,
			LayoutOrder = order,
			Color = color,
		})
		slot.Cadenas.Size = UDim2.fromOffset(48, 48)
		Layers.fit(slot.Cadenas, "teleport_locked_padlock")
		local layer = Layers.card(slot, "teleport_place_card", 16)
		-- the place's picture, top of the card (shown once reached)
		local picture = UI.Image(slot, "", {
			Name = "Photo",
			Size = UDim2.new(1, -16, 0, PICTURE_H),
			Position = UDim2.new(0.5, 0, 0, 8),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 6,
		})
		picture.ScaleType = Enum.ScaleType.Crop
		UI.Corner(picture, 8)
		UI.Stroke(picture, UI.Colors.SlotStroke, 2, 0, nil, "Bord")
		picture.Visible = false
		local function line(name: string, max: number, font: string?): TextLabel
			return WindowCard.text(slot, "", {
				Name = name,
				Size = UDim2.new(1, -14, 0, max + 4),
				Position = UDim2.new(0.5, 0, 0, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				AlignX = Enum.TextXAlignment.Center,
				Max = max,
				Font = font,
			})
		end
		local go = UI.Button(slot, {
			Name = "Aller",
			Theme = "green",
			Size = Vector2.new(104, 38),
			Position = UDim2.new(0.5, 0, 1, -24),
			Text = T.go,
			TextSize = 26,
			ZIndex = 9,
		})
		Layers.skin(go, "teleport_go_button", 19)
		local alert = UI.NotifBadge(slot, { Position = UDim2.new(1, -6, 0, 6), ZIndex = 14 })
		alert.Visible = false
		Motion.PulseScale(alert.Pulse)
		local card: Card = {
			slot = slot,
			layer = layer,
			picture = picture,
			name = line("Nom_Lieu", 20),
			height = line("Hauteur", 26),
			percent = line("Avancement", 16, "Bold"),
			locked = line("Verrou", 17),
			go = go,
			alert = alert,
			color = color,
			room = room,
			enabled = false,
		}
		card.locked.TextColor3 = Color3.fromRGB(225, 228, 236)
		Motion.Spin(slot.Rayons.Soleil, 18, order % 2 == 0)
		Stud.bind(slot, m, function()
			teleport(card)
		end)
		Stud.bind(go, m, function()
			teleport(card)
		end)
		return card
	end

	-- one card from its place: "???" until reached, the picture once reached
	local function updateCard(card: Card, place: QuaisWindows.PlaceCard)
		local slot = card.slot
		card.enabled = place.enabled
		local id = Layers.PLACE_PICTURES[place.room] or ""
		local withPicture = place.reached and id ~= ""
		local y = if withPicture then WITH_PICTURE else NO_PICTURE
		WindowCard.tint(slot, card.color, place.enabled)
		Layers.tintCard(slot, card.layer, card.color, place.enabled)
		card.picture.Visible = withPicture
		if withPicture then
			card.picture.Image = id
			card.picture.ImageColor3 = if place.enabled
				then Color3.new(1, 1, 1)
				else Color3.fromRGB(150, 154, 166)
		end
		card.name.Text = place.name
		card.height.Text = if withPicture
			then string.format(T.placeInfo, place.height, place.percent)
			else place.height
		card.percent.Text = place.percent
		card.locked.Text = place.locked or ""
		card.name.Position = UDim2.new(0.5, 0, 0, y.name)
		card.height.Position = UDim2.new(0.5, 0, 0, y.height)
		card.percent.Position = UDim2.new(0.5, 0, 0, y.percent)
		card.locked.Position = UDim2.new(0.5, 0, 0, y.locked)
		card.height.Size = UDim2.new(1, -14, 0, if withPicture then 18 else 30)
		slot.Cadenas.Position = UDim2.new(0.5, 0, 0, y.padlock)
		card.height.Visible = place.enabled
		card.percent.Visible = place.enabled and not withPicture
		card.go.Visible = place.enabled
		card.locked.Visible = not place.enabled
		slot.Cadenas.Visible = not place.enabled
		card.alert.Visible = place.alert
	end

	-- (re)builds the sections of the chosen world when its zones changed
	local function build(sections: { QuaisWindows.PlaceSection })
		local key = tostring(world)
		for _, section in sections do
			key ..= `|{section.id}:{#section.places}`
		end
		if key == built then
			return
		end
		built = key
		for _, card in cards do
			Motion.StopIdle(card.slot.Rayons.Soleil)
			Motion.StopIdle(card.alert.Pulse)
		end
		table.clear(cards)
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i, section in sections do
			local header = UI.StudPanel(scroll, {
				Name = `Zone_{section.id}`,
				Size = UDim2.fromOffset(sectionW, HEADER_H),
				Gradient = "cyan",
				LayoutOrder = 2 * i - 1,
				ZIndex = 4,
			})
			UI.ShadowText(header, section.name, {
				Name = "Nom",
				Size = UDim2.new(1, -24, 1, -8),
				Position = UDim2.fromScale(0.5, 0.5),
				Max = 28,
				Stroke = Color3.fromRGB(2, 30, 60),
				ZIndex = 8,
			})
			local grid = UI.new("Frame", {
				Name = `Lieux_{section.id}`,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(sectionW, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 2 * i,
				ZIndex = 3,
			}, scroll)
			UI.new("UIGridLayout", {
				CellSize = UDim2.fromOffset(CARD.X, CARD.Y),
				CellPadding = UDim2.fromOffset(GAP, GAP),
				FillDirectionMaxCells = COLUMNS,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}, grid)
			for order, place in section.places do
				cards[place.room] = makeCard(grid, place.room, order)
			end
		end
	end

	function render(snap: any)
		lastSnap = snap
		local sections = QuaisWindows.teleportSections(snap, world)
		build(sections)
		for _, section in sections do
			for _, place in section.places do
				local card = cards[place.room]
				if card then
					updateCard(card, place)
				end
			end
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisTeleportController
