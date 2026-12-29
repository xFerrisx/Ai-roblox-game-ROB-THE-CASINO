--!strict
--[[
	main.client.luau

	Client entry point for Bank-o-Robux.
	Milestone 1 gameplay code has not started.
	Clients only display state. The server owns all run logic.
	This script only prints a version line so the client build can be checked.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

print("[Bank-o-Robux] client v" .. Config.VERSION .. " loaded")
