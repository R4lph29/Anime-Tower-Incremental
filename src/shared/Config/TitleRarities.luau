--!strict
-- The rarity ladder of the titles, Common to Cosmic, with the colours of the
-- Stud UI kit (stud-ui-clean-roblox, UI.Rarities text gradients: `from` is the
-- light end, `to` the saturated end). `color` (the `to` end) is the plain
-- colour of a title's border and board cell.
--
-- Rule 84 (user, 2026-12-04): a title NAME never shows in a flat colour.
-- Every rarity draws its name with a gradient from `from` to `to` and a text
-- outline in `stroke`, a dark tint of the rarity (the kit's rarity tab border,
-- never pure black), and the higher rarities add effects, rising with the
-- rarity (`fx`, read by Core/TitleStyle and drawn by QuaisUi/TitleLook):
--   shine  a light band sweeping across the name once per `period` seconds,
--          for `sweep` of them, `width` wide (a fraction of the name),
--          lightened by `strength` (0..1); `bands` 2 is a shimmer;
--   glow   the outline pulses from `stroke` toward `color` (by `strength`)
--          and thickens by `thicken` (a fraction of its thickness), once per
--          `period` seconds;
--   flow   the gradient is a palette of colours sliding across the name at
--          `speed` palettes per second, `span` of the palette over the name.
export type Rgb = { r: number, g: number, b: number }
export type Shine =
	{ period: number, sweep: number, width: number, strength: number, bands: number }
export type Glow = { period: number, strength: number, thicken: number, color: Rgb }
export type Flow = { palette: { Rgb }, speed: number, span: number }
export type Fx = { shine: Shine?, glow: Glow?, flow: Flow? }
export type Rarity = { name: string, order: number, from: Rgb, to: Rgb, stroke: Rgb, fx: Fx }

local function rgb(r: number, g: number, b: number): Rgb
	return { r = r, g = g, b = b }
end

local ladder: { Rarity } = {
	{
		name = "Common",
		order = 1,
		from = rgb(217, 215, 227),
		to = rgb(173, 166, 180),
		stroke = rgb(40, 42, 48),
		fx = {},
	},
	{
		name = "Uncommon",
		order = 2,
		from = rgb(196, 247, 154),
		to = rgb(67, 194, 46),
		stroke = rgb(14, 50, 4),
		fx = {},
	},
	{
		name = "Rare",
		order = 3,
		from = rgb(132, 202, 232),
		to = rgb(61, 142, 224),
		stroke = rgb(4, 30, 70),
		-- a slow shine
		fx = { shine = { period = 3.6, sweep = 1.2, width = 0.16, strength = 0.6, bands = 1 } },
	},
	{
		name = "Epic",
		order = 4,
		from = rgb(226, 176, 255),
		to = rgb(154, 62, 240),
		stroke = rgb(34, 4, 70),
		-- a faster shine
		fx = { shine = { period = 2, sweep = 0.8, width = 0.16, strength = 0.7, bands = 1 } },
	},
	{
		name = "Legendary",
		order = 5,
		from = rgb(255, 226, 122),
		to = rgb(245, 162, 21),
		stroke = rgb(70, 34, 0),
		-- the shine and a gold glow pulsing on the outline
		fx = {
			shine = { period = 2, sweep = 0.8, width = 0.18, strength = 0.75, bands = 1 },
			glow = { period = 1.6, strength = 0.45, thicken = 0.4, color = rgb(255, 205, 70) },
		},
	},
	{
		name = "Mythic",
		order = 6,
		from = rgb(255, 154, 176),
		to = rgb(238, 47, 87),
		stroke = rgb(60, 0, 14),
		-- a shimmer (two quick thin bands) and a glow
		fx = {
			shine = { period = 1.1, sweep = 0.75, width = 0.1, strength = 0.7, bands = 2 },
			glow = { period = 1.3, strength = 0.45, thicken = 0.4, color = rgb(255, 110, 150) },
		},
	},
	{
		name = "Divine",
		order = 7,
		from = rgb(168, 255, 240),
		to = rgb(23, 196, 176),
		stroke = rgb(0, 44, 44),
		-- a moving multi-colour gradient and a glow
		fx = {
			flow = {
				palette = {
					rgb(168, 255, 240),
					rgb(235, 255, 250),
					rgb(23, 196, 176),
					rgb(110, 215, 255),
				},
				speed = 0.35,
				span = 0.6,
			},
			glow = { period = 1.4, strength = 0.45, thicken = 0.4, color = rgb(130, 255, 232) },
		},
	},
	{
		name = "Cosmic",
		order = 8,
		from = rgb(205, 188, 255),
		to = rgb(106, 69, 245),
		stroke = rgb(8, 4, 20),
		-- a moving multi-colour gradient, a glow and a shine on top
		fx = {
			flow = {
				palette = {
					rgb(205, 188, 255),
					rgb(255, 140, 230),
					rgb(106, 69, 245),
					rgb(120, 190, 255),
				},
				speed = 0.45,
				span = 0.7,
			},
			glow = { period = 1.2, strength = 0.5, thicken = 0.45, color = rgb(190, 160, 255) },
			shine = { period = 2.4, sweep = 0.9, width = 0.12, strength = 0.7, bands = 1 },
		},
	},
}

local byName: { [string]: Rarity } = {}
for _, rarity in ladder do
	byName[rarity.name] = rarity
end

-- The worn title over a player's head (rules 84 and 92,
-- QuaisHeadTitleController): a BillboardGui on the character's Head, its
-- centre `offset` studs over the Head's centre (above the name tag), seen up
-- to `maxDistance` studs. ONE line, "Quay Master  1 in 500": the name and,
-- to its right, the drop chance, both in the rarity's gradient (rule 92).
-- Its box is `width` x `height` studs plus `widthPx` x `heightPx` pixels: the
-- studs shrink with the distance like the character, the pixels do not, so
-- the line stays readable far away (text about 15 px high at 80 studs, 38 px
-- at 15 studs on a 1080p screen) while it stays small up close (rule 92: the
-- name was 1.18 studs high on an 8 x 1.9 box, two lines). The box is a cap
-- the text fits in (TextScaled); it is drawn with no background. `stroke`
-- is the outline in pixels per 100 px of text height (the outline follows
-- the text as it shrinks with the distance).
local head = {
	offset = 3.0,
	width = 7,
	height = 0.55,
	widthPx = 126,
	heightPx = 10,
	maxDistance = 80,
	stroke = 7,
}

return {
	ladder = ladder,
	byName = byName,
	head = head,
}
