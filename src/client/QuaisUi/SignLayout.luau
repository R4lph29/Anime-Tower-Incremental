--!strict
-- Every pixel of the room panel's sign (QuaisPanelController): the SurfaceGui
-- canvas drawn on the Front face of the room's sign part (20 x 11 studs,
-- QuaisWorldLayout.signs), and the sizes of what is in it. Pure data (no
-- Roblox type), checked by tests/QuaisSign.spec.luau: every text at least
-- `minText` pixels (readable from about 12 studs), the column pieces inside
-- a column, the header above the body, the canvas in the board's ratio.
--
-- Fields named `text` are text sizes in pixels (a scaled text never shrinks
-- below `minText`); `y` and `height` are pixel offsets inside their parent.

local SignLayout = {
	-- the canvas: 1100 px across the 20 studs, 605 px up the 11 studs (55 px
	-- per stud both ways, so nothing is stretched)
	canvas = { x = 1100, y = 605 },
	minText = 24,
	maxDistance = 70, -- studs, SurfaceGui.MaxDistance
	-- the screen window used while the sign part is missing: the same board
	-- at this scale, bottom right
	screenScale = 0.5,

	pad = 18, -- the board's inner margin
	corner = 22,
	boardTransparency = 0.15, -- the board over the dark part

	header = {
		top = 14,
		moneyWidth = 470,
		barHeight = 68, -- the money bar
		pillHeight = 34, -- the "+10/s" pill, overlapping the bar by half
		amountText = 46,
		pillText = 24,
		titleGap = 18, -- between the money bar and the title band
		titleText = 40,
		titleIcon = 44, -- the banknotes on both sides of the title
	},

	body = { top = 112, gap = 10, scrollBar = 10, inset = 4 },

	column = {
		width = 330,
		gap = 12,
		height = 300,
		padding = 10,
		name = { y = 0, height = 34, text = 32 },
		level = { y = 34, height = 28, text = 26 },
		icon = { y = 64, size = 90 },
		effect = { y = 156, height = 60, text = 24 },
		button = { height = 58, text = 30 }, -- at the column's foot
	},

	line = {
		height = 84,
		padding = 10,
		label = { height = 32, text = 28 },
		detail = { height = 32, text = 24 },
		info = { height = 32, text = 24 },
		state = { height = 32, text = 24 },
		leftShare = 0.62, -- label and detail on the left, info and state right
	},

	roulette = {
		height = 130,
		padding = 10,
		row = { height = 34, text = 26 },
		button = { height = 60, text = 28 },
	},
}

return SignLayout
