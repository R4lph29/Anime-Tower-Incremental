--!strict
-- Borrowing LOOKS from the user's UI kit, which builds its HUD at runtime
-- (the Studio-only script UIPackClient) under PlayerGui.UIPack.Root.HUD:
-- Menu (round buttons Store Rebirth Index Inventory Spin Daily Settings
-- Teleport, each with a Face ImageLabel holding an icon ImageLabel and a
-- TextLabel) and the money block Frame (banknote ImageLabel + "$0").
--
-- Only CLONES leave the kit (never a reparent, never an edit of the kit's
-- instances or scripts); the one thing done to the kit itself is hiding its
-- HUD (Kit.hideHud). Every lookup is FindFirstChild or a bounded
-- WaitForChild (Kit.waitPath yields: call it from a spawned task, never
-- from KnitStart directly). Any piece may be missing: callers fall back.
-- Not a controller (it lives outside Controllers).
local Players = game:GetService("Players")

local Kit = {}

Kit.TIMEOUT = 10 -- seconds, the whole wait for a chain of kit instances
-- the image of the kit's banknote: a SPRITE SHEET (the kit's ImageLabel picks
-- the banknote with its ImageRect). Used only to recognise that ImageLabel;
-- never shown whole (a clone keeps the rect, a fallback is a plain square)
Kit.MONEY_ICON = "rbxassetid://80802791043649"

-- the decorations of a kit Face that are ImageLabels but not its icon
local FACE_DECOR = { Falling = true, InnerRing = true, Highlights = true }

local function playerGui(): Instance?
	local player = Players.LocalPlayer
	return if player then player:FindFirstChildOfClass("PlayerGui") else nil
end

--- Walks `names` from PlayerGui, each step a FindFirstChild then a
--- WaitForChild bounded by what is left of `timeout` seconds (the whole
--- chain shares it). Nil when a piece is still missing at the deadline.
--- Yields.
function Kit.waitPath(names: { string }, timeout: number?): Instance?
	local deadline = os.clock() + (timeout or Kit.TIMEOUT)
	local node: Instance? = playerGui()
	if node == nil then
		local player = Players.LocalPlayer
		node = if player then player:WaitForChild("PlayerGui", timeout or Kit.TIMEOUT) else nil
	end
	for _, name in names do
		if node == nil then
			return nil
		end
		local current: Instance = node
		local child = current:FindFirstChild(name)
		local left = deadline - os.clock()
		if child == nil and left > 0 then
			child = current:WaitForChild(name, left)
		end
		node = child
	end
	return node
end

--- Walks `names` from PlayerGui with FindFirstChild only (never yields).
function Kit.findPath(names: { string }): Instance?
	local node: Instance? = playerGui()
	for _, name in names do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(name)
	end
	return node
end

--- The kit's HUD (UIPack.Root.HUD) if it exists now (never yields).
function Kit.hud(): Instance?
	return Kit.findPath({ "UIPack", "Root", "HUD" })
end

--- A copy of a kit instance that is safe to show as decoration: every
--- script inside it removed (a cloned LocalScript would run), the kit's
--- animated UIScale reset to 1, the root's rotation reset. Not parented:
--- the caller adds it to its Trove. Nil when the instance cannot be cloned.
function Kit.clone(source: Instance): Instance?
	local ok, copy = pcall(function()
		return source:Clone()
	end)
	if not ok or copy == nil then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local scale: any = copy:FindFirstChildWhichIsA("UIScale")
	if scale then
		scale.Scale = 1
	end
	if copy:IsA("GuiObject") then
		(copy :: any).Rotation = 0
	end
	return copy
end

--- The Face ImageLabel of a kit menu button, or nil.
local function faceOf(button: Instance): Instance?
	return button:FindFirstChild("Face")
end

--- The icon ImageLabel inside a kit menu button's Face (not one of its
--- decorations), or nil.
function Kit.buttonIcon(button: Instance): ImageLabel?
	local face = faceOf(button)
	if face == nil then
		return nil
	end
	for _, child in face:GetChildren() do
		if child:IsA("ImageLabel") and not FACE_DECOR[child.Name] then
			return child :: any
		end
	end
	local image: any = face:FindFirstChildWhichIsA("ImageLabel")
	return image
end

--- The TextLabel of a kit menu button's Face (its English name), or nil.
function Kit.buttonLabel(button: Instance): TextLabel?
	local face = faceOf(button)
	local label: any = if face then face:FindFirstChildWhichIsA("TextLabel") else nil
	return label
end

--- The banknote ImageLabel of the kit's money block inside `hud`: the
--- HUD Frame whose ImageLabel shows the banknote (several HUD children are
--- named "Frame"), else the first `Frame.ImageLabel`. Never yields.
function Kit.moneyIcon(hud: Instance): ImageLabel?
	local first: ImageLabel? = nil
	for _, child in hud:GetChildren() do
		if child.Name == "Frame" then
			local image: any = child:FindFirstChild("ImageLabel")
			if image and image:IsA("ImageLabel") then
				if image.Image == Kit.MONEY_ICON then
					return image
				end
				first = first or image
			end
		end
	end
	return first
end

--- The kit instance an Icons source names, if the kit exists now ("money":
--- the banknote; a menu button name: that button's icon). Never yields.
function Kit.iconSource(source: string): ImageLabel?
	local hud = Kit.hud()
	if hud == nil then
		return nil
	end
	if source == "money" then
		return Kit.moneyIcon(hud)
	end
	local menu = hud:FindFirstChild("Menu")
	local button = if menu then menu:FindFirstChild(source) else nil
	return if button then Kit.buttonIcon(button) else nil
end

--- A clone of the kit icon `source` filling its parent, or nil when the kit
--- is absent. Not parented.
function Kit.icon(source: string): ImageLabel?
	local image = Kit.iconSource(source)
	if image == nil then
		return nil
	end
	local copy = Kit.clone(image)
	if copy == nil or not copy:IsA("ImageLabel") then
		return nil
	end
	local icon = copy :: any
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(1, 1)
	icon.Visible = true
	icon.ImageTransparency = 0
	return icon
end

-- HUDs already hidden (weak keys: a destroyed kit HUD is forgotten)
local hidden: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

--- Hides the kit's own HUD (its numbers are meaningless: its server is
--- disabled) and hides it again whenever something sets it visible. The
--- connection goes into `trove`; the HUD itself is never destroyed, never
--- added to the trove. Does nothing to anything but a GuiObject.
function Kit.hideHud(trove: any, hud: Instance)
	if hidden[hud] or not hud:IsA("GuiObject") then
		return
	end
	hidden[hud] = true
	local object = hud :: GuiObject
	object.Visible = false
	trove:Add(object:GetPropertyChangedSignal("Visible"):Connect(function()
		if object.Visible then
			object.Visible = false
		end
	end))
end

return Kit
