--!strict
-- Les Quais, client: the room panel, right side, shown only while the player
-- stands in a room (QuaisView.panel). One line per row: label, detail,
-- level and price, and a buy button only for rows of kind "button"
-- (QuaisClientLogic.rowControl), enabled from `canBuy`; a click sends
-- Buy(id, level + 1) with the level of the snapshot shown at the click.
-- Tree nodes and info rows show their state, never a button.
--
-- In the titres, the roulette block: "Lancer" (RollTitle), the auto-roll
-- toggle (SetAutoRoll) and the cooldown, from QuaisView.roulette.
--
-- The close button hides the panel until the player enters another room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui
local ROW_HEIGHT = 66

local QuaisPanelController = Knit.CreateController({
	Name = "QuaisPanelController",
})

function QuaisPanelController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local window = Gui.window(quais.Root, "RoomPanel", "", {
		size = UDim2.new(0.3, 0, 0.48, 0),
		position = UDim2.new(1, -10, 1, -70),
		anchor = Vector2.new(1, 1),
		min = Vector2.new(270, 200),
		max = Vector2.new(440, 520),
	})

	-- the room the player closed the panel in: it stays closed there
	local closedIn: string? = nil
	local shownRoom: string? = nil
	window.onClose(function()
		closedIn = shownRoom
	end)

	-- Rows -----------------------------------------------------------------------

	local rows = Gui.keyedList()

	local function buy(id: string)
		local level = QuaisClientLogic.expectedLevel(quais:GetSnapshot(), id)
		if level then
			quais:Request(`Buy:{id}`, nil, "Buy", id, level)
		end
	end

	local function createRow(item: QuaisView.Row): any
		local frame = Gui.row(window.body, ROW_HEIGHT)
		Gui.padding(frame, 6)
		local label = Gui.label(frame, {
			Font = Enum.Font.GothamBold,
			Size = UDim2.new(0.62, 0, 0, 20),
		})
		local detail = Gui.label(frame, {
			TextSize = 13,
			TextColor3 = Gui.colors.muted,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.new(0, 0, 0, 20),
			Size = UDim2.new(0.62, 0, 1, -20),
		})
		local info = Gui.label(frame, {
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0.38, -4, 0, 20),
		})
		local id = item.id
		local button = Gui.button(frame, "", function()
			buy(id)
		end, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.new(0.38, -4, 0, 28),
		})
		local state = Gui.label(frame, {
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Gui.colors.muted,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.new(0.38, -4, 0, 28),
		})
		return {
			frame = frame,
			label = label,
			detail = detail,
			info = info,
			button = button,
			state = state,
		}
	end

	local function updateRow(row: any, item: QuaisView.Row)
		Gui.setText(row.label, item.label)
		Gui.setText(row.detail, item.detail)
		local parts = {}
		if item.level then
			table.insert(parts, item.level)
		end
		if item.price then
			table.insert(parts, string.format(T.price, item.price, item.currency or ""))
		end
		Gui.setText(row.info, table.concat(parts, " · "))
		local control = QuaisClientLogic.rowControl(item)
		Gui.setVisible(row.button, control.button)
		Gui.setVisible(row.state, not control.button)
		if control.button then
			Gui.setText(row.button, control.text)
			Gui.setEnabled(row.button, control.enabled)
		else
			Gui.setText(row.state, control.text)
		end
	end

	-- Roulette -------------------------------------------------------------------

	local roulette: Frame = Gui.make("Frame", {
		Name = "Roulette",
		LayoutOrder = 10000,
		BackgroundColor3 = Gui.colors.row,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 84),
		Visible = false,
	}, window.body)
	Gui.corner(roulette)
	Gui.padding(roulette, 6)
	local cooldown = Gui.label(roulette, { Size = UDim2.new(0.6, 0, 0, 20) })
	local price = Gui.label(roulette, {
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.4, 0, 0, 20),
	})
	local rollButton = Gui.button(roulette, T.roll, function()
		quais:Request("RollTitle", nil, "RollTitle")
	end, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(0.4, -4, 0, 30),
	})
	local autoButton = Gui.button(roulette, "", function()
		local view = QuaisView.roulette(quais:GetSnapshot())
		quais:Request("SetAutoRoll", nil, "SetAutoRoll", not view.autoRoll)
	end, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0.6, -4, 0, 30),
		TextSize = 13,
	})

	-- Render ---------------------------------------------------------------------

	local function render(snap: any)
		local hud = QuaisView.hud(snap)
		local inRoom = hud.room ~= nil
		local room = if inRoom and type(snap) == "table" then snap.room else nil
		if room ~= shownRoom then
			shownRoom = room
			if room ~= closedIn then
				closedIn = nil
			end
		end
		window:setOpen(inRoom and closedIn == nil)
		if not inRoom then
			return
		end

		local panel = QuaisView.panel(snap)
		Gui.setText(window.title, panel.title)
		Gui.sync(rows, panel.rows, "id", createRow, updateRow)

		local r = QuaisView.roulette(snap)
		Gui.setVisible(roulette, r.visible)
		if r.visible then
			Gui.setText(cooldown, r.cooldown)
			Gui.setText(price, r.price)
			Gui.setEnabled(rollButton, r.canRoll)
			Gui.setText(autoButton, r.auto)
			Gui.setEnabled(autoButton, true, if r.autoRoll then Gui.colors.gold else nil)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisPanelController
