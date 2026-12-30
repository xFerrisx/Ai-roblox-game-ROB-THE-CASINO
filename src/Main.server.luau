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

local ServerModules = script.Parent:WaitForChild("Server")
local ProfileService = require(ServerModules:WaitForChild("ProfileService"))
local LobbyService = require(ServerModules:WaitForChild("LobbyService"))
local World = require(ServerModules:WaitForChild("World"))

local LOG_PREFIX = "[Bank-o-Robux]"

local function log(message: string)
	print(LOG_PREFIX .. " " .. message)
end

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

-- Profile saves. An unpublished Studio place cannot use DataStore: GetDataStore throws
-- "You must publish this place to the web to access DataStore." In Studio only, use
-- temporary in-memory saves so the hideout and UI still work. Published games always
-- use the real DataStore.
local dataStoreService = game:GetService("DataStoreService")
local profileOptions: any = {
	config = Config,
	dataStoreService = dataStoreService,
	now = os.time,
	wait = task.wait,
	random = math.random,
	log = log,
}
if RunService:IsStudio() then
	local canUseDataStore = pcall(function()
		dataStoreService:GetDataStore(Config.DATA.PROFILE_STORE_NAME)
	end)
	if not canUseDataStore then
		profileOptions.memoryOnly = true
		log(
			"DataStore is not available in this unpublished Studio place. Using temporary in-memory saves."
		)
	end
end
local profileService = ProfileService.new(profileOptions)

local lobbyService = LobbyService.new({
	config = Config,
	now = os.time,
	random = math.random,
})

-- Maps a player's UserId to the Player object, for state pushes.
local playersById: { [number]: Player } = {}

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
	return {
		money = profile.money,
		ownedClasses = table.clone(profile.ownedClasses),
		selectedClass = profile.selectedClass,
		ownedCosmetics = table.clone(profile.ownedCosmetics),
		daily = dailyStatusFor(userId),
		publicLobbies = lobbyService.listPublicLobbies(),
		lobby = lobbyService.getSnapshotForPlayer(userId),
		serverTime = os.time(),
	}
end

local function pushStateTo(player: Player)
	local state = buildState(player)
	if state ~= nil then
		stateEvent:FireClient(player, state)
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

-- Fall safety: put a character back on the spawn pad if it falls below the map.
local function guardCharacter(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil then
		return
	end
	task.spawn(function()
		while player.Parent ~= nil and character.Parent ~= nil do
			if World.isFallen(character) then
				World.resetCharacter(character)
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
	end)
	if player.Character ~= nil then
		task.spawn(guardCharacter, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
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

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		playersById[player.UserId] = nil
		lobbyService.leaveLobby(player.UserId)
		profileService:releaseProfile(player.UserId)
	end
end)

log("server v" .. Config.VERSION .. " loaded")
