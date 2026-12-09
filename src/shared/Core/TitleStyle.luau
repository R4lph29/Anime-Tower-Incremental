--!strict
-- How a title's NAME looks at a given time (rule 84): the gradient of its
-- rarity, its dark tinted outline and the effects that rise with the rarity
-- (Config/TitleRarities: shine, glow, flow). Pure numbers, no Roblox type:
-- QuaisUi/TitleLook turns a Frame into a UIGradient and a UIStroke, every
-- frame, for every animated label at once.
-- selene: allow(incorrect_standard_library_use)
local TitleRarities = require("../Config/TitleRarities")

type Rgb = TitleRarities.Rgb
type Rarity = TitleRarities.Rarity

--- One key of the gradient: `time` 0..1 across the name, colour 0..255.
export type Key = { time: number, r: number, g: number, b: number }

--- The look of a name at one time: the gradient keys (first at 0, last at 1,
--- strictly rising, at most MAX_KEYS), the gradient's rotation in degrees
--- (90: top to bottom; 0: left to right, so a shine can sweep across), the
--- outline colour and its thickness factor (1, more while a glow pulses).
export type Frame = { keys: { Key }, rotation: number, stroke: Rgb, strokeScale: number }

local TitleStyle = {}

-- a ColorSequence holds at most 20 keypoints
TitleStyle.MAX_KEYS = 20

local FLOW_SAMPLES = 8 -- steps of a flowing palette across the name
local MIN_GAP = 1e-3 -- two keys closer than this are one
local WHITE: Rgb = { r = 255, g = 255, b = 255 }

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function mix(a: Rgb, b: Rgb, t: number): Rgb
	return { r = lerp(a.r, b.r, t), g = lerp(a.g, b.g, t), b = lerp(a.b, b.b, t) }
end

local function finite(t: any): number
	if type(t) ~= "number" or t ~= t or t == math.huge or t == -math.huge then
		return 0
	end
	return t
end

--- The rarity of `name`; an unknown one counts as Common.
function TitleStyle.rarity(name: any): Rarity
	return (if type(name) == "string" then TitleRarities.byName[name] else nil)
		or TitleRarities.ladder[1]
end

--- How many effects the rarity's name carries (shine, glow, flow): 0 for a
--- plain gradient.
function TitleStyle.effects(name: any): number
	local fx = TitleStyle.rarity(name).fx
	return (if fx.shine then 1 else 0) + (if fx.glow then 1 else 0) + (if fx.flow then 1 else 0)
end

--- Whether the name moves (it then joins TitleLook's one animation loop).
function TitleStyle.animated(name: any): boolean
	return TitleStyle.effects(name) > 0
end

-- The colour of the base gradient at `x` (0..1 across the name), time `t`.
local function baseAt(rarity: Rarity, x: number, t: number): Rgb
	local flow = rarity.fx.flow
	if flow == nil or #flow.palette == 0 then
		return mix(rarity.from, rarity.to, x)
	end
	local palette = flow.palette
	local n = #palette
	local u = (x * flow.span - t * flow.speed) % 1
	local scaled = u * n
	local index = math.floor(scaled)
	local i = index % n + 1
	local j = i % n + 1
	return mix(palette[i], palette[j], scaled - index)
end

-- The centres of the shine bands at time `t` (none outside a sweep).
local function bandCentres(rarity: Rarity, t: number): { number }
	local shine = rarity.fx.shine
	local out: { number } = {}
	if shine == nil or shine.period <= 0 or shine.sweep <= 0 then
		return out
	end
	local bands = math.max(1, math.floor(shine.bands))
	for b = 0, bands - 1 do
		local phase = (t / shine.period + b / bands) % 1
		local into = phase * shine.period
		if into < shine.sweep then
			local progress = into / shine.sweep
			table.insert(out, -shine.width + progress * (1 + 2 * shine.width))
		end
	end
	return out
end

-- The colour at `x`: the base, lightened under a shine band.
local function colourAt(rarity: Rarity, x: number, t: number, centres: { number }): Rgb
	local base = baseAt(rarity, x, t)
	local shine = rarity.fx.shine
	if shine == nil then
		return base
	end
	local lift = 0
	for _, p in centres do
		local d = math.abs(x - p)
		if d < shine.width then
			lift = math.max(lift, 1 - d / shine.width)
		end
	end
	return mix(base, WHITE, shine.strength * lift)
end

local function rounded(c: Rgb): Rgb
	local function one(v: number): number
		return math.clamp(math.floor(v + 0.5), 0, 255)
	end
	return { r = one(c.r), g = one(c.g), b = one(c.b) }
end

--- The look of a name of rarity `name` at time `t` seconds (any number; NaN
--- and infinities count as 0). A rarity without effects is the same at every
--- time: `from` at the top to `to` at the bottom.
function TitleStyle.frame(name: any, t: number): Frame
	local rarity = TitleStyle.rarity(name)
	local time = finite(t)
	local fx = rarity.fx
	local moving = fx.shine ~= nil or fx.flow ~= nil

	-- where the gradient is sampled: its two ends, the flow's steps, the bands
	local xs: { number } = { 0, 1 }
	if fx.flow then
		for i = 1, FLOW_SAMPLES - 1 do
			table.insert(xs, i / FLOW_SAMPLES)
		end
	end
	local centres = bandCentres(rarity, time)
	if fx.shine then
		for _, p in centres do
			for _, x in { p - fx.shine.width, p, p + fx.shine.width } do
				if x > 0 and x < 1 then
					table.insert(xs, x)
				end
			end
		end
	end
	table.sort(xs)
	local keys: { Key } = {}
	for _, x in xs do
		local last = keys[#keys]
		if last == nil or x - last.time >= MIN_GAP then
			if #keys < TitleStyle.MAX_KEYS - 1 or x == 1 then
				local c = rounded(colourAt(rarity, x, time, centres))
				table.insert(keys, { time = x, r = c.r, g = c.g, b = c.b })
			end
		end
	end
	-- the last key sits at 1 (a key just under 1 gives way to it)
	if keys[#keys].time < 1 then
		local c = rounded(colourAt(rarity, 1, time, centres))
		if 1 - keys[#keys].time < MIN_GAP then
			table.remove(keys)
		end
		table.insert(keys, { time = 1, r = c.r, g = c.g, b = c.b })
	end

	local stroke = rarity.stroke
	local scale = 1
	local glow = fx.glow
	if glow and glow.period > 0 then
		local a = 0.5 - 0.5 * math.cos(2 * math.pi * time / glow.period)
		stroke = mix(rarity.stroke, glow.color, a * glow.strength)
		scale = 1 + a * glow.thicken
	end
	return {
		keys = keys,
		rotation = if moving then 0 else 90,
		stroke = rounded(stroke),
		strokeScale = scale,
	}
end

return TitleStyle
