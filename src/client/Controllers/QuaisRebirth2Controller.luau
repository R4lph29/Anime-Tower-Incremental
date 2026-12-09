--!strict
-- Les Quais, client: rebirth 2 at the Sun Palace's throne (landing 176), and
-- its portal of light. Both are drawn here, locally, from Zone2View.rebirth2:
--
--  * a board over QuaisWorld.zone2Spot("rebirth"): the title "Rebirth 2", the
--    price, what it gives (money, crates and relics multipliers), what is lost
--    (zone 1 unless Keep Zone 1; zone 2's goods) and what is kept;
--  * a ProximityPrompt on the throne: "Rebirth 2" when it can be paid, the
--    reason otherwise. Triggered sends Rebirth; the server decides from the
--    player's place (the apse) and refuses with its reason in the toast;
--  * the portal's sign over zone2Spot("portal"): "Zone 3 - Coming soon", lit
--    once rebirth 2 is done. Nothing teleports from it yet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local BOARD_HEIGHT = 9 -- studs over the throne's floor spot
local BOARD_DISTANCE = 90
local PORTAL_HEIGHT = 6
local PORTAL_DISTANCE = 100
local LINE_COLOR = Color3.fromRGB(245, 240, 255)
local GOLD = Color3.fromRGB(255, 214, 72)
local LOCKED = Color3.fromRGB(170, 170, 185)
local LIT = Color3.fromRGB(150, 240, 255)

local QuaisRebirth2Controller = Knit.CreateController({
	Name = "QuaisRebirth2Controller",
})

local function anchorAt(folder: Instance, name: string, spot: any, height: number): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(spot.x, spot.y + height, spot.z)
	part.Parent = folder
	return part
end

function QuaisRebirth2Controller:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local stopped = false
	trove:Add(function()
		stopped = true
	end)

	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "QuaisRebirth2"
	folder.Parent = Workspace

	-- the throne's board ---------------------------------------------------------------

	local throne = QuaisWorld.zone2Spot("rebirth")
	local boardTitle: TextLabel? = nil
	local boardPrice: TextLabel? = nil
	local boardLines: { TextLabel } = {}
	local prompt: ProximityPrompt? = nil
	if throne then
		local anchor = anchorAt(folder, "RebirthAncre", throne, BOARD_HEIGHT)
		local board = Instance.new("BillboardGui")
		board.Name = "RebirthBoard"
		board.Adornee = anchor
		board.Size = UDim2.fromOffset(440, 250)
		board.LightInfluence = 0
		board.MaxDistance = BOARD_DISTANCE
		board.ResetOnSpawn = false
		board.Parent = anchor
		boardTitle = Gui.label(board, {
			Name = "Titre",
			Text = "",
			TextSize = 40,
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 48),
			Position = UDim2.fromOffset(0, 0),
		})
		Gui.textStroke(boardTitle, 3, Color3.fromRGB(60, 34, 0))
		boardPrice = Gui.label(board, {
			Name = "Prix",
			Text = "",
			TextSize = 28,
			TextColor3 = LINE_COLOR,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 36),
			Position = UDim2.fromOffset(0, 52),
		})
		Gui.textStroke(boardPrice, 2, Color3.fromRGB(20, 20, 30))
		for i = 1, 4 do
			local line = Gui.label(board, {
				Name = `Ligne{i}`,
				Text = "",
				TextSize = 22,
				TextColor3 = LINE_COLOR,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.fromOffset(0, 92 + (i - 1) * 36),
			})
			Gui.textStroke(line, 2, Color3.fromRGB(20, 20, 30))
			table.insert(boardLines, line)
		end

		local p = Instance.new("ProximityPrompt")
		p.Name = "PrompteRebirth2"
		p.ObjectText = Zone2View.rebirth2(quais:GetSnapshot()).title
		p.HoldDuration = 0.5
		p.MaxActivationDistance = 10
		p.RequiresLineOfSight = false
		p.Parent = anchor
		prompt = p
		trove:Connect(p.Triggered, function()
			quais:Request("Rebirth", nil, "Rebirth")
		end)
	end

	-- the portal ------------------------------------------------------------------------

	local portalSpot = QuaisWorld.zone2Spot("portal")
	local portalText: TextLabel? = nil
	if portalSpot then
		local anchor = anchorAt(folder, "PortailAncre", portalSpot, PORTAL_HEIGHT)
		local sign = Instance.new("BillboardGui")
		sign.Name = "PortailPanneau"
		sign.Adornee = anchor
		sign.Size = UDim2.fromOffset(360, 60)
		sign.LightInfluence = 0
		sign.MaxDistance = PORTAL_DISTANCE
		sign.ResetOnSpawn = false
		sign.Parent = anchor
		portalText = Gui.label(sign, {
			Name = "Texte",
			Text = "",
			TextSize = 30,
			TextColor3 = LOCKED,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
		})
		Gui.textStroke(portalText, 3, Color3.fromRGB(20, 20, 30))
	end

	-- render -------------------------------------------------------------------------------

	local function render(snap: any)
		if stopped then
			return
		end
		local view = Zone2View.rebirth2(snap)
		if boardTitle then
			Gui.setText(boardTitle, view.title)
		end
		if boardPrice then
			Gui.setText(boardPrice, view.price)
		end
		for i, line in boardLines do
			Gui.setText(line, view.lines[i] or "")
		end
		if prompt then
			prompt.ActionText = view.promptText
			prompt.Enabled = view.state ~= "done"
		end
		if portalText then
			Gui.setText(portalText, view.portal)
			portalText.TextColor3 = if view.portalLit then LIT else LOCKED
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisRebirth2Controller
