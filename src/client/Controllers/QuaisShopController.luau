--!strict
-- Les Quais, client: the left menu's "Shop" button (rule 99) opens the
-- place's OWN old shop, `StarterGui.MainHUD.ShopMenu` (in PlayerGui at
-- runtime): the UIverse "Ready to Use HUD Kit" shop window, with its passes,
-- the user's cart logo (CartIcon rbxassetid://98532188147612), its own
-- `ShopMenuController` script, its `Open` BindableEvent and its Frame's own
-- close button. Nothing of it is built, cloned or edited here: the shop is
-- opened by firing its `Open` event, as the kit does, and closed the same
-- way (the kit's `Open` toggles), by its own X or by Escape. Its Buy and Gift
-- buttons go through the kit's own scripts (MainHUD.PanelController,
-- HUDConfig.Products), untouched. The menu button keeps the user's shop logo
-- (QuaisMenuController, LOGO below).
--
-- Two runtime switches only, on the player's copy, never on StarterGui: the
-- place keeps every MainHUD frame hidden (`ShopMenu.Visible = false`), so the
-- ShopMenu container is shown while the shop is open and hidden again once
-- the kit has hidden its Frame; and `MainHUD.Enabled` is set true on open.
--
-- With the Stud UI kit menus (Daily, Titles; they hide every other screen,
-- MainHUD included): opening the shop first closes the open kit menu and
-- waits for it to give the screens back (STUD_CLOSE); a kit menu opening
-- while the shop shows closes the shop. Our other screens (QuaisHUD, money,
-- kit menus...) are hidden while the shop shows, as a kit menu does, so
-- nothing of ours draws over its window (MainHUD's DisplayOrder is 0); they
-- come back when it closes, or when the kit menu that closed it closes.
-- UIPack stays on (KEEP): it only shows the kit's toasts there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local WAIT = 10 -- seconds: at most, for MainHUD.ShopMenu at start
local STUD_CLOSE = 0.2 -- seconds: a closing kit menu gives the screens back after 0.16 s
local POLL = 0.1 -- seconds: between two looks for a kit menu still open
-- screens left on while the shop shows: MainHUD holds the shop; UIPack only
-- shows the kit's toast stack there (its HUD is hidden), where the shop's
-- Buy and Gift messages go (PlayerGui.StackToast)
local KEEP: { [string]: boolean } = { MainHUD = true, UIPack = true }

local QuaisShopController = Knit.CreateController({
	Name = "QuaisShopController",
})

--- The user's shop logo, worn by the menu button (QuaisMenuController).
QuaisShopController.LOGO = "rbxassetid://98532188147612"

type Shop = {
	hud: ScreenGui, -- PlayerGui.MainHUD
	root: GuiObject, -- MainHUD.ShopMenu
	frame: GuiObject, -- MainHUD.ShopMenu.Frame, shown and hidden by the kit
	open: BindableEvent, -- MainHUD.ShopMenu.Open, the kit's toggle
}

local shop: Shop? = nil
local showing = false -- from our Open until the kit hides its Frame
local waiting = false -- a kit menu is closing before the shop opens
local hidden: { [ScreenGui]: boolean } = {} -- the screens the shop turned off

--- True while the shop window shows.
function QuaisShopController:IsOpen(): boolean
	return showing
end

local function playerGui(): PlayerGui
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

local function hideOthers(s: Shop)
	for _, g in playerGui():GetChildren() do
		if g:IsA("ScreenGui") and g ~= s.hud and not KEEP[g.Name] and g.Enabled then
			g.Enabled = false
			hidden[g] = true
		end
	end
end

-- gives our screens back once no kit menu shows (a kit menu that closed the
-- shop keeps them hidden until it closes itself)
local function giveBack()
	task.spawn(function()
		while Stud.anyOpen() and not showing do
			task.wait(POLL)
		end
		if showing then
			return
		end
		for g in hidden do
			if g.Parent then
				g.Enabled = true
			end
		end
		table.clear(hidden)
	end)
end

local function openShop(s: Shop)
	showing = true
	s.hud.Enabled = true
	s.root.Visible = true
	hideOthers(s)
	s.open:Fire()
end

--- Opens or closes the shop.
function QuaisShopController:Toggle()
	local s = shop
	if s == nil then
		warn("[Quais] shop: PlayerGui.MainHUD.ShopMenu was not found")
		return
	end
	if showing then
		s.open:Fire() -- the kit's Open closes its open shop
		return
	end
	if waiting then
		return
	end
	if Stud.anyOpen() then
		waiting = true
		Stud.closeOpen()
		task.delay(STUD_CLOSE, function()
			waiting = false
			if not showing then
				openShop(s)
			end
		end)
	else
		openShop(s)
	end
end

-- the kit's shop under PlayerGui, nil when it is not there within WAIT
local function findShop(): Shop?
	local hud = playerGui():WaitForChild("MainHUD", WAIT)
	local root = hud and hud:WaitForChild("ShopMenu", WAIT)
	local frame = root and root:WaitForChild("Frame", WAIT)
	local open = root and root:WaitForChild("Open", WAIT)
	if
		hud
		and hud:IsA("ScreenGui")
		and root
		and root:IsA("GuiObject")
		and frame
		and frame:IsA("GuiObject")
		and open
		and open:IsA("BindableEvent")
	then
		return { hud = hud, root = root, frame = frame, open = open }
	end
	return nil
end

function QuaisShopController:KnitStart()
	local trove = Knit.GetController("QuaisController").Trove

	-- a kit menu opening while the shop shows closes the shop
	Stud.onMenuOpen(function()
		local s = shop
		if s and showing then
			s.open:Fire()
		end
	end)

	trove:Add(task.spawn(function()
		local s = findShop()
		if s == nil then
			warn("[Quais] shop: PlayerGui.MainHUD.ShopMenu was not found")
			return
		end
		shop = s
		-- the kit hid its Frame (its X, Escape, our toggle, a Gift click)
		trove:Add(s.frame:GetPropertyChangedSignal("Visible"):Connect(function()
			if s.frame.Visible or not showing then
				return
			end
			showing = false
			s.root.Visible = false
			giveBack()
		end))
	end))
end

return QuaisShopController
