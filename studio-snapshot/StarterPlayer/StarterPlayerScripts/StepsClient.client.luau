--!strict
-- Escalier de la zone 1 : les marches n'existent que chez le joueur qui les a achetees.
-- La prochaine marche est un fantome translucide avec son prix au-dessus ; on l'achete
-- avec le ProximityPrompt. Le serveur (UIPackServer > BuyStep) verifie l'argent et l'ordre.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local StepConfig = require(ReplicatedStorage.Shared.Config.StepConfig)
local stairParts = ReplicatedStorage:WaitForChild("StairParts")
local action = ReplicatedStorage:WaitForChild("UIPack"):WaitForChild("Remotes"):WaitForChild("Action") :: RemoteFunction

local GHOST_TRANSPARENCY = 0.6

local container = Instance.new("Folder")
container.Name = "LocalStairs"
container.Parent = workspace

local marches: { [number]: Instance } = {}
local landings: { Instance } = {}
for _, item in stairParts:GetChildren() do
	local idx = item:GetAttribute("Idx")
	if idx then
		marches[idx] = item
	else
		table.insert(landings, item)
	end
end
local TOTAL = #marches

local state: { [number]: string? } = {} -- [idx] = "solid" | "ghost"
local clones: { [number]: Instance } = {}
local landingClones: { [Instance]: Instance } = {}
local ghostLabel: TextLabel? = nil
local ghostIdx = 0
local ghostClone: Instance? = nil
local busy = false

local function firstPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function refreshLabel()
	local label = ghostLabel
	if not label or ghostIdx == 0 then
		return
	end
	local price = StepConfig.price(ghostIdx)
	local cash = player:GetAttribute("Cash") or 0
	label.Text = StepConfig.format(price)
	label.TextColor3 = if cash >= price then Color3.fromRGB(110, 255, 130) else Color3.fromRGB(255, 110, 110)
end

local function buy()
	if busy then
		return
	end
	busy = true
	local ok, success = pcall(function()
		return action:InvokeServer("BuyStep")
	end)
	busy = false
	local label = ghostLabel
	if ok and not success and label then
		label.Text = "Pas assez"
		task.delay(1, function()
			if ghostLabel == label then
				refreshLabel()
			end
		end)
	end
end

local function makeGhost(idx: number, clone: Instance)
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.Transparency = GHOST_TRANSPARENCY
		end
	end
	local anchor = firstPart(clone)
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PrixMarche"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(84, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	gui.Parent = anchor
	-- on achete en marchant dessus : le fantome n'a pas de collision, mais il detecte le contact
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = true
			d.Touched:Connect(function(hit)
				local character = player.Character
				if character and hit:IsDescendantOf(character) then
					buy()
				end
			end)
		end
	end
	ghostLabel = label
	ghostIdx = idx
	ghostClone = clone
	refreshLabel()
end

local function setStep(idx: number, want: string?)
	local existing = clones[idx]
	if want == nil or state[idx] ~= want or want == "ghost" then
		if existing then
			existing:Destroy()
			clones[idx] = nil
		end
	end
	if want ~= nil and clones[idx] == nil then
		local clone = marches[idx]:Clone()
		clone.Parent = container
		clones[idx] = clone
		if want == "ghost" then
			makeGhost(idx, clone)
		end
	end
	state[idx] = want
end

local function render()
	local owned = math.clamp(player:GetAttribute("Steps") or 0, 0, TOTAL)
	ghostLabel, ghostIdx, ghostClone = nil, 0, nil
	for idx = 1, TOTAL do
		local want: string? = nil
		if idx <= owned then
			want = "solid"
		elseif idx == owned + 1 then
			want = "ghost"
		end
		setStep(idx, want)
	end
	for _, part in landings do
		local need = part:GetAttribute("Need") or 0
		local has = landingClones[part]
		if owned >= need and not has then
			local c = part:Clone()
			c.Parent = container
			landingClones[part] = c
		elseif owned < need and has then
			has:Destroy()
			landingClones[part] = nil
		end
	end
end

-- attendre que le serveur ait charge les donnees
local waited = 0
while player:GetAttribute("Steps") == nil and waited < 30 do
	task.wait(0.25)
	waited += 0.25
end

render()
player:GetAttributeChangedSignal("Steps"):Connect(render)
local function standingOnGhost(): boolean
	local ghost, character = ghostClone, player.Character
	if not ghost or not character then
		return false
	end
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") then
			for _, touching in d:GetTouchingParts() do
				if touching:IsDescendantOf(character) then
					return true
				end
			end
		end
	end
	return false
end

player:GetAttributeChangedSignal("Cash"):Connect(function()
	refreshLabel()
	local cash = player:GetAttribute("Cash") or 0
	if ghostIdx > 0 and cash >= StepConfig.price(ghostIdx) and standingOnGhost() then
		buy()
	end
end)
