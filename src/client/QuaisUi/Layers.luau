--!strict
-- Les Quais, client: the owner's uploaded UI layer art (ui/concepts/layers2,
-- ids copied verbatim from ui/concepts/layers2/asset_ids.json), in ONE place.
-- The Titles, Index and Teleport windows lay these images over (or in place
-- of) the Stud UI kit's pieces; their texts and behaviour stay the kit's.
--
-- Every layer is a square PNG with transparent margins. Roblox keeps them at
-- 1024 x 1024 (the 1254 px uploads are scaled down; read in Studio with
-- AssetService:CreateEditableImageAsync, 2026-12-04), so `ART` gives each
-- layer's opaque box in that 1024 space and, for the 9-slice ones, the inset
-- that holds its rounded corner and rim:
--   * `fill` lays a 9-sliced layer over a whole control: the margins fall
--     outside the control, the corners keep their round at any size.
--   * `fit` shows a cropped layer whole (ScaleType Fit) in an ImageLabel.
--   * `skin` puts a layer under a kit button's text and hides the kit face.
local Layers = {
	titles_frame = "rbxassetid://87262855134462",
	boost_board_plank = "rbxassetid://71153096281884",
	boost_button_frame = "rbxassetid://140583539636871",
	index_close_x = "rbxassetid://97110335173101",
	index_count_box = "rbxassetid://116046565082388",
	teleport_go_button = "rbxassetid://99589210507608",
	teleport_locked_padlock = "rbxassetid://116875754628690",
	teleport_place_card = "rbxassetid://135006637254160",
	titles_card_small = "rbxassetid://132954566454670",
	titles_crown_sticker = "rbxassetid://93678393763409",
	titles_filter_pill = "rbxassetid://137335294125681",
	titles_header_band = "rbxassetid://107302343014286",
	titles_rarity_bar = "rbxassetid://113742892514581",
	titles_roll_button = "rbxassetid://86588975440682",
}

--- The picture of each place of the Teleport window (rule 119), by room id:
--- ui/places/<id>.png, made with Codex image from a Studio capture of the
--- room itself. "" until the owner OKs their upload (rule 48): a place with
--- no picture keeps its coloured card. Only these ids change after upload.
Layers.PLACE_PICTURES = {
	registre = "rbxassetid://73107529402248",
	den = "rbxassetid://101977498901314",
	caisses = "rbxassetid://132955542859605",
	arbre = "rbxassetid://93594782437065",
	titres = "rbxassetid://78401927781049",
	boss = "rbxassetid://74007352495740",
} :: { [string]: string }

type Art = {
	id: string,
	box: { number }, -- x0, y0, x1, y1 of the opaque art, in the 1024 texture
	inset: number, -- 9-slice: px from the box edge that hold corner + rim
}

local TEXTURE = 1024

local ART: { [string]: Art } = {
	titles_card_small = { id = Layers.titles_card_small, box = { 36, 384, 987, 673 }, inset = 90 },
	teleport_place_card = {
		id = Layers.teleport_place_card,
		box = { 83, 379, 941, 650 },
		inset = 90,
	},
	titles_filter_pill = {
		id = Layers.titles_filter_pill,
		box = { 222, 401, 800, 622 },
		inset = 100,
	},
	titles_roll_button = {
		id = Layers.titles_roll_button,
		box = { 30, 304, 993, 740 },
		inset = 160,
	},
	titles_rarity_bar = { id = Layers.titles_rarity_bar, box = { 444, 113, 580, 911 }, inset = 66 },
	teleport_go_button = {
		id = Layers.teleport_go_button,
		box = { 36, 374, 988, 671 },
		inset = 148,
	},
	index_count_box = { id = Layers.index_count_box, box = { 44, 333, 976, 703 }, inset = 130 },
	index_close_x = { id = Layers.index_close_x, box = { 72, 59, 945, 970 }, inset = 0 },
	teleport_locked_padlock = {
		id = Layers.teleport_locked_padlock,
		box = { 147, 60, 871, 981 },
		inset = 0,
	},
}

-- a card not rolled / a place not reached: the grey of WindowCard.tint
local GREY = Color3.fromRGB(120, 124, 134)

export type FillOptions = {
	Name: string?, -- "FondCouche" by default
	Corner: number, -- the rounded corner's size on screen, px (before UIScale)
	ZIndex: number,
	Color: Color3?,
}

--- A 9-sliced `key` layer filling `parent` exactly (see the header).
function Layers.fill(parent: GuiObject, key: string, o: FillOptions): ImageLabel
	local art = ART[key]
	local x0, y0, x1, y1 = art.box[1], art.box[2], art.box[3], art.box[4]
	local s = o.Corner / art.inset
	local img = Instance.new("ImageLabel")
	img.Name = o.Name or "FondCouche"
	img.BackgroundTransparency = 1
	img.Image = art.id
	img.ImageColor3 = o.Color or Color3.new(1, 1, 1)
	img.ScaleType = Enum.ScaleType.Slice
	img.SliceCenter = Rect.new(x0 + art.inset, y0 + art.inset, x1 - art.inset, y1 - art.inset)
	img.SliceScale = s
	img.AnchorPoint = Vector2.zero
	img.Position = UDim2.fromOffset(-x0 * s, -y0 * s)
	img.Size = UDim2.new(1, (x0 + TEXTURE - x1) * s, 1, (y0 + TEXTURE - y1) * s)
	img.ZIndex = o.ZIndex
	img.Parent = parent
	return img
end

--- Shows the `key` layer cropped to its art, whole, in `label` (Fit).
function Layers.fit(label: ImageLabel, key: string)
	local art = ART[key]
	label.Image = art.id
	label.ImageRectOffset = Vector2.new(art.box[1], art.box[2])
	label.ImageRectSize = Vector2.new(art.box[3] - art.box[1], art.box[4] - art.box[2])
	label.ScaleType = Enum.ScaleType.Fit
end

--- A kit button (UI.Button) drawn by the `key` layer: the kit's face and lip
--- hidden (kept, so the kit's motion still finds them), its text on top.
function Layers.skin(button: GuiButton, key: string, corner: number): ImageLabel
	button.BackgroundTransparency = 1
	for _, name in { "Face", "Biseau" } do
		local part = button:FindFirstChild(name)
		if part and part:IsA("GuiObject") then
			part.Visible = false
		end
	end
	return Layers.fill(button, key, { Corner = corner, ZIndex = button.ZIndex + 1 })
end

--- A kit card (WindowCard.card) drawn by the `key` layer: the kit's square
--- border and inner line off (the layer has its own rim), the layer under
--- the sunburst and the texts. Returns the layer, to tint with `tintCard`.
function Layers.card(slot: GuiObject, key: string, corner: number): ImageLabel
	local bord = slot:FindFirstChild("Bord")
	if bord and bord:IsA("UIStroke") then
		bord.Enabled = false
	end
	local lisere = slot:FindFirstChild("Lisere")
	local trait = lisere and lisere:FindFirstChild("Trait")
	if trait and trait:IsA("UIStroke") then
		trait.Enabled = false
	end
	slot.BackgroundTransparency = 1
	return Layers.fill(slot, key, { Corner = corner, ZIndex = 1 })
end

--- Tints a card's layer in `color`; `lit` false greys it as WindowCard.tint
--- does. Call it after WindowCard.tint (which shows the kit's square wash
--- again: the layer replaces it).
function Layers.tintCard(slot: GuiObject, layer: ImageLabel, color: Color3, lit: boolean)
	slot.BackgroundTransparency = 1
	layer.ImageColor3 = if lit then color else GREY
	layer.ImageTransparency = if lit then 0 else 0.2
end

return Layers
