--!strict
-- Les Quais, client: the price of the registre's door, drawn ON the door: a
-- BillboardGui on the invisible "Achat_registre" part (standing in front of
-- the grille buys it, see QuaisWorldService). Green when the money pays it,
-- red when not; hidden once the door is open or its steps are not owned yet
-- (QuaisView.doorLook decides, nothing is computed here).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local ROOM = "registre"
local WAIT = 10 -- seconds for the part to replicate before giving up
local GREEN = Color3.fromRGB(120, 255, 70)
local RED = Color3.fromRGB(255, 80, 80)

local QuaisDoorController = Knit.CreateController({
	Name = "QuaisDoorController",
})

function QuaisDoorController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local billboard: BillboardGui? = nil
	local label: TextLabel? = nil

	local function render(snap: any)
		if billboard == nil or label == nil then
			return
		end
		local look = QuaisView.doorLook(snap, ROOM)
		if look == nil then
			billboard.Enabled = false
			return
		end
		billboard.Enabled = true
		Gui.setText(label, look.text)
		label.TextColor3 = if look.enabled then GREEN else RED
	end

	-- the part is replicated with the tower's Quais folder: wait for it, bounded
	trove:Add(task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local doors = if quaisFolder then quaisFolder:WaitForChild("Portes", WAIT) else nil
		local part = if doors then doors:WaitForChild(`Achat_{ROOM}`, WAIT) else nil
		if part == nil or not part:IsA("BasePart") then
			warn("[Quais] the registre's door part is missing: no price on the door")
			return
		end
		local gui: BillboardGui = Gui.make("BillboardGui", {
			Name = "QuaisDoorPrice",
			Adornee = part,
			Size = UDim2.fromOffset(260, 54),
			StudsOffset = Vector3.new(0, 4, 0),
			AlwaysOnTop = false,
			MaxDistance = 60,
			Enabled = false,
			ResetOnSpawn = false,
		}, part)
		local text = Gui.label(gui, {
			Name = "Price",
			Size = UDim2.fromScale(1, 1),
			FontFace = Gui.fontBold,
			TextSize = 34,
			TextColor3 = GREEN,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Gui.textStroke(text, Gui.TEXT_STROKE, Gui.themes.gray.textOutline)
		trove:Add(gui)
		billboard = gui
		label = text
		render(quais:GetSnapshot())
	end))

	trove:Connect(quais.Changed, render)
end

return QuaisDoorController
