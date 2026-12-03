--!strict
-- Les Quais, client: the room panel, drawn on the SIGN standing in the room
-- the player is in (the server's part Workspace.Quais.Signs.Sign_<room>, see
-- QuaisWorld.sign): one SurfaceGui `QuaisSign` in PlayerGui (a client GUI,
-- not under the part) whose Adornee is the sign of `snapshot.room`, on its
-- Front face, a fixed canvas of QuaisUi/SignLayout pixels. Enabled only while
-- the player stands in a room; entering another room moves it to that sign
-- (the rows stay: they are rebuilt only when their ids change). A sign cannot
-- be closed.
--
-- The board: the money bar (banknote, QuaisView.hud(snap).money and its
-- "+x/s" pill) and the room's title in a gold band at the top; below, the
-- purchasable rows (QuaisClientLogic.rowControl(row).button: the three
-- buttons of the registre and the caisses, the two of the titres) as columns
-- side by side: name, level "3/30", a big icon (QuaisUi/Icons: an uploaded
-- image, else a kit placeholder), the effect line and a wide button whose
-- text and look come from QuaisClientLogic.buyButton: "AU MAXIMUM" in grey,
-- the price in green while canBuy, "Pas assez" in grey. A click sends
-- Buy(id, level + 1) with the level of the snapshot shown at the click
-- (ignored while the same Buy is pending: QuaisController:Request).
-- Every other row (tree nodes, info rows) is a plain line under the
-- columns: label, detail, level and price, its state; never a button (tree
-- nodes are bought by walking onto their tile). In the titres, the roulette
-- block: "Lancer" (RollTitle), the auto-roll toggle (SetAutoRoll) and the
-- cooldown, from QuaisView.roulette.
--
-- While the room's sign part is not there (not replicated yet, streamed
-- out), it is waited for in a spawned task (at most SIGN_TIMEOUT seconds);
-- if it is still missing, the same board is shown on the screen, bottom
-- right, scaled down (QuaisHUD.RoomPanel), until the part shows up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Icons = require(script.Parent.Parent.QuaisUi.Icons)
local Kit = require(script.Parent.Parent.QuaisUi.Kit)
local SignLayout = require(script.Parent.Parent.QuaisUi.SignLayout)

local T = QuaisText.ui
local S = SignLayout
local MIN = S.minText
local SIGN_TIMEOUT = 10 -- seconds, the wait for a room's sign part

local QuaisPanelController = Knit.CreateController({
	Name = "QuaisPanelController",
})

-- The room's sign part, if it is there now (never yields).
local function findSign(room: string): BasePart?
	local folder = Workspace:FindFirstChild("Quais")
	local signs = if folder then folder:FindFirstChild("Signs") else nil
	local part = if signs then signs:FindFirstChild(`Sign_{room}`) else nil
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

function QuaisPanelController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local player = Players.LocalPlayer
	local playerGui: Instance = player:FindFirstChildOfClass("PlayerGui")
		or quais.Root.Parent :: Instance

	local function buy(id: string)
		local level = QuaisClientLogic.expectedLevel(quais:GetSnapshot(), id)
		if level then
			quais:Request(`Buy:{id}`, nil, "Buy", id, level)
		end
	end

	-- "MAX": the server buys as many levels as the money pays for
	local function buyMax(id: string)
		quais:Request(`BuyMax:{id}`, nil, "BuyMax", id)
	end

	-- The sign's SurfaceGui and the screen fallback --------------------------------

	local old = playerGui:FindFirstChild("QuaisSign")
	if old then
		old:Destroy()
	end
	local surface: SurfaceGui = trove:Add(Gui.make("SurfaceGui", {
		Name = "QuaisSign",
		Enabled = false,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(S.canvas.x, S.canvas.y),
		LightInfluence = 0,
		AlwaysOnTop = false,
		MaxDistance = S.maxDistance,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui))

	local screen: Frame = Gui.make("Frame", {
		Name = "RoomPanel",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -70),
		Size = UDim2.fromOffset(S.canvas.x, S.canvas.y),
		Visible = false,
	}, quais.Root)
	Gui.make("UIScale", { Scale = S.screenScale }, screen)

	-- The board ------------------------------------------------------------------

	local board: Frame = Gui.make("Frame", {
		Name = "Board",
		BackgroundColor3 = Gui.colors.body,
		BackgroundTransparency = S.boardTransparency,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(S.canvas.x, S.canvas.y),
	}, surface)
	Gui.corner(board, S.corner)
	Gui.stroke(board, Gui.colors.edge, 3)

	-- the header row: the money bar on the left (its pill on its top edge),
	-- the gold title band on the rest of the width, level with the bar
	local h = S.header
	local barHeight = h.height - h.pillHeight / 2
	local money = Gui.moneyBar(board, barHeight, h.pillHeight, h.amountText, h.pillText, {
		Position = UDim2.fromOffset(S.pad, h.top),
		Size = UDim2.fromOffset(h.moneyWidth, h.height),
	}, MIN, h.icon)

	local titleLeft = S.pad + h.moneyWidth + h.titleGap
	local band = Gui.headerBand(board, {
		Position = UDim2.fromOffset(titleLeft, h.top + h.pillHeight / 2),
		Size = UDim2.fromOffset(S.canvas.x - S.pad - titleLeft, barHeight),
	}, 16, false)
	Gui.stroke(band, Gui.colors.edge, 2)
	local heading: Frame = Gui.make("Frame", {
		Name = "Heading",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
	}, band)
	local headingLayout = Gui.listLayout(heading, 12, true)
	headingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	headingLayout.VerticalAlignment = Enum.VerticalAlignment.Center

	-- the banknote slots (money bar, both sides of the title): a plain square
	-- until the kit's clone (its sprite rect kept) can replace it
	local banknoteSlots: { Frame } = { money.iconSlot }
	local function banknote(order: number)
		local slot: Frame = Gui.make("Frame", {
			Name = "Icon",
			LayoutOrder = order,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(h.titleIcon, h.titleIcon),
		}, heading)
		if Gui.MONEY_ASSET then
			Gui.moneyNote(slot)
		else
			Gui.iconFallback(slot)
			table.insert(banknoteSlots, slot)
		end
	end
	banknote(1)
	local title = Gui.headerTitle(heading, {
		LayoutOrder = 2,
		TextSize = h.titleText,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
	})
	banknote(3)
	local banknotesDone = false
	local function kitBanknotes()
		if banknotesDone then
			return
		end
		local all = true
		for _, slot in banknoteSlots do
			if not Gui.kitBanknote(slot, trove) then
				all = false
			end
		end
		banknotesDone = all
	end

	local body: ScrollingFrame = Gui.make("ScrollingFrame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(S.pad, S.body.top),
		Size = UDim2.fromOffset(S.canvas.x - 2 * S.pad, S.canvas.y - S.body.top - S.pad),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = S.body.scrollBar,
		ScrollBarImageColor3 = Gui.colors.gold,
	}, board)
	Gui.listLayout(body, S.body.gap)
	Gui.padding(body, S.body.inset)

	-- the width of a full row of the body: clear of the scroll bar
	local rowWidth = UDim.new(1, -S.body.scrollBar)

	-- Columns: the purchasable buttons ----------------------------------------------

	local c = S.column
	-- the columns' layout now: full alone on the board, compact over lines
	local spec: any = c.full
	local columnsFrame: Frame = Gui.make("Frame", {
		Name = "Columns",
		LayoutOrder = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(rowWidth.Scale, rowWidth.Offset, 0, spec.height),
		Visible = false,
	}, body)
	local columnsLayout = Gui.listLayout(columnsFrame, c.gap, true)
	columnsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	local columns = Gui.keyedList()

	-- the uploaded image for `id`, else the kit's icon when the kit exists,
	-- else a plain square
	local function fillIcon(column: any, id: string)
		local entry = Icons[id]
		local icon: GuiObject? = nil
		column.iconIsFallback = false
		if entry and entry.assetId then
			icon = Gui.make("ImageLabel", {
				BackgroundTransparency = 1,
				Image = `rbxassetid://{entry.assetId}`,
				ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
			})
		elseif entry and entry.pending then
			-- its own icon is not uploaded yet: the old kit sprite does not fit,
			-- so the slot stays empty
			for _, child in column.iconSlot:GetChildren() do
				child:Destroy()
			end
			return
		elseif entry then
			local ok, made = pcall(Kit.icon, entry.source)
			if ok and made then
				icon = made
			end
		end
		if icon == nil then
			column.iconIsFallback = true
			local rgb = if entry then entry.fallback else { 120, 130, 150 }
			local square: Frame = Gui.make("Frame", {
				BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
			})
			Gui.corner(square, 16)
			Gui.stroke(square, Gui.colors.edge, 3)
			icon = square
		end
		for _, child in column.iconSlot:GetChildren() do
			child:Destroy()
		end
		(icon :: GuiObject).Parent = column.iconSlot
	end

	-- the largest size of a scaled text (its UITextSizeConstraint)
	local function textMax(object: TextLabel | TextButton, max: number)
		local constraint = Gui.textOf(object):FindFirstChildOfClass("UITextSizeConstraint")
		if constraint and constraint.MaxTextSize ~= max then
			constraint.MaxTextSize = max
		end
	end

	-- places the pieces of a column for the layout `layout` (full or compact)
	local function layoutColumn(column: any, layout: any)
		column.frame.Size = UDim2.fromOffset(c.width, layout.height)
		column.name.Position = UDim2.new(0, 0, 0, layout.name.y)
		column.name.Size = UDim2.new(1, 0, 0, layout.name.height)
		textMax(column.name, layout.name.text)
		column.level.Position = UDim2.new(0, 0, 0, layout.level.y)
		column.level.Size = UDim2.new(1, 0, 0, layout.level.height)
		textMax(column.level, layout.level.text)
		column.iconSlot.Position = UDim2.new(0.5, 0, 0, layout.icon.y)
		column.iconSlot.Size = UDim2.fromOffset(layout.icon.size, layout.icon.size)
		column.detail.Position = UDim2.new(0, 0, 0, layout.effect.y)
		column.detail.Size = UDim2.new(1, 0, 0, layout.effect.height)
		textMax(column.detail, layout.effect.text)
		column.button.Size = UDim2.new(0.5, -4, 0, layout.button.height)
		textMax(column.button, layout.button.text)
		column.maxButton.Size = UDim2.new(0.5, 0, 0, layout.button.height)
		textMax(column.maxButton, layout.button.text)
		-- a full column carries its price above the buttons
		column.isFull = layout.price ~= nil
		column.price.Visible = column.isFull
		if layout.price then
			column.price.Position = UDim2.new(0, 0, 0, layout.price.y)
			column.price.Size = UDim2.new(1, 0, 0, layout.price.height)
			textMax(column.price, layout.price.text)
		end
	end

	local function createColumn(item: QuaisView.Row): any
		local frame: Frame = Gui.make("Frame", {
			Name = item.id,
			BackgroundColor3 = Gui.colors.row,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
		}, columnsFrame)
		Gui.corner(frame, 14)
		Gui.stroke(frame, Gui.colors.rowStroke, 2)
		Gui.padding(frame, c.padding)

		local name = Gui.label(frame, {
			Name = "Name",
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Gui.scaleText(name, spec.name.text, MIN)
		local level = Gui.label(frame, {
			Name = "Level",
			TextColor3 = Gui.colors.level,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Gui.scaleText(level, spec.level.text, MIN)
		local iconSlot: Frame = Gui.make("Frame", {
			Name = "Icon",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0),
		}, frame)
		local detail = Gui.label(frame, {
			Name = "Effect",
			FontFace = Gui.fontBold,
			TextColor3 = Gui.colors.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
		})
		Gui.textStroke(detail, Gui.TEXT_STROKE, Gui.themes.gray.textOutline)
		Gui.scaleText(detail, spec.effect.text, MIN)
		local id = item.id
		local button = Gui.button(frame, "", function()
			buy(id)
		end, {
			Name = "Buy",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
		})
		Gui.scaleText(button, spec.button.text, MIN)
		local maxButton = Gui.button(frame, "", function()
			buyMax(id)
		end, {
			Name = "BuyMax",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
		})
		Gui.scaleText(maxButton, spec.button.text, MIN)
		-- the price, written above the buttons of a full column
		local priceLine = Gui.label(frame, {
			Name = "Price",
			FontFace = Gui.font,
			TextColor3 = Gui.colors.pill,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
		})
		Gui.textStroke(priceLine, Gui.TEXT_STROKE, Gui.themes.gray.textOutline)
		Gui.scaleText(priceLine, (spec.price or { text = 26 }).text, MIN)
		local column = {
			frame = frame,
			name = name,
			level = level,
			iconSlot = iconSlot,
			iconIsFallback = true,
			detail = detail,
			price = priceLine,
			isFull = false,
			button = button,
			maxButton = maxButton,
		}
		layoutColumn(column, spec)
		fillIcon(column, id)
		return column
	end

	local function updateColumn(column: any, item: QuaisView.Row)
		Gui.setText(column.name, item.label)
		Gui.setText(column.level, item.level or "")
		Gui.setText(column.detail, item.effect or "")
		local look = QuaisClientLogic.buyButton(item)
		local theme: Gui.ThemeName = if look.colorKey == "button" then "cash" else "gray"
		-- a full column: the price is above, the button says "Acheter"
		local text = look.text
		if column.isFull and item.state ~= "maxed" then
			text = QuaisText.ui.buy
		end
		Gui.setText(column.button, text)
		Gui.setEnabled(column.button, look.enabled, theme, theme)
		if column.isFull then
			Gui.setText(
				column.price,
				if item.state == "maxed" then "" else QuaisClientLogic.priceText(item)
			)
		end
		local maxLook = QuaisClientLogic.maximumButton(item)
		local maxTheme: Gui.ThemeName = if maxLook.colorKey == "button" then "gold" else "gray"
		Gui.setText(column.maxButton, maxLook.text)
		Gui.setEnabled(column.maxButton, maxLook.enabled, maxTheme, maxTheme)
		-- the kit showed up after the column was made: borrow its icon now
		if column.iconIsFallback then
			local entry = Icons[item.id]
			if entry and Kit.iconSource(entry.source) ~= nil then
				fillIcon(column, item.id)
			end
		end
	end

	-- Lines: every other row ------------------------------------------------------------

	local l = S.line
	local lines = Gui.keyedList()

	local function createLine(_item: QuaisView.Row): any
		local frame = Gui.row(body, l.height)
		frame.Size = UDim2.new(rowWidth.Scale, rowWidth.Offset, 0, l.height)
		Gui.padding(frame, l.padding)
		local label = Gui.label(frame, {
			TextSize = l.label.text,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(l.leftShare, 0, 0, l.label.height),
		})
		local detail = Gui.label(frame, {
			FontFace = Gui.fontBold,
			TextSize = l.detail.text,
			TextColor3 = Gui.colors.muted,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.new(0, 0, 0, l.label.height),
			Size = UDim2.new(l.leftShare, 0, 0, l.detail.height),
		})
		local info = Gui.label(frame, {
			TextSize = l.info.text,
			TextColor3 = Gui.colors.price,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(1 - l.leftShare, -6, 0, l.info.height),
		})
		local state = Gui.label(frame, {
			TextSize = l.state.text,
			TextColor3 = Gui.colors.muted,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.new(1 - l.leftShare, -6, 0, l.state.height),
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

	local r = S.roulette
	local roulette: Frame = Gui.make("Frame", {
		Name = "Roulette",
		LayoutOrder = 10000,
		BackgroundColor3 = Gui.colors.row,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Size = UDim2.new(rowWidth.Scale, rowWidth.Offset, 0, r.height),
		Visible = false,
	}, body)
	Gui.corner(roulette, 14)
	Gui.stroke(roulette, Gui.colors.rowStroke, 2)
	Gui.padding(roulette, r.padding)
	local cooldown = Gui.label(roulette, {
		TextSize = r.row.text,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(0.6, 0, 0, r.row.height),
	})
	local price = Gui.label(roulette, {
		TextSize = r.row.text,
		TextColor3 = Gui.colors.price,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.4, 0, 0, r.row.height),
	})
	local rollButton = Gui.button(roulette, T.roll, function()
		Knit.GetController("QuaisReelController"):Roll()
	end, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(0.4, -6, 0, r.button.height),
	})
	Gui.scaleText(rollButton, r.button.text, MIN)
	local autoButton = Gui.button(roulette, "", function()
		local view = QuaisView.roulette(quais:GetSnapshot())
		quais:Request("SetAutoRoll", nil, "SetAutoRoll", not view.autoRoll)
	end, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0.6, -6, 0, r.button.height),
	})
	Gui.scaleText(autoButton, r.button.text, MIN)

	-- Where the board is drawn ---------------------------------------------------------

	local waiting: { [string]: boolean } = {} -- rooms whose sign is being waited for
	local missing: { [string]: boolean } = {} -- rooms whose wait ran out
	local currentRoom: string? = nil
	local place: (room: string?) -> ()

	local function setParent(object: Instance, parent: Instance)
		if object.Parent ~= parent then
			object.Parent = parent
		end
	end

	-- waits (bounded, in a spawned task) for the sign part of `room`, then
	-- places the board again
	local function waitSign(room: string)
		if waiting[room] then
			return
		end
		waiting[room] = true
		trove:Add(task.spawn(function()
			local deadline = os.clock() + SIGN_TIMEOUT
			local node: Instance? = Workspace
			for _, name in { "Quais", "Signs", `Sign_{room}` } do
				if node == nil then
					break
				end
				local current: Instance = node
				local child = current:FindFirstChild(name)
				local left = deadline - os.clock()
				if child == nil and left > 0 then
					child = current:WaitForChild(name, left)
				end
				node = child
			end
			waiting[room] = nil
			if findSign(room) == nil then
				missing[room] = true
				warn(`[Quais] the sign of {room} is missing: the room panel is on the screen`)
			end
			place(currentRoom)
		end))
	end

	place = function(room: string?)
		currentRoom = room
		if room == nil then
			if surface.Enabled then
				surface.Enabled = false
			end
			Gui.setVisible(screen, false)
			return
		end
		local part = findSign(room)
		if part then
			missing[room] = nil
			if surface.Adornee ~= part then
				surface.Adornee = part
			end
			setParent(board, surface)
			if not surface.Enabled then
				surface.Enabled = true
			end
			Gui.setVisible(screen, false)
		else
			if surface.Enabled then
				surface.Enabled = false
			end
			if missing[room] then
				setParent(board, screen)
				Gui.setVisible(screen, true)
			else
				Gui.setVisible(screen, false)
				waitSign(room)
			end
		end
	end

	-- Render ---------------------------------------------------------------------

	local function render(snap: any)
		local hud = QuaisView.hud(snap)
		local room: string? = nil
		if hud.room ~= nil and type(snap) == "table" and type(snap.room) == "string" then
			room = snap.room
		end
		-- the Smugglers' Den has its loot board (QuaisChestsController) and the
		-- boss room its fight window (QuaisBossController): no sign here. A room
		-- whose panel has nothing to show but its name gets no sign either.
		if room == "den" or room == "boss" then
			room = nil
		end
		if room ~= nil and #QuaisView.panel(snap).rows == 0 then
			room = nil
		end
		place(room)
		if room == nil then
			return
		end

		kitBanknotes()
		Gui.setMoney(money, hud.money)
		Gui.setText(money.perSecond, hud.moneyPerSecond)

		local panel = QuaisView.panel(snap)
		Gui.setText(title, panel.title)
		local split = QuaisClientLogic.splitRows(panel.rows)
		local view = QuaisView.roulette(snap)

		-- the columns fill the body alone, or leave room for what follows
		local wanted = if #split.lines > 0 or view.visible then c.compact else c.full
		if wanted ~= spec then
			spec = wanted
			columnsFrame.Size = UDim2.new(rowWidth.Scale, rowWidth.Offset, 0, spec.height)
			for _, column in columns.rows do
				layoutColumn(column, spec)
			end
		end
		Gui.sync(columns, split.columns, "id", createColumn, updateColumn)
		Gui.setVisible(columnsFrame, #columns.keys > 0)
		Gui.sync(lines, split.lines, "id", createLine, updateLine, 1)

		Gui.setVisible(roulette, view.visible)
		if view.visible then
			Gui.setText(cooldown, view.cooldown)
			Gui.setText(price, view.price)
			Gui.setEnabled(rollButton, view.canRoll)
			Gui.setText(autoButton, view.auto)
			Gui.setEnabled(autoButton, true, if view.autoRoll then "gold" else "cash")
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisPanelController
