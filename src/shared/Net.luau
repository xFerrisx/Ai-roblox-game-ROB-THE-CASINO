--!strict
--[[
	Net.luau

	Remote names and request action names shared by the server and the client.
	Clients send requests only. The server owns all state and returns results.
]]

local Net = {
	REQUEST_FUNCTION_NAME = "BankORobuxRequest",
	STATE_EVENT_NAME = "BankORobuxStateChanged",

	ACTIONS = {
		GET_STATE = "getState",
		CREATE_LOBBY = "createLobby",
		JOIN_LOBBY = "joinLobby",
		JOIN_BY_CODE = "joinByCode",
		LEAVE_LOBBY = "leaveLobby",
		BUY_CLASS_MONEY = "buyClassWithMoney",
		BUY_CLASS_ROBUX = "buyClassWithRobux",
		SELECT_CLASS = "selectClass",
		CLAIM_DAILY = "claimDaily",
		BUY_COSMETIC_ROBUX = "buyCosmeticWithRobux",
		BUY_COSMETIC_MONEY = "buyCosmeticWithMoney",
		START_RUN = "startRun",
		LEAVE_RUN = "leaveRun",
	},
}

return Net
