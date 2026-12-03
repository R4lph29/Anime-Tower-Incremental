--!strict
-- Les Quais, client: the skill tree window (button "Tree" of the left menu, and
-- a prompt in the arbre room). Works from any room: the nodes are bought by
-- clicking them (BuyNode, validated by the server). The whole tree lies on one
-- canvas (1050 x 620, scaled to fit the window): round stud-style buttons joined
-- by lines, from QuaisView.tree. A node is owned (green), buyable and
-- affordable (gold, pulsing softly), buyable but too expensive (dim gold) or
-- locked (grey: no owned neighbour). Hovering or tapping a node shows its card:
-- name, description, price and currency, state. A tap on a touch screen
-- selects; a second tap buys. The currency counters are at the top.
-- The window is built from the Gui kit in code (the nodes come from the layout:
-- the roblox-ui JSON pipeline has no way to draw a graph of ~30 nodes).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui

local CANVAS = Vector2.new(1050, 620) -- the reference size the nodes are laid out on
local NODE = 80 -- px, a node's diameter
local BAR = 40 -- px, the currency counters on top
local CARD = Vector2.new(300, 150)
local PROMPT_DISTANCE = 16

local COLORS = {
	owned = { face = Color3.fromRGB(96, 232, 122), ring = Color3.fromRGB(22, 104, 30) },
	buy = { face = Color3.fromRGB(255, 210, 63), ring = Color3.fromRGB(217, 116, 11) },
	poor = { face = Color3.fromRGB(150, 118, 52), ring = Color3.fromRGB(88, 64, 26) },
	locked = { face = Color3.fromRGB(52, 66, 82), ring = Color3.fromRGB(26, 38, 48) },
}
local LINE = {
	both = Color3.fromRGB(96, 232, 122), -- both ends owned
	one = Color3.fromRGB(255, 210, 63), -- one end owned: the way to the next
	none = Color3.fromRGB(44, 60, 74),
}

local QuaisTreeController = Knit.CreateController({
	Name = "QuaisTreeController",
})

local window: Gui.Window? = nil

--- Opens or closes the window.
function QuaisTreeController:Toggle()
	if window then
		window:toggle()
	end
end

--- Whether the window is shown (the find toasts keep out of its way).
function QuaisTreeController:IsOpen(): boolean
	return window ~= nil and window:isOpen()
end

--- Opens the window (nothing if it is open).
function QuaisTreeController:Open()
	if window then
		window:setOpen(true)
	end
end

type NodeUi = {
	button: TextButton,
	ring: UIStroke,
	name: TextLabel,
	pulse: UIScale,
	state: string,
}

function QuaisTreeController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "Tree", T.treeTitle, {
		size = UDim2.new(0.9, 0, 0.9, 0),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(640, 420),
		max = Vector2.new(1240, 780),
	})
	window = w
	-- the tree is drawn on its own canvas, not in the window's scrolling list
	w.body.Visible = false
	local content: Frame = Gui.make("Frame", {
		Name = "Tree",
		BackgroundTransparency = 1,
		Position = w.body.Position,
		Size = w.body.Size,
	}, w.frame)

	-- the currency counters
	local bar: Frame = Gui.make("Frame", {
		Name = "Counters",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, BAR),
	}, content)
	Gui.listLayout(bar, 12, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local function counter(order: number, color: Color3): TextLabel
		local pill: Frame = Gui.make("Frame", {
			LayoutOrder = order,
			BackgroundColor3 = Gui.colors.row,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 240, 0, 34),
		}, bar)
		Gui.corner(pill, 17)
		Gui.stroke(pill, Gui.colors.rowStroke, 2)
		return Gui.label(pill, {
			Size = UDim2.fromScale(1, 1),
			TextSize = 20,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = color,
		})
	end
	local moneyLabel = counter(1, Gui.colors.pill)
	local jetonsLabel = counter(2, Gui.colors.gold)

	-- the canvas, scaled to fit the room under the counters
	local area: Frame = Gui.make("Frame", {
		Name = "Area",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.new(0, 0, 0, BAR + 6),
		Size = UDim2.new(1, 0, 1, -(BAR + 6)),
	}, content)
	local canvas: Frame = Gui.make("Frame", {
		Name = "Canvas",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(CANVAS.X, CANVAS.Y),
	}, area)
	local scale: UIScale = Gui.make("UIScale", {}, canvas)
	local function fit()
		local size = area.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			scale.Scale = math.min(size.X / CANVAS.X, size.Y / CANVAS.Y)
		end
	end
	trove:Connect(area:GetPropertyChangedSignal("AbsoluteSize"), fit)
	fit()

	-- the card of the node pointed at
	local card: Frame = Gui.make("Frame", {
		Name = "Card",
		BackgroundColor3 = Gui.colors.body,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -6, 1, -6),
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		Visible = false,
		ZIndex = 10,
	}, area)
	Gui.corner(card, 10)
	Gui.stroke(card, Gui.colors.edge, 2)
	Gui.padding(card, 10)
	local cardName = Gui.label(card, {
		Size = UDim2.new(1, 0, 0, 26),
		TextSize = 20,
		TextWrapped = false,
		TextColor3 = Gui.colors.gold,
		ZIndex = 11,
	})
	local cardText = Gui.label(card, {
		FontFace = Gui.fontBold,
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 40),
		TextSize = 16,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 11,
	})
	local cardPrice = Gui.label(card, {
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 17,
		TextWrapped = false,
		ZIndex = 11,
	})
	local cardState = Gui.label(card, {
		Position = UDim2.fromOffset(0, 98),
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 16,
		TextWrapped = false,
		TextColor3 = Gui.colors.muted,
		ZIndex = 11,
	})

	local nodes: { [string]: NodeUi } = {}
	local lines: { { frame: Frame, a: string, b: string } } = {}
	local selected: string? = nil
	local latest: QuaisView.TreeView? = nil
	local byId: { [string]: QuaisView.TreeNode } = {}

	local function showCard(id: string?)
		local node = if id then byId[id] else nil
		if node == nil then
			card.Visible = false
			return
		end
		card.Visible = true
		cardName.Text = node.name
		cardText.Text = node.description
		cardPrice.Text = if node.price and node.currency
			then string.format(T.treePrice, node.price, node.currency)
			else ""
		-- red when it cannot be paid now
		cardPrice.TextColor3 = if node.price and not node.affordable
			then Gui.colors.alert
			else Gui.colors.text
		cardState.Text = (T.treeStates :: any)[node.state]
		cardState.TextColor3 = if node.state == "buy" then Gui.colors.pill else Gui.colors.muted
	end

	local function point(node: QuaisView.TreeNode): Vector2
		return Vector2.new(node.x * CANVAS.X, node.y * CANVAS.Y)
	end

	local function buy(id: string)
		quais:Request(`BuyNode:{id}`, nil, "BuyNode", id)
	end

	-- the lines, drawn once under the nodes, then the nodes
	local function build(view: QuaisView.TreeView)
		local placed: { [string]: QuaisView.TreeNode } = {}
		for _, node in view.nodes do
			placed[node.id] = node
		end
		for _, node in view.nodes do
			for _, other in node.links do
				local to = placed[other]
				if to then
					local a, b = point(node), point(to)
					local delta = b - a
					local frame: Frame = Gui.make("Frame", {
						Name = `Link_{node.id}_{other}`,
						BackgroundColor3 = LINE.none,
						BorderSizePixel = 0,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
						Size = UDim2.fromOffset(delta.Magnitude, 8),
						Rotation = math.deg(math.atan2(delta.Y, delta.X)),
						ZIndex = 1,
					}, canvas)
					table.insert(lines, { frame = frame, a = node.id, b = other })
				end
			end
		end
		for _, node in view.nodes do
			local at = point(node)
			local button: TextButton = Gui.make("TextButton", {
				Name = node.id,
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = COLORS.locked.face,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(NODE, NODE),
				ZIndex = 3,
			}, canvas)
			Gui.corner(button, NODE / 2)
			local ring = Gui.stroke(button, COLORS.locked.ring, 4)
			Gui.gradient(button, { Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190) }, 90)
			local name = Gui.label(button, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -16, 1, -16),
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = node.name,
				ZIndex = 4,
			})
			Gui.scaleText(name, 17, 9)
			local pulse: UIScale = Gui.make("UIScale", { Name = "Pulse" }, button)
			local ui: NodeUi =
				{ button = button, ring = ring, name = name, pulse = pulse, state = "locked" }
			nodes[node.id] = ui
			local id = node.id
			trove:Connect(button.MouseEnter, function()
				if not UserInputService.TouchEnabled then
					selected = id
					showCard(id)
				end
			end)
			trove:Connect(button.Activated, function()
				local wasSelected = selected == id
				selected = id
				showCard(id)
				local state = if byId[id] then byId[id].state else "locked"
				-- a mouse click buys; on a touch screen the second tap does
				if state == "buy" and (wasSelected or not UserInputService.TouchEnabled) then
					buy(id)
				end
			end)
		end
	end

	local function render(snap: any)
		local view = QuaisView.tree(snap)
		latest = view
		table.clear(byId)
		for _, node in view.nodes do
			byId[node.id] = node
		end
		if next(nodes) == nil then
			build(view)
		end
		Gui.setText(moneyLabel, string.format("%s %s", view.money, T.treeMoney))
		Gui.setText(jetonsLabel, string.format("%s %s", view.jetons, T.treeJetons))
		for id, node in byId do
			local ui = nodes[id]
			if ui then
				ui.state = node.state
				local look = COLORS[node.state]
				ui.button.BackgroundColor3 = look.face
				ui.ring.Color = look.ring
				ui.name.TextColor3 = if node.state == "locked" or node.state == "poor"
					then Gui.colors.muted
					else Gui.colors.text
				if node.state ~= "buy" then
					ui.pulse.Scale = 1
				end
			end
		end
		for _, line in lines do
			local a, b = byId[line.a], byId[line.b]
			local owned = (if a and a.state == "owned" then 1 else 0)
				+ (if b and b.state == "owned" then 1 else 0)
			line.frame.BackgroundColor3 = if owned == 2
				then LINE.both
				elseif owned == 1 then LINE.one
				else LINE.none
		end
		if selected then
			showCard(selected)
		end
	end

	-- buyable nodes breathe softly while the window is open
	trove:Connect(RunService.RenderStepped, function()
		if not w:isOpen() then
			return
		end
		local wave = 1 + 0.05 * math.sin(os.clock() * 4)
		for _, ui in nodes do
			if ui.state == "buy" then
				ui.pulse.Scale = wave
			end
		end
	end)

	-- the prompt in the arbre room (client-side: the world has no tile any more)
	local room = QuaisWorld.room("arbre")
	if room then
		local anchor: Part = Gui.make("Part", {
			Name = "QuaisTreePrompt",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Transparency = 1,
			Size = Vector3.new(1, 1, 1),
			Position = Vector3.new(room.center.x, room.floorY + 3, room.center.z),
		}, Workspace)
		trove:Add(anchor)
		local prompt: ProximityPrompt = Gui.make("ProximityPrompt", {
			ActionText = T.treeOpen,
			ObjectText = T.treeTitle,
			HoldDuration = 0,
			RequiresLineOfSight = false,
			MaxActivationDistance = PROMPT_DISTANCE,
		}, anchor)
		trove:Connect(prompt.Triggered, function()
			w:setOpen(true)
		end)
	end

	w.onClose(function()
		selected = nil
		showCard(nil)
	end)

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
	if latest == nil then
		warn("[Quais] the tree window has no snapshot yet")
	end
end

return QuaisTreeController
