--!strict
-- Les Quais, client: the Téléportation window (button "Téléport" of the left menu), from
-- QuaisView.teleport. The six rooms in tower order, each with its completion
-- ("40 % terminé") under its name; a disabled entry is greyed and shows its
-- hint; a red "!" on entries with an alert. A click
-- sends Teleport(room); the window closes when the server moved the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.ui
local ROW_HEIGHT = 44

local QuaisTeleportController = Knit.CreateController({
	Name = "QuaisTeleportController",
})

local window: Gui.Window? = nil

--- Opens or closes the window.
function QuaisTeleportController:Toggle()
	if window then
		window:toggle()
	end
end

function QuaisTeleportController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "Teleportation", T.teleport, {
		size = UDim2.new(0.36, 0, 0.6, 0),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(260, 300),
		max = Vector2.new(460, 440),
	})
	window = w

	local entries = Gui.keyedList()

	local function createEntry(item: QuaisView.TeleportEntry): any
		local room = item.room
		local button = Gui.button(w.body, "", function()
			quais:Request("Teleport", function(ok: boolean)
				if ok then
					w:setOpen(false)
				end
			end, "Teleport", room)
		end, {
			Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
			Text = "",
		}, "glass")
		local name = Gui.label(button, {
			Position = UDim2.new(0, 10, 0, 2),
			Size = UDim2.new(0.5, -10, 0.55, -2),
			ZIndex = 3,
		})
		local percent = Gui.label(button, {
			FontFace = Gui.fontBold,
			ZIndex = 3,
			TextSize = 12,
			TextColor3 = Gui.colors.muted,
			Position = UDim2.new(0, 10, 0.55, 0),
			Size = UDim2.new(0.5, -10, 0.45, -2),
		})
		local hint = Gui.label(button, {
			FontFace = Gui.fontBold,
			ZIndex = 3,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -30, 0, 0),
			Size = UDim2.new(0.5, -30, 1, 0),
		})
		local alert = Gui.label(button, {
			Text = T.alert,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0,
			BackgroundColor3 = Gui.colors.alert,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.new(0, 20, 0, 20),
			Visible = false,
			ZIndex = 3,
		})
		Gui.corner(alert, 10)
		Gui.textStroke(alert, Gui.TEXT_STROKE, Gui.themes.red.textOutline)
		return {
			frame = button,
			button = button,
			name = name,
			percent = percent,
			hint = hint,
			alert = alert,
		}
	end

	local function updateEntry(entry: any, item: QuaisView.TeleportEntry)
		Gui.setText(entry.name, item.name)
		Gui.setText(entry.percent, item.percentText)
		Gui.setText(entry.hint, item.hint or "")
		Gui.setEnabled(entry.button, item.enabled, "glass", "glass")
		entry.name.TextColor3 = if item.enabled then Gui.colors.text else Gui.colors.muted
		entry.hint.TextColor3 = Gui.colors.muted
		Gui.setVisible(entry.alert, item.alert)
	end

	local function render(snap: any)
		Gui.sync(entries, QuaisView.teleport(snap), "room", createEntry, updateEntry)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisTeleportController
