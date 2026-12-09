--!strict
-- Les Quais, client: the ONE look of a title name (rule 84), used wherever a
-- title name shows: over the heads (QuaisHeadTitleController), the roll cards
-- and the last title over the circle (QuaisReelController), the inventory
-- (QuaisTitlesController) and the titles board (QuaisTitlesBoardController).
--
-- A name is never a flat colour: white text under a UIGradient of its rarity
-- (`from` to `to`) and a Contextual outline in the rarity's dark tint (the
-- stud-ui rule: never pure black), in the kit's heavy font. Core/TitleStyle
-- says what the name looks like at a time t; this module draws it.
--
-- The higher rarities move (shine, shimmer, glow, flowing colours). Every
-- moving label is driven by ONE RenderStepped loop for all of them, which
-- computes one frame per rarity and paints every label of it; the loop runs
-- only while a moving label exists. A label leaves it when it is destroyed
-- (Destroying), when it has no parent any more, or when it is drawn again
-- with a still look. A label whose screen is off is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TitleStyle = require(ReplicatedStorage.Shared.Core.TitleStyle)
local Gui = require(script.Parent.Gui)

local TitleLook = {}

TitleLook.DIM = 0.45 -- text transparency of a title not owned yet (still look)

export type Options = {
	dim: boolean?, -- a title not owned yet: still look, faded
	still: boolean?, -- never moves (a small secondary line)
	thickness: number?, -- outline in px (default: the label's own, else the kit's)
	keepFont: boolean?, -- keep the label's font (default: the kit's heavy font)
}

type Entry = {
	rarity: string,
	moving: boolean,
	dim: boolean,
	gradient: UIGradient,
	stroke: UIStroke,
	base: number, -- outline thickness before a glow thickens it
	root: LayerCollector?, -- the screen it shows on (skipped while off)
	destroying: RBXScriptConnection?,
}

local entries: { [TextLabel]: Entry } = setmetatable({}, { __mode = "k" }) :: any
local moving: { [TextLabel]: boolean } = {}
local movingCount = 0
local loop: RBXScriptConnection? = nil

local function color3(c: { r: number, g: number, b: number }): Color3
	return Color3.fromRGB(c.r, c.g, c.b)
end

local function sequence(keys: { TitleStyle.Key }): ColorSequence
	local points = table.create(#keys)
	for i, k in keys do
		points[i] = ColorSequenceKeypoint.new(k.time, Color3.fromRGB(k.r, k.g, k.b))
	end
	return ColorSequence.new(points)
end

local function paint(entry: Entry, frame: TitleStyle.Frame, colors: ColorSequence)
	entry.gradient.Color = colors
	entry.gradient.Rotation = frame.rotation
	entry.stroke.Color = color3(frame.stroke)
	entry.stroke.Thickness = entry.base * frame.strokeScale
end

local function stopIfIdle()
	if movingCount <= 0 and loop then
		loop:Disconnect()
		loop = nil
		movingCount = 0
	end
end

local function leave(label: TextLabel)
	if moving[label] then
		moving[label] = nil
		movingCount -= 1
		stopIfIdle()
	end
end

local function step()
	local now = os.clock()
	-- one frame per rarity, shared by all its labels
	local frames: { [string]: { frame: TitleStyle.Frame, colors: ColorSequence } } = {}
	for label in moving do
		local entry = entries[label]
		if entry == nil or label.Parent == nil then
			leave(label)
			continue
		end
		local root = entry.root
		if root == nil or root.Parent == nil then
			root = label:FindFirstAncestorWhichIsA("LayerCollector")
			entry.root = root
		end
		if not label.Visible or (root ~= nil and not root.Enabled) then
			continue
		end
		local cached = frames[entry.rarity]
		if cached == nil then
			local frame = TitleStyle.frame(entry.rarity, now)
			cached = { frame = frame, colors = sequence(frame.keys) }
			frames[entry.rarity] = cached
		end
		paint(entry, cached.frame, cached.colors)
	end
end

local function join(label: TextLabel)
	if moving[label] then
		return
	end
	moving[label] = true
	movingCount += 1
	if loop == nil then
		loop = RunService.RenderStepped:Connect(step)
	end
end

--- Draws `label` as a title name of `rarity` ("Epic"; unknown: Common). Cheap
--- to call again on every render: nothing is rebuilt when nothing changed.
function TitleLook.apply(label: TextLabel, rarity: string, options: Options?)
	local opts: Options = options or {}
	local dim = opts.dim == true
	local wantsMove = TitleStyle.animated(rarity) and not dim and opts.still ~= true
	local entry = entries[label]
	if entry == nil then
		local gradient = label:FindFirstChildOfClass("UIGradient")
		if gradient == nil then
			gradient = Gui.make("UIGradient", { Name = "RarityGradient" }, label)
		end
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke == nil then
			stroke = Gui.make("UIStroke", { Name = "TextStroke" }, label)
		end
		local s = stroke :: UIStroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Transparency = 0
		local made: Entry = {
			rarity = "",
			moving = false,
			dim = false,
			gradient = gradient :: UIGradient,
			stroke = s,
			base = opts.thickness or (if s.Thickness > 0 then s.Thickness else Gui.TEXT_STROKE),
			root = nil,
			destroying = nil,
		}
		made.destroying = label.Destroying:Connect(function()
			leave(label)
			entries[label] = nil
		end)
		entries[label] = made
		entry = made
		label.TextColor3 = Color3.new(1, 1, 1)
		if opts.keepFont ~= true then
			label.FontFace = Gui.font
		end
	end
	local e = entry :: Entry
	if opts.thickness then
		e.base = opts.thickness
	end
	if e.rarity == rarity and e.dim == dim and e.moving == wantsMove then
		if wantsMove then
			join(label) -- back in the loop if it had left it (parent lost)
		end
		return
	end
	e.rarity = rarity
	e.dim = dim
	e.moving = wantsMove
	label.TextTransparency = if dim then TitleLook.DIM else 0
	-- the still look (and the first frame of a moving one)
	local frame = TitleStyle.frame(rarity, 0)
	paint(e, frame, sequence(frame.keys))
	if wantsMove then
		join(label)
	else
		leave(label)
	end
end

--- The outline of `label` follows its height: `perHundred` px of outline per
--- 100 px of label (between 1 and 5 px). For world labels sized in studs,
--- whose text shrinks with the distance while a fixed outline would not.
function TitleLook.fitStroke(label: TextLabel, perHundred: number): RBXScriptConnection
	local function fit()
		local px = math.clamp(label.AbsoluteSize.Y * perHundred / 100, 1, 5)
		local entry = entries[label]
		if entry then
			entry.base = px
			if not entry.moving then
				entry.stroke.Thickness = px
			end
		else
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = px
			end
		end
	end
	fit()
	return label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

--- A border (a UIStroke in Border mode, a card's frame) in the rarity's
--- gradient, still: white stroke under a UIGradient from `from` to `to`.
function TitleLook.border(stroke: UIStroke, rarity: string)
	stroke.Color = Color3.new(1, 1, 1)
	local gradient = stroke:FindFirstChildOfClass("UIGradient")
	if gradient == nil then
		gradient = Gui.make("UIGradient", { Name = "RarityGradient" }, stroke)
	end
	local frame = TitleStyle.frame(rarity, 0)
	local r = TitleStyle.rarity(rarity)
	local g = gradient :: UIGradient
	g.Color = ColorSequence.new(color3(r.from), color3(r.to))
	g.Rotation = if frame.rotation == 0 then 0 else 90
end

--- The rarity's dark outline colour (for a secondary line next to a name).
function TitleLook.strokeColor(rarity: string): Color3
	return color3(TitleStyle.rarity(rarity).stroke)
end

--- How many labels move now (for checks).
function TitleLook.movingCount(): number
	return movingCount
end

return TitleLook
