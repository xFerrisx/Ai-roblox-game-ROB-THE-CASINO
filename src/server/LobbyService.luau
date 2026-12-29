--!strict
--[[
	LobbyService.luau

	In-memory lobby list for Bank-o-Robux. No Roblox APIs here, so it can be tested headlessly.
	The server owns every lobby. Clients send requests, and this module enforces the rules.

	Rules (DESIGN.md sections 4.1 to 4.3):
	- One player is in one lobby at a time.
	- The host sets max players (1 to 5), visibility (Public or Private), and difficulty.
	- Difficulty is locked when the lobby is created. Joiners cannot change it.
	- Private lobbies get a short join code and are not shown in the public browser.
	- A join into a full lobby or a private lobby without the right code is refused.
	- When the host leaves, the next member in join order becomes host.
	- An empty lobby is removed.
]]

local LobbyService = {}

function LobbyService.new(options: any): any
	local config = options.config
	local now: any = options.now or os.time
	local random: any = options.random or math.random

	local lobbies: { [string]: any } = {}
	local playerLobby: { [any]: string } = {}
	local codeToLobby: { [string]: string } = {}
	local lobbyCounter = 0

	local service: any = {}

	local function capacityBadge(lobby: any): string
		return string.format("%d/%d", #lobby.members, lobby.maxPlayers)
	end

	local function isMember(lobby: any, playerId: any): boolean
		for _, memberId in ipairs(lobby.members) do
			if memberId == playerId then
				return true
			end
		end
		return false
	end

	local function snapshot(lobby: any, viewerId: any): any
		local members = {}
		for index, memberId in ipairs(lobby.members) do
			members[index] = {
				userId = memberId,
				name = lobby.names[memberId] or ("Player " .. tostring(memberId)),
				isHost = memberId == lobby.hostId,
			}
		end
		local data = {
			id = lobby.id,
			hostId = lobby.hostId,
			maxPlayers = lobby.maxPlayers,
			visibility = lobby.visibility,
			difficulty = lobby.difficulty,
			memberCount = #lobby.members,
			capacity = capacityBadge(lobby),
			members = members,
			createdAt = lobby.createdAt,
		}
		-- Only members can see the private join code.
		if viewerId ~= nil and isMember(lobby, viewerId) then
			data.joinCode = lobby.joinCode
		end
		return data
	end

	local function normalizeCode(code: any): string
		if type(code) ~= "string" then
			return ""
		end
		local cleaned = string.gsub(code, "%s+", "")
		return string.upper(cleaned)
	end

	local function generateJoinCode(): string?
		local alphabet = config.LOBBY.JOIN_CODE_ALPHABET
		local length = config.LOBBY.JOIN_CODE_LENGTH
		local alphabetLength = #alphabet
		for _attempt = 1, 200 do
			local chars = {}
			for index = 1, length do
				local pick = random(1, alphabetLength)
				chars[index] = string.sub(alphabet, pick, pick)
			end
			local code = table.concat(chars)
			if codeToLobby[code] == nil then
				return code
			end
		end
		return nil
	end

	local function bindPlayer(lobby: any, playerId: any, name: any)
		table.insert(lobby.members, playerId)
		if type(name) == "string" and name ~= "" then
			lobby.names[playerId] = name
		else
			lobby.names[playerId] = "Player " .. tostring(playerId)
		end
		playerLobby[playerId] = lobby.id
	end

	function service.createLobby(playerId: any, lobbyOptions: any): any
		if playerId == nil then
			return { ok = false, reason = "invalid_player", message = "Player is missing." }
		end
		if type(lobbyOptions) ~= "table" then
			lobbyOptions = {}
		end
		if playerLobby[playerId] ~= nil then
			return {
				ok = false,
				reason = "already_in_lobby",
				message = "You are already in a lobby. Leave it first.",
			}
		end

		local maxPlayers = lobbyOptions.maxPlayers
		local minPlayers = config.RUN.MIN_PLAYERS
		local maxAllowed = config.RUN.MAX_PLAYERS
		if
			type(maxPlayers) ~= "number"
			or maxPlayers ~= math.floor(maxPlayers)
			or maxPlayers < minPlayers
			or maxPlayers > maxAllowed
		then
			return {
				ok = false,
				reason = "invalid_max_players",
				message = string.format(
					"Max players must be a whole number from %d to %d.",
					minPlayers,
					maxAllowed
				),
			}
		end

		local visibility = lobbyOptions.visibility
		if visibility ~= "Public" and visibility ~= "Private" then
			return {
				ok = false,
				reason = "invalid_visibility",
				message = "Visibility must be Public or Private.",
			}
		end

		local difficulty = lobbyOptions.difficulty
		if type(difficulty) ~= "string" or config.DIFFICULTY[difficulty] == nil then
			return { ok = false, reason = "invalid_difficulty", message = "Unknown difficulty." }
		end

		local joinCode: string? = nil
		if visibility == "Private" then
			joinCode = generateJoinCode()
			if joinCode == nil then
				return {
					ok = false,
					reason = "join_code_unavailable",
					message = "Could not make a join code. Try again.",
				}
			end
		end

		lobbyCounter += 1
		local lobby = {
			id = string.format("L%04d", lobbyCounter),
			hostId = playerId,
			maxPlayers = maxPlayers,
			visibility = visibility,
			difficulty = difficulty,
			joinCode = joinCode,
			members = {},
			names = {},
			createdAt = now(),
		}
		lobbies[lobby.id] = lobby
		if joinCode ~= nil then
			codeToLobby[joinCode] = lobby.id
		end
		bindPlayer(lobby, playerId, lobbyOptions.name)
		return { ok = true, lobby = snapshot(lobby, playerId), message = "Lobby created." }
	end

	-- Public lobbies for the browser, with capacity badges. No join codes.
	function service.listPublicLobbies(): { any }
		local result = {}
		for _, lobby in pairs(lobbies) do
			if lobby.visibility == "Public" then
				table.insert(result, snapshot(lobby, nil))
			end
		end
		table.sort(result, function(a: any, b: any): boolean
			if a.createdAt ~= b.createdAt then
				return a.createdAt > b.createdAt
			end
			return a.id < b.id
		end)
		return result
	end

	function service.joinLobby(playerId: any, lobbyId: any, code: any, name: any): any
		if playerId == nil then
			return { ok = false, reason = "invalid_player", message = "Player is missing." }
		end
		if playerLobby[playerId] ~= nil then
			return {
				ok = false,
				reason = "already_in_lobby",
				message = "You are already in a lobby. Leave it first.",
			}
		end
		local lobby = lobbies[lobbyId]
		if lobby == nil then
			return {
				ok = false,
				reason = "lobby_not_found",
				message = "That lobby no longer exists.",
			}
		end
		if lobby.visibility == "Private" then
			local normalized = normalizeCode(code)
			if normalized == "" or normalized ~= lobby.joinCode then
				return {
					ok = false,
					reason = "invalid_code",
					message = "This lobby is private. Enter the correct join code.",
				}
			end
		end
		if #lobby.members >= lobby.maxPlayers then
			return { ok = false, reason = "lobby_full", message = "That lobby is full." }
		end
		bindPlayer(lobby, playerId, name)
		return { ok = true, lobby = snapshot(lobby, playerId), message = "Joined lobby." }
	end

	function service.joinByCode(playerId: any, code: any, name: any): any
		if playerId == nil then
			return { ok = false, reason = "invalid_player", message = "Player is missing." }
		end
		if playerLobby[playerId] ~= nil then
			return {
				ok = false,
				reason = "already_in_lobby",
				message = "You are already in a lobby. Leave it first.",
			}
		end
		local normalized = normalizeCode(code)
		local lobbyId = nil
		if normalized ~= "" then
			lobbyId = codeToLobby[normalized]
		end
		if lobbyId == nil then
			return {
				ok = false,
				reason = "invalid_code",
				message = "No private lobby uses that code.",
			}
		end
		return service.joinLobby(playerId, lobbyId, normalized, name)
	end

	function service.leaveLobby(playerId: any): any
		local lobbyId = playerLobby[playerId]
		if lobbyId == nil then
			return { ok = false, reason = "not_in_lobby", message = "You are not in a lobby." }
		end
		local lobby = lobbies[lobbyId]
		playerLobby[playerId] = nil
		if lobby == nil then
			return { ok = true, closed = true, lobbyId = lobbyId, message = "Left lobby." }
		end
		for index, memberId in ipairs(lobby.members) do
			if memberId == playerId then
				table.remove(lobby.members, index)
				break
			end
		end
		lobby.names[playerId] = nil
		if #lobby.members == 0 then
			if lobby.joinCode ~= nil then
				codeToLobby[lobby.joinCode] = nil
			end
			lobbies[lobbyId] = nil
			return { ok = true, closed = true, lobbyId = lobbyId, message = "Lobby closed." }
		end
		local newHostId = nil
		if lobby.hostId == playerId then
			lobby.hostId = lobby.members[1]
			newHostId = lobby.hostId
		end
		return {
			ok = true,
			closed = false,
			lobbyId = lobbyId,
			hostId = lobby.hostId,
			newHostId = newHostId,
			lobby = snapshot(lobby, nil),
			message = if newHostId ~= nil
				then "Host left. Host moved to the next player."
				else "Left lobby.",
		}
	end

	function service.getPlayerLobbyId(playerId: any): string?
		return playerLobby[playerId]
	end

	function service.getLobbySnapshot(lobbyId: any, viewerId: any): any
		local lobby = lobbies[lobbyId]
		if lobby == nil then
			return nil
		end
		return snapshot(lobby, viewerId)
	end

	function service.getSnapshotForPlayer(playerId: any): any
		local lobbyId = playerLobby[playerId]
		if lobbyId == nil then
			return nil
		end
		return service.getLobbySnapshot(lobbyId, playerId)
	end

	function service.getLobbyMemberIds(lobbyId: any): { any }
		local lobby = lobbies[lobbyId]
		if lobby == nil then
			return {}
		end
		return table.clone(lobby.members)
	end

	function service.getLobbyHostId(lobbyId: any): any
		local lobby = lobbies[lobbyId]
		if lobby == nil then
			return nil
		end
		return lobby.hostId
	end

	function service.getLobbyCount(): number
		local count = 0
		for _ in pairs(lobbies) do
			count += 1
		end
		return count
	end

	return service
end

return LobbyService
