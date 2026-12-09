--!strict
-- Les Quais, client: the left menu (QuaisHUD.MenuDock, left edge). CLONES
-- of the UI kit's round buttons (UIPack.Root.HUD.Menu .Daily / .Inventory /
-- .Index / .Teleport / .Store) relabelled "Daily", "Titles", "Index",
-- "Teleport", "Shop", each opening its window (Knit controller :Toggle());
-- the Shop clone wears the user's shop logo and opens the place's own old
-- shop, MainHUD.ShopMenu (rule 99, QuaisShopController). A red "!" on Daily when the day's reward is ready (rule 95), on
-- Titles when a new title is found, and Teleport when a destination has an alert. The
-- clones are decoration plus the click: no kit state is read, the kit's own
-- buttons are never touched.
--
-- Layout (rule 97): a grid of 2 rows x 3 columns (room for 6), filled column
-- by column from the top left (Daily / Titles, then Index / Teleport, then
-- Shop), its top where the old single column began. A small white triangle
-- on its right slides the grid off the left edge and back (QuaisUi/Drawer).
--
-- The kit is waited for in a spawned task (Kit.TIMEOUT seconds for the whole
-- chain, KnitStart never blocks); if it is absent or late, the menu falls
-- back to plain text buttons. Once the kit's HUD exists it is hidden (its
-- money and offers are meaningless here), again if it is ever rebuilt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Kit = require(script.Parent.Parent.QuaisUi.Kit)
local Motion = require(script.Parent.Parent.QuaisUi.Motion)
local KitFx = require(script.Parent.Parent.QuaisUi.KitFx)
local Drawer = require(script.Parent.Parent.QuaisUi.Drawer)

local T = QuaisText.ui

-- the kit button cloned, the label, the controller it toggles, and the
-- snapshot test of its red "!" (none: no "!")
type Entry = {
	kit: string,
	text: string,
	controller: string,
	alert: ((snap: any, unreadTitles: boolean) -> boolean)?,
	icon: string?, -- an image for the clone's icon, else the kit's own
	old: boolean?, -- the user's old MainHUD button (buildOldShop), not a UIPack clone
}
local ENTRIES: { Entry } = {
	{
		kit = "Daily",
		text = T.daily.button,
		controller = "QuaisDailyController",
		alert = function(snap: any): boolean
			return QuaisView.daily(snap).ready
		end,
	},
	{
		kit = "Inventory",
		text = T.titles,
		controller = "QuaisTitlesController",
		alert = function(_snap: any, unreadTitles: boolean): boolean
			return unreadTitles
		end,
	},
	-- a blue gem (the kit's sticker), not the kit's fossil and not a chest (a chest reads as a shop)
	{
		kit = "Index",
		text = T.index,
		controller = "QuaisIndexController",
		icon = "rbxassetid://109780730002745", -- the jewel pile (ui/icons/raw/index_jewels.png)
	},
	{
		kit = "Teleport",
		text = T.teleportShort,
		controller = "QuaisTeleportController",
		alert = function(snap: any): boolean
			return QuaisClientLogic.anyAlert(QuaisView.teleport(snap))
		end,
	},
	-- the user's old shop button (MainHUD.LeftMenu.ShopButton, his cart logo and
	-- its animation), cloned whole and animated here (rule 99)
	{
		kit = "Shop",
		text = T.shop.button,
		controller = "QuaisShopController",
		old = true,
	},
}
local KIT_BUTTON_SIZE = Vector2.new(82, 84) -- pixels, measured in Studio
local SHOP_ICON = "rbxassetid://74702914854881" -- the basket (ui/icons/raw/shop_basket.png)
local GAP = 8 -- pixels between the grid's buttons
local ROWS, COLUMNS = 2, 3 -- the grid, filled column by column
local MARGIN = 16 -- pixels from the left edge
local OLD_COLUMN_HALF = 226 -- pixels: half the old 5-button column; the grid's top is where it began
local GRID = Vector2.new(
	COLUMNS * KIT_BUTTON_SIZE.X + (COLUMNS - 1) * GAP,
	ROWS * KIT_BUTTON_SIZE.Y + (ROWS - 1) * GAP
)

local QuaisMenuController = Knit.CreateController({
	Name = "QuaisMenuController",
})

function QuaisMenuController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	-- the dock: the grid and, on its right, the triangle; the drawer slides it
	local dock: Frame = Gui.make("Frame", {
		Name = "MenuDock",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(GRID.X + GAP + Drawer.TRIANGLE.X, GRID.Y),
	}, quais.Root)
	trove:Add(dock)
	local menu: Frame = Gui.make("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(GRID.X, GRID.Y),
	}, dock)
	Gui.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(KIT_BUTTON_SIZE.X, KIT_BUTTON_SIZE.Y),
		CellPadding = UDim2.fromOffset(GAP, GAP),
		FillDirection = Enum.FillDirection.Vertical,
		FillDirectionMaxCells = ROWS,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, menu)
	local triangle = Drawer.triangle(dock, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, GRID.X + GAP, 0.5, 0),
	})
	local top = UDim2.new(0, MARGIN, 0.5, -OLD_COLUMN_HALF)
	Drawer.attach(
		dock,
		triangle,
		top,
		-- closed: only the triangle stays, against the left edge
		top - UDim2.fromOffset(MARGIN + GRID.X + GAP - 6, 0),
		"left"
	)
	-- the clicks' icon copies fly out over the whole screen, above the menu
	local fx: Frame = Gui.make("Frame", {
		Name = "MenuFx",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 250,
	}, quais.Root)
	trove:Add(fx)

	-- entry index -> its "!"
	local alerts: { [number]: TextLabel } = {}
	local unreadTitles = false

	local function render(snap: any)
		for i, label in alerts do
			local test = ENTRIES[i].alert
			Gui.setVisible(label, test ~= nil and test(snap, unreadTitles))
		end
	end

	local function toggle(controllerName: string)
		return function()
			local controller = Knit.GetController(controllerName)
			controller:Toggle()
			if controllerName == "QuaisTitlesController" and controller:IsOpen() then
				unreadTitles = false
				render(quais:GetSnapshot())
			end
		end
	end

	local function makeAlert(index: number, parent: Instance, inset: number)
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
		alerts[index] = label
	end

	-- the button's own icon (the Face's big ImageLabel) and the small copies
	-- of it falling behind (same image) take `image`
	local function setIcon(button: GuiButton, image: string)
		local face = button:FindFirstChild("Face")
		local main = face and face:FindFirstChild("ImageLabel")
		if main == nil or not main:IsA("ImageLabel") then
			return
		end
		local old = main.Image
		for _, d in button:GetDescendants() do
			if d:IsA("ImageLabel") and d.Image == old then
				d.Image = image
			end
		end
	end

	-- the user's old shop button: a clone of MainHUD.LeftMenu.ShopButton (the
	-- UIverse kit's, with his cart logo), kept as it is. The clone sits outside
	-- MainHUD, so the kit's HUDController does not animate it: the same hover
	-- grow, press shrink, icon lean and spinning inner ring are done here.
	-- True when it was built.
	local function buildOldShop(index: number, entry: Entry): boolean
		local source = Kit.waitPath({ "MainHUD", "LeftMenu", "ShopButton" })
		local copy: any = if source then Kit.clone(source) else nil
		if copy == nil or not copy:IsA("GuiObject") then
			return false
		end
		local hit: any = copy:FindFirstChild("HitTarget")
		local scale: any = copy:FindFirstChild("ButtonScale")
		if hit == nil or not hit:IsA("GuiButton") or scale == nil or not scale:IsA("UIScale") then
			copy:Destroy()
			return false
		end
		local icon: any = copy:FindFirstChild("Icon")
		local face: any = copy:FindFirstChild("ButtonBackground")
		local inner: any = if face then face:FindFirstChild("InnerStroke") else nil
		local ring: any = if inner then inner:FindFirstChildOfClass("UIGradient") else nil

		-- the cell is the grid's size; the 94 px kit button is scaled to fit it
		local cell: Frame = Gui.make("Frame", {
			Name = entry.kit,
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Size = UDim2.fromOffset(KIT_BUTTON_SIZE.X, KIT_BUTTON_SIZE.Y),
		}, menu)
		trove:Add(cell)
		local fit = KIT_BUTTON_SIZE.X / (copy.AbsoluteSize.X > 0 and copy.AbsoluteSize.X or 94)
		Gui.make("UIScale", { Scale = fit }, cell)
		copy.Name = "OldShopButton"
		copy.AnchorPoint = Vector2.new(0.5, 0.5)
		copy.Position = UDim2.fromScale(0.5, 0.5)
		copy.Visible = true
		copy.Parent = cell

		local label: any = copy:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = entry.text
		end
		-- the basket the owner asked for (ui/icons/raw/shop_basket.png)
		if icon and icon:IsA("ImageLabel") then
			icon.Image = SHOP_ICON
		end

		local baseScale: number = scale.Scale
		local baseRotation: number = if icon then icon.Rotation else 0
		local function ease(target: number, lean: number, seconds: number)
			local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(scale, info, { Scale = baseScale * target }):Play()
			if icon then
				TweenService:Create(icon, info, { Rotation = baseRotation + lean }):Play()
			end
		end
		local touchOnly = game:GetService("UserInputService").TouchEnabled
			and not game:GetService("UserInputService").MouseEnabled
		trove:Add(hit.MouseEnter:Connect(function()
			if touchOnly then
				return
			end
			ease(1.08, -12, 0.18)
		end))
		trove:Add(hit.MouseLeave:Connect(function()
			ease(1, 0, 0.18)
		end))
		trove:Add(hit.MouseButton1Down:Connect(function()
			ease(0.92, -12, 0.08)
		end))
		trove:Add(hit.Activated:Connect(function()
			ease(1, 0, 0.18)
			toggle(entry.controller)()
		end))
		if ring then
			trove:Connect(RunService.RenderStepped, function()
				ring.Rotation = (os.clock() * 70) % 360
			end)
		end
		return true
	end

	-- the kit's round buttons: true when all were cloned
	local function buildFromKit(menuFolder: Instance, layer: GuiObject): boolean
		local sources = {}
		for i, entry in ENTRIES do
			if entry.old then
				continue
			end
			local source = menuFolder:FindFirstChild(entry.kit)
			if source == nil or not source:IsA("GuiButton") then
				return false
			end
			sources[i] = source
		end
		local clones: { [number]: GuiButton } = {}
		for i, entry in ENTRIES do
			if entry.old then
				continue
			end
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
			if entry.icon then
				setIcon(button, entry.icon)
			end
			clones[i] = button
		end
		for i, entry in ENTRIES do
			if entry.old then
				continue
			end
			local button = clones[i]
			trove:Add(button)
			trove:Add(button.Activated:Connect(toggle(entry.controller)))
			-- the clones carry none of the kit's scripts: hover and press by us
			KitFx.attach(button, layer)
			button.Parent = menu
			if entry.alert then
				makeAlert(i, button, 8)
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
			if entry.alert then
				makeAlert(i, button, 4)
			end
		end
	end

	local function hideKitHud()
		local hud = Kit.hud()
		if hud then
			Kit.hideHud(trove, hud)
		end
	end

	trove:Connect(quais.Notices, function(notice: any)
		if type(notice) == "table" and notice.kind == "title" then
			unreadTitles = not Knit.GetController("QuaisTitlesController"):IsOpen()
			render(quais:GetSnapshot())
		end
	end)

	trove:Add(task.spawn(function()
		-- each button in turn, the whole chain within Kit.TIMEOUT seconds
		local menuFolder = Kit.waitPath({ "UIPack", "Root", "HUD", "Menu" })
		local built = false
		if menuFolder then
			local deadline = os.clock() + Kit.TIMEOUT
			for _, entry in ENTRIES do
				local left = deadline - os.clock()
				if not entry.old and menuFolder:FindFirstChild(entry.kit) == nil and left > 0 then
					menuFolder:WaitForChild(entry.kit, left)
				end
			end
			local ok, result = pcall(buildFromKit, menuFolder, fx)
			if not ok then
				warn(`[Quais] the kit menu buttons could not be cloned: {result}`)
			end
			built = ok and result == true
		end
		if built then
			for i, entry in ENTRIES do
				if entry.old and not buildOldShop(i, entry) then
					-- the place has no MainHUD button: a plain one in its cell
					Gui.button(menu, entry.text, toggle(entry.controller), {
						Name = entry.kit,
						LayoutOrder = i,
						FontFace = Gui.fontHud,
						TextSize = 18,
						Size = UDim2.fromOffset(KIT_BUTTON_SIZE.X, KIT_BUTTON_SIZE.Y),
					})
				end
			end
		end
		if not built then
			for _, child in menu:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			table.clear(alerts)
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
