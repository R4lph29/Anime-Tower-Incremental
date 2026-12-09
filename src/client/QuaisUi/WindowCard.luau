--!strict
-- Les Quais, client: the pieces the Titles, Index and Teleport windows share
-- (rules 94, 110, 111), all from the Stud UI kit:
--   * `card`: a kit item slot (UI.ItemSlot: dark glass, 3 px black border,
--     inner line, lime "Selection" stroke, clipped spinning sunburst) with no
--     icon, tinted in a colour (the inner line, the sunburst, a dark wash of
--     the colour) and, for the title cards, a bar of the colour on the left.
--     Its texts are added with `text`.
--   * `tabs`: a column of kit Chunky buttons (rounded, bright), one per named
--     tab, chosen with `select`.
--   * `ring` + `select` (rule 114): the chosen tab or filter stands out: full
--     colour, a thick white outline that pulses, slid toward the cards; the
--     others keep their bright colour, only a little softer (never dark).
local TweenService = game:GetService("TweenService")

local Stud = require(script.Parent.Stud)

local UI = Stud.UI
local Motion = Stud.Motion

local WindowCard = {}

-- the tab buttons' colours, in turn (the active one shows in full colour)
WindowCard.TAB_THEMES = { "yellow", "purple", "blue", "meadow", "red", "orange" }

-- a tab or filter not chosen: its colour a little softer (Face.GroupColor3)
local SOFT = Color3.fromRGB(206, 208, 220)
local SELECT = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type CardOptions = {
	Name: string,
	Size: Vector2,
	LayoutOrder: number?,
	Position: UDim2?,
	Color: Color3,
	Bar: boolean?, -- a bar of the colour along the left edge (title cards)
	Button: boolean?, -- false: a Frame (not clickable)
}

local function darken(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

--- One card (see the header). Returns the kit slot; its own icon, name, tag,
--- check and lock are there (Icone hidden; Nom and Etiquette hidden too: the
--- caller writes its texts with `text`).
function WindowCard.card(parent: Instance, o: CardOptions): any
	local slot = UI.ItemSlot(parent, {
		Name = o.Name,
		Size = o.Size,
		Position = o.Position,
		LayoutOrder = o.LayoutOrder,
		Icon = "",
		Title = "",
		Button = o.Button,
	})
	slot.Icone.Visible = false
	slot.Nom.Visible = false
	slot.Etiquette.Visible = false
	local bar = UI.new("Frame", {
		Name = "Barre",
		BorderSizePixel = 0,
		BackgroundColor3 = o.Color,
		Size = UDim2.new(0, 6, 1, -26),
		Position = UDim2.fromOffset(11, 13),
		ZIndex = 5,
		Visible = o.Bar == true,
	}, slot)
	UI.Corner(bar, 3)
	WindowCard.tint(slot, o.Color, true)
	return slot
end

--- Tints a card in `color`; `lit` false greys it (a title not rolled, a place
--- not reached).
function WindowCard.tint(slot: any, color: Color3, lit: boolean)
	local c = if lit then color else Color3.fromRGB(120, 124, 134)
	slot.BackgroundColor3 = darken(c, 0.32)
	slot.BackgroundTransparency = if lit then 0.15 else 0.3
	slot.Lisere.Trait.Color = c
	slot.Lisere.Trait.Transparency = if lit then 0.1 else 0.5
	slot.Rayons.Soleil.ImageColor3 = c
	slot.Rayons.Soleil.ImageTransparency = if lit then 0.62 else 0.85
	local bar = slot:FindFirstChild("Barre")
	if bar then
		bar.BackgroundColor3 = c
	end
end

export type TextOptions = {
	Name: string,
	Size: UDim2,
	Position: UDim2,
	AnchorPoint: Vector2?,
	Max: number,
	AlignX: Enum.TextXAlignment?,
	Font: string?,
	Color: Color3?,
	Stroke: Color3?,
}

--- A kit outlined label on a card (dark slot outline, never pure black).
function WindowCard.text(card: Instance, text: string, o: TextOptions): TextLabel
	return UI.Text(card, text, {
		Name = o.Name,
		Size = o.Size,
		Position = o.Position,
		AnchorPoint = o.AnchorPoint or Vector2.new(0, 0.5),
		AlignX = o.AlignX or Enum.TextXAlignment.Left,
		Max = o.Max,
		Min = 1,
		Font = o.Font or "Heavy",
		Color = o.Color,
		Stroke = o.Stroke or UI.Colors.StrokeSlot,
		Thickness = 2.4,
		ZIndex = 8,
	})
end

--- The white outline that marks a chosen kit button (off until `select`).
function WindowCard.ring(button: GuiObject): UIStroke
	local ring = UI.new("UIStroke", {
		Name = "Choisi",
		Color = Color3.new(1, 1, 1),
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Enabled = false,
	}, button)
	return ring
end

--- Marks `active` among `buttons` (kit buttons with a `ring`): it slides by
--- `slide` px (x) from its home, shows its white pulsing outline and its full
--- colour; the others go home, ring off, a little softer.
function WindowCard.select(buttons: { any }, active: any, slide: number, homes: { UDim2 })
	for i, b in buttons do
		local on = b == active
		TweenService:Create(b, SELECT, {
			Position = homes[i] + UDim2.fromOffset(if on then slide else 0, 0),
		}):Play()
		local face = b:FindFirstChild("Face")
		if face then
			TweenService:Create(face, SELECT, {
				GroupColor3 = if on then Color3.new(1, 1, 1) else SOFT,
			}):Play()
		end
		local lip = b:FindFirstChild("Biseau")
		if lip then
			TweenService:Create(lip, SELECT, {
				BackgroundColor3 = if on then Color3.new(1, 1, 1) else SOFT,
			}):Play()
		end
		b.ZIndex = if on then 6 else 4
		local ring = b:FindFirstChild("Choisi")
		if ring then
			ring.Enabled = on
			if on then
				Motion.PulseStroke(ring, 3.2, 1, 5)
			else
				Motion.StopIdle(ring)
			end
		end
	end
end

export type Tabs = {
	buttons: { any },
	select: (index: number) -> (),
}

--- A column of tab buttons in `parent` (one per name), `size` each, `gap`
--- between them, from (x, y) down; `onPick(index)` when one is chosen.
function WindowCard.tabs(
	parent: Instance,
	menu: Stud.Menu,
	names: { string },
	size: Vector2,
	x: number,
	y: number,
	gap: number,
	onPick: (index: number) -> ()
): Tabs
	local buttons: { any } = {}
	local homes: { UDim2 } = {}
	for i, name in names do
		local b = UI.Button(parent, {
			Name = `Onglet_{i}`,
			Style = "Chunky",
			Theme = WindowCard.TAB_THEMES[(i - 1) % #WindowCard.TAB_THEMES + 1],
			Size = size,
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.fromOffset(x, y + (i - 1) * (size.Y + gap)),
			Text = name,
			TextSize = 26,
			ZIndex = 4,
		})
		WindowCard.ring(b)
		table.insert(buttons, b)
		table.insert(homes, b.Position)
	end
	local function choose(index: number)
		local active = buttons[index]
		if active then
			-- the active tab slides toward the cards (right), the kit's 6 px
			WindowCard.select(buttons, active, 6, homes)
		end
	end
	for i, b in buttons do
		Stud.bind(b, menu, function()
			choose(i)
			onPick(i)
		end)
	end
	return { buttons = buttons, select = choose }
end

return WindowCard
