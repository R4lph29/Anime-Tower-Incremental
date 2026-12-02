--!strict
-- Small helpers that build the Quais interface in code, in the navy look of
-- the user's UI kit (every colour in Gui.colors): rounded outlined panels,
-- labels, buttons, closable windows with a title bar and a scrolling list,
-- and keyed lists
-- whose rows are created once and then only updated (a rebuilt button would
-- eat clicks at 5 Hz). No rule here: the controllers pass texts and states
-- that come from QuaisView. Not a controller (it lives outside Controllers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)

type Key = QuaisClientLogic.Key

export type Window = {
	frame: Frame,
	title: TextLabel,
	body: ScrollingFrame,
	isOpen: (self: Window) -> boolean,
	setOpen: (self: Window, open: boolean) -> (),
	toggle: (self: Window) -> (),
	onClose: (() -> ()) -> (),
}

-- A list of rows kept by key: `rows[key]` is whatever `create` returned, a
-- table whose `frame` is the row's instance (a GuiObject, or a world part).
export type KeyedList = {
	keys: { Key },
	rows: { [Key]: any },
}

local Gui = {}

-- Every colour of the Quais interface (the navy look of the user's UI kit).
Gui.colors = {
	panel = Color3.fromRGB(14, 32, 66), -- windows and panels
	titleBar = Color3.fromRGB(22, 46, 92), -- the band behind a window title
	row = Color3.fromRGB(24, 50, 96), -- a line or a column inside a panel
	stroke = Color3.fromRGB(78, 140, 230), -- the thin lighter outline of panels
	rowStroke = Color3.fromRGB(46, 86, 150), -- the outline of rows and columns
	outline = Color3.fromRGB(8, 14, 28), -- dark outline of buttons and big texts
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(170, 190, 220),
	level = Color3.fromRGB(120, 235, 90), -- "3/30" under a column name
	button = Color3.fromRGB(62, 190, 78), -- green: can be bought or clicked
	maxed = Color3.fromRGB(128, 132, 142), -- grey "AU MAXIMUM"
	disabled = Color3.fromRGB(58, 62, 74), -- dark grey: cannot be clicked
	close = Color3.fromRGB(215, 60, 60),
	alert = Color3.fromRGB(225, 40, 40),
	gold = Color3.fromRGB(240, 190, 50),
	bar = Color3.fromRGB(200, 50, 50),
	barBack = Color3.fromRGB(60, 30, 30),
	hudBar = Color3.fromRGB(18, 24, 40), -- the dark money bar, top right
	pill = Color3.fromRGB(70, 200, 80), -- the green "+10/s" pill
}

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local FONT_TITLE = Enum.Font.GothamBlack
Gui.FONT_TITLE = FONT_TITLE

local WINDOW_CORNER = 18
local TITLE_HEIGHT = 44

--- An instance of `className` with `props` set, parented last.
function Gui.make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Gui.corner(parent: Instance, radius: number?)
	Gui.make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

--- An outline around the object's border (not its text).
function Gui.stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return Gui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color or Gui.colors.stroke,
		Thickness = thickness or 1,
	}, parent)
end

--- A dark outline around the text of a label (the big white texts).
function Gui.textStroke(parent: Instance, thickness: number?): UIStroke
	return Gui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = Gui.colors.outline,
		Thickness = thickness or 1.5,
	}, parent)
end

--- Text scaled to its box, between `min` and `max` points: it shrinks
--- instead of being cut.
function Gui.scaleText(label: TextLabel | TextButton, max: number, min: number?)
	label.TextScaled = true
	Gui.make("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = min or 8 }, label)
end

function Gui.padding(parent: Instance, px: number)
	Gui.make("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	}, parent)
end

function Gui.listLayout(parent: Instance, gap: number?, horizontal: boolean?): UIListLayout
	return Gui.make("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 4),
		FillDirection = if horizontal
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical,
	}, parent)
end

--- Pixel minimum (and maximum) for a scale-sized object.
function Gui.sizeLimits(parent: Instance, min: Vector2, max: Vector2?)
	Gui.make("UISizeConstraint", {
		MinSize = min,
		MaxSize = max or Vector2.new(math.huge, math.huge),
	}, parent)
end

--- A text label, transparent, left aligned, wrapped.
function Gui.label(parent: Instance, props: { [string]: any }?): TextLabel
	local label = Gui.make("TextLabel", {
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 15,
		TextColor3 = Gui.colors.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
		Text = "",
		Size = UDim2.new(1, 0, 0, 20),
	}, parent)
	if props then
		for key, value in props do
			(label :: any)[key] = value
		end
	end
	return label
end

--- A text button that calls `onClick` only while it is enabled (Gui.setEnabled).
function Gui.button(
	parent: Instance,
	text: string,
	onClick: () -> (),
	props: { [string]: any }?
): TextButton
	local button: TextButton = Gui.make("TextButton", {
		BackgroundColor3 = Gui.colors.button,
		AutoButtonColor = true,
		Font = FONT_BOLD,
		TextSize = 15,
		TextColor3 = Gui.colors.text,
		TextWrapped = true,
		Text = text,
		Size = UDim2.new(0, 100, 0, 30),
		BorderSizePixel = 0,
	}, parent)
	Gui.corner(button, 8)
	Gui.stroke(button, Gui.colors.outline, 2)
	button:SetAttribute("Enabled", true)
	if props then
		for key, value in props do
			(button :: any)[key] = value
		end
	end
	button.Activated:Connect(function()
		if button:GetAttribute("Enabled") == true then
			onClick()
		end
	end)
	return button
end

-- The look last applied by setEnabled to each button (weak keys: a destroyed
-- button is forgotten). Compared instead of the properties, whose floats
-- (TextTransparency is a float32) never equal the Lua number written.
local appliedLook: { [TextButton]: { enabled: boolean, color: Color3?, disabledColor: Color3? } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

--- Greys out a button and stops its clicks (or the reverse). `color` is the
--- background while enabled (default green), `disabledColor` while disabled
--- (default dark grey). Writes the properties only when the state or a
--- colour asked for changed.
function Gui.setEnabled(
	button: TextButton,
	enabled: boolean,
	color: Color3?,
	disabledColor: Color3?
)
	if button:GetAttribute("Enabled") ~= enabled then
		button:SetAttribute("Enabled", enabled)
	end
	local applied = appliedLook[button]
	if
		applied
		and applied.enabled == enabled
		and applied.color == color
		and applied.disabledColor == disabledColor
	then
		return
	end
	appliedLook[button] = { enabled = enabled, color = color, disabledColor = disabledColor }
	button.BackgroundColor3 = if enabled
		then color or Gui.colors.button
		else disabledColor or Gui.colors.disabled
	button.AutoButtonColor = enabled
	button.TextTransparency = if enabled then 0 else 0.35
end

--- Sets a text only when it changed.
function Gui.setText(label: TextLabel | TextButton, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

function Gui.setVisible(object: GuiObject, visible: boolean)
	if object.Visible ~= visible then
		object.Visible = visible
	end
end

--- A window: a titled panel with a close button and a scrolling list body,
--- closed by default.
function Gui.window(
	root: Instance,
	name: string,
	title: string,
	layout: {
		size: UDim2,
		position: UDim2,
		anchor: Vector2,
		min: Vector2,
		max: Vector2?,
	}
): Window
	local frame: Frame = Gui.make("Frame", {
		Name = name,
		BackgroundColor3 = Gui.colors.panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = layout.size,
		Position = layout.position,
		AnchorPoint = layout.anchor,
		Visible = false,
	}, root)
	Gui.corner(frame, WINDOW_CORNER)
	Gui.stroke(frame, Gui.colors.stroke, 3)
	Gui.sizeLimits(frame, layout.min, layout.max)

	-- the title bar: a lighter band, rounded on top only (a filler squares
	-- its bottom corners), the title centred between two small diamonds
	local bar: Frame = Gui.make("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = Gui.colors.titleBar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, TITLE_HEIGHT),
	}, frame)
	Gui.corner(bar, WINDOW_CORNER)
	Gui.make("Frame", {
		Name = "Filler",
		BackgroundColor3 = Gui.colors.titleBar,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, WINDOW_CORNER),
	}, bar)
	Gui.make("Frame", {
		Name = "Line",
		BackgroundColor3 = Gui.colors.stroke,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2),
		ZIndex = 2,
	}, bar)

	local heading: Frame = Gui.make("Frame", {
		Name = "Heading",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, -100, 1, 0),
		ClipsDescendants = true,
		ZIndex = 2,
	}, bar)
	local headingLayout = Gui.listLayout(heading, 8, true)
	headingLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	headingLayout.VerticalAlignment = Enum.VerticalAlignment.Center

	local function diamond(order: number)
		local d: Frame = Gui.make("Frame", {
			Name = "Icon",
			LayoutOrder = order,
			BackgroundColor3 = Gui.colors.gold,
			BorderSizePixel = 0,
			Rotation = 45,
			Size = UDim2.new(0, 10, 0, 10),
			ZIndex = 2,
		}, heading)
		Gui.corner(d, 2)
		Gui.stroke(d, Gui.colors.outline, 1)
	end
	diamond(1)
	local titleLabel = Gui.label(heading, {
		Name = "Title",
		LayoutOrder = 2,
		Font = FONT_TITLE,
		TextSize = 19,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})
	Gui.textStroke(titleLabel, 1.5)
	diamond(3)

	local body: ScrollingFrame = Gui.make("ScrollingFrame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 10, 0, TITLE_HEIGHT + 8),
		Size = UDim2.new(1, -20, 1, -(TITLE_HEIGHT + 16)),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Gui.colors.stroke,
	}, frame)
	Gui.listLayout(body, 6)
	-- room for the 1 px outlines of the rows, which the scrolling frame clips
	Gui.padding(body, 3)

	local closeHandlers: { () -> () } = {}
	local window: Window
	window = {
		frame = frame,
		title = titleLabel,
		body = body,
		isOpen = function(_self: Window): boolean
			return frame.Visible
		end,
		setOpen = function(_self: Window, open: boolean)
			Gui.setVisible(frame, open)
		end,
		toggle = function(self: Window)
			self:setOpen(not frame.Visible)
		end,
		onClose = function(handler: () -> ())
			table.insert(closeHandlers, handler)
		end,
	}

	Gui.button(bar, QuaisText.ui.close, function()
		window:setOpen(false)
		for _, handler in closeHandlers do
			handler()
		end
	end, {
		Name = "Close",
		BackgroundColor3 = Gui.colors.close,
		Font = FONT_TITLE,
		TextSize = 18,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 32),
		ZIndex = 2,
	})

	return window
end

--- A row frame inside a list: full width, `height` pixels, navy with a thin
--- outline.
function Gui.row(parent: Instance, height: number): Frame
	local frame: Frame = Gui.make("Frame", {
		BackgroundColor3 = Gui.colors.row,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, height),
	}, parent)
	Gui.corner(frame, 10)
	Gui.stroke(frame, Gui.colors.rowStroke, 1)
	return frame
end

function Gui.keyedList(): KeyedList
	return { keys = {}, rows = {} }
end

-- Keys whose row failed to create, per list: warned once, not every sync
-- (weak keys: a dropped list is forgotten).
local failedRows: { [KeyedList]: { [Key]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

--- Brings a keyed list in line with `items`: rows of keys gone are destroyed,
--- new keys get a row from `create(item)`, every row is updated with
--- `update(row, item)`; layout orders follow `items` (offset by `orderBase`).
--- Rows whose key stays are never rebuilt.
function Gui.sync(
	list: KeyedList,
	items: { any },
	keyField: string,
	create: (item: any) -> any,
	update: (row: any, item: any) -> (),
	orderBase: number?
)
	local keys = QuaisClientLogic.keys(items, keyField)
	local diff = QuaisClientLogic.diff(list.keys, keys)
	for _, key in diff.removed do
		local row = list.rows[key]
		if row then
			row.frame:Destroy()
			list.rows[key] = nil
		end
	end
	local byKey: { [Key]: any } = {}
	for _, item in items do
		if type(item) == "table" then
			local key = item[keyField]
			if key ~= nil and byKey[key] == nil then
				byKey[key] = item
			end
		end
	end
	for _, key in diff.added do
		-- one broken row must not break the list: it is skipped (and tried
		-- again at the next sync, since its key is not kept)
		local ok, row = pcall(create, byKey[key])
		if ok then
			list.rows[key] = row
		else
			local warned = failedRows[list]
			if warned == nil then
				warned = {}
				failedRows[list] = warned
			end
			if not warned[key] then
				warned[key] = true
				warn(`[Quais] row {tostring(key)} could not be created: {row}`)
			end
		end
	end
	-- only the keys that have a row: list.keys and list.rows stay in step
	local kept: { Key } = {}
	for i, key in keys do
		local row = list.rows[key]
		if row then
			table.insert(kept, key)
			local order = (orderBase or 0) + i
			-- world parts (crates, attacks) are kept the same way, without order
			if row.frame:IsA("GuiObject") and row.frame.LayoutOrder ~= order then
				row.frame.LayoutOrder = order
			end
			update(row, byKey[key])
		end
	end
	list.keys = kept
end

return Gui
