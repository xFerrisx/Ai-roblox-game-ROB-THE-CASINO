--!strict
--[[
	ProfileSchema.luau

	Pure profile schema helpers: defaults, validation, and migrations.
	No Roblox APIs are used here, so this module can be unit tested headlessly.

	Schema history:
	- v1: legacy saves. Fields: money, ownedClasses, selectedClass, dailyStreak, lastClaimDay.
	  A save with no schemaVersion field is treated as v1.
	- v2: adds ownedCosmetics.
	- A save with a schemaVersion newer than Config.DATA.PROFILE_SCHEMA_VERSION is refused.
	  The server never writes to it, so a newer save is never wiped.
]]

local ProfileSchema = {}

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in pairs(value) do
		result[key] = copy(item)
	end
	return result
end

ProfileSchema.copy = copy

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function integerOr(value: any, fallback: number): number
	if not isFiniteNumber(value) then
		return fallback
	end
	return math.floor(value)
end

local function normalizeBooleans(raw: any): { [string]: boolean }
	local result: { [string]: boolean } = {}
	if type(raw) == "table" then
		for key, value in pairs(raw) do
			if type(key) == "string" and value == true then
				result[key] = true
			end
		end
	end
	return result
end

function ProfileSchema.newProfile(config: any): any
	return {
		schemaVersion = config.DATA.PROFILE_SCHEMA_VERSION,
		money = 0,
		ownedClasses = { Robber = true },
		selectedClass = "Robber",
		dailyStreak = 0,
		lastClaimDay = 0,
		ownedCosmetics = {},
	}
end

-- Returns the migrated profile, or nil and a reason code.
-- Reason codes: "schema_too_new" (never overwrite), "invalid_save" (not a table or bad version).
function ProfileSchema.migrate(raw: any, config: any): (any, string?)
	if raw == nil then
		return ProfileSchema.newProfile(config), nil
	end
	if type(raw) ~= "table" then
		return nil, "invalid_save"
	end

	local currentVersion = config.DATA.PROFILE_SCHEMA_VERSION
	local storedVersion = raw.schemaVersion
	if storedVersion == nil then
		-- Legacy saves had no schemaVersion field.
		storedVersion = 1
	elseif not isFiniteNumber(storedVersion) or storedVersion < 0 then
		return nil, "invalid_save"
	else
		storedVersion = math.floor(storedVersion)
	end
	if storedVersion > currentVersion then
		return nil, "schema_too_new"
	end

	local profile = copy(raw)

	-- Money: a non-negative finite number.
	local money = 0
	if isFiniteNumber(profile.money) and profile.money > 0 then
		money = profile.money
	end
	profile.money = money

	-- Owned classes: only known class IDs count. Robber is always owned.
	local ownedClasses = normalizeBooleans(profile.ownedClasses)
	for classId in pairs(ownedClasses) do
		if config.CLASSES[classId] == nil then
			ownedClasses[classId] = nil
		end
	end
	ownedClasses.Robber = true
	profile.ownedClasses = ownedClasses

	-- Selected class: must be a known class the player owns. Otherwise Robber.
	local selectedClass = profile.selectedClass
	if
		type(selectedClass) ~= "string"
		or config.CLASSES[selectedClass] == nil
		or ownedClasses[selectedClass] ~= true
	then
		selectedClass = "Robber"
	end
	profile.selectedClass = selectedClass

	-- Daily reward state.
	local streakCap = config.DAILY_REWARDS.streakCapDays
	local streak = integerOr(profile.dailyStreak, 0)
	if streak < 0 then
		streak = 0
	end
	if streak > streakCap then
		streak = streakCap
	end
	profile.dailyStreak = streak
	local lastClaimDay = integerOr(profile.lastClaimDay, 0)
	if lastClaimDay < 0 then
		lastClaimDay = 0
	end
	profile.lastClaimDay = lastClaimDay

	-- Migration v1 -> v2: add ownedCosmetics. Only known cosmetic item IDs count.
	local validItems: { [string]: boolean } = {}
	for _, item in ipairs(config.COSMETICS.ITEMS) do
		validItems[item.id] = true
	end
	local ownedCosmetics = normalizeBooleans(profile.ownedCosmetics)
	for itemId in pairs(ownedCosmetics) do
		if validItems[itemId] ~= true then
			ownedCosmetics[itemId] = nil
		end
	end
	profile.ownedCosmetics = ownedCosmetics

	profile.schemaVersion = currentVersion
	return profile, nil
end

return ProfileSchema
