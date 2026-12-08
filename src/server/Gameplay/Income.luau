--!strict
-- [GAMEPLAY] Revenu passif et achat des niveaux de revenu.
-- Exemple de système complet : copier sa forme pour les nouveaux systèmes.
-- Les chiffres viennent de Shared/Balance (rôle Équilibrage), pas d'ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Economy = require(ReplicatedStorage.Shared.Balance.Economy)
local Net = require(ServerScriptService.Server.Net)
local PlayerData = require(ServerScriptService.Server.Data.PlayerData)

local Income = {}

-- Recopie le profil dans des attributs du joueur : le client (UI) les lit pour l'affichage.
local function replicate(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	player:SetAttribute("Coins", profile.coins)
	player:SetAttribute("IncomeLevel", profile.incomeLevel)
end

local function buyIncomeUpgrade(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local cost = Economy.upgradeCost(profile.incomeLevel)
	if profile.coins < cost then
		return
	end
	profile.coins -= cost
	profile.incomeLevel += 1
	replicate(player)
end

function Income.init()
	PlayerData.ProfileLoaded:Connect(replicate)
	for _, player in Players:GetPlayers() do
		replicate(player)
	end

	-- Aucun argument attendu : on ignore tout ce que le client pourrait envoyer.
	Net.on("BuyIncomeUpgrade", function(player)
		buyIncomeUpgrade(player)
	end)
end

function Income.start()
	while true do
		task.wait(Economy.TICK_SECONDS)
		for _, player in Players:GetPlayers() do
			local profile = PlayerData.get(player)
			if profile then
				profile.coins += Economy.incomePerSecond(profile.incomeLevel) * Economy.TICK_SECONDS
				replicate(player)
			end
		end
	end
end

return Income
