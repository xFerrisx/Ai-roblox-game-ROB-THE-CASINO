--[[
	tests/framework.luau

	Loaded by tests/run.mjs after the module sources and before the test cases.
	Builds a small Roblox shim:
	- Mock script tree, so modules can call require(script.Parent.SomeModule).
	- Fake DataStoreService with optional failures for retry tests.
	- Fake clock, wait function, and random number source.
]]

local baseGlobals = getfenv(1)

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in pairs(value) do
		result[key] = deepCopy(item)
	end
	return result
end

-- Mock instance tree for `script` and `script.Parent`.
local sourceInstances = {}

local function makeInstance(name, parent)
	local instance = {}
	instance.Name = name
	instance.Parent = parent
	instance._children = {}
	setmetatable(instance, {
		__index = function(self, key)
			return rawget(self, "_children")[key]
		end,
	})
	return instance
end

local rootInstance = makeInstance("Root", nil)
for path in pairs(SOURCES) do
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		table.insert(parts, part)
	end
	local parent = rootInstance
	for index = 1, #parts - 1 do
		local dirName = parts[index]
		local children = rawget(parent, "_children")
		if children[dirName] == nil then
			children[dirName] = makeInstance(dirName, parent)
		end
		parent = children[dirName]
	end
	local fileName = parts[#parts]
	local name = string.gsub(fileName, "%.luau$", "")
	local leaf = makeInstance(name, parent)
	leaf._sourcePath = path
	rawget(parent, "_children")[name] = leaf
	sourceInstances[path] = leaf
end

local loadedModules = {}
local harnessCount = 0
local function nextHarnessSeed()
	harnessCount += 1
	return harnessCount * 1000
end

local function loadModule(path)
	if loadedModules[path] ~= nil then
		return loadedModules[path]
	end
	local source = SOURCES[path]
	if source == nil then
		error("Unknown module: " .. tostring(path), 0)
	end
	local chunk, compileError = loadstring(source, "@" .. path)
	if chunk == nil then
		error("Compile error in " .. path .. ": " .. tostring(compileError), 0)
	end
	local env = setmetatable({}, { __index = baseGlobals })
	env.script = sourceInstances[path]
	env.require = function(target)
		if type(target) == "table" and target._sourcePath ~= nil then
			return loadModule(target._sourcePath)
		end
		if type(target) == "string" then
			return loadModule(target)
		end
		error("Unsupported require target", 2)
	end
	setfenv(chunk, env)
	local ok, result = pcall(chunk)
	if not ok then
		error("Error while loading " .. path .. ": " .. tostring(result), 0)
	end
	loadedModules[path] = result
	return result
end

local Config = loadModule("src/shared/Config.luau")
local Hideout = loadModule("src/shared/Hideout.luau")
local DailyRewards = loadModule("src/server/DailyRewards.luau")
local LobbyServiceModule = loadModule("src/server/LobbyService.luau")
local ProfileServiceModule = loadModule("src/server/ProfileService.luau")

-- Tiny test framework.

local passed = 0
local failed = 0

local function fail(message)
	error(message, 2)
end

local function assertTrue(value, message)
	if not value then
		fail("expected true: " .. tostring(message or ""))
	end
end

local function assertFalse(value, message)
	if value then
		fail("expected false: " .. tostring(message or ""))
	end
end

local function assertEqual(actual, expected, message)
	if actual ~= expected then
		fail(
			string.format(
				"%s: expected %s, got %s",
				tostring(message or "value"),
				tostring(expected),
				tostring(actual)
			)
		)
	end
end

local function assertContains(text, part, message)
	if type(text) ~= "string" or string.find(text, part, 1, true) == nil then
		fail(
			string.format(
				"%s: expected %s to contain %s",
				tostring(message or "text"),
				tostring(text),
				tostring(part)
			)
		)
	end
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. " :: " .. tostring(err))
	end
end

-- Fake DataStore with optional injected failures.

local function newFakeStore()
	local store = {
		data = {},
		failGet = 0,
		failSet = 0,
		failUpdate = 0,
		getCalls = 0,
		setCalls = 0,
		updateCalls = 0,
	}
	function store:GetAsync(key)
		self.getCalls += 1
		if self.failGet > 0 then
			self.failGet -= 1
			error("simulated GetAsync failure")
		end
		return deepCopy(self.data[key])
	end
	function store:SetAsync(key, value)
		self.setCalls += 1
		if self.failSet > 0 then
			self.failSet -= 1
			error("simulated SetAsync failure")
		end
		self.data[key] = deepCopy(value)
	end
	function store:UpdateAsync(key, transform)
		self.updateCalls += 1
		if self.failUpdate > 0 then
			self.failUpdate -= 1
			error("simulated UpdateAsync failure")
		end
		local updated = transform(deepCopy(self.data[key]))
		if updated == nil then
			-- Roblox cancels the write and returns nil.
			return nil
		end
		self.data[key] = deepCopy(updated)
		return deepCopy(updated)
	end
	return store
end

local function newFakeDataStoreService()
	local service = { stores = {} }
	function service:GetDataStore(name)
		local store = self.stores[name]
		if store == nil then
			store = newFakeStore()
			self.stores[name] = store
		end
		return store
	end
	return service
end

local function dayTimestamp(day)
	return day * 86400 + 3600
end

local function newProfileHarness(options)
	options = options or {}
	local dataStoreService = options.dataStoreService or newFakeDataStoreService()
	local clock = options.clock or { now = dayTimestamp(1000) }
	local waits = {}
	local logs = {}
	local randomState = nextHarnessSeed()
	local service = ProfileServiceModule.new({
		config = Config,
		dataStoreService = dataStoreService,
		now = function()
			return clock.now
		end,
		wait = function(seconds)
			table.insert(waits, seconds)
		end,
		random = function(min, max)
			randomState += 1
			return min + ((randomState * 37) % (max - min + 1))
		end,
		log = function(message)
			table.insert(logs, message)
		end,
	})
	return {
		dataStoreService = dataStoreService,
		clock = clock,
		waits = waits,
		logs = logs,
		service = service,
	}
end

local function profileStore(h)
	return h.dataStoreService:GetDataStore(Config.DATA.PROFILE_STORE_NAME)
end

local function lockStore(h)
	return h.dataStoreService:GetDataStore(Config.DATA.LOCK_STORE_NAME)
end

local function giveMoney(h, userId, amount)
	local profile = h.service:getProfile(userId)
	assertTrue(profile ~= nil, "profile must be loaded")
	profile.money = amount
	local saved, reason = h.service:saveProfile(userId)
	assertTrue(saved, "save setup money failed: " .. tostring(reason))
end

local function newLobby(options)
	options = options or {}
	return LobbyServiceModule.new({
		config = Config,
		now = options.now or function()
			return 1000
		end,
		random = options.random or math.random,
	})
end
