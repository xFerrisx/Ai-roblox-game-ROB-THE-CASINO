--!strict
--[[
	ProfileService.luau

	Server-side profile persistence for Bank-o-Robux.

	- One cached profile per online player.
	- DataStore reads and writes with retry and exponential backoff.
	- Session locking: a profile has one active session at a time. A lock expires after
	  Config.DATA.SESSION_LOCK_TTL_SECONDS so a crashed server cannot block a save forever.
	- Schema versioning: old saves are migrated. A save made by a newer schema version is
	  never overwritten.
	- Money, class, cosmetic, and daily reward changes happen here on the server and are
	  saved at once. Failed saves roll back the change in memory.

	All dependencies are passed in options, so this module can be tested headlessly with
	a fake DataStore, clock, and wait function.
]]

local ClassShop = require(script.Parent.ClassShop)
local CosmeticShop = require(script.Parent.CosmeticShop)
local DailyRewards = require(script.Parent.DailyRewards)
local ProfileSchema = require(script.Parent.ProfileSchema)

local ProfileService = {}
ProfileService.__index = ProfileService

local function profileKey(userId: number): string
	return "profile_" .. tostring(userId)
end

local function lockKey(userId: number): string
	return "lock_" .. tostring(userId)
end

-- Small in-memory store with the same GetAsync/UpdateAsync shape as a DataStore.
-- Used only for Studio Play in an unpublished place, where DataStore is not available.
local function newMemoryStore(): any
	local data: { [string]: any } = {}
	local store: any = {}
	function store:GetAsync(key: string): any
		return data[key]
	end
	function store:UpdateAsync(key: string, transform: (any) -> any): any
		local current = data[key]
		local updated = transform(current)
		if updated == nil then
			return nil
		end
		data[key] = updated
		return updated
	end
	return store
end

-- An unpublished Studio place (GameId 0) cannot use DataStore. The caller decides
-- this before any DataStore call, because GetDataStore throws there and a debugger
-- can stop on the error even when it is inside pcall.
function ProfileService.useMemoryOnly(isStudio: boolean, gameId: number): boolean
	return isStudio and gameId == 0
end

function ProfileService.new(options: any): any
	local profileStore: any = nil
	local lockStore: any = nil
	local storeError: string? = nil
	if options.memoryOnly then
		profileStore = newMemoryStore()
		lockStore = newMemoryStore()
	elseif options.dataStoreAvailable == false or options.dataStoreService == nil then
		storeError = "DataStore is not available."
	else
		-- Called only when DataStore is allowed (published place or live server).
		profileStore = options.dataStoreService:GetDataStore(options.config.DATA.PROFILE_STORE_NAME)
		lockStore = options.dataStoreService:GetDataStore(options.config.DATA.LOCK_STORE_NAME)
	end
	local self = setmetatable({
		_config = options.config,
		_profileStore = profileStore,
		_lockStore = lockStore,
		_storeError = storeError,
		_now = options.now or os.time,
		_wait = options.wait or function(_seconds: number) end,
		_random = options.random or math.random,
		_log = options.log or function(_message: string) end,
		_sessions = {},
	}, ProfileService)
	return self
end

-- Runs fn with retries and exponential backoff. Returns true and the result, or false and the error.
function ProfileService._withRetry(self: any, label: string, fn: () -> any): (boolean, any)
	local settings = self._config.DATA
	local attempt = 0
	local lastError: any = nil
	while attempt < settings.RETRY_ATTEMPTS do
		attempt += 1
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < settings.RETRY_ATTEMPTS then
			local delay = settings.RETRY_BASE_DELAY_SECONDS * (2 ^ (attempt - 1))
			self._log(
				string.format(
					"[ProfileService] %s failed on attempt %d: %s",
					label,
					attempt,
					tostring(result)
				)
			)
			self._wait(delay)
		end
	end
	return false, lastError
end

function ProfileService._newToken(self: any, userId: number): string
	return string.format("%d-%d-%d", userId, self._now(), self._random(1000000, 999999999))
end

-- Takes the session lock for userId. Returns true, or false and a reason.
function ProfileService._acquireLock(self: any, userId: number, token: string): (boolean, string?)
	local settings = self._config.DATA
	local attempts = settings.SESSION_LOCK_WAIT_ATTEMPTS
	for lockAttempt = 1, attempts do
		local ok, acquired = self:_withRetry("acquireLock", function()
			return self._lockStore:UpdateAsync(lockKey(userId), function(current: any)
				local now = self._now()
				local lockFree = current == nil
					or current.token == token
					or type(current.expiresAt) ~= "number"
					or current.expiresAt <= now
				if lockFree then
					return {
						token = token,
						expiresAt = now + settings.SESSION_LOCK_TTL_SECONDS,
						userId = userId,
					}
				end
				return current
			end)
		end)
		if not ok then
			return false, "datastore_error"
		end
		if type(acquired) == "table" and acquired.token == token then
			return true, nil
		end
		if lockAttempt < attempts then
			self._wait(settings.SESSION_LOCK_WAIT_SECONDS * lockAttempt)
		end
	end
	return false, "session_locked"
end

function ProfileService._releaseLock(self: any, userId: number, token: string): boolean
	local ok = self:_withRetry("releaseLock", function()
		return self._lockStore:UpdateAsync(lockKey(userId), function(current: any)
			if type(current) == "table" and current.token ~= token then
				return current
			end
			return { token = "", expiresAt = 0, userId = userId }
		end)
	end)
	return ok
end

-- Loads a profile and holds its session lock. Returns the profile, or nil and a reason.
-- Reason codes: "session_locked", "datastore_error", "schema_too_new", "invalid_save".
function ProfileService.loadProfile(self: any, userId: number): (any, string?)
	local existing = self._sessions[userId]
	if existing ~= nil then
		return existing.profile, nil
	end
	if self._profileStore == nil or self._lockStore == nil then
		return nil, "datastore_unavailable"
	end

	local token = self:_newToken(userId)
	local acquired, lockReason = self:_acquireLock(userId, token)
	if not acquired then
		return nil, lockReason
	end

	local ok, raw = self:_withRetry("loadProfile", function()
		return self._profileStore:GetAsync(profileKey(userId))
	end)
	if not ok then
		self:_releaseLock(userId, token)
		return nil, "datastore_error"
	end

	local profile, migrateReason = ProfileSchema.migrate(raw, self._config)
	if profile == nil then
		self:_releaseLock(userId, token)
		return nil, migrateReason
	end

	self._sessions[userId] = { profile = profile, token = token, readOnly = false }

	-- Persist a migrated old save at once. A save with the current version is left alone.
	if raw ~= nil then
		local storedVersion = if type(raw) == "table" then (raw.schemaVersion or 1) else nil
		if storedVersion ~= profile.schemaVersion then
			local saved, saveReason = self:saveProfile(userId)
			if not saved then
				self._log(
					string.format(
						"[ProfileService] could not save migrated profile for user %d: %s",
						userId,
						tostring(saveReason)
					)
				)
			end
		end
	end

	return profile, nil
end

-- Saves the cached profile. Never overwrites a save made by a newer schema version.
function ProfileService.saveProfile(self: any, userId: number): (boolean, string?)
	local session = self._sessions[userId]
	if session == nil then
		return false, "not_loaded"
	end
	if self._profileStore == nil then
		return false, "datastore_unavailable"
	end
	if session.readOnly then
		return false, "schema_too_new"
	end
	local currentVersion = self._config.DATA.PROFILE_SCHEMA_VERSION
	local ok, result = self:_withRetry("saveProfile", function()
		return self._profileStore:UpdateAsync(profileKey(userId), function(current: any)
			if
				type(current) == "table"
				and type(current.schemaVersion) == "number"
				and current.schemaVersion > currentVersion
			then
				-- Cancel the write. A newer version owns this save.
				return nil
			end
			return ProfileSchema.copy(session.profile)
		end)
	end)
	if not ok then
		return false, "datastore_error"
	end
	if result == nil then
		session.readOnly = true
		return false, "schema_too_new"
	end
	return true, nil
end

-- Saves the profile, releases its session lock, and drops it from the cache.
function ProfileService.releaseProfile(self: any, userId: number): (boolean, string?)
	local session = self._sessions[userId]
	if session == nil then
		return true, nil
	end
	local saved = true
	local saveReason: string? = nil
	if session.readOnly then
		saved = false
		saveReason = "schema_too_new"
	else
		saved, saveReason = self:saveProfile(userId)
	end
	self:_releaseLock(userId, session.token)
	self._sessions[userId] = nil
	return saved, saveReason
end

function ProfileService.getProfile(self: any, userId: number): any
	local session = self._sessions[userId]
	if session == nil then
		return nil
	end
	return session.profile
end

function ProfileService.isLoaded(self: any, userId: number): boolean
	return self._sessions[userId] ~= nil
end

-- Applies a change to the cached profile and saves it. Rolls back if no save happens.
function ProfileService._commit(self: any, userId: number, mutate: (any) -> any): any
	local session = self._sessions[userId]
	if session == nil then
		return {
			ok = false,
			reason = "profile_not_loaded",
			message = "Your profile is still loading. Try again.",
		}
	end
	local before = ProfileSchema.copy(session.profile)
	local result = mutate(session.profile)
	if not result.ok then
		return result
	end
	local saved, saveReason = self:saveProfile(userId)
	if not saved then
		session.profile = before
		local message = "Could not save your profile. Try again."
		if saveReason == "schema_too_new" then
			message =
				"Your save data is from a newer game version. Changes are locked to protect it."
		end
		return {
			ok = false,
			reason = saveReason or "save_failed",
			message = message,
		}
	end
	return result
end

function ProfileService.claimDaily(self: any, userId: number, nowTimestamp: number?): any
	return self:_commit(userId, function(profile: any)
		return DailyRewards.claim(profile, nowTimestamp or self._now(), self._config.DAILY_REWARDS)
	end)
end

function ProfileService.buyClassWithMoney(self: any, userId: number, classId: any): any
	return self:_commit(userId, function(profile: any)
		return ClassShop.purchaseWithMoney(profile, classId, self._config)
	end)
end

-- Robux purchases are refused while product IDs are 0. No profile change and no save.
function ProfileService.buyClassWithRobux(self: any, userId: number, classId: any): any
	local session = self._sessions[userId]
	if session == nil then
		return {
			ok = false,
			reason = "profile_not_loaded",
			message = "Your profile is still loading. Try again.",
		}
	end
	return ClassShop.purchaseWithRobux(session.profile, classId, self._config)
end

function ProfileService.selectClass(self: any, userId: number, classId: any, inLobby: boolean): any
	return self:_commit(userId, function(profile: any)
		return ClassShop.selectClass(profile, classId, self._config, inLobby)
	end)
end

function ProfileService.buyCosmeticWithRobux(self: any, userId: number, itemId: any): any
	local session = self._sessions[userId]
	if session == nil then
		return {
			ok = false,
			reason = "profile_not_loaded",
			message = "Your profile is still loading. Try again.",
		}
	end
	return CosmeticShop.purchaseWithRobux(session.profile, itemId, self._config)
end

function ProfileService.buyCosmeticWithMoney(self: any, userId: number, itemId: any): any
	local session = self._sessions[userId]
	if session == nil then
		return {
			ok = false,
			reason = "profile_not_loaded",
			message = "Your profile is still loading. Try again.",
		}
	end
	return CosmeticShop.purchaseWithMoney(session.profile, itemId, self._config)
end

function ProfileService.getDailyStatus(self: any, userId: number, nowTimestamp: number?): any
	local session = self._sessions[userId]
	if session == nil then
		return nil
	end
	return DailyRewards.getStatus(
		session.profile,
		nowTimestamp or self._now(),
		self._config.DAILY_REWARDS
	)
end

return ProfileService
