--!strict
-- Les Quais, client: the titles inventory (button "Titres" of the left menu),
-- from QuaisView.titles. Every title of the roulette in roulette order: an
-- owned one has "Équiper" (EquipTitle) or "Retirer" (UnequipTitle), enabled
-- from canEquip / canUnequip; one not drawn yet is greyed, without button.
-- The header shows the two slots; the "Roll" button opens the title reel
-- (QuaisReelController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui
local ROW_HEIGHT = 56

local QuaisTitlesController = Knit.CreateController({
	Name = "QuaisTitlesController",
})

local window: Gui.Window? = nil

--- Opens or closes the window.
function QuaisTitlesController:Toggle()
	if window then
		window:toggle()
	end
end

function QuaisTitlesController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "Titres", T.titles, {
		size = UDim2.new(0.42, 0, 0.6, 0),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(280, 240),
		max = Vector2.new(520, 560),
	})
	window = w

	local header = Gui.label(w.body, { LayoutOrder = -1, TextColor3 = Gui.colors.muted })
	Gui.button(w.body, QuaisText.reel.open, function()
		Knit.GetController("QuaisReelController"):Open()
	end, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 36) }, "gold")
	local empty = Gui.label(w.body, {
		LayoutOrder = 1,
		Text = T.noTitle,
		TextColor3 = Gui.colors.muted,
		Visible = false,
	})

	local rows = Gui.keyedList()

	local function createRow(item: QuaisView.TitleRow): any
		local frame = Gui.row(w.body, ROW_HEIGHT)
		Gui.padding(frame, 6)
		local name = Gui.label(frame, {
			Size = UDim2.new(0.62, 0, 0, 20),
		})
		local detail = Gui.label(frame, {
			FontFace = Gui.fontBold,
			TextSize = 13,
			TextColor3 = Gui.colors.muted,
			Position = UDim2.new(0, 0, 0, 22),
			Size = UDim2.new(0.62, 0, 0, 20),
		})
		local row: any = { frame = frame, name = name, detail = detail, action = nil }
		local id = item.id
		row.button = Gui.button(frame, "", function()
			local method = row.action
			if method then
				quais:Request(`Title:{id}`, nil, method, id)
			end
		end, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.new(0.36, -4, 0, 30),
		})
		row.state = Gui.label(frame, {
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Gui.colors.muted,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.new(0.36, -4, 0, 30),
		})
		return row
	end

	local function updateRow(row: any, item: QuaisView.TitleRow)
		Gui.setText(row.name, item.name)
		Gui.setText(row.detail, if item.effect then `{item.odds} · {item.effect}` else item.odds)
		row.name.TextColor3 = if item.owned then Gui.colors.text else Gui.colors.muted
		Gui.setVisible(row.button, item.owned)
		Gui.setVisible(row.state, not item.owned)
		if item.equipped then
			row.action = "UnequipTitle"
			Gui.setText(row.button, T.unequip)
			Gui.setEnabled(row.button, item.canUnequip, "red")
		elseif item.owned then
			row.action = "EquipTitle"
			Gui.setText(row.button, T.equip)
			Gui.setEnabled(row.button, item.canEquip)
		else
			row.action = nil
			Gui.setText(row.state, T.notOwned)
		end
	end

	local function render(snap: any)
		local view = QuaisView.titles(snap)
		Gui.setText(header, string.format(T.slots, view.slots, view.equippedCount))
		Gui.setVisible(empty, #view.owned == 0)
		Gui.sync(rows, view.all, "id", createRow, updateRow, 1)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisTitlesController
