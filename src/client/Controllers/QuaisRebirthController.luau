--!strict
-- Les Quais, client: the rebirth. The panel on the rebirth room's sign
-- (`Workspace.Quais.Signs.Sign_rebirth`, 20 x 10 studs), an info page in the
-- style of the reference pages: the title "Rebirth", the count, the money
-- multiplier now and after one more, what resets and what stays, the price
-- (green when held, red when not) and a big Rebirth button (off, with the
-- reason above it, until the boss of the run is beaten and the price is held).
-- The button opens a confirmation window (price, gain, what resets, what
-- stays) with "Rebirth" and "Cancel"; "Rebirth" sends QuaisService:Rebirth(),
-- a refusal shows its reason in the toast (QuaisController does it). The
-- texts come from QuaisView.rebirth / rebirthConfirm.
--
-- From a client script: Knit.GetController("QuaisRebirthController"):Open()
-- opens the confirmation at once (the server refuses it with its reason when
-- the rebirth is not possible), :Close() closes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local CANVAS = Vector2.new(1000, 500) -- pixels, 50 per stud on the 20 x 10 sign
local MAX_DISTANCE = 120
local WAIT = 30
local GREEN = Color3.fromRGB(120, 255, 70)
local RED = Color3.fromRGB(255, 80, 80)

local QuaisRebirthController = Knit.CreateController({
	Name = "QuaisRebirthController",
})

local confirmWindow: Gui.Window? = nil

--- Opens the confirmation window.
function QuaisRebirthController:Open()
	if confirmWindow then
		confirmWindow:setOpen(true)
	end
end

--- Closes the confirmation window.
function QuaisRebirthController:Close()
	if confirmWindow then
		confirmWindow:setOpen(false)
	end
end

function QuaisRebirthController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local playerGui: Instance = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		or quais.Root.Parent :: Instance

	-- the confirmation window ------------------------------------------------------

	local w = Gui.window(quais.Root, "RebirthConfirm", "", {
		size = UDim2.new(0.4, 0, 0, 372),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(380, 372),
		max = Vector2.new(540, 372),
	})
	confirmWindow = w
	local lines: { TextLabel } = {}
	for i = 1, 4 do
		table.insert(
			lines,
			Gui.label(w.body, {
				LayoutOrder = i,
				TextSize = 18,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 52),
				TextColor3 = if i <= 2 then Gui.colors.text else Gui.colors.muted,
			})
		)
	end
	lines[2].TextColor3 = Gui.colors.pill
	local buttons = Gui.row(w.body, 56)
	buttons.LayoutOrder = 5
	local confirmButton = Gui.button(buttons, "", function()
		quais:Request("Rebirth", function()
			w:setOpen(false)
		end, "Rebirth")
	end, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.new(0.5, -8, 1, -8),
	}, "cash")
	Gui.scaleText(confirmButton, 22, 12)
	local cancelButton = Gui.button(buttons, "", function()
		w:setOpen(false)
	end, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0.5, -8, 1, -8),
	}, "red")
	Gui.scaleText(cancelButton, 22, 12)

	-- the panel on the sign ----------------------------------------------------------

	local surface: SurfaceGui = trove:Add(Gui.make("SurfaceGui", {
		Name = "QuaisRebirthSign",
		Enabled = false,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = CANVAS,
		LightInfluence = 0,
		AlwaysOnTop = false,
		MaxDistance = MAX_DISTANCE,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui))
	local board: Frame = Gui.make("Frame", {
		Name = "Board",
		BackgroundColor3 = Gui.colors.body,
		BackgroundTransparency = Gui.GLASS,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(CANVAS.X, CANVAS.Y),
	}, surface)
	Gui.corner(board, 24)
	Gui.stroke(board, Gui.colors.edge, 3)

	local function line(y: number, height: number, max: number, color: Color3): TextLabel
		local label = Gui.label(board, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
			Position = UDim2.fromOffset(20, y),
			Size = UDim2.fromOffset(CANVAS.X - 40, height),
			TextColor3 = color,
		})
		Gui.scaleText(label, max, 12)
		Gui.textStroke(label, 3)
		return label
	end
	local title = line(12, 80, 72, Gui.colors.gold)
	local count = line(98, 44, 36, Gui.colors.text)
	local multiplier = line(144, 44, 36, Gui.colors.pill)
	local resets = line(194, 32, 24, Gui.colors.muted)
	local stays = line(228, 32, 24, Gui.colors.muted)
	local price = line(266, 56, 46, GREEN)
	local hint = line(322, 30, 24, RED)
	local button = Gui.button(board, "", function()
		self:Open()
	end, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 358),
		Size = UDim2.fromOffset(520, 124),
	}, "cash")
	Gui.scaleText(button, 56, 14)

	local function render(snap: any)
		local view = QuaisView.rebirth(snap)
		Gui.setText(title, view.title)
		Gui.setText(count, view.count)
		Gui.setText(multiplier, view.multiplier)
		Gui.setText(resets, view.resets)
		Gui.setText(stays, view.stays)
		Gui.setText(price, view.price)
		price.TextColor3 = if view.affordable then GREEN else RED
		Gui.setText(hint, view.hint)
		Gui.setText(button, view.button)
		Gui.setEnabled(button, view.canRebirth, "cash")
		local confirm = QuaisView.rebirthConfirm(snap)
		w.title.Text = confirm.title
		for i, text in confirm.lines do
			Gui.setText(lines[i], text)
		end
		Gui.setText(confirmButton, confirm.confirm)
		Gui.setText(cancelButton, confirm.cancel)
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("Quais", WAIT)
		local signs = if folder then folder:WaitForChild("Signs", WAIT) else nil
		local sign = if signs then signs:WaitForChild("Sign_rebirth", WAIT) else nil
		if sign == nil or not sign:IsA("BasePart") then
			warn("[Quais] the rebirth sign is missing: no rebirth panel")
			return
		end
		surface.Adornee = sign
		surface.Enabled = true
	end)

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisRebirthController
