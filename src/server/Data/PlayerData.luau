--!strict
-- [SAUVEGARDE / DONNÉES] Charge, garde en mémoire et sauvegarde le profil de chaque joueur.
-- Les autres systèmes passent par PlayerData.get(player) et ne touchent jamais au DataStore.
--
-- À faire par le rôle Sauvegarde : verrou de session (éviter deux serveurs qui écrivent le même
-- profil), migration des anciennes versions, et passage éventuel à UpdateAsync.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Economy = require(ReplicatedStorage.Shared.Balance.Economy)
local Types = require(ReplicatedStorage.Shared.Types)

type PlayerProfile = Types.PlayerProfile

local PlayerData = {}

local STORE_NAME = "PlayerData_v1"
local PROFILE_VERSION = 1
local AUTOSAVE_SECONDS = 120
local MAX_ATTEMPTS = if RunService:IsStudio() then 1 else 3

local profiles: { [Player]: PlayerProfile } = {}
local unsaved: { [Player]: boolean } = {} -- profils à ne jamais sauvegarder (chargement raté en Studio)
local loadedEvent = Instance.new("BindableEvent")

-- Signal déclenché quand le profil d'un joueur est prêt : PlayerData.ProfileLoaded:Connect(function(player) ... end)
PlayerData.ProfileLoaded = loadedEvent.Event

local store: DataStore? = nil

local function defaultProfile(): PlayerProfile
	return {
		version = PROFILE_VERSION,
		coins = Economy.STARTING_COINS,
		incomeLevel = 0,
	}
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function withRetries<T>(label: string, callback: () -> T): (boolean, T?)
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		warn(`[PlayerData] {label} échec ({attempt}/{MAX_ATTEMPTS}) : {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(2 ^ attempt)
		end
	end
	return false, nil
end

local function reconcile(saved: any): PlayerProfile
	local profile = defaultProfile()
	if typeof(saved) == "table" then
		if typeof(saved.coins) == "number" then
			profile.coins = saved.coins
		end
		if typeof(saved.incomeLevel) == "number" then
			profile.incomeLevel = saved.incomeLevel
		end
	end
	return profile
end

local function load(player: Player)
	if not store then
		-- DataStore indisponible : profil neuf, non sauvegardé.
		profiles[player] = defaultProfile()
		loadedEvent:Fire(player)
		return
	end
	local currentStore: DataStore = store

	local ok, saved = withRetries("chargement " .. player.Name, function()
		return currentStore:GetAsync(keyFor(player))
	end)
	if not player.Parent then
		return
	end
	if not ok then
		if RunService:IsStudio() then
			-- En Studio sans "Enable Studio Access to API Services" : on joue avec un profil neuf, jamais sauvegardé.
			warn("[PlayerData] Chargement impossible en Studio : profil temporaire, rien ne sera sauvegardé.")
			unsaved[player] = true
			profiles[player] = defaultProfile()
			loadedEvent:Fire(player)
			return
		end
		-- En jeu : ne jamais jouer avec un profil vide, il écraserait la vraie sauvegarde.
		player:Kick("Impossible de charger ta sauvegarde, réessaie dans un instant.")
		return
	end

	profiles[player] = reconcile(saved)
	loadedEvent:Fire(player)
end

local function save(player: Player)
	local profile = profiles[player]
	if not store or not profile or unsaved[player] then
		return
	end
	local currentStore: DataStore = store
	withRetries("sauvegarde " .. player.Name, function()
		currentStore:SetAsync(keyFor(player), profile, { player.UserId })
		return nil
	end)
end

-- Profil en mémoire du joueur, ou nil s'il n'est pas encore chargé.
function PlayerData.get(player: Player): PlayerProfile?
	return profiles[player]
end

function PlayerData.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStore indisponible, les données ne seront pas sauvegardées :", result)
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		unsaved[player] = nil
	end)

	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		while pending > 0 do
			task.wait()
		end
	end)
end

function PlayerData.start()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, player in Players:GetPlayers() do
			task.spawn(save, player)
		end
	end
end

return PlayerData
