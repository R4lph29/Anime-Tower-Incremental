--!strict
-- Les Quais, client: the "Top Boosters of the month" board (rule 108) near the
-- spawn. ServerBoostService builds the plank (Workspace.TopBoostersBoard.Board)
-- and writes on it the month's top 10 (attribute TopBoosters, JSON rows from
-- ServerBoost.boardRows) and the month ("2026-12"), read every 60 s. This
-- controller only draws them: a SurfaceGui fixed FLAT on the plank's front face
-- (rule 24), in the Stud UI kit's look: a gold stud header with the trophy
-- sticker overflowing its corner, the month under it, then ten dark rows (gold,
-- silver and bronze trophies for the first three), the name, the count.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local UI = Stud.UI
local T = QuaisText.boost
local Board = QuaisTuning.ServerBoost.board

local BOARD_MODEL = "TopBoostersBoard"
local PIXELS_PER_STUD = 100 -- 12 x 9.5 studs: a 1200 x 950 canvas
local HEADER = 200
local ROW = 60
local ROW_GAP = 6
local PAD = 26
local GOLD_TEXT = Color3.fromRGB(255, 214, 72)
local MEDALS = {
	Stud.icon("Item/Trophy/Golden Trophy 1st Outline"),
	Stud.icon("Item/Trophy/Silver Trophy 1st Outline"),
	Stud.icon("Item/Trophy/Bronze Trophy 1st Outline"),
}

local QuaisBoostersBoardController = Knit.CreateController({
	Name = "QuaisBoostersBoardController",
})

type RowUi = { frame: Frame, rank: TextLabel, medal: ImageLabel, name: TextLabel, count: TextLabel }

local function build(part: BasePart, trove: any): (SurfaceGui, { [string]: TextLabel }, { RowUi })
	local width = part.Size.X * PIXELS_PER_STUD
	local surface = Instance.new("SurfaceGui")
	surface.Name = "QuaisTopBoosters"
	surface.Adornee = part
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = PIXELS_PER_STUD
	surface.LightInfluence = 0
	surface.MaxDistance = 160
	surface.ResetOnSpawn = false
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	trove:Add(surface)

	-- the body: the kit's dark glass, a thin light second frame
	local body = UI.new("Frame", {
		Name = "Corps",
		BackgroundColor3 = Color3.fromRGB(16, 14, 28),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, surface)
	UI.Corner(body, 6)
	UI.Stroke(body, Color3.fromRGB(8, 6, 14), 6)
	UI.InnerLine(body, "Liseré", 10, Color3.new(1, 1, 1), 2, 0.75, 4, 2)

	-- the gold stud header, the trophy overflowing its top left corner
	UI.StudPanel(body, {
		Name = "Entete",
		Size = UDim2.new(1, -2 * PAD, 0, HEADER - 40),
		Position = UDim2.fromOffset(PAD, PAD),
		Gradient = "gold",
		ZIndex = 2,
	})
	UI.Image(body, MEDALS[1], {
		Name = "Icone",
		Size = UDim2.fromOffset(190, 190),
		Position = UDim2.fromOffset(PAD + 70, PAD + 60),
		Rotation = -10,
		ZIndex = 6,
	})
	local labels: { [string]: TextLabel } = {}
	labels.title = UI.ShadowText(body, T.boardTitle, {
		Name = "Titre",
		TextSize = 104,
		Stroke = Color3.fromRGB(70, 40, 0),
		Thickness = 5,
		Offset = 4,
		Size = UDim2.new(1, -330, 0, 120),
		Position = UDim2.new(0.5, 70, 0, PAD + 78),
		ZIndex = 5,
	})
	labels.month = UI.Text(body, "", {
		Name = "Mois",
		Font = "Bold",
		TextSize = 42,
		Color = GOLD_TEXT,
		Stroke = Color3.fromRGB(20, 12, 0),
		Thickness = 3,
		Size = UDim2.new(1, -2 * PAD, 0, 46),
		Position = UDim2.new(0.5, 0, 0, HEADER + 6),
		ZIndex = 5,
	})
	labels.empty = UI.Text(body, T.boardEmpty, {
		Name = "Vide",
		Font = "Bold",
		TextSize = 56,
		Size = UDim2.new(1, -4 * PAD, 0, 160),
		Position = UDim2.new(0.5, 0, 0.55, 0),
		ZIndex = 5,
	})
	labels.empty.TextWrapped = true

	local rows: { RowUi } = {}
	local top = HEADER + 50
	for i = 1, Board.top do
		local frame = UI.new("Frame", {
			Name = `Ligne{i}`,
			BackgroundColor3 = if i % 2 == 1
				then Color3.fromRGB(34, 30, 54)
				else Color3.fromRGB(26, 23, 42),
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(width - 2 * PAD, ROW),
			Position = UDim2.fromOffset(PAD, top + (i - 1) * (ROW + ROW_GAP)),
			ZIndex = 3,
			Visible = false,
		}, body)
		UI.Corner(frame, 6)
		UI.Stroke(frame, Color3.fromRGB(6, 4, 12), 3)
		local medal = UI.Image(frame, MEDALS[i] or "", {
			Name = "Medaille",
			Size = UDim2.fromOffset(ROW + 6, ROW + 6),
			Position = UDim2.new(0, 46, 0.5, -2),
			Rotation = -8,
			ZIndex = 5,
		})
		medal.Visible = MEDALS[i] ~= nil
		local rank = UI.Text(frame, `#{i}`, {
			Name = "Rang",
			TextSize = 44,
			Size = UDim2.fromOffset(80, ROW),
			Position = UDim2.new(0, 46, 0.5, 0),
			ZIndex = 6,
		})
		rank.Visible = MEDALS[i] == nil
		local name = UI.Text(frame, "", {
			Name = "Nom",
			TextSize = 44,
			AlignX = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, -400, 1, 0),
			Position = UDim2.new(0, 100, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			ZIndex = 6,
		})
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local count = UI.Text(frame, "", {
			Name = "Nombre",
			TextSize = 44,
			Color = GOLD_TEXT,
			Stroke = Color3.fromRGB(40, 24, 0),
			AlignX = Enum.TextXAlignment.Right,
			Size = UDim2.fromOffset(260, ROW),
			Position = UDim2.new(1, -24, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			ZIndex = 6,
		})
		table.insert(
			rows,
			{ frame = frame, rank = rank, medal = medal, name = name, count = count }
		)
	end

	surface.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return surface, labels, rows
end

local function render(part: BasePart, labels: { [string]: TextLabel }, rows: { RowUi })
	local month = part:GetAttribute(Board.monthAttribute)
	labels.month.Text =
		string.format(T.boardMonth, if type(month) == "string" then month else "...")
	local data: any = {}
	local raw = part:GetAttribute(Board.dataAttribute)
	if type(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(decoded) == "table" then
			data = decoded
		end
	end
	labels.empty.Visible = #data == 0
	for i, row in rows do
		local entry = data[i]
		row.frame.Visible = type(entry) == "table"
		if type(entry) == "table" then
			row.name.Text = tostring(entry.name or "")
			local n = tonumber(entry.count) or 0
			row.count.Text = if n == 1 then T.boardOne else string.format(T.boardMany, tostring(n))
		end
	end
end

function QuaisBoostersBoardController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	task.spawn(function()
		local model = workspace:WaitForChild(BOARD_MODEL, 60)
		local part = model and model:WaitForChild("Board", 10)
		if part == nil or not part:IsA("BasePart") then
			return
		end
		local ok, surface, labels, rows = pcall(build, part, trove)
		if not ok then
			warn(`[Boost] Top Boosters board not drawn: {surface}`)
			return
		end
		local function redraw()
			local drawn, err = pcall(render, part, labels, rows)
			if not drawn then
				warn(`[Boost] Top Boosters board: {err}`)
			end
		end
		redraw()
		trove:Add(part:GetAttributeChangedSignal(Board.dataAttribute):Connect(redraw))
		trove:Add(part:GetAttributeChangedSignal(Board.monthAttribute):Connect(redraw))
		trove:Add(part.AncestryChanged:Connect(function()
			if part.Parent == nil then
				surface:Destroy()
			end
		end))
	end)
end

return QuaisBoostersBoardController
