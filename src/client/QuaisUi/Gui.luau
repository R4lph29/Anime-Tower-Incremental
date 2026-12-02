--!strict
-- Small helpers that build the plain Quais interface in code: flat panels,
-- labels, buttons, closable windows with a scrolling list, and keyed lists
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

Gui.colors = {
	panel = Color3.fromRGB(28, 30, 36),
	row = Color3.fromRGB(44, 47, 56),
	text = Color3.fromRGB(240, 240, 240),
	muted = Color3.fromRGB(170, 172, 180),
	button = Color3.fromRGB(46, 140, 80),
	disabled = Color3.fromRGB(80, 82, 90),
	close = Color3.fromRGB(150, 60, 60),
	alert = Color3.fromRGB(225, 40, 40),
	gold = Color3.fromRGB(230, 185, 40),
	bar = Color3.fromRGB(200, 50, 50),
	barBack = Color3.fromRGB(60, 30, 30),
}

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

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
	Gui.corner(button)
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
local appliedLook: { [TextButton]: { enabled: boolean, color: Color3? } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

--- Greys out a button and stops its clicks (or the reverse). Writes the
--- properties only when the state or the colour asked for changed.
function Gui.setEnabled(button: TextButton, enabled: boolean, color: Color3?)
	if button:GetAttribute("Enabled") ~= enabled then
		button:SetAttribute("Enabled", enabled)
	end
	local applied = appliedLook[button]
	if applied and applied.enabled == enabled and applied.color == color then
		return
	end
	appliedLook[button] = { enabled = enabled, color = color }
	button.BackgroundColor3 = if enabled then color or Gui.colors.button else Gui.colors.disabled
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
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Size = layout.size,
		Position = layout.position,
		AnchorPoint = layout.anchor,
		Visible = false,
	}, root)
	Gui.corner(frame, 8)
	Gui.sizeLimits(frame, layout.min, layout.max)

	local titleLabel = Gui.label(frame, {
		Name = "Title",
		Font = FONT_BOLD,
		TextSize = 18,
		Text = title,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -56, 0, 28),
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local body: ScrollingFrame = Gui.make("ScrollingFrame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 8, 0, 40),
		Size = UDim2.new(1, -16, 1, -48),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
	}, frame)
	Gui.listLayout(body, 6)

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

	Gui.button(frame, QuaisText.ui.close, function()
		window:setOpen(false)
		for _, handler in closeHandlers do
			handler()
		end
	end, {
		Name = "Close",
		BackgroundColor3 = Gui.colors.close,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.new(0, 32, 0, 28),
	})

	return window
end

--- A row frame inside a list: full width, `height` pixels.
function Gui.row(parent: Instance, height: number): Frame
	local frame: Frame = Gui.make("Frame", {
		BackgroundColor3 = Gui.colors.row,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, height),
	}, parent)
	Gui.corner(frame)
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
