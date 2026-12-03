--!strict
-- Les Quais, client: the left menu (QuaisHUD.Menu, left edge, vertically
-- centred). Three CLONES of the UI kit's round buttons
-- (UIPack.Root.HUD.Menu.Inventory / .Index / .Teleport) relabelled
-- "Titres", "Index", "Téléport", each opening its window
-- (Knit controller :Toggle()); a red "!" on Téléport when a teleport entry
-- has an alert (QuaisView.teleport). The clones are decoration plus the
-- click: no kit state is read, the kit's own buttons are never touched.
--
-- The kit is waited for in a spawned task (Kit.TIMEOUT seconds for the whole
-- chain, KnitStart never blocks); if it is absent or late, the menu falls
-- back to plain text buttons. Once the kit's HUD exists it is hidden (its
-- money and offers are meaningless here), again if it is ever rebuilt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Kit = require(script.Parent.Parent.QuaisUi.Kit)
local Motion = require(script.Parent.Parent.QuaisUi.Motion)
local KitFx = require(script.Parent.Parent.QuaisUi.KitFx)

local T = QuaisText.ui

-- the kit button cloned, the label, the controller it toggles
local ENTRIES: { { kit: string, source: string?, text: string, controller: string } } = {
	{ kit = "Inventory", text = T.titles, controller = "QuaisTitlesController" },
	{ kit = "Index", text = T.index, controller = "QuaisIndexController" },
	-- the tree: a copy of the kit's Inventory round button (`source`)
	{
		kit = "Tree",
		source = "Inventory",
		text = T.treeButton,
		controller = "QuaisTreeController",
	},
	{ kit = "Teleport", text = T.teleportShort, controller = "QuaisTeleportController" },
}
local TELEPORT = 4 -- the entry that carries the "!"
local KIT_BUTTON_SIZE = Vector2.new(82, 84) -- pixels, measured in Studio

local QuaisMenuController = Knit.CreateController({
	Name = "QuaisMenuController",
})

function QuaisMenuController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local menu: Frame = Gui.make("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.new(0, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	}, quais.Root)
	Gui.listLayout(menu, 8)
	-- the clicks' icon copies fly out over the whole screen, above the menu
	local fx: Frame = Gui.make("Frame", {
		Name = "MenuFx",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 250,
	}, quais.Root)
	trove:Add(fx)

	local alert: TextLabel? = nil

	local function toggle(controllerName: string)
		return function()
			Knit.GetController(controllerName):Toggle()
		end
	end

	local function makeAlert(parent: Instance, inset: number)
		local label = Gui.label(parent, {
			Name = "Alert",
			Text = T.alert,
			FontFace = Gui.fontHud,
			TextSize = 18,
			TextColor3 = Gui.colors.text,
			BackgroundTransparency = 0,
			BackgroundColor3 = Gui.colors.alert,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -inset, 0, inset),
			Size = UDim2.new(0, 22, 0, 22),
			Visible = false,
			ZIndex = 20,
		})
		Gui.corner(label, 11)
		Gui.textStroke(label, Gui.TEXT_STROKE, Gui.themes.red.textOutline)
		-- the border from a child: the label's own stroke outlines its text
		Gui.outline(label, Gui.themes.red.border, 2, 11)
		Motion.pulse(label)
		alert = label
	end

	-- the kit's round buttons: true when all three were cloned
	local function buildFromKit(menuFolder: Instance, layer: GuiObject): boolean
		local sources = {}
		for i, entry in ENTRIES do
			local source = menuFolder:FindFirstChild(entry.source or entry.kit)
			if source == nil or not source:IsA("GuiButton") then
				return false
			end
			sources[i] = source
		end
		local clones: { GuiButton } = {}
		for i, entry in ENTRIES do
			local copy = Kit.clone(sources[i])
			if copy == nil or not copy:IsA("GuiButton") then
				for _, made in clones do
					made:Destroy()
				end
				return false
			end
			local button = copy :: any
			button.Name = entry.kit
			button.LayoutOrder = i
			button.AnchorPoint = Vector2.new(0, 0)
			button.Position = UDim2.new(0, 0, 0, 0)
			button.Visible = true
			-- a size in scale (or set by a kit grid layout) means nothing in
			-- our list: the kit's measured 82 x 84 pixels
			local size: UDim2 = button.Size
			if
				size.X.Scale ~= 0
				or size.Y.Scale ~= 0
				or size.X.Offset <= 0
				or size.Y.Offset <= 0
			then
				button.Size = UDim2.fromOffset(KIT_BUTTON_SIZE.X, KIT_BUTTON_SIZE.Y)
			end
			local label = Kit.buttonLabel(button)
			if label then
				label.Text = entry.text
				label.FontFace = Gui.fontHud
			end
			table.insert(clones, button)
		end
		for i, entry in ENTRIES do
			local button = clones[i]
			trove:Add(button)
			trove:Add(button.Activated:Connect(toggle(entry.controller)))
			-- the clones carry none of the kit's scripts: hover and press by us
			KitFx.attach(button, layer)
			button.Parent = menu
			if i == TELEPORT then
				makeAlert(button, 8)
			end
		end
		return true
	end

	-- plain text buttons when the kit is absent
	local function buildFallback()
		for i, entry in ENTRIES do
			local button = Gui.button(menu, entry.text, toggle(entry.controller), {
				Name = entry.kit,
				LayoutOrder = i,
				FontFace = Gui.fontHud,
				TextSize = 18,
				Size = UDim2.new(0, 110, 0, 44),
			})
			if i == TELEPORT then
				makeAlert(button, 4)
			end
		end
	end

	local function hideKitHud()
		local hud = Kit.hud()
		if hud then
			Kit.hideHud(trove, hud)
		end
	end

	local function render(snap: any)
		if alert then
			Gui.setVisible(alert, QuaisClientLogic.anyAlert(QuaisView.teleport(snap)))
		end
	end

	trove:Add(task.spawn(function()
		-- each button in turn, the whole chain within Kit.TIMEOUT seconds
		local menuFolder = Kit.waitPath({ "UIPack", "Root", "HUD", "Menu" })
		local built = false
		if menuFolder then
			local deadline = os.clock() + Kit.TIMEOUT
			for _, entry in ENTRIES do
				local left = deadline - os.clock()
				local kitName = entry.source or entry.kit
				if menuFolder:FindFirstChild(kitName) == nil and left > 0 then
					menuFolder:WaitForChild(kitName, left)
				end
			end
			local ok, result = pcall(buildFromKit, menuFolder, fx)
			if not ok then
				warn(`[Quais] the kit menu buttons could not be cloned: {result}`)
			end
			built = ok and result == true
		end
		if not built then
			for _, child in menu:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			alert = nil
			buildFallback()
		end
		hideKitHud()
		render(quais:GetSnapshot())
	end))

	-- the kit may rebuild its ScreenGui (a respawn): hide the new HUD too
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		trove:Add(playerGui.ChildAdded:Connect(function(child: Instance)
			if child.Name == "UIPack" then
				trove:Add(task.spawn(function()
					if Kit.waitPath({ "UIPack", "Root", "HUD" }) then
						hideKitHud()
					end
				end))
			end
		end))
	end

	trove:Connect(quais.Changed, render)
end

return QuaisMenuController
