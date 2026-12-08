--!strict
-- [COMMUN] Crée les RemoteEvents listés dans Shared/Remotes et filtre les appels des clients.
-- Toujours valider les arguments reçus : le client peut envoyer n'importe quoi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Net = {}

local MAX_CALLS_PER_SECOND = 10

local folder: Folder? = nil
local callCounts: { [Player]: { count: number, windowStart: number } } = {}

function Net.init()
	local remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	for _, name in Remotes do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotesFolder
	end
	remotesFolder.Parent = ReplicatedStorage
	folder = remotesFolder

	Players.PlayerRemoving:Connect(function(player)
		callCounts[player] = nil
	end)
end

local function allowCall(player: Player): boolean
	local now = os.clock()
	local entry = callCounts[player]
	if not entry or now - entry.windowStart >= 1 then
		callCounts[player] = { count = 1, windowStart = now }
		return true
	end
	entry.count += 1
	return entry.count <= MAX_CALLS_PER_SECOND
end

local function getRemote(name: Remotes.RemoteName): RemoteEvent
	assert(folder, "Net.init() doit être appelé avant d'utiliser les remotes")
	return folder:FindFirstChild(name) :: RemoteEvent
end

-- Écouter un remote venant des clients (limité à MAX_CALLS_PER_SECOND par joueur).
function Net.on(name: Remotes.RemoteName, handler: (player: Player, ...any) -> ())
	getRemote(name).OnServerEvent:Connect(function(player, ...)
		if allowCall(player) then
			handler(player, ...)
		end
	end)
end

function Net.fireClient(name: Remotes.RemoteName, player: Player, ...: any)
	getRemote(name):FireClient(player, ...)
end

function Net.fireAllClients(name: Remotes.RemoteName, ...: any)
	getRemote(name):FireAllClients(...)
end

return Net
