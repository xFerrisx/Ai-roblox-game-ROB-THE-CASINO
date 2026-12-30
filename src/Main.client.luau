--!strict
--[[
	Main.client.luau

	Client entry point for Bank-o-Robux (Milestone 1: lobby foundation).
	- Finds the remote objects made by the server.
	- Builds the client UI (menu, lobby browser, lobby room, classes, daily, cosmetics).
	- Sends requests to the server and displays the state the server sends back.
	The client owns no money, class, or lobby data. The server owns all of it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local ClientModules = script.Parent:WaitForChild("Client")
local LobbyUI = require(ClientModules:WaitForChild("LobbyUI"))
local HideoutStations = require(ClientModules:WaitForChild("HideoutStations"))
local RunPrompts = require(ClientModules:WaitForChild("RunPrompts"))

local LOG_PREFIX = "[Bank-o-Robux]"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotesFolder = ReplicatedStorage:WaitForChild("BankORobuxNet")
local requestFunction = remotesFolder:WaitForChild(Net.REQUEST_FUNCTION_NAME) :: RemoteFunction
local stateEvent = remotesFolder:WaitForChild(Net.STATE_EVENT_NAME) :: RemoteEvent

local function request(action: string, payload: any): any
	local ok, result = pcall(function()
		return requestFunction:InvokeServer(action, payload or {})
	end)
	if not ok then
		return {
			ok = false,
			reason = "network_error",
			message = "Could not reach the server. Try again.",
		}
	end
	return result
end

local ui = LobbyUI.new({
	config = Config,
	net = Net,
	request = request,
	playerGui = playerGui,
})

-- The server pushes new state after every change.
stateEvent.OnClientEvent:Connect(function(state: any)
	ui:setState(state)
end)

-- ProximityPrompt stations in the physical hideout open the UI screens.
local stations = HideoutStations.new({
	config = Config,
	player = player,
	workspace = Workspace,
	ui = ui,
})
ui.onStateChanged = function(state: any)
	stations:updateState(state)
end

-- ProximityPrompt parts in the casino run map (leave run sign).
RunPrompts.new({
	net = Net,
	ui = ui,
	workspace = Workspace,
})

-- Ask for the first state. The profile may still be loading on the server, so retry a few times.
task.spawn(function()
	for attempt = 1, 10 do
		local result = request(Net.ACTIONS.GET_STATE, {})
		if type(result) == "table" and result.ok and result.state ~= nil then
			ui:setState(result.state)
			return
		end
		if attempt < 10 then
			task.wait(1)
		end
	end
	ui:showMessage("Could not load your profile. Rejoin the game.", false)
end)

print(LOG_PREFIX .. " client v" .. Config.VERSION .. " loaded")
