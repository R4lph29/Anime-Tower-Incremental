--!strict
-- Les Quais, client: the friends badge at the bottom left (rule 95),
-- "Friends 3/5  +15% luck", in the Stud UI kit's look but small and with no
-- frame (rule 97): the kit's friend sticker, tilted, and an extruded label
-- (the kit's "Friend Boost" line), readable over the world. The
-- count comes from the snapshot: the server counts the friends
-- (Player:IsFriendsWith), the client only shows it.
--
-- On a touch screen the bottom left belongs to the thumbstick (roblox-gui):
-- there the badge rises above it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local UI = Stud.UI
local Motion = Stud.Motion

local SIZE = Vector2.new(200, 30)
local ICON = 34 -- pixels, the friend sticker
local MARGIN = 14 -- pixels from the left and bottom edges
local TOUCH_LIFT = 230 -- pixels the badge rises on a touch screen (thumbstick zone)
local POSITIVE = Color3.fromRGB(96, 232, 122) -- the kit's Positive green, when a friend counts

local QuaisFriendsController = Knit.CreateController({
	Name = "QuaisFriendsController",
})

local function touchFirst(): boolean
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	if ok and preferred ~= nil then
		return preferred == (Enum :: any).PreferredInput.Touch
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function QuaisFriendsController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	-- a holder at the screen's bottom left; the kit chrome inside it, in
	-- offset pixels, scaled as a whole by the kit's WindowScale
	local holder = UI.new("Frame", {
		Name = "Amis",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		ZIndex = 20,
	}, quais.Root)
	trove:Add(holder)
	local scale = UI.new("UIScale", { Name = "WindowScale" }, holder)
	-- the kit's screen factor (1050 x 620 reference), a little smaller for the HUD
	Motion.BindResponsive(scale, 0.9)

	UI.Image(holder, Stud.icon("Player/Friend/Friend 1st Outline"), {
		Name = "Icone",
		Size = UDim2.fromOffset(ICON, ICON),
		Position = UDim2.new(0, ICON / 2, 0.5, -2),
		Rotation = -10,
		ZIndex = 24,
	})
	local label: TextLabel, shadow: TextLabel = UI.ShadowText(holder, "", {
		Font = "Gotham",
		TextSize = 15,
		Thickness = 2,
		AlignX = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(SIZE.X - ICON - 4, SIZE.Y),
		Position = UDim2.new(0, ICON + 4, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		ZIndex = 22,
	})

	local function place()
		local lift = if touchFirst() then TOUCH_LIFT else 0
		holder.Position = UDim2.new(0, MARGIN, 1, -(MARGIN + lift))
	end
	place()
	trove:Add(UserInputService.LastInputTypeChanged:Connect(place))

	local function render(snap: any)
		local view = QuaisView.friends(snap)
		label.Text = view.text
		shadow.Text = view.text
		label.TextColor3 = if view.count > 0 then POSITIVE else Color3.new(1, 1, 1)
	end
	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisFriendsController
