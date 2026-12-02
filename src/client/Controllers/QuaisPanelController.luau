--!strict
-- Les Quais, client: the room panel, bottom right, shown only while the
-- player stands in a room (QuaisView.panel), in the navy look of the kit.
--
-- The purchasable rows (QuaisClientLogic.rowControl(row).button: the three
-- buttons of the registre and the caisses, the two of the titres) are
-- columns side by side: name, level "3/30" in green, a big icon (a kit
-- placeholder, QuaisUi/Icons), the effect line and a wide button whose text
-- and colour come from QuaisClientLogic.buyButton: "AU MAXIMUM" in grey,
-- the price in green while canBuy, "Pas assez" in dark grey. A click sends
-- Buy(id, level + 1) with the level of the snapshot shown at the click
-- (ignored while the same Buy is pending: QuaisController:Request).
-- Every other row (tree nodes, info rows) is a plain line under the
-- columns: label, detail, level and price, its state; never a button (tree
-- nodes are bought by walking onto their tile).
--
-- In the titres, the roulette block: "Lancer" (RollTitle), the auto-roll
-- toggle (SetAutoRoll) and the cooldown, from QuaisView.roulette.
--
-- The close button hides the panel until the player enters another room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Icons = require(script.Parent.Parent.QuaisUi.Icons)
local Kit = require(script.Parent.Parent.QuaisUi.Kit)

local T = QuaisText.ui
local ROW_HEIGHT = 66
local COLUMN_HEIGHT = 206 -- pixels: name 22, level 16, icon 64, effect 46, button 34
local ICON_SIZE = 64

local QuaisPanelController = Knit.CreateController({
	Name = "QuaisPanelController",
})

function QuaisPanelController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local window = Gui.window(quais.Root, "RoomPanel", "", {
		size = UDim2.new(0.42, 0, 0.52, 0),
		position = UDim2.new(1, -10, 1, -70),
		anchor = Vector2.new(1, 1),
		min = Vector2.new(330, 260),
		max = Vector2.new(600, 460),
	})

	-- the room the player closed the panel in: it stays closed there
	local closedIn: string? = nil
	local shownRoom: string? = nil
	window.onClose(function()
		closedIn = shownRoom
	end)

	local function buy(id: string)
		local level = QuaisClientLogic.expectedLevel(quais:GetSnapshot(), id)
		if level then
			quais:Request(`Buy:{id}`, nil, "Buy", id, level)
		end
	end

	-- Columns: the purchasable buttons ----------------------------------------------

	local columnsFrame: Frame = Gui.make("Frame", {
		Name = "Columns",
		LayoutOrder = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, COLUMN_HEIGHT),
		Visible = false,
	}, window.body)
	local columnsLayout = Gui.listLayout(columnsFrame, 8, true)
	columnsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	local columns = Gui.keyedList()

	-- the kit's icon for `id` when the kit exists, else a plain square
	local function fillIcon(column: any, id: string)
		local entry = Icons[id]
		local icon: GuiObject? = nil
		if entry then
			local ok, made = pcall(Kit.icon, entry.source)
			if ok and made then
				icon = made
			end
		end
		column.iconIsFallback = icon == nil
		if icon == nil then
			local rgb = if entry then entry.fallback else { 120, 130, 150 }
			local square: Frame = Gui.make("Frame", {
				BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
			})
			Gui.corner(square, 12)
			Gui.stroke(square, Gui.colors.outline, 2)
			icon = square
		end
		for _, child in column.iconSlot:GetChildren() do
			child:Destroy()
		end
		(icon :: GuiObject).Parent = column.iconSlot
	end

	local function createColumn(item: QuaisView.Row): any
		local frame: Frame = Gui.make("Frame", {
			Name = item.id,
			BackgroundColor3 = Gui.colors.row,
			BorderSizePixel = 0,
			Size = UDim2.new(1 / 3, -6, 1, 0),
		}, columnsFrame)
		Gui.corner(frame, 12)
		Gui.stroke(frame, Gui.colors.rowStroke, 1)
		Gui.padding(frame, 6)

		local name = Gui.label(frame, {
			Name = "Name",
			Font = Gui.FONT_TITLE,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 22),
		})
		Gui.scaleText(name, 17, 8)
		Gui.textStroke(name, 1)
		local level = Gui.label(frame, {
			Name = "Level",
			Font = Enum.Font.GothamBold,
			TextColor3 = Gui.colors.level,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 0, 0, 22),
			Size = UDim2.new(1, 0, 0, 16),
		})
		Gui.scaleText(level, 15, 8)
		local iconSlot: Frame = Gui.make("Frame", {
			Name = "Icon",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 42),
			Size = UDim2.new(0, ICON_SIZE, 0, ICON_SIZE),
		}, frame)
		local detail = Gui.label(frame, {
			Name = "Effect",
			TextColor3 = Gui.colors.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.new(0, 0, 0, 110),
			Size = UDim2.new(1, 0, 0, 46),
		})
		Gui.scaleText(detail, 13, 7)
		local id = item.id
		local button = Gui.button(frame, "", function()
			buy(id)
		end, {
			Name = "Buy",
			Font = Gui.FONT_TITLE,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 34),
		})
		Gui.scaleText(button, 16, 8)
		local column = {
			frame = frame,
			name = name,
			level = level,
			iconSlot = iconSlot,
			iconIsFallback = true,
			detail = detail,
			button = button,
		}
		fillIcon(column, id)
		return column
	end

	local function updateColumn(column: any, item: QuaisView.Row)
		Gui.setText(column.name, item.label)
		Gui.setText(column.level, item.level or "")
		Gui.setText(column.detail, item.detail)
		local look = QuaisClientLogic.buyButton(item)
		local color = (Gui.colors :: any)[look.colorKey]
		Gui.setText(column.button, look.text)
		Gui.setEnabled(column.button, look.enabled, color, color)
		-- the kit showed up after the column was made: borrow its icon now
		if column.iconIsFallback then
			local entry = Icons[item.id]
			if entry and Kit.iconSource(entry.source) ~= nil then
				fillIcon(column, item.id)
			end
		end
	end

	-- Lines: every other row ------------------------------------------------------------

	local lines = Gui.keyedList()

	local function createLine(_item: QuaisView.Row): any
		local frame = Gui.row(window.body, ROW_HEIGHT)
		Gui.padding(frame, 6)
		local label = Gui.label(frame, {
			Font = Enum.Font.GothamBold,
			Size = UDim2.new(0.62, 0, 0, 20),
		})
		local detail = Gui.label(frame, {
			TextSize = 13,
			TextColor3 = Gui.colors.muted,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.new(0, 0, 0, 20),
			Size = UDim2.new(0.62, 0, 1, -20),
		})
		local info = Gui.label(frame, {
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0.38, -4, 0, 20),
		})
		local state = Gui.label(frame, {
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Gui.colors.muted,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.new(0.38, -4, 0, 28),
		})
		return {
			frame = frame,
			label = label,
			detail = detail,
			info = info,
			state = state,
		}
	end

	local function updateLine(line: any, item: QuaisView.Row)
		Gui.setText(line.label, item.label)
		Gui.setText(line.detail, item.detail)
		local parts = {}
		if item.level then
			table.insert(parts, item.level)
		end
		if item.price then
			table.insert(parts, string.format(T.price, item.price, item.currency or ""))
		end
		Gui.setText(line.info, table.concat(parts, " · "))
		Gui.setText(line.state, QuaisClientLogic.rowControl(item).text)
	end

	-- Roulette -------------------------------------------------------------------

	local roulette: Frame = Gui.make("Frame", {
		Name = "Roulette",
		LayoutOrder = 10000,
		BackgroundColor3 = Gui.colors.row,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 84),
		Visible = false,
	}, window.body)
	Gui.corner(roulette, 10)
	Gui.stroke(roulette, Gui.colors.rowStroke, 1)
	Gui.padding(roulette, 6)
	local cooldown = Gui.label(roulette, { Size = UDim2.new(0.6, 0, 0, 20) })
	local price = Gui.label(roulette, {
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.4, 0, 0, 20),
	})
	local rollButton = Gui.button(roulette, T.roll, function()
		quais:Request("RollTitle", nil, "RollTitle")
	end, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(0.4, -4, 0, 30),
	})
	local autoButton = Gui.button(roulette, "", function()
		local view = QuaisView.roulette(quais:GetSnapshot())
		quais:Request("SetAutoRoll", nil, "SetAutoRoll", not view.autoRoll)
	end, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0.6, -4, 0, 30),
		TextSize = 13,
	})

	-- Render ---------------------------------------------------------------------

	local function render(snap: any)
		local hud = QuaisView.hud(snap)
		local inRoom = hud.room ~= nil
		local room = if inRoom and type(snap) == "table" then snap.room else nil
		if room ~= shownRoom then
			shownRoom = room
			if room ~= closedIn then
				closedIn = nil
			end
		end
		window:setOpen(inRoom and closedIn == nil)
		if not inRoom then
			return
		end

		local panel = QuaisView.panel(snap)
		Gui.setText(window.title, panel.title)
		local split = QuaisClientLogic.splitRows(panel.rows)
		Gui.sync(columns, split.columns, "id", createColumn, updateColumn)
		Gui.setVisible(columnsFrame, #columns.keys > 0)
		Gui.sync(lines, split.lines, "id", createLine, updateLine, 1)

		local r = QuaisView.roulette(snap)
		Gui.setVisible(roulette, r.visible)
		if r.visible then
			Gui.setText(cooldown, r.cooldown)
			Gui.setText(price, r.price)
			Gui.setEnabled(rollButton, r.canRoll)
			Gui.setText(autoButton, r.auto)
			Gui.setEnabled(autoButton, true, if r.autoRoll then Gui.colors.gold else nil)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisPanelController
