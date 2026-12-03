--!strict
-- Les Quais, client: the titles page of the titres room, an info page like the
-- den's loot page (screen TitlesBoard, built from ui/TitlesBoard.json): a
-- portrait BillboardGui, fixed in place, facing the camera, mounted on the
-- titres room's existing sign part (Workspace.Quais.Signs.Sign_titres) and
-- offset beside the panel drawn there, so it never covers it. Big title, titles
-- found, one line per title (name in its rarity colour, odds, Owned in green /
-- Equipped in gold / nothing), a big green roll-price footer. From
-- QuaisView.titlesBoard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)

local PAGE_STUDS = Vector2.new(9, 13)
local PAGE_DISTANCE = 200
-- world studs from the sign's centre: 15 across (the sign is 20 wide, the page
-- 9: it clears it), a stud towards the entry
local PAGE_OFFSET = Vector3.new(-15, 0, -1)
local WAIT = 30
local OWNED_GREEN = Color3.fromRGB(150, 240, 72)

local QuaisTitlesBoardController = Knit.CreateController({
	Name = "QuaisTitlesBoardController",
})

function QuaisTitlesBoardController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local ui: { [string]: TextLabel } = {}
	local rows: { { frame: GuiObject, name: TextLabel, odds: TextLabel, state: TextLabel } } = {}
	local mounted = false

	local function render(snap: any)
		if not mounted then
			return
		end
		local board = QuaisView.titlesBoard(snap)
		Gui.setText(ui.TitlesTitle, board.title)
		Gui.setText(ui.Found, board.subtitle)
		Gui.setText(ui.RollPrice, board.footer)
		ui.RollPrice.TextColor3 = Gui.colors.pill -- the big green footer
		for i, line in rows do
			local row = board.rows[i]
			line.frame.Visible = row ~= nil
			if row then
				Gui.setText(line.name, row.name)
				Gui.setText(line.odds, row.odds)
				Gui.setText(line.state, row.state)
				line.name.TextColor3 = Color3.fromRGB(row.color.r, row.color.g, row.color.b)
				line.state.TextColor3 = if row.equipped then Gui.colors.gold else OWNED_GREEN
			end
		end
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("Quais", WAIT)
		local signs = if folder then folder:WaitForChild("Signs", WAIT) else nil
		local sign = if signs then signs:WaitForChild("Sign_titres", WAIT) else nil
		if sign == nil or not sign:IsA("BasePart") then
			warn("[Quais] the titres sign is missing: no titles page")
			return
		end
		local page = Screen.mountBillboard("TitlesBoard", trove, sign, PAGE_STUDS, PAGE_DISTANCE)
		if page == nil then
			return
		end
		page.StudsOffsetWorldSpace = PAGE_OFFSET
		local function find(name: string): Instance
			local found = page:FindFirstChild(name, true)
			assert(found, `TitlesBoard has no {name}`)
			return found
		end
		for _, name in { "TitlesTitle", "Found", "RollPrice" } do
			ui[name] = find(name) :: TextLabel
		end
		for i = 1, 6 do
			table.insert(rows, {
				frame = find(`TRow{i}`) :: GuiObject,
				name = find(`TName{i}`) :: TextLabel,
				odds = find(`TOdds{i}`) :: TextLabel,
				state = find(`TState{i}`) :: TextLabel,
			})
		end
		mounted = true
		render(quais:GetSnapshot())
	end)

	trove:Connect(quais.Changed, render)
end

return QuaisTitlesBoardController
