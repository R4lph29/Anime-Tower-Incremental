--!strict
-- Les Quais, client: zone 2's incubators room (landing 110) and the
-- observatory's prompts (landing 165), drawn by this client alone, from
-- Zone2View (nothing is decided here; the server checks every click).
--
--  * The upgrade board: game design's frame (the mesh "Tableau des
--    améliorations", three dark windows under a winged sun, concept
--    ui/concepts/zone2/03_room110_incubators.png) stands where the server's
--    support Workspace.Quais.Zone2.BoardSupport_incubateurs is, and hides it.
--    So the page is drawn on a local part just in front of the frame's
--    windows: a SurfaceGui in PlayerGui (so its buttons take clicks), one
--    window per upgrade (Relic Value, Spin Speed, Money Boost): its sticker,
--    name, level and a green button with the price in relics (grey at MAX or
--    when the relics do not pay it). A click sends UpgradeIncubator(key).
--  * The next machine to buy has a ProximityPrompt on its foot ("Buy
--    Incubator", its price): BuyIncubator().
--  * A label over each machine (QuaisWorld.machines): its tornado's progress
--    while it spins, "READY +N relics" and "Step on the red plate" when it is
--    ready (the plate is the server's: QuaisServerLogic.touchPlate), the price
--    of the next machine to buy, "Locked" for the others. Hidden while the
--    room is shut. A relics notice (kind "relics", id the machine) floats
--    "+N relics" over its machine.
--  * The observatory's three ProximityPrompts (Workspace.Quais.Speciales,
--    built by the server): their ObjectText and ActionText are rewritten
--    here with the level and the price (Zone2View.specialPrompt).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local UI = Stud.UI
local T = QuaisText.zone2.incubators

local WAIT = 30 -- seconds to wait for the server's zone 2 parts
local PIXELS_PER_STUD = 100
-- the frame's three windows, in the support's frame (studs): their whole
-- width and height, how far below the support's centre, how far in front
local WINDOWS = Vector2.new(13.4, 3.9)
local WINDOWS_DROP = 0.75
local WINDOWS_OUT = 0.55
local WINDOW_GAP = 0.3 -- studs between two windows (the gold posts)
local BOARD_DISTANCE = 160
local LABEL_HEIGHT = 11 -- studs over a machine's foot
local LABEL_DISTANCE = 120
local PROMPT_HEIGHT = 3 -- studs over a machine's foot, the buy prompt
local GOLD_TEXT = Color3.fromRGB(255, 214, 72)
local READY_GREEN = Color3.fromRGB(150, 240, 72)
local MUTED = Color3.fromRGB(190, 190, 200)
local UPGRADE_ICONS = {
	value = "Currency/Crystal/Crystal Yellow Outline",
	speed = "Item/Clock/Clock 1st Outline",
	money = "Currency/Cash/Green Cash 1st Outline",
}

local QuaisIncubatorsController = Knit.CreateController({
	Name = "QuaisIncubatorsController",
})

type Column = {
	key: string,
	name: TextLabel,
	level: TextLabel,
	button: any,
}

local function icon(path: string): string
	local ok, id = pcall(Stud.icon, path)
	return if ok and type(id) == "string" then id else ""
end

local function buildBoard(support: BasePart, trove: any, onClick: (key: string) -> ()): { Column }
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("QuaisIncubatorsBoard")
	if old then
		old:Destroy()
	end
	-- the local face in front of the frame's windows
	local face = Instance.new("Part")
	face.Name = "QuaisIncubatorsBoardFace"
	face.Anchored = true
	face.CanCollide = false
	face.CanQuery = false
	face.CanTouch = false
	face.CastShadow = false
	face.Transparency = 1
	face.Size = Vector3.new(WINDOWS.X, WINDOWS.Y, 0.05)
	face.CFrame = support.CFrame * CFrame.new(0, -WINDOWS_DROP, -WINDOWS_OUT)
	face.Parent = Workspace
	trove:Add(face)

	local surface = Instance.new("SurfaceGui")
	surface.Name = "QuaisIncubatorsBoard"
	surface.Adornee = face
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = PIXELS_PER_STUD
	surface.LightInfluence = 0
	surface.MaxDistance = BOARD_DISTANCE
	surface.ResetOnSpawn = false
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	trove:Add(surface)

	local gap = WINDOW_GAP * PIXELS_PER_STUD
	local width = (WINDOWS.X * PIXELS_PER_STUD - 2 * gap) / 3
	local height = WINDOWS.Y * PIXELS_PER_STUD
	local columns: { Column } = {}
	for i, key in Zone2View.UPGRADES do
		local window = UI.new("Frame", {
			Name = `Fenetre_{key}`,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, height),
			Position = UDim2.fromOffset((i - 1) * (width + gap), 0),
		}, surface)
		UI.Image(window, icon(UPGRADE_ICONS[key]), {
			Name = "Icone",
			Size = UDim2.fromOffset(140, 140),
			Position = UDim2.fromOffset(84, 92),
			Rotation = -8,
			ZIndex = 6,
		})
		local name = UI.Text(window, "", {
			Name = "Nom",
			Size = UDim2.new(1, -175, 0, 64),
			Position = UDim2.new(0, 160, 0, 62),
			AnchorPoint = Vector2.new(0, 0.5),
			AlignX = Enum.TextXAlignment.Left,
			Max = 56,
			ZIndex = 7,
		})
		local level = UI.Text(window, "", {
			Name = "Niveau",
			Size = UDim2.new(1, -175, 0, 46),
			Position = UDim2.new(0, 160, 0, 122),
			AnchorPoint = Vector2.new(0, 0.5),
			AlignX = Enum.TextXAlignment.Left,
			Max = 42,
			Color = GOLD_TEXT,
			ZIndex = 7,
		})
		local button = UI.Button(window, {
			Name = "Acheter",
			Theme = "green",
			Size = Vector2.new(width - 50, 120),
			Position = UDim2.new(0.5, 0, 1, -84),
			Text = "-", -- the kit makes its label only for a text
			TextSize = 52,
			ZIndex = 8,
		})
		trove:Add(button.Activated:Connect(function()
			onClick(key)
		end))
		table.insert(columns, { key = key, name = name, level = level, button = button })
	end

	surface.Parent = playerGui
	return columns
end

type Label = {
	gui: BillboardGui,
	text: TextLabel,
	sub: TextLabel,
	bar: Frame,
	fill: Frame,
	anchor: BasePart,
	lock: ImageLabel, -- the padlock of a machine not yet buyable (concept 03)
	prompt: ProximityPrompt, -- buys this machine while it is the next one
}

local function buildLabel(folder: Instance, index: number, foot: QuaisWorld.Pos): Label
	local anchor = Instance.new("Part")
	anchor.Name = `IncubatorLabel_{index}`
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(foot.x, foot.y + LABEL_HEIGHT, foot.z)
	anchor.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(260, 96)
	gui.LightInfluence = 0
	gui.MaxDistance = LABEL_DISTANCE
	gui.AlwaysOnTop = false
	gui.ResetOnSpawn = false
	gui.Parent = anchor
	local text = UI.Text(gui, "", {
		Name = "Etat",
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.new(0.5, 0, 0, 20),
		Max = 34,
		Thickness = 3,
	})
	local sub = UI.Text(gui, "", {
		Name = "Aide",
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.new(0.5, 0, 0, 82),
		Max = 22,
		Font = "Bold",
		Color = MUTED,
	})
	local bar = UI.ProgressBar(gui, {
		Name = "Tornade",
		Size = UDim2.fromOffset(220, 26),
		Position = UDim2.new(0.5, 0, 0, 58),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Progress = 0,
		Text = "",
	})
	local lock = UI.Image(gui, icon("Item/Lock/Lock 1st Outline"), {
		Name = "Cadenas",
		Size = UDim2.fromOffset(64, 64),
		Position = UDim2.new(0.5, 0, 0, 48),
		ZIndex = 6,
	})
	lock.Visible = false
	-- the kit's ProgressBar always holds its fill
	local fill = bar:FindFirstChild("Remplissage")
	assert(fill and fill:IsA("Frame"), "the kit's ProgressBar has no Remplissage")
	-- the buy prompt, low on the machine (a local part: the click is sent
	-- to the server, which checks the relics)
	local base = Instance.new("Part")
	base.Name = `IncubatorPrompt_{index}`
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Transparency = 1
	base.Size = Vector3.new(1, 1, 1)
	base.CFrame = CFrame.new(foot.x, foot.y + PROMPT_HEIGHT, foot.z)
	base.Parent = folder
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = T.next
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = base
	return {
		lock = lock,
		prompt = prompt,
		gui = gui,
		text = text,
		sub = sub,
		bar = bar,
		fill = fill,
		anchor = anchor,
	}
end

function QuaisIncubatorsController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local stopped = false
	trove:Add(function()
		stopped = true
	end)

	local board: { Column }? = nil
	local labels: { Label } = {}

	-- the board -------------------------------------------------------------------

	local function onClick(key: string)
		quais:Request(`UpgradeIncubator:{key}`, nil, "UpgradeIncubator", key)
	end

	local function setButton(button: any, text: string, live: boolean)
		UI.SetButtonText(button, text)
		UI.Recolor(button, if live then "green" else "gray")
		UI.SetDisabled(button, not live)
	end

	local function renderBoard(snap: any)
		local ui = board
		if ui == nil then
			return
		end
		local view = Zone2View.incubatorBoard(snap)
		for i, column in ui do
			local row = view.upgrades[i]
			column.name.Text = row.name
			-- the money window also says the boost it gives now
			column.level.Text = if column.key == "money"
				then `{row.level}  {view.moneyBoost}`
				else row.level
			setButton(column.button, row.price, row.affordable)
		end
	end

	-- the machines' labels -------------------------------------------------------

	local function renderLabels(snap: any)
		local list = Zone2View.machines(snap, #labels)
		for i, label in labels do
			local m = list[i]
			label.gui.Enabled = m ~= nil and m.state ~= "hidden"
			if m == nil or m.state == "hidden" then
				label.prompt.Enabled = false
				continue
			end
			label.text.Text = m.text
			label.sub.Text = m.sub
			label.text.TextColor3 = if m.state == "ready"
				then READY_GREEN
				elseif m.state == "locked" then MUTED
				else Color3.new(1, 1, 1)
			label.bar.Visible = m.state == "spinning"
			-- a machine that cannot be bought yet: only its padlock
			local later = m.state == "locked" and not m.buyable
			label.lock.Visible = later
			label.text.Visible = not later
			label.prompt.Enabled = m.buyable
			label.prompt.ActionText = m.text
			label.fill.Size = UDim2.new(m.progress, 0, 1, 0)
		end
	end

	-- a relics notice floats "+N relics" over its machine
	local function floatOver(index: number, text: string)
		local label = labels[index]
		if label == nil then
			return
		end
		local pop = UI.Text(label.gui, text, {
			Name = "Gain",
			Size = UDim2.new(1, 0, 0, 40),
			Position = UDim2.new(0.5, 0, 0, 0),
			Max = 36,
			Color = GOLD_TEXT,
			Thickness = 3,
			ZIndex = 9,
		})
		local tween = TweenService:Create(
			pop,
			TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, -60), TextTransparency = 1 }
		)
		tween.Completed:Once(function()
			pop:Destroy()
		end)
		tween:Play()
	end

	-- the observatory's prompts ----------------------------------------------------

	local prompts: { [string]: ProximityPrompt } = {}

	local function renderPrompts(snap: any)
		for key, prompt in prompts do
			local view = Zone2View.specialPrompt(snap, key)
			prompt.ObjectText = view.objectText
			prompt.ActionText = view.actionText
			prompt.Enabled = not view.maxed
		end
	end

	local function render(snap: any)
		renderBoard(snap)
		renderLabels(snap)
		renderPrompts(snap)
	end

	-- the server's parts, waited for off the main path -----------------------------

	task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local zone2 = if quaisFolder then quaisFolder:WaitForChild("Zone2", WAIT) else nil
		if stopped then
			return
		end
		local support = if zone2 then zone2:WaitForChild("BoardSupport_incubateurs", WAIT) else nil
		if stopped then
			return
		end
		if support and support:IsA("BasePart") then
			board = buildBoard(support, trove, onClick)
		else
			warn("[Quais] the incubators' board support is missing")
		end
		render(quais:GetSnapshot())
	end)

	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "QuaisIncubatorLabels"
	folder.Parent = Workspace
	for i, foot in QuaisWorld.machines() do
		local label = buildLabel(folder, i, foot)
		table.insert(labels, label)
		trove:Connect(label.prompt.Triggered, function()
			quais:Request("BuyIncubator", nil, "BuyIncubator")
		end)
	end

	task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local specials = if quaisFolder then quaisFolder:WaitForChild("Speciales", WAIT) else nil
		if specials == nil or stopped then
			return
		end
		local function add(part: Instance)
			local key = part:GetAttribute("Speciale")
			local prompt = part:FindFirstChildOfClass("ProximityPrompt")
				or part:WaitForChild("ProximityPrompt", 5)
			if type(key) == "string" and prompt and prompt:IsA("ProximityPrompt") then
				prompts[key] = prompt
			end
		end
		for _, part in specials:GetChildren() do
			add(part)
		end
		trove:Connect(specials.ChildAdded, function(part: Instance)
			add(part)
			renderPrompts(quais:GetSnapshot())
		end)
		renderPrompts(quais:GetSnapshot())
	end)

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
	trove:Connect(quais.Notices, function(notice: any)
		local index, text = Zone2View.relicNotice(notice)
		if index and text then
			floatOver(index, text)
		end
	end)
end

return QuaisIncubatorsController
