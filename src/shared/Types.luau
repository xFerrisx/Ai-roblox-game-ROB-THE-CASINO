--!strict
--[[
	Types.luau

	Shared type definitions for Bank-o-Robux.
	This module has no runtime logic.
]]

export type DifficultyTier = "Easy" | "Normal" | "Hard" | "Insane"

export type ClassId =
	"Robber"
	| "Hacker"
	| "Lock Picker"
	| "Climber"
	| "Dress Artist"
	| "Brute"
	| "Runner"
	| "Spotter"
	| "Medic"
	| "Demolition"

export type LobbyVisibility = "Public" | "Private"

export type RunPhase = "Infiltration" | "Extraction" | "ChaseEscape" | "FalloutEscape"

export type DifficultySettings = {
	guardCount: number,
	heatRisePerSecond: number,
	lootPoolSize: number,
	detectionSensitivity: number,
	vaultSequenceLength: number,
	vaultWindowSeconds: number,
}

export type PayoutSettings = {
	-- Multiplier for players at the van when the run finishes.
	vanBonusMultiplier: number,
	-- Multiplier for players who did not reach the van, but someone did.
	noVanMultiplier: number,
}

export type DailyRewardSettings = {
	baseAmount: number,
	growthPerDay: number,
	streakCapDays: number,
}

export type ClassInfo = {
	displayName: string,
	description: string,
	moneyPrice: number,
	robuxPrice: number,
	-- Roblox developer product ID. 0 means not set, and the class cannot be bought with Robux.
	robuxProductId: number,
	carryLimit: number,
	-- True for classes from the design's "Suggested additions" list. Not confirmed yet.
	suggested: boolean,
}

export type LobbySettings = {
	MIN_PLAYERS: number,
	MAX_PLAYERS: number,
	DEFAULT_MAX_PLAYERS: number,
	DEFAULT_VISIBILITY: LobbyVisibility,
	DEFAULT_DIFFICULTY: DifficultyTier,
	DIFFICULTY_ORDER: { DifficultyTier },
	JOIN_CODE_LENGTH: number,
	JOIN_CODE_ALPHABET: string,
}

export type CosmeticItem = {
	id: string,
	name: string,
	category: string,
	robuxPrice: number,
	-- Roblox developer product ID. 0 means not set, and the item cannot be bought yet.
	robuxProductId: number,
}

export type CosmeticsConfig = {
	CATEGORIES: { string },
	ITEMS: { CosmeticItem },
}

export type RobuxSettings = {
	instantRevivePriceRobux: number,
	instantReviveProductId: number,
}

export type Profile = {
	schemaVersion: number,
	money: number,
	ownedClasses: { [string]: boolean },
	selectedClass: string,
	dailyStreak: number,
	-- UTC day index (math.floor(unixTime / 86400)). 0 means never claimed.
	lastClaimDay: number,
	ownedCosmetics: { [string]: boolean },
}

export type DailyStatus = {
	canClaim: boolean,
	claimedToday: boolean,
	streak: number,
	streakCap: number,
	nextStreak: number,
	reward: number,
	todayDayIndex: number,
}

export type ActionResult = {
	ok: boolean,
	reason: string?,
	message: string?,
}

export type LootItem = {
	id: string,
	value: number,
	weight: number,
}

return {}
