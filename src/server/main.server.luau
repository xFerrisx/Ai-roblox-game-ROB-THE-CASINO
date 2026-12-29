--!strict
--[[
	main.server.luau

	Server entry point for Bank-o-Robux.
	Milestone 1 gameplay code has not started.
	This script only prints a version line so the server build can be checked.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

print("[Bank-o-Robux] server v" .. Config.VERSION .. " loaded")
