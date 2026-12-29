--!strict
--[[
	Config.luau

	The single balance and configuration module for Bank-o-Robux.
	Both the server and the client read tuning values from here.

	IMPORTANT:
	- Every number in this file is a PLACEHOLDER for the prototype.
	- These values are not final. They will change during the balance pass.
	- Real Robux product IDs, pass IDs, and Robux prices stay 0 until the
	  user gives them. Never invent real Robux IDs.
]]

local Types = require(script.Parent.Types)

local RUN = {
	-- Lobby crew size. The host picks a max between these two values.
	MIN_PLAYERS = 1,
	MAX_PLAYERS = 5,

	-- Hold time at the van before the run ends. Design says about 3 seconds.
	FINISH_HOLD_SECONDS = 3,

	-- How long a disconnected player can rejoin the same active run. Design says about 60 seconds.
	REJOIN_WINDOW_SECONDS = 60,

	-- Time a free teammate revive takes. Can be interrupted by guards.
	TEAMMATE_REVIVE_SECONDS = 4,
}

-- Payout multipliers. Payout comes from loot inside the van, split evenly.
-- The 1.5x bonus is accepted as inflation. Check the money supply in playtesting.
local PAYOUT: Types.PayoutSettings = {
	vanBonusMultiplier = 1.5,
	noVanMultiplier = 1.0,
}

-- Difficulty tiers. Placeholder tuning values only.
-- Difficulty never sets payout. Payout comes from loot delivered to the van.
local DIFFICULTY: { [Types.DifficultyTier]: Types.DifficultySettings } = {
	Easy = {
		guardCount = 4,
		heatRisePerSecond = 1.0,
		lootPoolSize = 12,
		detectionSensitivity = 0.75,
		vaultSequenceLength = 3,
		vaultWindowSeconds = 2.2,
	},
	Normal = {
		guardCount = 6,
		heatRisePerSecond = 1.5,
		lootPoolSize = 16,
		detectionSensitivity = 1.0,
		vaultSequenceLength = 4,
		vaultWindowSeconds = 1.8,
	},
	Hard = {
		guardCount = 8,
		heatRisePerSecond = 2.25,
		lootPoolSize = 20,
		detectionSensitivity = 1.35,
		vaultSequenceLength = 5,
		vaultWindowSeconds = 1.5,
	},
	Insane = {
		guardCount = 10,
		heatRisePerSecond = 3.0,
		lootPoolSize = 24,
		detectionSensitivity = 1.7,
		vaultSequenceLength = 6,
		vaultWindowSeconds = 1.2,
	},
}

-- Carry limit per class, in weight units. Placeholder values.
-- Robber is the free default class. The other classes are planned for later milestones.
local CARRY_LIMITS: { [Types.ClassId]: number } = {
	Robber = 10,
	Hacker = 10,
	["Lock Picker"] = 10,
	Climber = 10,
	["Dress Artist"] = 10,
	Brute = 18,
	Runner = 8,
}

-- Daily login rewards. Placeholder values.
-- A missed day resets the streak. Streak cap is a tuning value.
local DAILY_REWARDS: Types.DailyRewardSettings = {
	baseAmount = 100,
	growthPerDay = 50,
	streakCapDays = 7,
}

-- Class prices. Placeholder values.
-- Robber is free and has no buffs. Robux prices stay 0 (not set) until the user gives them.
local CLASS_PRICES: { [Types.ClassId]: Types.Price } = {
	Robber = { money = 0, robux = 0 },
	Hacker = { money = 5000, robux = 0 },
	["Lock Picker"] = { money = 4000, robux = 0 },
	Climber = { money = 3500, robux = 0 },
	["Dress Artist"] = { money = 6000, robux = 0 },
	Brute = { money = 7500, robux = 0 },
	Runner = { money = 4500, robux = 0 },
}

-- Robux purchases. Convenience and cosmetics only. Robux never changes the payout.
-- ALL Robux prices and product IDs are placeholders set to 0 until the user gives real ones.
local ROBUX: Types.RobuxSettings = {
	instantRevivePriceRobux = 0,
	instantReviveProductId = 0,
}

local Config = {
	VERSION = "0.1.0",

	RUN = RUN,
	PAYOUT = PAYOUT,
	DIFFICULTY = DIFFICULTY,
	CARRY_LIMITS = CARRY_LIMITS,
	DAILY_REWARDS = DAILY_REWARDS,
	CLASS_PRICES = CLASS_PRICES,
	ROBUX = ROBUX,
}

return Config
