--!strict
-- Player data (profile) configuration: store name, data version and the template every profile is
-- reconciled against. Add new keys to TEMPLATE (and PlayerData) — existing profiles pick them up on load.

export type Stats = {
	TotalCashEarned: number,
	GeodesMined: number,
	TimePlayed: number, -- seconds
}

export type PlayerData = {
	Version: number,
	Cash: number,
	MineSkill: number,
	Rebirths: number,
	Stats: Stats,
}

local DATA_VERSION = 1

local TEMPLATE: PlayerData = {
	Version = DATA_VERSION,
	Cash = 0,
	MineSkill = 0,
	Rebirths = 0,
	Stats = {
		TotalCashEarned = 0,
		GeodesMined = 0,
		TimePlayed = 0,
	},
}

local Data = {
	-- DataStore name. Changing it wipes everyone's data (new store), so only bump for a deliberate reset.
	STORE_NAME = "PlayerData",
	-- Profile key = KEY_PREFIX .. UserId
	KEY_PREFIX = "Player_",
	DATA_VERSION = DATA_VERSION,
	TEMPLATE = TEMPLATE,

	KICK_LOAD_FAILED = "Your data could not be loaded. Please rejoin in a moment.",
	KICK_SESSION_ENDED = "Your data session ended (you may have joined another server). Please rejoin.",
}

table.freeze(TEMPLATE.Stats)
table.freeze(TEMPLATE)

return table.freeze(Data)
