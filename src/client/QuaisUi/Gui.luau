--!strict
-- Small helpers that build the Quais interface in code, in the look of the
-- user's UI kit ("Stud UI Clean": every font in Gui.font*, every colour in
-- Gui.colors, every button look in Gui.themes): dark glass windows with a
-- gold title bar, outlined heavy texts, square glossy buttons with a lip,
-- closable windows with a scrolling list, the money bar, and keyed lists
-- whose rows are created once and then only updated (a rebuilt button would
-- eat clicks at 5 Hz). No rule here: the controllers pass texts and states
-- that come from QuaisView. Not a controller (it lives outside Controllers).
--
-- An object carries at most one UIStroke: a text gets its outline from a
-- Contextual stroke on itself (Gui.textStroke), and a text object that also
-- needs a border gets it from a transparent child frame (Gui.outline).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Kit = require(script.Parent.Kit)
local Motion = require(script.Parent.Motion)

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

-- The look of a button: its face gradient (keys at 0..1), its lip (the
-- darker strip at its foot, top to bottom), border, text and text outline.
export type Theme = {
	face: { { number | Color3 } },
	lip: { Color3 },
	border: Color3,
	text: Color3,
	textOutline: Color3,
	textThickness: number?, -- the text outline, default Gui.TEXT_STROKE
}
export type ThemeName = "cash" | "gray" | "red" | "gold" | "glass"

-- The money bar (HUD and sign): the block holds the bar and the pill.
export type MoneyBar = {
	block: Frame,
	body: Frame, -- the bar, its note and its pill: what a money proc scales
	bar: Frame,
	iconSlot: Frame,
	amount: TextLabel,
	perSecond: TextLabel,
}

local Gui = {}

-- Fonts of the kit, measured on its labels. Never Enum.Font.
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local GOTHAM_SSM = "rbxasset://fonts/families/GothamSSm.json"
Gui.font = Font.new(MONTSERRAT, Enum.FontWeight.Heavy) -- titles, names, prices, levels, buttons
Gui.fontBold = Font.new(MONTSERRAT, Enum.FontWeight.Bold) -- descriptions only
Gui.fontHud = Font.new(GOTHAM_SSM, Enum.FontWeight.Heavy) -- HUD lines and menu labels

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Every colour of the Quais interface.
Gui.colors = {
	body = rgb(12, 20, 26), -- #0C141A, the dark glass of windows and the sign
	row = rgb(26, 38, 48), -- a line or a column inside a panel, lighter glass
	rowStroke = rgb(44, 60, 74), -- the thin outline of rows and columns
	edge = rgb(5, 8, 12), -- the thin dark outline of windows and the sign
	textOutline = rgb(12, 20, 26), -- #0C141A, outline of texts on the glass
	headerOutline = rgb(10, 22, 40), -- #0A1628, outline of texts on gold
	moneyOutline = rgb(15, 51, 0), -- #0F3300, outline of the money and the pill
	text = rgb(255, 255, 255),
	price = rgb(255, 255, 255),
	muted = rgb(184, 196, 208), -- descriptions, hints
	disabledText = rgb(226, 230, 236), -- #E2E6EC
	level = rgb(255, 210, 63), -- #FFD23F, "3/30" under a column name
	gold = rgb(255, 210, 63),
	alert = rgb(245, 15, 34), -- the red "!"
	bar = rgb(245, 15, 34), -- boss hp
	barBack = rgb(40, 16, 20),
	pill = rgb(96, 232, 122), -- #60E87A, the "+10/s" pill
	moneyBar = { rgb(150, 240, 72), rgb(84, 208, 52), rgb(40, 160, 44) }, -- green bar, top to bottom
	moneyLip = rgb(22, 104, 30), -- the darker strip at the money bar's foot
	header = { rgb(255, 222, 80), rgb(255, 170, 30), rgb(245, 120, 10) }, -- gold bar, top to bottom
}

Gui.GLASS = 0.04 -- BackgroundTransparency of the dark body of windows: readable over the world
--- The game's money note: the banknote with the user's logo (rule 69,
--- ui/icons/raw/billet.png, uploaded 2026-12-04; was 94650007796151, the
--- note of the user's icon pack).
Gui.MONEY_ASSET = 102342598217268 :: number?
Gui.TEXT_STROKE = 2.4 -- thickness of the outline of every text
Gui.LIP = 4 -- pixels, the lip at a button's foot

Gui.themes = {
	-- green: money and confirm
	cash = {
		face = {
			{ 0, rgb(238, 251, 58) },
			{ 0.35, rgb(198, 251, 32) },
			{ 0.7, rgb(146, 247, 22) },
			{ 1, rgb(98, 236, 18) },
		},
		lip = { rgb(63, 164, 10), rgb(28, 98, 6) },
		border = rgb(43, 52, 0),
		-- white outlined dark green, as the reference board: dark #14170D on
		-- the lime face read badly from a distance (Studio, Task 19 round 1)
		text = rgb(255, 255, 255),
		textOutline = rgb(26, 36, 2), -- #1A2402
		textThickness = 3,
	},
	-- "AU MAXIMUM", not affordable, disabled
	gray = {
		face = { { 0, rgb(64, 72, 84) }, { 1, rgb(30, 35, 42) } },
		lip = { rgb(26, 30, 36), rgb(16, 18, 22) },
		border = rgb(12, 14, 18),
		text = rgb(150, 158, 170),
		textOutline = rgb(12, 14, 18),
	},
	-- close X, hit, unequip
	red = {
		face = { { 0, rgb(249, 106, 172) }, { 1, rgb(245, 15, 34) } },
		lip = { rgb(179, 10, 58), rgb(122, 6, 20) },
		border = rgb(20, 6, 10),
		text = rgb(255, 255, 255),
		textOutline = rgb(20, 6, 10),
	},
	-- a toggle that is on (auto roll)
	gold = {
		face = { { 0, rgb(255, 222, 80) }, { 0.5, rgb(255, 170, 30) }, { 1, rgb(245, 120, 10) } },
		lip = { rgb(192, 90, 8), rgb(126, 58, 4) },
		border = rgb(10, 22, 40),
		text = rgb(255, 255, 255),
		textOutline = rgb(10, 22, 40),
	},
	-- a row that is a button (teleport entries): dark glass
	glass = {
		face = { { 0, rgb(34, 48, 60) }, { 1, rgb(20, 30, 38) } },
		lip = { rgb(10, 16, 22), rgb(5, 8, 12) },
		border = rgb(5, 8, 12),
		text = rgb(255, 255, 255),
		textOutline = rgb(12, 20, 26),
	},
} :: { [ThemeName]: Theme }

local BUTTON_GRADIENT_ROTATION = 28
local BUTTON_RADIUS = 12 -- pixels, the rounded corners of every button
local WINDOW_CORNER = 22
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

--- A colour gradient of `keys` ({ position 0..1, Color3 }, or plain Color3s
--- spread evenly).
function Gui.sequence(keys: { any }): ColorSequence
	local points = {}
	for i, key in keys do
		if typeof(key) == "Color3" then
			local t = if #keys > 1 then (i - 1) / (#keys - 1) else 0
			table.insert(points, ColorSequenceKeypoint.new(t, key))
		else
			table.insert(points, ColorSequenceKeypoint.new(key[1], key[2]))
		end
	end
	if #points == 1 then
		table.insert(points, ColorSequenceKeypoint.new(1, points[1].Value))
	end
	return ColorSequence.new(points)
end

--- A gradient on `parent` (its background, and its text if it has one);
--- `rotation` 90 runs top to bottom.
function Gui.gradient(parent: Instance, keys: { any }, rotation: number?): UIGradient
	return Gui.make("UIGradient", {
		Color = Gui.sequence(keys),
		Rotation = rotation or 90,
	}, parent)
end

--- An outline around the object's border (not its text). For objects
--- without text only: a text object uses Gui.outline.
function Gui.stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return Gui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Color = color or Gui.colors.edge,
		Thickness = thickness or 1,
	}, parent)
end

--- A border for a text object, which keeps its own UIStroke for its text:
--- a transparent child frame filling it, with a Border stroke (and the same
--- corner radius, if any). It takes no input: clicks reach the object.
function Gui.outline(
	parent: GuiObject,
	color: Color3?,
	thickness: number?,
	radius: number?
): (Frame, UIStroke)
	local frame: Frame = Gui.make("Frame", {
		Name = "Outline",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		Size = UDim2.fromScale(1, 1),
	}, parent)
	if radius then
		Gui.corner(frame, radius)
	end
	return frame, Gui.stroke(frame, color, thickness)
end

--- The outline of a text (Contextual stroke, round joins): set on the
--- object's stroke "TextStroke", made if missing.
function Gui.textStroke(parent: Instance, thickness: number?, color: Color3?): UIStroke
	local stroke: any = parent:FindFirstChild("TextStroke")
	if stroke == nil or not stroke:IsA("UIStroke") then
		stroke = Gui.make("UIStroke", {
			Name = "TextStroke",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			LineJoinMode = Enum.LineJoinMode.Round,
		}, parent)
	end
	stroke.Color = color or Gui.colors.textOutline
	stroke.Thickness = thickness or Gui.TEXT_STROKE
	return stroke
end

--- Text scaled to its box, between `min` and `max` points: it shrinks
--- instead of being cut (a button's: its Label's).
function Gui.scaleText(object: TextLabel | TextButton, max: number, min: number?)
	local label = Gui.textOf(object)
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

--- A text label, transparent, left aligned, wrapped, in the kit's heavy
--- font with a dark outline (Gui.textStroke to change it).
function Gui.label(parent: Instance, props: { [string]: any }?): TextLabel
	local label = Gui.make("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Gui.font,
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
	Gui.textStroke(label)
	return label
end

-- The pieces of each button that a theme recolours (weak keys). A button's
-- text is its child TextLabel `Label`: a UIGradient on a text object tints
-- its text too, so the face gradient sits on the button's background while
-- the text lives in a child that the gradient does not reach.
type ButtonParts = {
	face: UIGradient,
	lip: UIGradient,
	border: UIStroke,
	label: TextLabel,
	textStroke: UIStroke,
}
local buttonParts: { [GuiObject]: ButtonParts } = setmetatable({}, { __mode = "k" }) :: any

local function applyTheme(button: TextButton, theme: Theme)
	local parts = buttonParts[button]
	if parts == nil then
		return
	end
	parts.face.Color = Gui.sequence(theme.face)
	parts.lip.Color = Gui.sequence(theme.lip)
	parts.border.Color = theme.border
	parts.textStroke.Color = theme.textOutline
	parts.textStroke.Thickness = theme.textThickness or Gui.TEXT_STROKE
	parts.label.TextColor3 = theme.text
end

--- The object that shows the text of `object`: a button's `Label`, else
--- the object itself.
function Gui.textOf(object: TextLabel | TextButton): TextLabel | TextButton
	local parts = buttonParts[object :: any]
	return if parts then parts.label else object
end

-- the properties of a button that belong to its text label
local function isTextProp(key: string): boolean
	return string.sub(key, 1, 4) == "Text" or key == "FontFace" or key == "RichText"
end

--- A square glossy button (face gradient, lip, border, outlined text) that
--- calls `onClick` only while it is enabled (Gui.setEnabled). `theme`
--- defaults to "cash" (green). Text properties in `props` (Text*, FontFace)
--- go to its `Label`; Gui.setText and Gui.scaleText reach it too.
function Gui.button(
	parent: Instance,
	text: string,
	onClick: () -> (),
	props: { [string]: any }?,
	theme: ThemeName?
): TextButton
	local look = Gui.themes[theme or "cash"]
	local button: TextButton = Gui.make("TextButton", {
		BackgroundColor3 = Color3.new(1, 1, 1), -- the face gradient gives the colour
		AutoButtonColor = true,
		Text = "",
		Size = UDim2.new(0, 100, 0, 30),
		BorderSizePixel = 0,
	}, parent)
	Gui.corner(button, BUTTON_RADIUS)
	local face = Gui.gradient(button, look.face, BUTTON_GRADIENT_ROTATION)
	face.Name = "Face"
	local lipFrame: Frame = Gui.make("Frame", {
		Name = "Lip",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Active = false,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, Gui.LIP),
		ZIndex = 1,
	}, button)
	Gui.corner(lipFrame, BUTTON_RADIUS)
	local lip = Gui.gradient(lipFrame, look.lip, 90)
	local outline, border = Gui.outline(button, look.border, 2, BUTTON_RADIUS)
	outline.ZIndex = 1
	local label = Gui.label(button, {
		Name = "Label",
		Active = false,
		FontFace = Gui.font,
		TextSize = 15,
		TextColor3 = look.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text,
		-- above the lip
		Size = UDim2.new(1, -6, 1, -Gui.LIP),
		Position = UDim2.new(0, 3, 0, 0),
		ZIndex = 2,
	})
	local textStroke =
		Gui.textStroke(label, look.textThickness or Gui.TEXT_STROKE, look.textOutline)
	buttonParts[button] = {
		face = face,
		lip = lip,
		border = border,
		label = label,
		textStroke = textStroke,
	}
	button:SetAttribute("Enabled", true)
	if props then
		for key, value in props do
			if isTextProp(key) then
				(label :: any)[key] = value
			else
				(button :: any)[key] = value
			end
		end
	end
	button.Activated:Connect(function()
		if button:GetAttribute("Enabled") == true then
			onClick()
		end
	end)
	Motion.bindButton(button, 1.04)
	return button
end

-- The look last applied by setEnabled to each button (weak keys: a destroyed
-- button is forgotten): the properties are written only on a change.
local appliedLook: { [TextButton]: { enabled: boolean, theme: ThemeName? } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

--- Greys out a button and stops its clicks (or the reverse). `theme` is its
--- look while enabled (default "cash"), `disabledTheme` while disabled
--- (default "gray"). Writes the properties only when something changed.
function Gui.setEnabled(
	button: TextButton,
	enabled: boolean,
	theme: ThemeName?,
	disabledTheme: ThemeName?
)
	if button:GetAttribute("Enabled") ~= enabled then
		button:SetAttribute("Enabled", enabled)
	end
	local name: ThemeName = if enabled then theme or "cash" else disabledTheme or "gray"
	local applied = appliedLook[button]
	if applied and applied.enabled == enabled and applied.theme == name then
		return
	end
	appliedLook[button] = { enabled = enabled, theme = name }
	applyTheme(button, Gui.themes[name])
	button.AutoButtonColor = enabled
end

--- Sets a text (a button's: its Label's) only when it changed.
function Gui.setText(object: TextLabel | TextButton, text: string)
	local label = Gui.textOf(object)
	if label.Text ~= text then
		label.Text = text
	end
end

--- The skill's "proc" effect for money: the object scales 1 -> `peak`
--- (default 1.12) -> 1 (0.07 s out, 0.16 s back, Back Out), each time it is
--- called. Its own UIScale ("Proc"), created on first use.
function Gui.proc(object: GuiObject, peak: number?)
	local scale = object:FindFirstChild("Proc")
	if scale == nil then
		scale = Instance.new("UIScale")
		scale.Name = "Proc"
		scale.Parent = object
	end
	local sc = scale :: UIScale
	TweenService:Create(
		sc,
		TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = peak or 1.12 }
	):Play()
	task.delay(0.07, function()
		TweenService:Create(
			sc,
			TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end)
end

--- The money amount of a money bar: its text, and a proc of the whole bar
--- (bar, note and pill together) each time it changes (income).
function Gui.setMoney(money: MoneyBar, text: string)
	local label = money.amount
	if label.Text ~= text and label.Text ~= "" then
		Gui.proc(money.body, 1.08)
	end
	Gui.setText(label, text)
end

function Gui.setVisible(object: GuiObject, visible: boolean)
	if object.Visible ~= visible then
		object.Visible = visible
	end
end

--- The gold title band of a window or the sign: the header gradient top to
--- bottom, rounded on top only when `squareBottom` (a filler carrying the
--- lower half of the gradient squares its bottom corners).
function Gui.headerBand(
	parent: Instance,
	props: { [string]: any },
	radius: number,
	squareBottom: boolean
): Frame
	local band: Frame = Gui.make("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, parent)
	for key, value in props do
		(band :: any)[key] = value
	end
	Gui.corner(band, radius)
	local h = Gui.colors.header
	Gui.gradient(band, h, 90)
	if squareBottom then
		local filler: Frame = Gui.make("Frame", {
			Name = "Filler",
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0.5, 0),
		}, band)
		-- the lower half of the band's gradient: middle to bottom colour
		Gui.gradient(filler, { h[2], h[3] }, 90)
	end
	return band
end

--- A title text on the gold band: white, heavy, outlined in the header tint.
function Gui.headerTitle(parent: Instance, props: { [string]: any }): TextLabel
	local title = Gui.label(parent, {
		Name = "Title",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	for key, value in props do
		(title :: any)[key] = value
	end
	Gui.textStroke(title, 4, Gui.colors.headerOutline)
	return title
end

--- A window: a titled dark glass panel with a close button and a scrolling
--- list body, closed by default.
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
		BackgroundColor3 = Gui.colors.body,
		BackgroundTransparency = Gui.GLASS,
		BorderSizePixel = 0,
		Size = layout.size,
		Position = layout.position,
		AnchorPoint = layout.anchor,
		Visible = false,
	}, root)
	Gui.corner(frame, WINDOW_CORNER)
	Gui.stroke(frame, Gui.colors.edge, 2)
	Gui.sizeLimits(frame, layout.min, layout.max)

	-- the title bar: the gold band, the title centred between two small
	-- white diamonds
	local bar = Gui.headerBand(frame, {
		Size = UDim2.new(1, 0, 0, TITLE_HEIGHT),
	}, WINDOW_CORNER, true)
	Gui.make("Frame", {
		Name = "Line",
		BackgroundColor3 = Gui.colors.edge,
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
			BackgroundColor3 = Gui.colors.text,
			BorderSizePixel = 0,
			Rotation = 45,
			Size = UDim2.new(0, 10, 0, 10),
			ZIndex = 2,
		}, heading)
		Gui.corner(d, 2)
		Gui.stroke(d, Gui.colors.headerOutline, 1.5)
	end
	diamond(1)
	local titleLabel = Gui.headerTitle(heading, {
		LayoutOrder = 2,
		TextSize = 22,
		Text = title,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 2,
	})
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
		ScrollBarImageColor3 = Gui.colors.gold,
	}, frame)
	Gui.listLayout(body, 6)
	-- room for the 1 px outlines of the rows, which the scrolling frame clips
	Gui.padding(body, 3)

	local closeHandlers: { () -> () } = {}
	local opened = false
	local window: Window
	window = {
		frame = frame,
		title = titleLabel,
		body = body,
		isOpen = function(_self: Window): boolean
			return opened
		end,
		setOpen = function(_self: Window, open: boolean)
			if open == opened then
				return
			end
			opened = open
			if open then
				Motion.popOpen(frame)
			else
				Motion.popClose(frame)
				task.delay(Motion.CLOSE_TIME, function()
					-- reopened meanwhile: stays shown
					if not opened then
						Gui.setVisible(frame, false)
					end
				end)
			end
		end,
		toggle = function(self: Window)
			self:setOpen(not opened)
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
		TextSize = 20,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 32),
		ZIndex = 2,
	}, "red")

	return window
end

--- A row frame inside a list: full width, `height` pixels, lighter glass
--- with a thin outline.
function Gui.row(parent: Instance, height: number): Frame
	local frame: Frame = Gui.make("Frame", {
		BackgroundColor3 = Gui.colors.row,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, height),
	}, parent)
	Gui.corner(frame, 10)
	Gui.stroke(frame, Gui.colors.rowStroke, 1)
	return frame
end

-- the colour of the square shown while the kit's banknote is not there
local BANKNOTE_FALLBACK = Color3.fromRGB(90, 200, 90)

--- Puts `icon` alone in `slot` (anything there before is destroyed),
--- filling it, on the slot's ZIndex.
function Gui.placeIcon(slot: GuiObject, icon: GuiObject)
	for _, child in slot:GetChildren() do
		child:Destroy()
	end
	icon.ZIndex = slot.ZIndex
	icon.Parent = slot
end

--- A plain rounded square of `color` in `slot`, named "Fallback": what an
--- icon slot shows while the kit's sprite is not there. Never the kit's
--- whole sprite sheet (Kit.MONEY_ICON is one: only a clone carries the
--- ImageRect that picks its banknote).
function Gui.iconFallback(slot: GuiObject, color: Color3?)
	local square: Frame = Gui.make("Frame", {
		Name = "Fallback",
		BackgroundColor3 = color or BANKNOTE_FALLBACK,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
	})
	Gui.corner(square, 6)
	Gui.stroke(square, Gui.colors.edge, 2)
	Gui.placeIcon(slot, square)
end

--- Whether `slot` still shows its fallback square (no kit clone yet).
function Gui.isFallback(slot: Instance): boolean
	return slot:FindFirstChild("Fallback") ~= nil or #slot:GetChildren() == 0
end

--- Puts a clone of the kit's banknote (Kit.icon "money", its sprite's
--- ImageRect kept) in `slot` when the kit exists and the slot still shows
--- its fallback; the clone goes into `trove`. Never yields. True when the
--- slot holds the kit's banknote.
function Gui.kitBanknote(slot: GuiObject, trove: any): boolean
	-- the game's own note (MONEY_ASSET) is the money icon: the kit's is not used
	if Gui.MONEY_ASSET ~= nil or not Gui.isFallback(slot) then
		return true
	end
	local ok, icon = pcall(Kit.icon, "money")
	if ok and icon then
		trove:Add(icon)
		Gui.placeIcon(slot, icon)
		return true
	end
	return false
end

--- The game's money note filling `slot` (needs Gui.MONEY_ASSET).
function Gui.moneyNote(slot: GuiObject): ImageLabel
	local note: ImageLabel = Gui.make("ImageLabel", {
		Name = "Note",
		BackgroundTransparency = 1,
		Image = `rbxassetid://{Gui.MONEY_ASSET}`,
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = slot.ZIndex,
	}, slot)
	return note
end

--- The money bar of the HUD and of the sign: a green glossy bar (`barHeight`
--- pixels, its top `pillHeight / 2` below the block's top), the game's note
--- at its left (`iconSize` pixels, default barHeight - 6; larger than the bar,
--- it sticks out of it, tilted, left and above; a plain square when there is
--- no note, until the caller puts the kit's clone in it, Gui.kitBanknote),
--- the amount
--- in big white heavy text outlined dark green on its right (at most
--- `amountSize` points), and the green pill "+10/s" (`pillText` points) on
--- the bar's top edge. `props` sets the block (Size, Position,
--- LayoutOrder...); the amount never shrinks below `amountMin` points
--- (default 12).
function Gui.moneyBar(
	parent: Instance,
	barHeight: number,
	pillHeight: number,
	amountSize: number,
	pillText: number,
	props: { [string]: any },
	amountMin: number?,
	iconSize: number?
): MoneyBar
	local slotSize = iconSize or (barHeight - 6)
	local block: Frame = Gui.make("Frame", {
		Name = "Money",
		BackgroundTransparency = 1,
	}, parent)
	for key, value in props do
		(block :: any)[key] = value
	end

	-- what a money proc scales, around its centre: the block keeps its size,
	-- so a list around it never moves
	local body: Frame = Gui.make("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, block)

	local radius = math.floor(barHeight / 4)
	local bar: Frame = Gui.make("Frame", {
		Name = "Bar",
		BackgroundColor3 = Color3.new(1, 1, 1), -- the gradient gives the colour
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, pillHeight / 2),
		Size = UDim2.new(1, 0, 0, barHeight),
	}, body)
	Gui.corner(bar, radius)
	Gui.gradient(bar, Gui.colors.moneyBar, 90)
	Gui.stroke(bar, Gui.colors.moneyOutline, 3)
	-- the lip: a darker strip at the bar's foot, as on the buttons
	local lip: Frame = Gui.make("Frame", {
		Name = "Lip",
		BackgroundColor3 = Gui.colors.moneyLip,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0.3, 0),
	}, bar)
	Gui.corner(lip, radius)
	-- the shine: a thin light strip under the bar's top edge
	local shine: Frame = Gui.make("Frame", {
		Name = "Shine",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.new(1, -radius * 2, 0, math.max(2, barHeight // 12)),
	}, bar)
	Gui.corner(shine, 4)

	-- a note larger than the bar sticks out of it, tilted
	local popped = slotSize > barHeight
	local iconSlot: Frame = Gui.make("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if popped
			then UDim2.new(0, slotSize * 0.3, 0.5, 0)
			else UDim2.new(0, 6 + slotSize / 2, 0.5, 0),
		Size = UDim2.new(0, slotSize, 0, slotSize),
		Rotation = if popped then -8 else 0,
		ZIndex = 4,
	}, bar)
	-- the game's money: the uploaded green note when it exists, else the kit's
	if Gui.MONEY_ASSET then
		Gui.moneyNote(iconSlot)
	else
		Gui.iconFallback(iconSlot)
	end

	local amountLeft = if popped then slotSize * 0.8 + 6 else slotSize + 14
	local amount = Gui.label(bar, {
		Name = "Amount",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		-- below the half of the pill that overlaps the bar
		Position = UDim2.new(0, amountLeft, 0, pillHeight / 2),
		Size = UDim2.new(1, -(amountLeft + 12), 1, -(pillHeight / 2 + 4)),
		ZIndex = 2,
	})
	Gui.scaleText(amount, amountSize, math.min(amountMin or 12, amountSize))
	Gui.textStroke(amount, 3, Gui.colors.moneyOutline)

	local pill: Frame = Gui.make("Frame", {
		Name = "PerSecond",
		BackgroundColor3 = Gui.colors.pill,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 0, 0, pillHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 3,
	}, body)
	Gui.corner(pill, pillHeight // 2)
	Gui.stroke(pill, Gui.colors.moneyOutline, 2)
	Gui.make("UIPadding", {
		PaddingLeft = UDim.new(0, pillHeight // 2),
		PaddingRight = UDim.new(0, pillHeight // 2),
	}, pill)
	local perSecond = Gui.label(pill, {
		FontFace = Gui.fontHud,
		TextSize = pillText,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 3,
	})
	Gui.textStroke(perSecond, Gui.TEXT_STROKE, Gui.colors.moneyOutline)

	return {
		block = block,
		body = body,
		bar = bar,
		iconSlot = iconSlot,
		amount = amount,
		perSecond = perSecond,
	}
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
