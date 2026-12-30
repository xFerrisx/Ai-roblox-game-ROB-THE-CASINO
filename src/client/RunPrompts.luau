--!strict
--[[
	RunPrompts.luau

	Wires the ProximityPrompt parts in the casino run map to client requests.
	- The "Leave run" sign near the entrance sends LEAVE_RUN to the server.
	Rooms are copied into Workspace while the run runs, so this watches for new
	parts as well as ones that already exist. Display only.
]]

local RunPrompts: any = {}
RunPrompts.__index = RunPrompts

function RunPrompts.new(options: any): any
	local self = setmetatable({}, RunPrompts)
	self.net = options.net
	self.ui = options.ui
	self.workspace = options.workspace
	self.bound = {}
	self:_watch()
	return self
end

function RunPrompts._bindPrompt(self: any, prompt: any)
	if self.bound[prompt] == true then
		return
	end
	self.bound[prompt] = true
	prompt.Destroying:Connect(function()
		self.bound[prompt] = nil
	end)
	prompt.Triggered:Connect(function()
		self.ui:_send(self.net.ACTIONS.LEAVE_RUN, {})
	end)
end

function RunPrompts._checkPart(self: any, part: any)
	if not part:IsA("BasePart") then
		return
	end
	local action = part:GetAttribute("RunAction")
	if action ~= "leaveRun" then
		return
	end
	local prompt = part:FindFirstChild("Prompt")
	if prompt ~= nil and prompt:IsA("ProximityPrompt") then
		self:_bindPrompt(prompt)
	end
end

function RunPrompts._watch(self: any)
	task.spawn(function()
		for _, descendant in ipairs(self.workspace:GetDescendants()) do
			self:_checkPart(descendant)
		end
		self.workspace.DescendantAdded:Connect(function(descendant: Instance)
			self:_checkPart(descendant)
		end)
	end)
end

return RunPrompts
