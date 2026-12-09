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
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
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
	-- what resets and what stays is on the recap board beside it (rule 67):
	-- the panel keeps the count, the gain, the price and the button
	local price = line(226, 56, 46, GREEN)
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

	-- the recap board and the zone 2 sign (rule 67) ---------------------------------
	-- client parts flush on the rebirth room's back wall and on the bars of the
	-- zone 2 doorway (QuaisWorldLayout.rebirthRoom.recap / nextZone), their
	-- texts from QuaisView.rebirthRecap / nextZone (numbers from QuaisTuning)

	local boards: Folder = trove:Add(Gui.make("Folder", { Name = "QuaisRebirthBoards" }, Workspace))
	local function boardPart(name: string, box: any, pixelsPerStud: number): (Frame, Vector2)
		local c, f, sz = box.center, box.facing, box.size
		local at = Vector3.new(c.x, c.y, c.z)
		local part: Part = Gui.make("Part", {
			Name = name,
			Anchored = true,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
			Material = Enum.Material.SmoothPlastic,
			Color = Gui.colors.edge,
			Size = Vector3.new(sz.x, sz.y, sz.z),
			CFrame = CFrame.lookAt(at, at + Vector3.new(f.x, 0, f.z)),
		}, boards)
		local canvas = Vector2.new(sz.x * pixelsPerStud, sz.y * pixelsPerStud)
		local gui: SurfaceGui = Gui.make("SurfaceGui", {
			Face = Enum.NormalId.Front,
			SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
			CanvasSize = canvas,
			LightInfluence = 0,
			MaxDistance = MAX_DISTANCE,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, part)
		local frame: Frame = Gui.make("Frame", {
			BackgroundColor3 = Gui.colors.body,
			BackgroundTransparency = Gui.GLASS,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(canvas.X, canvas.Y),
		}, gui)
		Gui.corner(frame, 18)
		Gui.stroke(frame, Gui.colors.gold, 4)
		return frame, canvas
	end
	local function text(
		parent: Instance,
		value: string,
		color: Color3,
		pos: UDim2,
		size: UDim2,
		max: number,
		align: Enum.TextXAlignment?
	)
		local label = Gui.label(parent, {
			Text = value,
			TextColor3 = color,
			TextXAlignment = align or Enum.TextXAlignment.Center,
			TextWrapped = false,
			Position = pos,
			Size = size,
		})
		Gui.scaleText(label, max, 12)
		Gui.textStroke(label, 3)
		return label
	end

	local Layout = QuaisWorldLayout.rebirthRoom
	if Layout.recap then
		local recap = QuaisView.rebirthRecap()
		local frame, canvas = boardPart("RecapBoard", Layout.recap, 50)
		text(
			frame,
			recap.title,
			Gui.colors.gold,
			UDim2.fromOffset(20, 14),
			UDim2.fromOffset(canvas.X - 40, 70),
			60
		)
		local columnW = (canvas.X - 60) / 2
		local function column(
			x: number,
			heading: string,
			rows: { string },
			color: Color3,
			mark: string
		)
			local box: Frame = Gui.make("Frame", {
				BackgroundColor3 = Gui.colors.row,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(x, 96),
				Size = UDim2.fromOffset(columnW, canvas.Y - 116),
			}, frame)
			Gui.corner(box, 12)
			Gui.stroke(box, Gui.colors.rowStroke, 2)
			text(box, heading, color, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 52), 44)
			for i, row in rows do
				text(
					box,
					mark .. " " .. row,
					Gui.colors.text,
					UDim2.fromOffset(18, 66 + (i - 1) * 62),
					UDim2.new(1, -36, 0, 50),
					34,
					Enum.TextXAlignment.Left
				)
			end
		end
		column(20, recap.lostTitle, recap.lost, RED, "-")
		column(40 + columnW, recap.gainedTitle, recap.gained, GREEN, "+")
	end
	if Layout.nextZone then
		local zone = QuaisView.nextZone()
		local frame, canvas = boardPart("NextZoneSign", Layout.nextZone, 100)
		text(
			frame,
			zone.name,
			Gui.colors.gold,
			UDim2.fromOffset(14, 8),
			UDim2.fromOffset(canvas.X - 28, 112),
			100
		)
		text(
			frame,
			zone.status,
			Gui.colors.text,
			UDim2.fromOffset(14, 124),
			UDim2.fromOffset(canvas.X - 28, 60),
			48
		)
		text(
			frame,
			zone.price,
			GREEN,
			UDim2.fromOffset(14, 190),
			UDim2.fromOffset(canvas.X - 28, 70),
			44
		)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisRebirthController
