--!strict
-- Sfx: the sounds of the community pack (docs/reference/sfx-candidates.md), one
-- table of ids and one play function for the game's events. Client only. Each
-- play makes a Sound under SoundService, plays it once and removes it after its
-- end (or after its max length, for a long clip). Only ids that loaded in a
-- Play test are listed here.

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local M = {}

type Clip = { id: string, maxLength: number? }

local CLIPS: { [string]: Clip } = {
	ReelTick = { id = "rbxassetid://4621722813" }, -- Time Tick, one per card passing
	ReelStop = { id = "rbxassetid://1259155076" }, -- Bell Impact, the reel stops
	RarityCommon = { id = "rbxassetid://4612386227" }, -- ui_starbar_impact_2
	RarityRare = { id = "rbxassetid://9119834423" }, -- synth sparkle
	RarityEpic = { id = "rbxassetid://9116395085" }, -- chiming glows
	RarityLegendary = { id = "rbxassetid://18601481435" }, -- orchestra hit
	RarityCosmic = { id = "rbxassetid://113313795928049", maxLength = 4 }, -- charge up, cut short
	CratePickup = { id = "rbxassetid://4612375802" }, -- pickup collect, a crate taken
	BossHit = { id = "rbxassetid://86812684303392" }, -- sword hit, the boss takes damage
	Victory = { id = "rbxassetid://74216560469867" }, -- Victory!, the boss is beaten
	Boost = { id = "rbxassetid://9065783664" }, -- power up sfx (2.77 s), a server boost bought
}

-- the rarity ladder of the titles (TitleRarities) to its reveal sound
local RARITY_CLIP: { [string]: string } = {
	Common = "RarityCommon",
	Uncommon = "RarityCommon",
	Rare = "RarityRare",
	Epic = "RarityEpic",
	Legendary = "RarityLegendary",
	Mythic = "RarityLegendary",
	Divine = "RarityLegendary",
	Cosmic = "RarityCosmic",
}

local DEFAULT_MAX_LENGTH = 12
-- rule 113: every game sound was too loud; one factor for all of them. No clip is
-- played for a plain UI button (hover, press): only the reel, the loot and the fights.
local MASTER = 0.45
local TICK_GAP = 0.06 -- seconds: the reel passes many cards a frame, one tick per gap

local lastTick = 0

--- Plays one clip once at `volume` (0 to 1, default 0.5).
function M.play(name: string, volume: number?)
	local clip = CLIPS[name]
	if clip == nil then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = clip.id
	sound.Volume = (volume or 0.5) * MASTER
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, clip.maxLength or DEFAULT_MAX_LENGTH)
end

--- One reel tick, at most one per TICK_GAP.
function M.tick()
	local now = os.clock()
	if now - lastTick < TICK_GAP then
		return
	end
	lastTick = now
	M.play("ReelTick", 0.3)
end

--- The sound of a chest item found for the FIRST time (never for a repeat find).
function M.newItem()
	M.play("RarityRare", 0.7)
end

--- The reveal sound of a title's rarity; an unknown rarity plays the common one.
function M.rarity(rarity: string)
	M.play(RARITY_CLIP[rarity] or "RarityCommon", 0.6)
end

return M
