--!strict
-- Les Quais, client: the titles index of the titres room (reference 38), a big
-- board FIXED FLAT on the wall (a SurfaceGui, not camera-facing), built with
-- the roblox-ui skill (ui/TitlesIndex.json -> Screens/TitlesIndex.model.json).
-- Header "Titles Index" and "N/M found", then three columns of cells: the
-- title's name in its rarity colour, "1/N" under it and "xN" (times rolled)
-- at the right. Mounted on the layout board `boards.titresIndex` (the part
-- BoardSupport_titresIndex) once the world has it; until then on the back
-- face of the existing Sign_titres. From QuaisView.titlesIndex.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local WallMount = require(script.Parent.Parent.QuaisUi.WallMount)

local CELLS = 18
local BOARD_NAMES = { "BoardSupport_titresIndex", "Board_titresIndex" }
local FALLBACK_AFTER = 8 -- seconds before the old sign is used
local GREEN = Color3.fromRGB(150, 240, 72)

local QuaisTitlesBoardController = Knit.CreateController({
	Name = "QuaisTitlesBoardController",
})

function QuaisTitlesBoardController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local surface: SurfaceGui? = nil
	local ui: { [string]: TextLabel } = {}
	local cells: { { frame: GuiObject, name: TextLabel, odds: TextLabel, count: TextLabel } } = {}

	local function render(snap: any)
		if surface == nil then
			return
		end
		local index = QuaisView.titlesIndex(snap)
		Gui.setText(ui.IndexTitle, index.title)
		Gui.setText(ui.IndexFound, index.found)
		for i, cell in cells do
			local data = index.cells[i]
			cell.frame.Visible = data ~= nil
			if data then
				Gui.setText(cell.name, data.name)
				Gui.setText(cell.odds, data.odds)
				Gui.setText(cell.count, data.count)
				cell.name.TextColor3 = Color3.fromRGB(data.color.r, data.color.g, data.color.b)
				cell.count.TextColor3 = if data.found then GREEN else Gui.colors.muted
			end
		end
	end

	local function mount(part: BasePart, face: Enum.NormalId)
		if surface then
			surface:Destroy()
			surface = nil
		end
		local made = Screen.mountSurface("TitlesIndex", trove, part, face)
		if made == nil then
			return
		end
		made.MaxDistance = 220
		local function find(name: string): Instance
			local found = made:FindFirstChild(name, true)
			assert(found, `TitlesIndex has no {name}`)
			return found
		end
		ui.IndexTitle = find("IndexTitle") :: TextLabel
		ui.IndexFound = find("IndexFound") :: TextLabel
		cells = {}
		for i = 1, CELLS do
			table.insert(cells, {
				frame = find(`Cell{i}`) :: GuiObject,
				name = find(`Name{i}`) :: TextLabel,
				odds = find(`Odds{i}`) :: TextLabel,
				count = find(`Count{i}`) :: TextLabel,
			})
		end
		surface = made
		render(quais:GetSnapshot())
	end

	local onBoard = false
	trove:Add(WallMount.watch(BOARD_NAMES, function(part: BasePart)
		onBoard = true
		mount(part, Enum.NormalId.Front)
	end))
	trove:Add(task.delay(FALLBACK_AFTER, function()
		if onBoard then
			return
		end
		local sign = WallMount.find("Sign_titres")
		if sign then
			mount(sign, Enum.NormalId.Back)
		else
			warn(
				"[Quais] no wall for the titles index: boards.titresIndex and Sign_titres are missing"
			)
		end
	end))

	trove:Connect(quais.Changed, render)
end

return QuaisTitlesBoardController
