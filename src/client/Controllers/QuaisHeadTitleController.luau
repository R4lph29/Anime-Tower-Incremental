--!strict
-- Les Quais, client: the worn title over every player's head (rule 84), seen
-- by everyone. ONE small line on a BillboardGui adorned to the character's
-- Head (rule 92): the title's name and, to its right, its drop chance in the
-- text of the roll cards ("Quay Master  1 in 500", QuaisView.headTitle), the
-- whole line in the rarity look (TitleLook: gradient, outline, effects), so
-- the odds take the name's colour. Nothing when no title is worn.
--
-- Client-made, for every player: the server only writes the worn title's id
-- in the Player attribute QuaisTuning.Titres.wornAttribute (QuaisService,
-- from the session), which replicates to every client; each client draws the
-- billboards itself. So the rarity effects run in the one TitleLook loop
-- (a server-made billboard would still need a client to animate it), no UI
-- instance is added to the characters, and nothing is sent per frame.
-- Updates on the attribute (equip / unequip), on respawn, on a Head streamed
-- in again, and for players joining (and leaving).
--
-- Placement (TitleRarities.head): StudsOffsetWorldSpace straight up from the
-- Head, above the Roblox name tag, so the name tag stays readable;
-- AlwaysOnTop false (walls hide it), MaxDistance in studs. Sized in studs
-- plus a few pixels: it shrinks with the distance like the character, its
-- outline with it, while the pixels keep it readable far away (rule 92).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local TitleRarities = require(ReplicatedStorage.Shared.Config.TitleRarities)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local TitleLook = require(script.Parent.Parent.QuaisUi.TitleLook)

local ATTRIBUTE = QuaisTuning.Titres.wornAttribute
local HEAD = TitleRarities.head

local QuaisHeadTitleController = Knit.CreateController({
	Name = "QuaisHeadTitleController",
})

type Tag = {
	gui: BillboardGui,
	line: TextLabel,
	connections: { RBXScriptConnection },
	character: { RBXScriptConnection },
}

function QuaisHeadTitleController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local tags: { [Player]: Tag } = {}

	local function disconnect(list: { RBXScriptConnection })
		for _, connection in list do
			connection:Disconnect()
		end
		table.clear(list)
	end

	-- the billboard of one player (hidden until a title is worn)
	local function make(player: Player): Tag
		local gui: BillboardGui = Gui.make("BillboardGui", {
			Name = `QuaisHeadTitle_{player.UserId}`,
			Size = UDim2.new(HEAD.width, HEAD.widthPx, HEAD.height, HEAD.heightPx),
			StudsOffsetWorldSpace = Vector3.new(0, HEAD.offset, 0),
			LightInfluence = 0,
			AlwaysOnTop = false,
			MaxDistance = HEAD.maxDistance,
			ResetOnSpawn = false,
			ClipsDescendants = false,
			Enabled = false,
		}, playerGui)
		-- one label for the name and the odds: one gradient runs across both
		local line = Gui.label(gui, {
			Name = "TitleLine",
			Size = UDim2.fromScale(1, 1),
			TextScaled = true,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local tag: Tag = {
			gui = gui,
			line = line,
			connections = {},
			character = {},
		}
		table.insert(tag.connections, TitleLook.fitStroke(line, HEAD.stroke))
		return tag
	end

	local function refresh(player: Player)
		local tag = tags[player]
		if tag == nil then
			return
		end
		local worn = QuaisView.headTitle(player:GetAttribute(ATTRIBUTE))
		local character = player.Character
		local head = if character then character:FindFirstChild("Head") else nil
		if worn == nil or head == nil or not head:IsA("BasePart") then
			tag.gui.Enabled = false
			tag.gui.Adornee = nil
			return
		end
		Gui.setText(tag.line, worn.line)
		TitleLook.apply(tag.line, worn.rarity)
		tag.gui.Adornee = head
		tag.gui.Enabled = true
	end

	local function watchCharacter(player: Player, character: Model?)
		local tag = tags[player]
		if tag == nil then
			return
		end
		disconnect(tag.character)
		if character then
			-- a Head streamed out and in again, or added late
			table.insert(
				tag.character,
				character.ChildAdded:Connect(function(child)
					if child.Name == "Head" then
						refresh(player)
					end
				end)
			)
			table.insert(
				tag.character,
				character.ChildRemoved:Connect(function(child)
					if child.Name == "Head" then
						refresh(player)
					end
				end)
			)
		end
		refresh(player)
	end

	local function add(player: Player)
		if tags[player] then
			return
		end
		local tag = make(player)
		tags[player] = tag
		table.insert(
			tag.connections,
			player:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
				refresh(player)
			end)
		)
		table.insert(
			tag.connections,
			player.CharacterAdded:Connect(function(character)
				watchCharacter(player, character)
			end)
		)
		table.insert(
			tag.connections,
			player.CharacterRemoving:Connect(function()
				watchCharacter(player, nil)
			end)
		)
		watchCharacter(player, player.Character)
	end

	local function remove(player: Player)
		local tag = tags[player]
		if tag == nil then
			return
		end
		tags[player] = nil
		disconnect(tag.connections)
		disconnect(tag.character)
		tag.gui:Destroy()
	end

	for _, player in Players:GetPlayers() do
		add(player)
	end
	trove:Connect(Players.PlayerAdded, add)
	trove:Connect(Players.PlayerRemoving, remove)
	trove:Add(function()
		for player in tags do
			remove(player)
		end
	end)
end

return QuaisHeadTitleController
