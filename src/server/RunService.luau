--!strict
--[[
	RunService.luau

	Server-side run membership and starting rules for Milestone 2. No Roblox APIs
	here, so it can be tested headlessly with fake callbacks.

	Rules:
	- A player in no lobby starts a solo run.
	- A player in a lobby must be the host. Everyone in that lobby enters the same
	  generated layout. Other members cannot start a run while their host has not.
	- One player is in one run at a time.
	- Each run gets a fresh server seed, a generated and validated layout, and its
	  own map origin far from the hideout.
	- Leaving a run moves the player back to the hideout. When the last member
	  leaves, the run layout is cleared.
	- The client never gets the layout. It only gets active and phase.
]]

local RunService = {}
RunService.__index = RunService

function RunService.new(options: any): any
	local config = options.config
	local cfg = config.RUN_LAYOUT
	local self = setmetatable({
		_config = config,
		_layoutModule = options.layoutModule,
		_lobbyService = options.lobbyService,
		_random = options.random or math.random,
		_now = options.now or os.time,
		_buildWorld = options.buildWorld
			or function(_runId: string, _layout: any, _origin: any) end,
		_clearWorld = options.clearWorld or function(_runId: string) end,
		_revealWorld = options.revealWorld or function(_runId: string, _positions: any) end,
		_teleport = options.teleport or function(_userId: any, _destination: any) end,
		_getPlayerPosition = options.getPlayerPosition or function(_userId: any)
			return nil
		end,
		_log = options.log or function(_message: string) end,
		_runs = {},
		_playerRun = {},
		_counter = 0,
	}, RunService)
	self._maxSeed = (10 ^ cfg.SEED_LENGTH) - 1
	return self
end

function RunService._newRunId(self: any): string
	self._counter += 1
	return string.format("R%04d", self._counter)
end

-- Starts a run for the player, or for their whole lobby if the player is the host.
function RunService.startRun(self: any, userId: any): any
	if self._playerRun[userId] ~= nil then
		return {
			ok = false,
			reason = "already_in_run",
			message = "You are already in a run. Leave it first.",
		}
	end

	local memberIds: { any }
	local lobbyId = nil
	if self._lobbyService ~= nil then
		lobbyId = self._lobbyService.getPlayerLobbyId(userId)
	end
	if lobbyId ~= nil then
		local hostId = self._lobbyService.getLobbyHostId(lobbyId)
		if hostId ~= userId then
			return {
				ok = false,
				reason = "not_host",
				message = "Only the lobby host can start the run.",
			}
		end
		memberIds = self._lobbyService.getLobbyMemberIds(lobbyId)
		for _, memberId in ipairs(memberIds) do
			if self._playerRun[memberId] ~= nil then
				return {
					ok = false,
					reason = "member_in_run",
					message = "A crew member is already in a run.",
				}
			end
		end
	else
		memberIds = { userId }
	end
	if #memberIds == 0 then
		return { ok = false, reason = "no_players", message = "No players to start a run." }
	end

	local seed = self._random(0, self._maxSeed)
	local layout, errors = self._layoutModule.generate(seed, self._config)
	if layout == nil then
		self._log("layout generation failed: " .. table.concat(errors or { "unknown" }, "; "))
		return {
			ok = false,
			reason = "layout_failed",
			message = "Could not build the run layout. Try again.",
		}
	end

	local runId = self:_newRunId()
	local cfg = self._config.RUN_LAYOUT
	local origin = {
		x = cfg.ORIGIN_X + (self._counter - 1) * cfg.RUN_SPACING,
		z = cfg.ORIGIN_Z,
	}
	local built, buildError = pcall(self._buildWorld, runId, layout, origin)
	if not built then
		self._log("run world build failed: " .. tostring(buildError))
		pcall(self._clearWorld, runId)
		return {
			ok = false,
			reason = "layout_failed",
			message = "Could not build the run layout. Try again.",
		}
	end

	local members = {}
	local memberSet = {}
	for _, memberId in ipairs(memberIds) do
		table.insert(members, memberId)
		memberSet[memberId] = true
		self._playerRun[memberId] = runId
	end
	local run = {
		runId = runId,
		lobbyId = lobbyId,
		seed = layout.seed,
		signature = layout.signature,
		layout = layout,
		origin = origin,
		members = members,
		memberSet = memberSet,
		phase = "loading",
		startedAt = self._now(),
	}
	self._runs[runId] = run
	if lobbyId ~= nil then
		self._log(
			string.format("run %s started for lobby %s: %s", runId, lobbyId, layout.signature)
		)
	else
		self._log(string.format("solo run %s started: %s", runId, layout.signature))
	end
	return {
		ok = true,
		runId = runId,
		members = table.clone(members),
		phase = run.phase,
		message = if #members > 1
			then "Starting the run for the crew..."
			else "Entering the casino...",
	}
end

function RunService.getRun(self: any, runId: string): any
	return self._runs[runId]
end

function RunService.getRunForPlayer(self: any, userId: any): any
	local runId = self._playerRun[userId]
	if runId == nil then
		return nil
	end
	return self._runs[runId]
end

function RunService.isInRun(self: any, userId: any): boolean
	return self._playerRun[userId] ~= nil
end

function RunService.getRunMembers(self: any, runId: string): { any }
	local run = self._runs[runId]
	if run == nil then
		return {}
	end
	return table.clone(run.members)
end

function RunService.getRunOrigin(self: any, runId: string): any
	local run = self._runs[runId]
	if run == nil then
		return nil
	end
	return run.origin
end

function RunService.setPhase(self: any, runId: string, phase: string): boolean
	local run = self._runs[runId]
	if run == nil then
		return false
	end
	run.phase = phase
	return true
end

-- World spawn position for a player in a run, or nil if the player is not in a run.
function RunService.getSpawnForPlayer(self: any, userId: any): any
	local run = self:getRunForPlayer(userId)
	if run == nil then
		return nil
	end
	return self._layoutModule.spawnPosition(run.layout, run.origin)
end

-- Removes the player from their run. Teleports to the hideout when shouldTeleport
-- is true. Clears the layout when the run has no members left.
function RunService.leaveRun(self: any, userId: any, shouldTeleport: boolean?): any
	local runId = self._playerRun[userId]
	if runId == nil then
		return { ok = false, reason = "not_in_run", message = "You are not in a run." }
	end
	local run = self._runs[runId]
	self._playerRun[userId] = nil
	if run ~= nil then
		run.memberSet[userId] = nil
		for index, memberId in ipairs(run.members) do
			if memberId == userId then
				table.remove(run.members, index)
				break
			end
		end
	end
	if shouldTeleport == true then
		self._teleport(userId, { hideout = true })
	end
	if run == nil or #run.members == 0 then
		if run ~= nil then
			self._runs[runId] = nil
		end
		pcall(self._clearWorld, runId)
		if run ~= nil then
			self._log(string.format("run %s cleared", runId))
		end
		return { ok = true, cleared = true, runId = runId, message = "Left the run." }
	end
	return {
		ok = true,
		cleared = false,
		runId = runId,
		message = if #run.members == 1
			then "Left the run. 1 crew member is still inside."
			else string.format("Left the run. %d crew members are still inside.", #run.members),
	}
end

function RunService.handlePlayerRemoving(self: any, userId: any)
	self:leaveRun(userId, false)
end

-- Reveals nearby rooms and corridors for each active run. Only players in the
-- run count as viewers. The world module decides what to copy into Workspace.
function RunService.updateReveal(self: any)
	for runId, run in pairs(self._runs) do
		local positions = {}
		for _, memberId in ipairs(run.members) do
			local position = self._getPlayerPosition(memberId)
			if
				position ~= nil
				and type(position.x) == "number"
				and type(position.z) == "number"
			then
				table.insert(positions, position)
			end
		end
		if #positions > 0 then
			self._revealWorld(runId, positions)
		end
	end
end

return RunService
