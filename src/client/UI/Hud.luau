--!strict
-- [UI] Affichage des pièces et bouton d'amélioration du revenu.
-- L'UI ne fait qu'afficher et envoyer des demandes : c'est le serveur qui décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Balance.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local player = Players.LocalPlayer

local Hud = {}

local function create(): (TextLabel, TextButton)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "Coins"
	coinsLabel.AnchorPoint = Vector2.new(0.5, 0)
	coinsLabel.Position = UDim2.fromScale(0.5, 0.03)
	coinsLabel.Size = UDim2.fromScale(0.3, 0.07)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.TextScaled = true
	coinsLabel.Font = Enum.Font.FredokaOne
	coinsLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
	coinsLabel.Parent = gui

	local upgradeButton = Instance.new("TextButton")
	upgradeButton.Name = "Upgrade"
	upgradeButton.AnchorPoint = Vector2.new(0.5, 1)
	upgradeButton.Position = UDim2.fromScale(0.5, 0.95)
	upgradeButton.Size = UDim2.fromScale(0.25, 0.08)
	upgradeButton.TextScaled = true
	upgradeButton.Font = Enum.Font.FredokaOne
	upgradeButton.BackgroundColor3 = Color3.fromRGB(90, 170, 255)
	upgradeButton.TextColor3 = Color3.new(1, 1, 1)
	upgradeButton.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = upgradeButton

	gui.Parent = player:WaitForChild("PlayerGui")
	return coinsLabel, upgradeButton
end

function Hud.start()
	local coinsLabel, upgradeButton = create()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BuyIncomeUpgrade") :: RemoteEvent

	local function refresh()
		local coins = (player:GetAttribute("Coins") :: number?) or 0
		local level = (player:GetAttribute("IncomeLevel") :: number?) or 0
		coinsLabel.Text = `{Format.number(coins)} pièces`
		upgradeButton.Text = `Revenu +{Economy.INCOME_PER_LEVEL}/s : {Format.number(Economy.upgradeCost(level))}`
	end

	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("IncomeLevel"):Connect(refresh)
	upgradeButton.Activated:Connect(function()
		remote:FireServer()
	end)
	refresh()
end

return Hud
