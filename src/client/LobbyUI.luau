--!strict
--[[
	LobbyUI.luau

	Builds and drives the Bank-o-Robux client UI in code. No asset IDs, no images.
	Gritty dim casino style: charcoal, deep blue, black marble, red alarm accents,
	warm gold for money.

	The world behind the UI is the physical crew hideout. Screens open over it
	from ProximityPrompt stations, and Close (or walking away) hides them again.
	The top bar with the money display is always visible.

	Screens: Lobby browser, Lobby room, Classes, Daily reward, Cosmetics.
	The client only displays state and sends requests. The server owns all state.
]]

local Theme = require(script.Parent.Theme)
local UIKit = require(script.Parent.UIKit)

local LobbyUI: any = {}
LobbyUI.__index = LobbyUI

local MAX_TOAST_CHARACTERS = 140

function LobbyUI.new(options: any): any
	local self = setmetatable({}, LobbyUI)
	self.config = options.config
	self.net = options.net
	self.request = options.request
	self.playerGui = options.playerGui
	self.state = nil
	self.currentScreen = "closed"
	self.selectedCosmeticCategory = self.config.COSMETICS.CATEGORIES[1]
	-- Optional listener set by the client entry. Called after every new state.
	self.onStateChanged = function(_state: any) end

	-- Create lobby form values. The server checks them again.
	self.formMaxPlayers = self.config.LOBBY.DEFAULT_MAX_PLAYERS
	self.formVisibility = self.config.LOBBY.DEFAULT_VISIBILITY
	self.formDifficulty = self.config.LOBBY.DEFAULT_DIFFICULTY

	self.screens = {}
	self.toastToken = 0
	self:_build()
	self:_show("closed")
	return self
end

-- Builds the whole ScreenGui once. Dynamic parts are refreshed by _refresh().
function LobbyUI._build(self: any)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BankORobuxUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = self.playerGui
	self.gui = gui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui
	self.root = root

	-- Top bar: title on the left, money corner on the right.
	local topBar = UIKit.panel({
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, 64),
		Color = Theme.panel,
		Corner = 0,
		StrokeColor = Theme.alarmRedDark,
		Parent = root,
		ZIndex = 5,
	})
	UIKit.label({
		Name = "Title",
		Text = "BANK-O-ROBUX",
		Size = UDim2.new(0.5, -12, 1, 0),
		Position = UDim2.new(0, 16, 0, 0),
		TextSize = 24,
		Color = Theme.text,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = topBar,
		ZIndex = 6,
	})
	local moneyBox = UIKit.panel({
		Name = "MoneyBox",
		Size = UDim2.new(0, 190, 0, 44),
		Position = UDim2.new(1, -16, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.background,
		StrokeColor = Theme.goldDark,
		Parent = topBar,
		ZIndex = 6,
	})
	self.moneyLabel = UIKit.label({
		Name = "Money",
		Text = "$0",
		Size = UDim2.fromScale(1, 1),
		TextSize = 24,
		Color = Theme.gold,
		Font = Theme.fontBold,
		Parent = moneyBox,
		ZIndex = 7,
	})

	-- Screen container below the top bar.
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(1, 0, 1, -64)
	content.Position = UDim2.new(0, 0, 0, 64)
	content.BackgroundTransparency = 1
	content.Parent = root
	self.content = content

	-- Dim layer shown only while a screen is open, so the hideout stays visible.
	local dimmer = Instance.new("Frame")
	dimmer.Name = "Dimmer"
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.BackgroundColor3 = Theme.background
	dimmer.BackgroundTransparency = 0.25
	dimmer.BorderSizePixel = 0
	dimmer.Visible = false
	dimmer.ZIndex = 0
	dimmer.Parent = content
	self.dimmer = dimmer

	-- Small hint panel shown while no screen is open.
	self.hintPanel = UIKit.panel({
		Name = "HintPanel",
		Size = UDim2.new(0.9, 0, 0, 40),
		Position = UDim2.new(0.5, 0, 0, 76),
		AnchorPoint = Vector2.new(0.5, 0),
		Color = Theme.background,
		StrokeColor = Theme.goldDark,
		Parent = root,
		ZIndex = 6,
	})
	self.hintLabel = UIKit.label({
		Name = "Hint",
		Text = "Walk to a station and press E to open it. On mobile, tap the prompt.",
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.new(0, 10, 0, 0),
		TextSize = 15,
		Color = Theme.text,
		Parent = self.hintPanel,
		ZIndex = 7,
	})

	self:_buildBrowser()
	self:_buildRoom()
	self:_buildClasses()
	self:_buildDaily()
	self:_buildCosmetics()
	self:_buildToast()
	self:_buildLoading()
end

-- Makes a full-size screen frame inside the content area.
function LobbyUI._makeScreen(self: any, name: string): Frame
	local screen = Instance.new("Frame")
	screen.Name = name
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundTransparency = 1
	screen.Visible = false
	screen.Parent = self.content
	self.screens[name] = screen
	return screen
end

-- Header row with a Back button and a screen title.
function LobbyUI._makeHeader(self: any, screen: Frame, title: string, withBack: boolean)
	if withBack then
		UIKit.button({
			Name = "Close",
			Text = "CLOSE",
			Size = UDim2.new(0, 110, 0, 44),
			Position = UDim2.new(0, 12, 0, 8),
			TextSize = 16,
			Color = Theme.panelRaised,
			StrokeColor = Theme.panelRaised,
			Parent = screen,
			OnClick = function()
				self:closeScreen()
			end,
		})
	end
	UIKit.label({
		Name = "ScreenTitle",
		Text = title,
		Size = UDim2.new(0.5, 0, 0, 44),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		TextSize = 22,
		Color = Theme.text,
		Font = Theme.fontBold,
		Parent = screen,
	})
end

-- Lobby browser

function LobbyUI._buildBrowser(self: any)
	local screen = self:_makeScreen("browser")
	self:_makeHeader(screen, "LOBBIES", true)

	local scroller = UIKit.scrollList({
		Name = "BrowserScroll",
		Size = UDim2.new(1, -24, 1, -64),
		Position = UDim2.new(0, 12, 0, 56),
		Padding = 10,
		Parent = screen,
	})
	self.browserList = scroller

	-- Create lobby panel
	local createPanel = UIKit.panel({
		Name = "CreatePanel",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Color = Theme.panel,
		StrokeColor = Theme.goldDark,
		LayoutOrder = 1,
		Parent = scroller,
	})
	local createLayout = Instance.new("UIListLayout")
	createLayout.Padding = UDim.new(0, 8)
	createLayout.SortOrder = Enum.SortOrder.LayoutOrder
	createLayout.Parent = createPanel
	local createPadding = Instance.new("UIPadding")
	createPadding.PaddingTop = UDim.new(0, 10)
	createPadding.PaddingBottom = UDim.new(0, 10)
	createPadding.PaddingLeft = UDim.new(0, 10)
	createPadding.PaddingRight = UDim.new(0, 10)
	createPadding.Parent = createPanel

	UIKit.label({
		Name = "CreateTitle",
		Text = "CREATE LOBBY",
		Size = UDim2.new(1, 0, 0, 26),
		TextSize = 18,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = createPanel,
	})

	local stepperRow = Instance.new("Frame")
	stepperRow.Name = "MaxPlayersRow"
	stepperRow.Size = UDim2.new(1, 0, 0, 46)
	stepperRow.BackgroundTransparency = 1
	stepperRow.LayoutOrder = 2
	stepperRow.Parent = createPanel

	UIKit.button({
		Name = "MaxPlayersMinus",
		Text = "-",
		Size = UDim2.new(0, 56, 0, 44),
		Position = UDim2.new(0, 0, 0, 1),
		TextSize = 24,
		Parent = stepperRow,
		OnClick = function()
			local low = self.config.LOBBY.MIN_PLAYERS
			self.formMaxPlayers = math.max(low, self.formMaxPlayers - 1)
			self:_refresh()
		end,
	})
	self.maxPlayersLabel = UIKit.label({
		Name = "MaxPlayersLabel",
		Text = "Max players: 4 (1 to 5)",
		Size = UDim2.new(1, -128, 0, 44),
		Position = UDim2.new(0, 64, 0, 1),
		TextSize = 18,
		Font = Theme.fontBold,
		Parent = stepperRow,
	})
	UIKit.button({
		Name = "MaxPlayersPlus",
		Text = "+",
		Size = UDim2.new(0, 56, 0, 44),
		Position = UDim2.new(1, -56, 0, 1),
		TextSize = 24,
		Parent = stepperRow,
		OnClick = function()
			local high = self.config.LOBBY.MAX_PLAYERS
			self.formMaxPlayers = math.min(high, self.formMaxPlayers + 1)
			self:_refresh()
		end,
	})

	self.visibilityButton = UIKit.button({
		Name = "Visibility",
		Text = "Visibility: Public",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 3,
		Parent = createPanel,
		OnClick = function()
			if self.formVisibility == "Public" then
				self.formVisibility = "Private"
			else
				self.formVisibility = "Public"
			end
			self:_refresh()
		end,
	})
	self.visibilityButton.TextXAlignment = Enum.TextXAlignment.Left
	UIKit.addCorner(self.visibilityButton, Theme.corner)
	local visPad = Instance.new("UIPadding")
	visPad.PaddingLeft = UDim.new(0, 12)
	visPad.Parent = self.visibilityButton

	self.difficultyButton = UIKit.button({
		Name = "Difficulty",
		Text = "Difficulty: Normal",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 4,
		Parent = createPanel,
		OnClick = function()
			local order = self.config.LOBBY.DIFFICULTY_ORDER
			local index = 1
			for i, tier in ipairs(order) do
				if tier == self.formDifficulty then
					index = i
					break
				end
			end
			index = (index % #order) + 1
			self.formDifficulty = order[index]
			self:_refresh()
		end,
	})
	self.difficultyButton.TextXAlignment = Enum.TextXAlignment.Left
	local diffPad = Instance.new("UIPadding")
	diffPad.PaddingLeft = UDim.new(0, 12)
	diffPad.Parent = self.difficultyButton

	self.createButton = UIKit.button({
		Name = "Create",
		Text = "CREATE LOBBY",
		Size = UDim2.new(1, 0, 0, 48),
		TextSize = 20,
		Color = Theme.alarmRedDark,
		StrokeColor = Theme.alarmRed,
		LayoutOrder = 5,
		Parent = createPanel,
		OnClick = function()
			self:_send(self.net.ACTIONS.CREATE_LOBBY, {
				maxPlayers = self.formMaxPlayers,
				visibility = self.formVisibility,
				difficulty = self.formDifficulty,
			})
		end,
	})

	UIKit.label({
		Name = "CreateNote",
		Text = "Difficulty is locked by the host when the lobby is created.",
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 13,
		Color = Theme.textDim,
		XAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 6,
		Parent = createPanel,
	})

	-- Join by code panel
	local codePanel = UIKit.panel({
		Name = "CodePanel",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Color = Theme.panel,
		StrokeColor = Theme.panelRaised,
		LayoutOrder = 2,
		Parent = scroller,
	})
	local codeLayout = Instance.new("UIListLayout")
	codeLayout.Padding = UDim.new(0, 8)
	codeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	codeLayout.Parent = codePanel
	local codePadding = Instance.new("UIPadding")
	codePadding.PaddingTop = UDim.new(0, 10)
	codePadding.PaddingBottom = UDim.new(0, 10)
	codePadding.PaddingLeft = UDim.new(0, 10)
	codePadding.PaddingRight = UDim.new(0, 10)
	codePadding.Parent = codePanel

	UIKit.label({
		Name = "CodeTitle",
		Text = "JOIN WITH A CODE",
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 18,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = codePanel,
	})
	self.joinCodeBox = UIKit.textBox({
		Placeholder = "Private lobby code",
		Parent = codePanel,
		OnSubmit = function(text: string)
			if text ~= "" then
				self:_send(self.net.ACTIONS.JOIN_BY_CODE, { code = text })
			end
		end,
	})
	self.joinCodeBox.LayoutOrder = 2
	self.joinCodeBox.Size = UDim2.new(1, 0, 0, 44)
	UIKit.button({
		Name = "JoinByCode",
		Text = "JOIN BY CODE",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 3,
		Parent = codePanel,
		OnClick = function()
			local text = self.joinCodeBox.Text
			if text ~= "" then
				self:_send(self.net.ACTIONS.JOIN_BY_CODE, { code = text })
			else
				self:showMessage("Type a join code first.", false)
			end
		end,
	})

	UIKit.label({
		Name = "PublicTitle",
		Text = "PUBLIC LOBBIES",
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.new(0, 4, 0, 0),
		TextSize = 18,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 3,
		Parent = scroller,
	})

	self.publicLobbyList = Instance.new("Frame")
	self.publicLobbyList.Name = "PublicList"
	self.publicLobbyList.Size = UDim2.new(1, 0, 0, 0)
	self.publicLobbyList.AutomaticSize = Enum.AutomaticSize.Y
	self.publicLobbyList.BackgroundTransparency = 1
	self.publicLobbyList.LayoutOrder = 4
	self.publicLobbyList.Parent = scroller
	local publicLayout = Instance.new("UIListLayout")
	publicLayout.Padding = UDim.new(0, 8)
	publicLayout.SortOrder = Enum.SortOrder.LayoutOrder
	publicLayout.Parent = self.publicLobbyList
end

-- Lobby room

function LobbyUI._buildRoom(self: any)
	local screen = self:_makeScreen("room")
	self:_makeHeader(screen, "YOUR LOBBY", true)

	local infoPanel = UIKit.panel({
		Name = "Info",
		Size = UDim2.new(1, -24, 0, 76),
		Position = UDim2.new(0, 12, 0, 56),
		Color = Theme.deepBlue,
		StrokeColor = Theme.goldDark,
		Parent = screen,
	})
	self.roomCapacityLabel = UIKit.label({
		Name = "Capacity",
		Text = "0/0",
		Size = UDim2.new(0, 110, 0, 40),
		Position = UDim2.new(0, 12, 0, 8),
		TextSize = 30,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = infoPanel,
	})
	self.roomDifficultyLabel = UIKit.label({
		Name = "Difficulty",
		Text = "Difficulty: Normal",
		Size = UDim2.new(0.5, -10, 0, 26),
		Position = UDim2.new(0, 128, 0, 12),
		TextSize = 16,
		Color = Theme.text,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = infoPanel,
	})
	self.roomCodeLabel = UIKit.label({
		Name = "JoinCode",
		Text = "",
		Size = UDim2.new(0.5, -10, 0, 26),
		Position = UDim2.new(0, 128, 0, 38),
		TextSize = 16,
		Color = Theme.gold,
		Font = Theme.fontMono,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = infoPanel,
	})
	UIKit.label({
		Name = "CapacityCaption",
		Text = "CREW",
		Size = UDim2.new(0, 110, 0, 18),
		Position = UDim2.new(0, 12, 0, 50),
		TextSize = 12,
		Color = Theme.textDim,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = infoPanel,
	})
	self.roomLeaveButton = UIKit.button({
		Name = "Leave",
		Text = "LEAVE",
		Size = UDim2.new(0, 110, 0, 44),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.alarmRedDark,
		StrokeColor = Theme.alarmRed,
		Parent = infoPanel,
		OnClick = function()
			self:_send(self.net.ACTIONS.LEAVE_LOBBY, {})
		end,
	})

	UIKit.label({
		Name = "MembersTitle",
		Text = "CREW MEMBERS",
		Size = UDim2.new(0.5, -18, 0, 24),
		Position = UDim2.new(0, 12, 0, 142),
		TextSize = 16,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = screen,
	})
	self.memberList = Instance.new("Frame")
	self.memberList.Name = "Members"
	self.memberList.Size = UDim2.new(0.5, -18, 1, -180)
	self.memberList.Position = UDim2.new(0, 12, 0, 170)
	self.memberList.BackgroundColor3 = Theme.panel
	self.memberList.BorderSizePixel = 0
	self.memberList.Parent = screen
	UIKit.addCorner(self.memberList, Theme.corner)
	UIKit.addStroke(self.memberList, Theme.panelRaised, 1)
	self.memberScroll = UIKit.scrollList({
		Name = "MemberScroll",
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
		Padding = 6,
		Parent = self.memberList,
	})

	UIKit.label({
		Name = "ClassesTitle",
		Text = "PICK A CLASS (OWNED ONLY)",
		Size = UDim2.new(0.5, -18, 0, 24),
		Position = UDim2.new(0.5, 6, 0, 142),
		TextSize = 16,
		Color = Theme.gold,
		Font = Theme.fontBold,
		XAlignment = Enum.TextXAlignment.Left,
		Parent = screen,
	})
	local classPanel = Instance.new("Frame")
	classPanel.Name = "RoomClasses"
	classPanel.Size = UDim2.new(0.5, -18, 1, -180)
	classPanel.Position = UDim2.new(0.5, 6, 0, 170)
	classPanel.BackgroundColor3 = Theme.panel
	classPanel.BorderSizePixel = 0
	classPanel.Parent = screen
	UIKit.addCorner(classPanel, Theme.corner)
	UIKit.addStroke(classPanel, Theme.panelRaised, 1)
	self.roomClassList = UIKit.scrollList({
		Name = "RoomClassScroll",
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
		Padding = 6,
		Parent = classPanel,
	})
end

-- Classes shop

function LobbyUI._buildClasses(self: any)
	local screen = self:_makeScreen("classes")
	self:_makeHeader(screen, "CLASSES", true)

	local note = UIKit.label({
		Name = "Note",
		Text = "Buy with money, or with Robux when product IDs are set. Pick your class inside a lobby.",
		Size = UDim2.new(1, -24, 0, 22),
		Position = UDim2.new(0, 12, 0, 54),
		TextSize = 14,
		Color = Theme.textDim,
		Parent = screen,
	})
	note.TextWrapped = true

	self.classesList = UIKit.scrollList({
		Name = "ClassScroll",
		Size = UDim2.new(1, -24, 1, -88),
		Position = UDim2.new(0, 12, 0, 80),
		Padding = 8,
		Parent = screen,
	})
end

-- Daily reward

function LobbyUI._buildDaily(self: any)
	local screen = self:_makeScreen("daily")
	self:_makeHeader(screen, "DAILY REWARD", true)

	local panel = UIKit.panel({
		Name = "DailyPanel",
		Size = UDim2.new(0.92, 0, 0, 280),
		Position = UDim2.new(0.5, 0, 0.5, -20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Theme.deepBlue,
		StrokeColor = Theme.goldDark,
		Parent = screen,
	})
	self.dailyStreakLabel = UIKit.label({
		Name = "Streak",
		Text = "Streak: 0 days",
		Size = UDim2.new(1, -20, 0, 36),
		Position = UDim2.new(0, 10, 0, 20),
		TextSize = 26,
		Color = Theme.text,
		Font = Theme.fontBold,
		Parent = panel,
	})
	self.dailyRewardLabel = UIKit.label({
		Name = "Reward",
		Text = "Next reward: $0",
		Size = UDim2.new(1, -20, 0, 44),
		Position = UDim2.new(0, 10, 0, 66),
		TextSize = 34,
		Color = Theme.gold,
		Font = Theme.fontBold,
		Parent = panel,
	})
	self.dailyInfoLabel = UIKit.label({
		Name = "Info",
		Text = "",
		Size = UDim2.new(1, -24, 0, 44),
		Position = UDim2.new(0, 12, 0, 116),
		TextSize = 15,
		Color = Theme.textDim,
		Wrapped = true,
		Parent = panel,
	})
	self.dailyClaimButton = UIKit.button({
		Name = "Claim",
		Text = "CLAIM REWARD",
		Size = UDim2.new(1, -24, 0, 52),
		Position = UDim2.new(0, 12, 0, 176),
		TextSize = 20,
		Color = Theme.goldDark,
		StrokeColor = Theme.gold,
		Parent = panel,
		OnClick = function()
			if self.state ~= nil and self.state.daily ~= nil and self.state.daily.canClaim then
				self:_send(self.net.ACTIONS.CLAIM_DAILY, {})
			else
				self:showMessage("You already claimed today's reward.", false)
			end
		end,
	})
	UIKit.label({
		Name = "ResetNote",
		Text = "Rewards reset at 00:00 UTC. Miss a day and the streak resets.",
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.new(0, 12, 0, 240),
		TextSize = 13,
		Color = Theme.textDim,
		Parent = panel,
	})
end

-- Cosmetics placeholder shop

function LobbyUI._buildCosmetics(self: any)
	local screen = self:_makeScreen("cosmetics")
	self:_makeHeader(screen, "COSMETICS", true)

	UIKit.label({
		Name = "Note",
		Text = "Robux only. Cosmetics never change gameplay. Item product IDs are not set yet, so nothing is purchasable.",
		Size = UDim2.new(1, -24, 0, 34),
		Position = UDim2.new(0, 12, 0, 54),
		TextSize = 14,
		Color = Theme.textDim,
		Wrapped = true,
		Parent = screen,
	})

	local tabs = Instance.new("Frame")
	tabs.Name = "CategoryTabs"
	tabs.Size = UDim2.new(1, -24, 0, 44)
	tabs.Position = UDim2.new(0, 12, 0, 94)
	tabs.BackgroundTransparency = 1
	tabs.Parent = screen
	self.cosmeticTabs = {}
	local categories = self.config.COSMETICS.CATEGORIES
	local gap = 8
	local tabWidth = (1 - (gap * (#categories - 1)) / 100) / #categories
	for index, category in ipairs(categories) do
		local tab = UIKit.button({
			Name = "Tab_" .. tostring(index),
			Text = string.upper(category),
			Size = UDim2.new(tabWidth, -gap, 0, 44),
			Position = UDim2.new((index - 1) * (tabWidth + gap / 100), 0, 0, 0),
			TextSize = 14,
			Parent = tabs,
			OnClick = function()
				self.selectedCosmeticCategory = category
				self:_refresh()
			end,
		})
		self.cosmeticTabs[category] = tab
	end

	self.cosmeticsList = UIKit.scrollList({
		Name = "CosmeticsScroll",
		Size = UDim2.new(1, -24, 1, -154),
		Position = UDim2.new(0, 12, 0, 146),
		Padding = 8,
		Parent = screen,
	})
end

-- Toast message

function LobbyUI._buildToast(self: any)
	local toast = UIKit.panel({
		Name = "Toast",
		Size = UDim2.new(0.9, 0, 0, 52),
		Position = UDim2.new(0.5, 0, 1, -18),
		AnchorPoint = Vector2.new(0.5, 1),
		Color = Theme.panel,
		StrokeColor = Theme.goldDark,
		Parent = self.gui,
		ZIndex = 20,
	})
	toast.Visible = false
	local toastLabel = UIKit.label({
		Name = "ToastText",
		Text = "",
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.new(0, 10, 0, 0),
		TextSize = 15,
		Color = Theme.text,
		Wrapped = true,
		Parent = toast,
		ZIndex = 21,
	})
	self.toast = toast
	self.toastLabel = toastLabel
end

-- Short loading overlay shown while the server builds and enters a run.
function LobbyUI._buildLoading(self: any)
	local overlay = Instance.new("Frame")
	overlay.Name = "LoadingOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Theme.background
	overlay.BackgroundTransparency = 0.1
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 30
	overlay.Parent = self.gui
	self.loadingOverlay = overlay
	UIKit.label({
		Name = "LoadingTitle",
		Text = "ENTERING THE CASINO...",
		Size = UDim2.new(1, -24, 0, 48),
		Position = UDim2.new(0.5, 0, 0.5, -40),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextSize = 30,
		Color = Theme.gold,
		Font = Theme.fontBold,
		Parent = overlay,
		ZIndex = 31,
	})
	UIKit.label({
		Name = "LoadingNote",
		Text = "Generating a new run layout...",
		Size = UDim2.new(1, -24, 0, 32),
		Position = UDim2.new(0.5, 0, 0.5, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextSize = 18,
		Color = Theme.text,
		Parent = overlay,
		ZIndex = 31,
	})
end

-- Shows a short message at the bottom of the screen.
function LobbyUI.showMessage(self: any, text: string, good: boolean)
	if #text > MAX_TOAST_CHARACTERS then
		text = string.sub(text, 1, MAX_TOAST_CHARACTERS - 3) .. "..."
	end
	self.toastToken += 1
	local token = self.toastToken
	self.toastLabel.Text = text
	self.toastLabel.TextColor3 = if good then Theme.gold else Theme.text
	local toastStroke = UIKit.strokeOf(self.toast)
	if toastStroke ~= nil then
		toastStroke.Color = if good then Theme.goldDark else Theme.alarmRed
	end
	self.toast.Visible = true
	task.delay(4, function()
		if self.toastToken == token then
			self.toast.Visible = false
		end
	end)
end

-- Sends a request to the server and shows its message. State comes back through setState.
function LobbyUI._send(self: any, action: string, payload: any): any
	local ok, result = pcall(self.request, action, payload or {})
	if not ok or type(result) ~= "table" then
		self:showMessage("Request failed. Try again.", false)
		return { ok = false, reason = "client_error" }
	end
	if type(result.message) == "string" and result.message ~= "" then
		self:showMessage(result.message, result.ok == true)
	end
	if result.state ~= nil then
		self:setState(result.state)
	end
	return result
end

-- Shows one screen and hides the others. "closed" hides every screen.
function LobbyUI._show(self: any, screenName: string)
	self.currentScreen = screenName
	local isOpen = screenName ~= "closed"
	for name, frame in pairs(self.screens :: { [string]: any }) do
		frame.Visible = name == screenName
	end
	if self.dimmer ~= nil then
		self.dimmer.Visible = isOpen
	end
	if self.hintPanel ~= nil then
		self.hintPanel.Visible = not isOpen
	end
	self:_refresh()
end

-- Hides the open screen. The player stays in the hideout.
function LobbyUI.closeScreen(self: any)
	if self.currentScreen ~= "closed" then
		self:_show("closed")
	end
end

-- Opens the screen for a hideout station. Display only.
function LobbyUI.openStation(self: any, stationId: string)
	if stationId == "jobBoard" then
		if self.state ~= nil and self.state.lobby ~= nil then
			self:_show("room")
		else
			self:_show("browser")
		end
	elseif stationId == "classes" then
		self:_show("classes")
	elseif stationId == "daily" then
		self:_show("daily")
	elseif stationId == "cosmetics" then
		self:_show("cosmetics")
	elseif stationId == "startRun" then
		self:closeScreen()
		if self.state ~= nil and self.state.run ~= nil then
			self:showMessage("You are already in a run. Leave it first.", false)
		elseif self.state == nil then
			self:showMessage("Your profile is still loading. Try again in a moment.", false)
		else
			self:_send(self.net.ACTIONS.START_RUN, {})
		end
	end
end

function LobbyUI.setState(self: any, state: any)
	if type(state) ~= "table" then
		return
	end
	local wasInLobby = self.state ~= nil and self.state.lobby ~= nil
	local nowInLobby = state.lobby ~= nil
	self.state = state
	-- If the player left or was removed from a lobby, close the room screen.
	if self.currentScreen == "room" and not nowInLobby then
		self:_show("closed")
	elseif nowInLobby and not wasInLobby and self.currentScreen == "browser" then
		self:_show("room")
	end
	self:_refresh()
	self.onStateChanged(state)
end

-- Refreshes every visible dynamic part from the last server state.
function LobbyUI._refresh(self: any)
	local state = self.state
	local money = 0
	if state ~= nil and type(state.money) == "number" then
		money = state.money
	end
	self.moneyLabel.Text = Theme.money(money)

	local runState = nil
	if state ~= nil then
		runState = state.run
	end
	local runActive = runState ~= nil and runState.active == true
	if self.loadingOverlay ~= nil then
		self.loadingOverlay.Visible = runActive and runState.phase == "loading"
	end

	if self.currentScreen == "closed" then
		if state == nil then
			self.hintLabel.Text = "Loading your profile..."
		elseif runActive then
			self.hintLabel.Text =
				"Casino run active. Walk around to explore. Use the exit sign near the entrance to leave."
		elseif state.lobby ~= nil then
			self.hintLabel.Text = "In lobby "
				.. tostring(state.lobby.capacity)
				.. ". Go to the Job Board to see your crew."
		else
			self.hintLabel.Text =
				"Walk to a station and press E to open it. On mobile, tap the prompt."
		end
		return
	end

	if self.currentScreen == "browser" then
		self:_refreshBrowser()
	elseif self.currentScreen == "room" then
		self:_refreshRoom()
	elseif self.currentScreen == "classes" then
		self:_refreshClasses()
	elseif self.currentScreen == "daily" then
		self:_refreshDaily()
	elseif self.currentScreen == "cosmetics" then
		self:_refreshCosmetics()
	end
end

-- Browser refresh

function LobbyUI._refreshBrowser(self: any)
	self.maxPlayersLabel.Text = string.format(
		"Max players: %d (%d to %d)",
		self.formMaxPlayers,
		self.config.LOBBY.MIN_PLAYERS,
		self.config.LOBBY.MAX_PLAYERS
	)
	self.visibilityButton.Text = "Visibility: " .. self.formVisibility
	local visStroke = UIKit.strokeOf(self.visibilityButton)
	if visStroke ~= nil then
		if self.formVisibility == "Private" then
			visStroke.Color = Theme.gold
		else
			visStroke.Color = Theme.goldDark
		end
	end
	self.difficultyButton.Text = "Difficulty: " .. self.formDifficulty

	local inLobby = self.state ~= nil and self.state.lobby ~= nil
	if inLobby then
		self.createButton.Text = "ALREADY IN A LOBBY"
		self.createButton.BackgroundColor3 = Theme.disabled
		self.createButton.TextColor3 = Theme.textDim
	else
		self.createButton.Text = "CREATE LOBBY"
		self.createButton.BackgroundColor3 = Theme.alarmRedDark
		self.createButton.TextColor3 = Theme.text
	end

	UIKit.clearChildren(self.publicLobbyList)
	local lobbies = {}
	if self.state ~= nil and type(self.state.publicLobbies) == "table" then
		lobbies = self.state.publicLobbies
	end
	if #lobbies == 0 then
		UIKit.label({
			Name = "NoLobbies",
			Text = "No public lobbies right now. Create one and start a crew.",
			Size = UDim2.new(1, 0, 0, 44),
			TextSize = 15,
			Color = Theme.textDim,
			Parent = self.publicLobbyList,
			LayoutOrder = 1,
		})
		return
	end
	for index: number, lobby: any in ipairs(lobbies) do
		local row = UIKit.panel({
			Name = "Lobby_" .. tostring(index),
			Size = UDim2.new(1, 0, 0, 68),
			Color = Theme.panel,
			StrokeColor = Theme.panelRaised,
			LayoutOrder = index,
			Parent = self.publicLobbyList,
		})
		UIKit.label({
			Name = "Name",
			Text = "Lobby " .. tostring(lobby.id) .. "  -  Host: " .. tostring(lobby.hostId),
			Size = UDim2.new(1, -130, 0, 28),
			Position = UDim2.new(0, 12, 0, 6),
			TextSize = 16,
			Font = Theme.fontBold,
			XAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		UIKit.label({
			Name = "Details",
			Text = tostring(lobby.difficulty) .. "  -  Public",
			Size = UDim2.new(1, -130, 0, 24),
			Position = UDim2.new(0, 12, 0, 34),
			TextSize = 14,
			Color = Theme.textDim,
			XAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		local badge = UIKit.label({
			Name = "Badge",
			Text = tostring(lobby.capacity),
			Size = UDim2.new(0, 54, 0, 24),
			Position = UDim2.new(1, -64, 0, 8),
			AnchorPoint = Vector2.new(1, 0),
			TextSize = 16,
			Color = Theme.gold,
			Font = Theme.fontBold,
			Parent = row,
		})
		badge.Text = tostring(lobby.capacity)
		UIKit.button({
			Name = "Join",
			Text = "JOIN",
			Size = UDim2.new(0, 64, 0, 44),
			Position = UDim2.new(1, -8, 0, 22),
			AnchorPoint = Vector2.new(1, 0.5),
			TextSize = 15,
			Color = Theme.deepBlueRaised,
			StrokeColor = Theme.goldDark,
			Parent = row,
			OnClick = function()
				if self.state ~= nil and self.state.lobby ~= nil then
					self:showMessage("You are already in a lobby. Leave it first.", false)
					return
				end
				self:_send(self.net.ACTIONS.JOIN_LOBBY, { lobbyId = lobby.id })
			end,
		})
	end
end

-- Room refresh

function LobbyUI._refreshRoom(self: any)
	local lobby = nil
	if self.state ~= nil then
		lobby = self.state.lobby
	end
	if lobby == nil then
		self.roomCapacityLabel.Text = "0/0"
		self.roomDifficultyLabel.Text = "Not in a lobby"
		self.roomCodeLabel.Text = ""
		UIKit.clearChildren(self.memberScroll)
		UIKit.clearChildren(self.roomClassList)
		return
	end
	self.roomCapacityLabel.Text = tostring(lobby.capacity)
	self.roomDifficultyLabel.Text = "Difficulty: "
		.. tostring(lobby.difficulty)
		.. "  -  "
		.. tostring(lobby.visibility)
	if type(lobby.joinCode) == "string" and lobby.joinCode ~= "" then
		self.roomCodeLabel.Text = "Join code: " .. lobby.joinCode
	else
		self.roomCodeLabel.Text = "Public lobby"
	end

	UIKit.clearChildren(self.memberScroll)
	if type(lobby.members) == "table" then
		for index: number, member: any in ipairs(lobby.members) do
			local text = tostring(member.name)
			if member.isHost == true then
				text = text .. "  [HOST]"
			end
			UIKit.label({
				Name = "Member_" .. tostring(index),
				Text = text,
				Size = UDim2.new(1, -8, 0, 36),
				TextSize = 16,
				Color = if member.isHost == true then Theme.gold else Theme.text,
				Font = if member.isHost == true then Theme.fontBold else Theme.fontBody,
				XAlignment = Enum.TextXAlignment.Left,
				Parent = self.memberScroll,
				LayoutOrder = index,
			})
		end
	end

	UIKit.clearChildren(self.roomClassList)
	local owned = {}
	if self.state ~= nil and type(self.state.ownedClasses) == "table" then
		owned = self.state.ownedClasses
	end
	owned.Robber = true
	local selected = ""
	if self.state ~= nil and type(self.state.selectedClass) == "string" then
		selected = self.state.selectedClass
	end
	local order = 0
	for _, classId in ipairs(self.config.CLASS_ORDER) do
		if owned[classId] == true then
			order += 1
			local info = self.config.CLASSES[classId]
			local isSelected = classId == selected
			local text = tostring(info.displayName)
			if isSelected then
				text = text .. "  [SELECTED]"
			end
			UIKit.button({
				Name = "Pick_" .. tostring(order),
				Text = text,
				Size = UDim2.new(1, 0, 0, 44),
				TextSize = 15,
				Color = if isSelected then Theme.goldDark else Theme.deepBlueRaised,
				StrokeColor = if isSelected then Theme.gold else Theme.panelRaised,
				LayoutOrder = order,
				Parent = self.roomClassList,
				OnClick = function()
					if not isSelected then
						self:_send(self.net.ACTIONS.SELECT_CLASS, { classId = classId })
					end
				end,
			})
		end
	end
end

-- Classes refresh

function LobbyUI._refreshClasses(self: any)
	UIKit.clearChildren(self.classesList)
	local owned = {}
	if self.state ~= nil and type(self.state.ownedClasses) == "table" then
		owned = self.state.ownedClasses
	end
	owned.Robber = true

	for index, classId in ipairs(self.config.CLASS_ORDER) do
		local info = self.config.CLASSES[classId]
		local isOwned = owned[classId] == true
		local row = UIKit.panel({
			Name = "Class_" .. tostring(index),
			Size = UDim2.new(1, 0, 0, 112),
			Color = Theme.panel,
			StrokeColor = if info.suggested then Theme.alarmRedDark else Theme.panelRaised,
			LayoutOrder = index,
			Parent = self.classesList,
		})
		local title = tostring(info.displayName)
		if info.suggested then
			title = title .. "  (SUGGESTED)"
		end
		UIKit.label({
			Name = "Name",
			Text = title,
			Size = UDim2.new(1, -20, 0, 26),
			Position = UDim2.new(0, 10, 0, 6),
			TextSize = 18,
			Color = Theme.gold,
			Font = Theme.fontBold,
			XAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		UIKit.label({
			Name = "Desc",
			Text = tostring(info.description),
			Size = UDim2.new(1, -20, 0, 22),
			Position = UDim2.new(0, 10, 0, 32),
			TextSize = 14,
			Color = Theme.textDim,
			XAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		local priceText = string.format(
			"Money: %s   Robux: %d R$ (placeholder, not available yet)",
			Theme.money(info.moneyPrice),
			info.robuxPrice
		)
		UIKit.label({
			Name = "Price",
			Text = priceText,
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.new(0, 10, 0, 54),
			TextSize = 13,
			Color = Theme.textDim,
			XAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})

		if isOwned then
			UIKit.label({
				Name = "Owned",
				Text = "OWNED",
				Size = UDim2.new(1, -20, 0, 32),
				Position = UDim2.new(0, 10, 0, 76),
				TextSize = 16,
				Color = Theme.good,
				Font = Theme.fontBold,
				XAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
		else
			local buyMoney = UIKit.button({
				Name = "BuyMoney",
				Text = "BUY " .. Theme.money(info.moneyPrice),
				Size = UDim2.new(0.5, -14, 0, 44),
				Position = UDim2.new(0, 10, 0, 78),
				TextSize = 15,
				Color = Theme.goldDark,
				StrokeColor = Theme.gold,
				Parent = row,
				OnClick = function()
					self:_send(self.net.ACTIONS.BUY_CLASS_MONEY, { classId = classId })
				end,
			})
			if
				self.state ~= nil
				and type(self.state.money) == "number"
				and self.state.money < info.moneyPrice
			then
				buyMoney.BackgroundColor3 = Theme.disabled
				buyMoney.TextColor3 = Theme.textDim
			end
			UIKit.button({
				Name = "BuyRobux",
				Text = string.format("%d R$ (SOON)", info.robuxPrice),
				Size = UDim2.new(0.5, -14, 0, 44),
				Position = UDim2.new(0.5, 4, 0, 78),
				TextSize = 15,
				Color = Theme.disabled,
				StrokeColor = Theme.disabled,
				TextColor = Theme.textDim,
				Parent = row,
				OnClick = function()
					self:_send(self.net.ACTIONS.BUY_CLASS_ROBUX, { classId = classId })
				end,
			})
		end
	end
end

-- Daily refresh

function LobbyUI._refreshDaily(self: any)
	local daily = nil
	if self.state ~= nil then
		daily = self.state.daily
	end
	if daily == nil then
		self.dailyStreakLabel.Text = "Loading..."
		self.dailyRewardLabel.Text = "Next reward: --"
		self.dailyInfoLabel.Text = "Your daily reward is loading."
		self.dailyClaimButton.Text = "CLAIM REWARD"
		self.dailyClaimButton.BackgroundColor3 = Theme.disabled
		self.dailyClaimButton.TextColor3 = Theme.textDim
		return
	end
	self.dailyStreakLabel.Text =
		string.format("Streak: %d / %d days", daily.streak, daily.streakCap)
	if daily.canClaim then
		self.dailyRewardLabel.Text = "Claim " .. Theme.money(daily.reward)
		self.dailyInfoLabel.Text =
			string.format("Today's claim starts or continues a %d day streak.", daily.nextStreak)
		self.dailyClaimButton.Text = "CLAIM REWARD"
		self.dailyClaimButton.BackgroundColor3 = Theme.goldDark
		self.dailyClaimButton.TextColor3 = Theme.text
	else
		self.dailyRewardLabel.Text = "Claimed today"
		self.dailyInfoLabel.Text = "Come back after 00:00 UTC for the next reward."
		self.dailyClaimButton.Text = "ALREADY CLAIMED"
		self.dailyClaimButton.BackgroundColor3 = Theme.disabled
		self.dailyClaimButton.TextColor3 = Theme.textDim
	end
end

-- Cosmetics refresh

function LobbyUI._refreshCosmetics(self: any)
	for category, tab in pairs(self.cosmeticTabs) do
		local tabStroke = UIKit.strokeOf(tab)
		if category == self.selectedCosmeticCategory then
			tab.BackgroundColor3 = Theme.goldDark
			if tabStroke ~= nil then
				tabStroke.Color = Theme.gold
			end
		else
			tab.BackgroundColor3 = Theme.panelRaised
			if tabStroke ~= nil then
				tabStroke.Color = Theme.panelRaised
			end
		end
	end
	UIKit.clearChildren(self.cosmeticsList)
	local owned = {}
	if self.state ~= nil and type(self.state.ownedCosmetics) == "table" then
		owned = self.state.ownedCosmetics
	end
	local order = 0
	for _, item in ipairs(self.config.COSMETICS.ITEMS) do
		if item.category == self.selectedCosmeticCategory then
			order += 1
			local row = UIKit.panel({
				Name = "Item_" .. tostring(order),
				Size = UDim2.new(1, 0, 0, 84),
				Color = Theme.panel,
				StrokeColor = Theme.panelRaised,
				LayoutOrder = order,
				Parent = self.cosmeticsList,
			})
			UIKit.label({
				Name = "Name",
				Text = tostring(item.name),
				Size = UDim2.new(1, -150, 0, 28),
				Position = UDim2.new(0, 10, 0, 8),
				TextSize = 18,
				Color = Theme.text,
				Font = Theme.fontBold,
				XAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
			UIKit.label({
				Name = "Category",
				Text = tostring(item.category) .. "  -  Robux only",
				Size = UDim2.new(1, -150, 0, 22),
				Position = UDim2.new(0, 10, 0, 38),
				TextSize = 14,
				Color = Theme.textDim,
				XAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
			if owned[item.id] == true then
				UIKit.label({
					Name = "Owned",
					Text = "OWNED",
					Size = UDim2.new(0, 120, 0, 44),
					Position = UDim2.new(1, -10, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					TextSize = 16,
					Color = Theme.good,
					Font = Theme.fontBold,
					Parent = row,
				})
			else
				UIKit.button({
					Name = "Buy",
					Text = string.format("%d R$ (SOON)", item.robuxPrice),
					Size = UDim2.new(0, 124, 0, 44),
					Position = UDim2.new(1, -10, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					TextSize = 14,
					Color = Theme.disabled,
					StrokeColor = Theme.disabled,
					TextColor = Theme.textDim,
					Parent = row,
					OnClick = function()
						self:_send(self.net.ACTIONS.BUY_COSMETIC_ROBUX, { itemId = item.id })
					end,
				})
			end
		end
	end
end

return LobbyUI
