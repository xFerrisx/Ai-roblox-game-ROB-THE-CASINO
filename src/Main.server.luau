--!strict
--[[
	Main.server.luau

	Server entry point for Bank-o-Robux (Milestone 1: lobby foundation).

	- Creates the remote objects from Net.luau.
	- Loads and saves profiles through ProfileService (server-authoritative money).
	- Owns lobbies through LobbyService (in memory for now).
	- Handles client requests, checks player state, and sends state back to clients.
	Clients never change money, classes, or lobbies directly. They only send requests.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local RunLayout = require(Shared:WaitForChild("RunLayout"))

local ServerModules = script.Parent:WaitForChild("Server")
local ProfileService = require(ServerModules:WaitForChild("ProfileService"))
local LobbyService = require(ServerModules:WaitForChild("LobbyService"))
local World = require(ServerModules:WaitForChild("World"))
local RunServiceModule = require(ServerModules:WaitForChild("RunService"))
local RunWorld = require(ServerModules:WaitForChild("RunWorld"))

local LOG_PREFIX = "[Bank-o-Robux]"

local function log(message: string)
	print(LOG_PREFIX .. " " .. message)
end

-- Use the modern text chat service. Roblox's legacy chat CoreScript (ChatScript.ChatMain)
-- looks up the "PlayerBlockedEvent" core script and errors in Studio 0.751 before any
-- place code runs. With ChatVersion set to TextChatService, the legacy chat script is
-- not loaded. This property can be set by a server Script, before any player joins.
local TextChatService = game:GetService("TextChatService")
TextChatService.ChatVersion = Enum.ChatVersion.TextChatService

-- Build the physical hideout (floor, walls, spawn, stations) first, before any service.
-- Then the map exists even if a service fails to start.
World.build()

-- Remote objects

local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "BankORobuxNet"
remotesFolder.Parent = ReplicatedStorage

local requestFunction = Instance.new("RemoteFunction")
requestFunction.Name = Net.REQUEST_FUNCTION_NAME
requestFunction.Parent = remotesFolder

local stateEvent = Instance.new("RemoteEvent")
stateEvent.Name = Net.STATE_EVENT_NAME
stateEvent.Parent = remotesFolder

-- Services

-- Profile saves. An unpublished Studio place (GameId 0) cannot use DataStore:
-- GetDataStore throws "You must publish this place to the web to access DataStore."
-- A debugger can stop on that error even when it is caught, so decide first and
-- never call GetDataStore there. Use temporary in-memory saves instead.
-- Published places and live servers use the real DataStore.
local dataStoreService = game:GetService("DataStoreService")
local profileOptions: any = {
	config = Config,
	dataStoreService = dataStoreService,
	now = os.time,
	wait = task.wait,
	random = math.random,
	log = log,
}
if ProfileService.useMemoryOnly(RunService:IsStudio(), game.GameId) then
	profileOptions.memoryOnly = true
	profileOptions.dataStoreAvailable = false
	log(
		"DataStore is not available in this unpublished Studio place. Using temporary in-memory saves."
	)
else
	profileOptions.dataStoreAvailable = true
end
local profileService = ProfileService.new(profileOptions)

local lobbyService = LobbyService.new({
	config = Config,
	now = os.time,
	random = math.random,
})

-- Maps a player's UserId to the Player object, for state pushes.
local playersById: { [number]: Player } = {}

-- Moves a player's character to a destination: a run spawn {x, y, z} or {hideout = true}.
local function teleportTo(player: Player, destination: any)
	if destination == nil then
		return
	end
	local character = player.Character
	if character == nil then
		return
	end
	local target = nil
	if destination.hideout == true then
		target = World.getSpawnCFrame()
	else
		target = CFrame.new(destination.x, destination.y, destination.z)
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	character:PivotTo(target)
end

-- Runs: server-owned layout per run, shared by a lobby crew or a solo player.
-- The full map lives in ServerStorage. Clients only get active and phase.
local runService = RunServiceModule.new({
	config = Config,
	layoutModule = RunLayout,
	lobbyService = lobbyService,
	random = math.random,
	now = os.time,
	buildWorld = function(runId: string, layout: any, origin: any)
		return RunWorld.build(runId, layout, origin, Config, RunLayout)
	end,
	clearWorld = function(runId: string)
		RunWorld.clear(runId)
	end,
	revealWorld = function(runId: string, positions: { any })
		RunWorld.reveal(runId, positions, Config, RunLayout)
	end,
	teleport = function(userId: number, destination: any)
		local target = playersById[userId]
		if target ~= nil then
			teleportTo(target, destination)
		end
	end,
	getPlayerPosition = function(userId: number): any
		local target = playersById[userId]
		if target == nil then
			return nil
		end
		local character = target.Character
		if character == nil then
			return nil
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") then
			return { x = root.Position.X, z = root.Position.Z }
		end
		return nil
	end,
	log = log,
})

local function dailyStatusFor(userId: number): any
	local session = profileService:getProfile(userId)
	if session == nil then
		return nil
	end
	return profileService:getDailyStatus(userId, os.time())
end

-- Builds the state a client may see. No secrets: private join codes go only to members.
local function buildState(player: Player): any
	local userId = player.UserId
	local profile = profileService:getProfile(userId)
	if profile == nil then
		return nil
	end
	local run = runService:getRunForPlayer(userId)
	local runState = nil
	if run ~= nil then
		-- Only active and phase go to the client. The layout stays on the server.
		runState = { active = true, phase = run.phase }
	end
	return {
		money = profile.money,
		ownedClasses = table.clone(profile.ownedClasses),
		selectedClass = profile.selectedClass,
		ownedCosmetics = table.clone(profile.ownedCosmetics),
		daily = dailyStatusFor(userId),
		publicLobbies = lobbyService.listPublicLobbies(),
		lobby = lobbyService.getSnapshotForPlayer(userId),
		run = runState,
		serverTime = os.time(),
	}
end

local function pushStateTo(player: Player)
	local state = buildState(player)
	if state ~= nil then
		stateEvent:FireClient(player, state)
	end
end

local function pushStateToId(userId: any)
	local target = playersById[userId]
	if target ~= nil then
		pushStateTo(target)
	end
end

-- Lobby changes can affect every player (public list, member lists). Push to all online players.
local function pushStateToAll()
	for _, player in pairs(playersById) do
		pushStateTo(player)
	end
end

local function pushLobbyMembers(lobbyId: any)
	if lobbyId == nil then
		return
	end
	for _, memberId in ipairs(lobbyService.getLobbyMemberIds(lobbyId)) do
		local member = playersById[memberId]
		if member ~= nil then
			pushStateTo(member)
		end
	end
end

-- Request handlers. Each returns a result table with ok, message, and optional fields.

local function requireProfile(player: Player): (any, any)
	local profile = profileService:getProfile(player.UserId)
	if profile == nil then
		return nil,
			{
				ok = false,
				reason = "profile_not_loaded",
				message = "Your profile is still loading. Try again in a moment.",
			}
	end
	return profile, nil
end

local function handleLobbyRequest(player: Player, action: string, payload: any): any
	local userId = player.UserId
	local name = player.Name
	if action == Net.ACTIONS.CREATE_LOBBY then
		return lobbyService.createLobby(userId, {
			maxPlayers = payload.maxPlayers,
			visibility = payload.visibility,
			difficulty = payload.difficulty,
			name = name,
		})
	elseif action == Net.ACTIONS.JOIN_LOBBY then
		return lobbyService.joinLobby(userId, payload.lobbyId, payload.code, name)
	elseif action == Net.ACTIONS.JOIN_BY_CODE then
		return lobbyService.joinByCode(userId, payload.code, name)
	end
	return lobbyService.leaveLobby(userId)
end

local function handleRequest(player: Player, action: any, payload: any): any
	if type(action) ~= "string" then
		return { ok = false, reason = "invalid_action", message = "Invalid request." }
	end
	if type(payload) ~= "table" then
		payload = {}
	end

	-- Lobby requests do not need a loaded profile, but the player must be real.
	if
		action == Net.ACTIONS.CREATE_LOBBY
		or action == Net.ACTIONS.JOIN_LOBBY
		or action == Net.ACTIONS.JOIN_BY_CODE
		or action == Net.ACTIONS.LEAVE_LOBBY
	then
		local lobbyResult = handleLobbyRequest(player, action, payload)
		pushStateToAll()
		return lobbyResult
	end

	local userId = player.UserId
	local profile, profileError = requireProfile(player)
	if profile == nil then
		return profileError
	end

	if action == Net.ACTIONS.GET_STATE then
		return { ok = true, state = buildState(player) }
	elseif action == Net.ACTIONS.CLAIM_DAILY then
		-- The server clock owns the day. A client cannot pass a timestamp.
		local result = profileService:claimDaily(userId, os.time())
		if result.ok then
			pushStateTo(player)
		end
		return result
	elseif action == Net.ACTIONS.BUY_CLASS_MONEY then
		local result = profileService:buyClassWithMoney(userId, payload.classId)
		if result.ok then
			pushStateTo(player)
		end
		return result
	elseif action == Net.ACTIONS.BUY_CLASS_ROBUX then
		-- Always refused while product IDs are 0. No profile change and no save.
		return profileService:buyClassWithRobux(userId, payload.classId)
	elseif action == Net.ACTIONS.SELECT_CLASS then
		local inLobby = lobbyService.getPlayerLobbyId(userId) ~= nil
		local result = profileService:selectClass(userId, payload.classId, inLobby)
		if result.ok then
			pushStateTo(player)
			pushLobbyMembers(lobbyService.getPlayerLobbyId(userId))
		end
		return result
	elseif action == Net.ACTIONS.BUY_COSMETIC_ROBUX then
		return profileService:buyCosmeticWithRobux(userId, payload.itemId)
	elseif action == Net.ACTIONS.BUY_COSMETIC_MONEY then
		-- Cosmetics are Robux only. Always refused. Money never buys cosmetics.
		return profileService:buyCosmeticWithMoney(userId, payload.itemId)
	elseif action == Net.ACTIONS.START_RUN then
		local result = runService:startRun(userId)
		if not result.ok then
			return { ok = false, reason = result.reason, message = result.message }
		end
		local runId = result.runId
		for _, memberId in ipairs(result.members) do
			pushStateToId(memberId)
		end
		-- Short loading moment, then move every crew member to the entrance spawn.
		task.delay(Config.RUN_LAYOUT.LOADING_SECONDS, function()
			local run = runService:getRun(runId)
			if run == nil then
				return
			end
			runService:setPhase(runId, "playing")
			for _, memberId in ipairs(runService:getRunMembers(runId)) do
				local member = playersById[memberId]
				if member ~= nil then
					teleportTo(member, runService:getSpawnForPlayer(memberId))
				end
				pushStateToId(memberId)
			end
		end)
		-- Do not return the layout. The client gets it through state only.
		return { ok = true, message = result.message }
	elseif action == Net.ACTIONS.LEAVE_RUN then
		local result = runService:leaveRun(userId, true)
		pushStateTo(player)
		return { ok = result.ok, reason = result.reason, message = result.message }
	end

	return { ok = false, reason = "unknown_action", message = "Unknown request." }
end

requestFunction.OnServerInvoke = function(player: Player, action: any, payload: any): any
	local ok, result = pcall(handleRequest, player, action, payload)
	if not ok then
		log(string.format("request error from %s: %s", player.Name, tostring(result)))
		return { ok = false, reason = "server_error", message = "Something went wrong. Try again." }
	end
	if type(result) ~= "table" then
		return { ok = false, reason = "server_error", message = "Something went wrong. Try again." }
	end
	return result
end

-- Player lifecycle

-- Fall safety: put a character back on the right spawn (run entrance or hideout)
-- if it falls below the map.
local function guardCharacter(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil then
		return
	end
	task.spawn(function()
		while player.Parent ~= nil and character.Parent ~= nil do
			if World.isFallen(character) then
				local runSpawn = runService:getSpawnForPlayer(player.UserId)
				if runSpawn ~= nil then
					teleportTo(player, runSpawn)
				else
					World.resetCharacter(character)
				end
			end
			task.wait(Config.HIDEOUT.FALL_CHECK_SECONDS)
		end
	end)
end

local function onPlayerAdded(player: Player)
	playersById[player.UserId] = player
	local profile, reason = profileService:loadProfile(player.UserId)
	if profile == nil then
		log(
			string.format(
				"could not load profile for %s (%d): %s",
				player.Name,
				player.UserId,
				tostring(reason)
			)
		)
		local kickMessage = "Could not load your save data. Rejoin in a moment."
		if reason == "session_locked" then
			kickMessage = "Your save is open in another server. Wait a moment and rejoin."
		elseif reason == "schema_too_new" then
			kickMessage = "Your save is from a newer version of the game. Update and rejoin."
		end
		playersById[player.UserId] = nil
		player:Kick(kickMessage)
		return
	end
	log(string.format("loaded profile for %s (%d): $%d", player.Name, player.UserId, profile.money))
	pushStateTo(player)
	pushStateToAll()
	player.CharacterAdded:Connect(function(character: Model)
		guardCharacter(player, character)
		-- A respawn during a run lands back at the casino entrance.
		if runService:isInRun(player.UserId) then
			task.defer(function()
				local runSpawn = runService:getSpawnForPlayer(player.UserId)
				if runSpawn ~= nil and player.Character ~= nil then
					teleportTo(player, runSpawn)
				end
			end)
		end
	end)
	if player.Character ~= nil then
		task.spawn(guardCharacter, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	runService:handlePlayerRemoving(player.UserId)
	playersById[player.UserId] = nil
	local leaveResult = lobbyService.leaveLobby(player.UserId)
	if leaveResult.ok then
		pushStateToAll()
	end
	local saved, reason = profileService:releaseProfile(player.UserId)
	if not saved then
		log(
			string.format(
				"could not save profile for %s (%d): %s",
				player.Name,
				player.UserId,
				tostring(reason)
			)
		)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Reveal only nearby rooms to clients. Far rooms stay in ServerStorage.
task.spawn(function()
	while true do
		task.wait(Config.RUN_LAYOUT.REVEAL_CHECK_SECONDS)
		local ok, err = pcall(function()
			runService:updateReveal()
		end)
		if not ok then
			log("reveal error: " .. tostring(err))
		end
	end
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		runService:handlePlayerRemoving(player.UserId)
		playersById[player.UserId] = nil
		lobbyService.leaveLobby(player.UserId)
		profileService:releaseProfile(player.UserId)
	end
	RunWorld.clearAll()
end)

log("server v" .. Config.VERSION .. " loaded")
