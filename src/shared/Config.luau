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

-- Profile persistence settings. Placeholder values for the prototype.
local DATA = {
	-- Profile schema version written by this code.
	-- Bump it and add a migration in ProfileSchema.luau when the profile shape changes.
	PROFILE_SCHEMA_VERSION = 2,

	-- DataStore names.
	PROFILE_STORE_NAME = "BankORobuxProfiles",
	LOCK_STORE_NAME = "BankORobuxProfileLocks",

	-- Session lock settings. A stale lock expires after TTL seconds.
	SESSION_LOCK_TTL_SECONDS = 120,
	SESSION_LOCK_WAIT_ATTEMPTS = 3,
	SESSION_LOCK_WAIT_SECONDS = 1.0,

	-- Retry and backoff for DataStore calls.
	RETRY_ATTEMPTS = 4,
	RETRY_BASE_DELAY_SECONDS = 0.5,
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

-- Lobby settings. Placeholder values for the prototype.
local LOBBY: Types.LobbySettings = {
	MIN_PLAYERS = RUN.MIN_PLAYERS,
	MAX_PLAYERS = RUN.MAX_PLAYERS,
	DEFAULT_MAX_PLAYERS = 4,
	DEFAULT_VISIBILITY = "Public",
	DEFAULT_DIFFICULTY = "Normal",
	DIFFICULTY_ORDER = { "Easy", "Normal", "Hard", "Insane" },
	-- Private lobby join codes are short. Ambiguous letters and digits are left out.
	JOIN_CODE_LENGTH = 5,
	JOIN_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789",
}

-- Class roster. Placeholder prices.
-- - Robber is the free default class and has no buffs.
-- - moneyPrice is the game money price. 0 means free.
-- - robuxPrice is a placeholder Robux price shown in the UI.
-- - robuxProductId is the Roblox developer product ID. ALL are 0 (not set), so no class
--   can be bought with Robux yet. Never fake a Robux purchase.
-- - suggested = true marks classes from the design's "Suggested additions" list.
--   They are placeholders for review. Keep or cut them later.
local CLASSES: { [Types.ClassId]: Types.ClassInfo } = {
	Robber = {
		displayName = "Robber",
		description = "Free starter class. No buffs.",
		moneyPrice = 0,
		robuxPrice = 0,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = false,
	},
	Hacker = {
		displayName = "Hacker",
		description = "Terminal hacks, camera and door control.",
		moneyPrice = 5000,
		robuxPrice = 99,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = false,
	},
	["Lock Picker"] = {
		displayName = "Lock Picker",
		description = "Faster door and safe bypass.",
		moneyPrice = 4000,
		robuxPrice = 79,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = false,
	},
	Climber = {
		displayName = "Climber",
		description = "Vertical routes, vents, and ledges.",
		moneyPrice = 3500,
		robuxPrice = 69,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = false,
	},
	["Dress Artist"] = {
		displayName = "Dress Artist",
		description = "Disguises and access to restricted areas.",
		moneyPrice = 6000,
		robuxPrice = 119,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = false,
	},
	Brute = {
		displayName = "Brute",
		description = "Bigger carry limit. Tougher when downed.",
		moneyPrice = 7500,
		robuxPrice = 149,
		robuxProductId = 0,
		carryLimit = 18,
		suggested = false,
	},
	Runner = {
		displayName = "Runner",
		description = "Higher speed. Quicker trips to the van.",
		moneyPrice = 4500,
		robuxPrice = 89,
		robuxProductId = 0,
		carryLimit = 8,
		suggested = false,
	},
	-- Suggested additions from the design. Ideas only, not confirmed.
	Spotter = {
		displayName = "Spotter",
		description = "Suggested: shows guard vision cones on a short cooldown.",
		moneyPrice = 8000,
		robuxPrice = 159,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = true,
	},
	Medic = {
		displayName = "Medic",
		description = "Suggested: faster teammate revives and a small free revive.",
		moneyPrice = 7000,
		robuxPrice = 139,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = true,
	},
	Demolition = {
		displayName = "Demolition",
		description = "Suggested: breaks walls and locks, but raises heat faster.",
		moneyPrice = 9000,
		robuxPrice = 179,
		robuxProductId = 0,
		carryLimit = 10,
		suggested = true,
	},
}

-- Display order for the class roster. Keep in sync with CLASSES above.
local CLASS_ORDER: { Types.ClassId } = {
	"Robber",
	"Hacker",
	"Lock Picker",
	"Climber",
	"Dress Artist",
	"Brute",
	"Runner",
	"Spotter",
	"Medic",
	"Demolition",
}

-- Daily login rewards. Placeholder values.
-- A missed day resets the streak. Streak cap is a tuning value.
local DAILY_REWARDS: Types.DailyRewardSettings = {
	baseAmount = 100,
	growthPerDay = 50,
	streakCapDays = 7,
}

-- Cosmetics shop. Robux only. Placeholder items and placeholder prices.
-- ALL product IDs are 0 (not set), so nothing is purchasable yet.
-- Cosmetics never change gameplay stats. Money never buys cosmetics.
local COSMETICS: Types.CosmeticsConfig = {
	CATEGORIES = { "Outfits", "Skins", "Van Decals" },
	ITEMS = {
		{
			id = "outfit_tuxedo",
			name = "Tuxedo",
			category = "Outfits",
			robuxPrice = 79,
			robuxProductId = 0,
		},
		{
			id = "outfit_getaway_driver",
			name = "Getaway Driver",
			category = "Outfits",
			robuxPrice = 79,
			robuxProductId = 0,
		},
		{
			id = "skin_gold_bar",
			name = "Gold Bar Wrap",
			category = "Skins",
			robuxPrice = 149,
			robuxProductId = 0,
		},
		{
			id = "skin_black_marble",
			name = "Black Marble Wrap",
			category = "Skins",
			robuxPrice = 149,
			robuxProductId = 0,
		},
		{
			id = "van_decal_alarm_stripes",
			name = "Alarm Stripes",
			category = "Van Decals",
			robuxPrice = 99,
			robuxProductId = 0,
		},
		{
			id = "van_decal_gold_trim",
			name = "Gold Trim",
			category = "Van Decals",
			robuxPrice = 99,
			robuxProductId = 0,
		},
	},
}

-- Physical hideout settings. Geometry and colors live in src/shared/Hideout.luau.
local HIDEOUT = {
	-- A character below this height is put back on the spawn instead of falling forever.
	-- Scripts cannot set FallenPartsDestroyHeight. Roblox's default (-500) is far below.
	FALL_RESET_HEIGHT = -20,
	-- How often the server checks each character for a fall.
	FALL_CHECK_SECONDS = 0.5,
	-- ProximityPrompt distance. Big enough to read and use on a phone.
	PROMPT_MAX_DISTANCE = 10,
	PROMPT_HOLD_SECONDS = 0,
	-- Walking farther than this from the station closes its screen.
	PROMPT_CLOSE_DISTANCE = 13,
	-- Build the underground tunnel (Hideout.TUNNEL) instead of the single room.
	USE_TUNNEL = true,
}

-- Run layout settings (Milestone 2). Room geometry and variants live in src/shared/RunLayout.luau.
local RUN_LAYOUT = {
	-- Seed is a whole number with up to this many digits. The server picks it per run.
	SEED_LENGTH = 8,
	-- A room or corridor is copied to Workspace when a player is within this distance of its edge.
	SIGHT_RADIUS = 28,
	-- Short loading moment before the player is moved to the casino entrance.
	LOADING_SECONDS = 1.2,
	-- How often the server checks for rooms to reveal.
	REVEAL_CHECK_SECONDS = 0.25,
	-- Wall and corridor sizes. All in studs. The floor top is at y = 0.
	WALL_HEIGHT = 14,
	WALL_THICKNESS = 1.5,
	DOOR_WIDTH = 10,
	DOOR_HEIGHT = 12,
	CORRIDOR_LENGTH = 6,
	FLOOR_THICKNESS = 2,
	-- Character root height above the outside pad when a player enters the run.
	SPAWN_HEIGHT = 4,
	OUTSIDE_PAD_WIDTH = 18,
	OUTSIDE_PAD_DEPTH = 10,
	-- Validation minimums. Doorways must be wide enough to walk through.
	MIN_DOOR_WIDTH = 8,
	MIN_DOOR_HEIGHT = 10,
	-- The vault wing must be at least this many rooms deep from the entrance.
	MIN_VAULT_DEPTH = 4,
	-- Space in front of each doorway kept clear of props.
	PROP_DOOR_CLEARANCE = 6,
	-- Van size on the loading dock.
	VAN_WIDTH = 5,
	VAN_HEIGHT = 4,
	VAN_DEPTH = 10,
	VAN_MARGIN = 3,
	-- At most one real-time lamp per room. Keep this low for mid-range phones.
	MAX_REALTIME_LIGHTS = 6,
	-- Run maps are built far from the hideout so they never overlap.
	ORIGIN_X = 1000,
	ORIGIN_Z = 0,
	RUN_SPACING = 600,
	-- How many times layout generation retries if validation fails.
	GENERATE_ATTEMPTS = 8,
}

-- Robux purchases. Convenience and cosmetics only. Robux never changes the payout.
-- ALL Robux prices and product IDs are placeholders set to 0 until the user gives real ones.
local ROBUX: Types.RobuxSettings = {
	instantRevivePriceRobux = 0,
	instantReviveProductId = 0,
}

local Config = {
	VERSION = "0.4.0",

	RUN = RUN,
	DATA = DATA,
	PAYOUT = PAYOUT,
	DIFFICULTY = DIFFICULTY,
	LOBBY = LOBBY,
	CLASSES = CLASSES,
	CLASS_ORDER = CLASS_ORDER,
	DAILY_REWARDS = DAILY_REWARDS,
	COSMETICS = COSMETICS,
	HIDEOUT = HIDEOUT,
	RUN_LAYOUT = RUN_LAYOUT,
	ROBUX = ROBUX,
}

return Config
