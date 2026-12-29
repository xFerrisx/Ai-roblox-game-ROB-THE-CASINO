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

export type Price = {
	money: number,
	robux: number,
}

export type RobuxSettings = {
	instantRevivePriceRobux: number,
	instantReviveProductId: number,
}

export type LootItem = {
	id: string,
	value: number,
	weight: number,
}
