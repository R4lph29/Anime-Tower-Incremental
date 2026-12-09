--!strict
-- Art for the RollHud model. Text, hit areas and reel positions stay live.
local Gui = require(script.Parent.Gui)

local RollHudArt = {}

local IMAGES = {
	luck = "rbxassetid://126198496378909",
	body = "rbxassetid://121999223182971",
	reel = "rbxassetid://109218207510568",
	card = "rbxassetid://87873641441044",
	roll = "rbxassetid://93238348964042",
	auto = "rbxassetid://72759719332773",
}

RollHudArt.WIDTH = 780

-- The body and its inner wells use independent sprites.
local ART_SCALE = RollHudArt.WIDTH / 1024
local LUCK_WIDTH = 620
local LUCK_HEIGHT = 76 * LUCK_WIDTH / 1024
local LUCK_TOP = 9
local REEL_WIDTH = 718
local REEL_HEIGHT = 150 * REEL_WIDTH / 1024
RollHudArt.TOP = 62
RollHudArt.REEL = 112
RollHudArt.BOTTOM = 344 * ART_SCALE - RollHudArt.TOP - RollHudArt.REEL

local function image(parent: GuiObject, name: string, asset: string, zIndex: number): ImageLabel
	return Gui.make("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Image = asset,
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
	}, parent)
end

local function clearFace(frame: GuiObject)
	frame.BackgroundTransparency = 1
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = false
	end
end

local function insetLabel(label: TextLabel, textSize: number)
	local previousStroke = label:FindFirstChildOfClass("UIStroke")
	if previousStroke then
		previousStroke.Enabled = false
	end
	Gui.textStroke(label, 2, Color3.fromRGB(8, 24, 37))
	local sizeCap = label:FindFirstChildOfClass("UITextSizeConstraint")
	if sizeCap then
		sizeCap.MaxTextSize = textSize
	end
end

local function hideShadow(frame: GuiObject)
	local shadow = frame:FindFirstChild("Shadow")
	if shadow and shadow:IsA("GuiObject") then
		shadow.Visible = false
	end
end

function RollHudArt.mount(
	window: Frame,
	luckBar: Frame,
	roll: TextButton,
	auto: TextButton
): ImageLabel
	local face = window:WaitForChild("Face") :: Frame
	local heading = face:WaitForChild("RollTitle") :: TextLabel
	heading.Visible = false
	local footer = face:WaitForChild("Footer") :: TextLabel
	clearFace(face)
	hideShadow(window)
	window.Position = UDim2.fromScale(0.5, 0)
	window.Size = UDim2.fromScale(1, 1)

	local body = image(window, "BodyArt", IMAGES.body, 0)
	body.ScaleType = Enum.ScaleType.Slice
	body.SliceCenter = Rect.new(90, 58, 934, 286)
	body.SliceScale = ART_SCALE

	local luck = image(window, "LuckArt", IMAGES.luck, 0)
	luck.AnchorPoint = Vector2.new(0.5, 0)
	luck.Position = UDim2.new(0.5, 0, 0, LUCK_TOP)
	luck.Size = UDim2.fromOffset(LUCK_WIDTH, LUCK_HEIGHT)

	luckBar.Parent = face
	luckBar.Position = UDim2.new(0.5, 0, 0, LUCK_TOP)
	luckBar.Size = UDim2.fromOffset(600, LUCK_HEIGHT)
	local luckFace = luckBar:WaitForChild("Face") :: Frame
	clearFace(luckFace)
	hideShadow(luckBar)
	local track = luckFace:WaitForChild("LuckTrack") :: Frame
	clearFace(track)
	track.Position = UDim2.new(0, 181, 0.5, 0)
	track.Size = UDim2.fromOffset(226, 18)
	insetLabel(luckFace:WaitForChild("LuckLabel") :: TextLabel, 23)
	insetLabel(luckFace:WaitForChild("LuckValue") :: TextLabel, 23)

	footer.Position = UDim2.new(0.5, 0, 1, -14)
	footer.Size = UDim2.new(1, -128, 0, 22)
	insetLabel(footer, 23)

	for _, button in { roll, auto } do
		hideShadow(button)
		local buttonFace = button:WaitForChild("Face") :: Frame
		buttonFace.Visible = false
		button.Size = UDim2.fromOffset(154, 47)
		button.Position = UDim2.new(0.5, if button == roll then -12 else 12, 1, -42)
		local label = button:WaitForChild("Label") :: TextLabel
		label.Position = UDim2.fromOffset(13, 4)
		label.Size = UDim2.new(1, -26, 1, -12)
		insetLabel(label, 25)
	end
	image(roll, "RollArt", IMAGES.roll, 1)
	return image(auto, "AutoArt", IMAGES.auto, 1)
end

function RollHudArt.reel(window: Frame, viewport: Frame, pointer: Frame, index: number): ImageLabel
	local y = RollHudArt.TOP + (index - 1) * RollHudArt.REEL
	local art = image(window, `ReelArt{index}`, IMAGES.reel, 0)
	art.AnchorPoint = Vector2.new(0.5, 0)
	art.Position = UDim2.new(0.5, 0, 0, y + (RollHudArt.REEL - REEL_HEIGHT) / 2)
	art.Size = UDim2.fromOffset(REEL_WIDTH, REEL_HEIGHT)
	clearFace(viewport)
	viewport.Position = UDim2.new(0.5, 0, 0, y + 10)
	viewport.Size = UDim2.fromOffset(REEL_WIDTH - 36, RollHudArt.REEL - 20)
	pointer.Position = UDim2.new(0.5, 0, 0, y + 10)
	pointer.Size = UDim2.fromOffset(4, RollHudArt.REEL - 20)
	return art
end

function RollHudArt.card(frame: Frame, tint: Color3)
	frame.BackgroundTransparency = 1
	local art = image(frame, "CardArt", IMAGES.card, 0)
	art.ImageColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.18)
end

function RollHudArt.paintAuto(art: ImageLabel, on: boolean)
	art.Image = if on then IMAGES.roll else IMAGES.auto
end

return RollHudArt
