--!strict
--[[
	HideoutStations.luau

	Wires the ProximityPrompts in the physical hideout to the client UI.
	- A prompt opens its screen in LobbyUI.
	- The Daily Safe prompt text shows if today is already claimed.
	- Walking away from a station closes its screen.
	Display only. The server still owns all state.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Hideout = require(Shared:WaitForChild("Hideout"))

local HideoutStations: any = {}
HideoutStations.__index = HideoutStations

function HideoutStations.new(options: any): any
	local self = setmetatable({}, HideoutStations)
	self.config = options.config
	self.player = options.player
	self.workspace = options.workspace
	self.ui = options.ui
	self.prompts = {}
	self.dailyPrompt = nil
	self.doors = {}
	self.signs = {}
	self.activePart = nil
	self:_bindPrompts()
	self:_watchDistance()
	return self
end

function HideoutStations._bindPrompts(self: any)
	task.spawn(function()
		local hideout: any = self.workspace:WaitForChild("Hideout", 15)
		if hideout == nil then
			return
		end
		local stationsFolder: any = hideout:WaitForChild("Stations", 5)
		if stationsFolder == nil then
			return
		end
		for _, child in ipairs(stationsFolder:GetChildren()) do
			local part: any = child
			if part:IsA("BasePart") and part:GetAttribute("LobbyCapacity") ~= nil then
				if part.Name:sub(1, 4) == "Door" then
					table.insert(self.doors, part)
				else
					table.insert(self.signs, part)
				end
			end
			if part:IsA("BasePart") then
				local stationId = part:GetAttribute("StationId")
				local prompt = part:FindFirstChild("Prompt")
				if
					type(stationId) == "string"
					and prompt ~= nil
					and prompt:IsA("ProximityPrompt")
				then
					self.prompts[stationId] = prompt
					prompt.Triggered:Connect(function()
						self.ui:openStation(stationId)
						if self.ui.currentScreen ~= "closed" then
							self.activePart = part
						end
					end)
				end
			end
		end
		self.dailyPrompt = self.prompts["daily"]
		self:updateState(self.lastState)
	end)
end

-- Closes an open screen when the player walks away from the station.
function HideoutStations._watchDistance(self: any)
	task.spawn(function()
		while self.player ~= nil do
			task.wait(0.2)
			if self.activePart ~= nil and self.ui.currentScreen ~= "closed" then
				local character = self.player.Character
				local root = nil
				if character ~= nil then
					root = character:FindFirstChild("HumanoidRootPart")
				end
				if root ~= nil and root:IsA("BasePart") then
					local distance = (root.Position - self.activePart.Position).Magnitude
					if distance > self.config.HIDEOUT.PROMPT_CLOSE_DISTANCE then
						self.activePart = nil
						self.ui:closeScreen()
					end
				end
			elseif self.activePart ~= nil then
				self.activePart = nil
			end
		end
	end)
end

-- Updates the Daily Safe prompt text from the latest server state.
function HideoutStations.updateState(self: any, state: any)
	self.lastState = state
	self:_updateLobbyDoors(state)
	local prompt = self.dailyPrompt
	if prompt == nil then
		return
	end
	local claimed = state ~= nil and state.daily ~= nil and state.daily.canClaim == false
	if claimed then
		prompt.ObjectText = "Daily Safe (claimed today)"
	else
		prompt.ObjectText = "Daily Safe (claim ready)"
	end
end

-- Updates lobby door signs and door prompts from the public lobby list.
function HideoutStations._updateLobbyDoors(self: any, state: any)
	local lobbies = nil
	if state ~= nil then
		lobbies = state.publicLobbies
	end
	for _, sign in ipairs(self.signs) do
		local capacity = sign:GetAttribute("LobbyCapacity")
		local gui = sign:FindFirstChild("Label")
		if type(capacity) == "number" and gui ~= nil then
			local label = gui:FindFirstChildWhichIsA("TextLabel")
			if label ~= nil then
				label.Text = Hideout.lobbySignText(lobbies, capacity)
			end
		end
	end
	for _, door in ipairs(self.doors) do
		local capacity = door:GetAttribute("LobbyCapacity")
		local prompt = door:FindFirstChild("Prompt")
		if type(capacity) == "number" and prompt ~= nil and prompt:IsA("ProximityPrompt") then
			prompt.ObjectText = "Lobby " .. Hideout.lobbySignText(lobbies, capacity)
		end
	end
end

return HideoutStations
