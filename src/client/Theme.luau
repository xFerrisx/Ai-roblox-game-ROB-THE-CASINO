--!strict
--[[
	Theme.luau

	Colors, text sizes, and shared style values for the Bank-o-Robux client UI.
	Gritty and dim casino look: charcoal, deep blue, black marble, red alarm accents,
	warm gold for money. Built in code. No asset IDs needed.
]]

local Theme: any = {
	-- Base surfaces
	background = Color3.fromRGB(14, 15, 19), -- near black marble
	panel = Color3.fromRGB(24, 27, 35), -- charcoal
	panelRaised = Color3.fromRGB(33, 38, 50), -- lighter charcoal
	deepBlue = Color3.fromRGB(16, 28, 52), -- deep blue
	deepBlueRaised = Color3.fromRGB(22, 38, 70),

	-- Accents
	alarmRed = Color3.fromRGB(196, 38, 44), -- red alarm lights
	alarmRedDark = Color3.fromRGB(120, 22, 28),
	gold = Color3.fromRGB(236, 190, 92), -- warm gold for money
	goldDark = Color3.fromRGB(138, 104, 44),

	-- Text
	text = Color3.fromRGB(238, 236, 230),
	textDim = Color3.fromRGB(160, 164, 176),
	textDark = Color3.fromRGB(18, 20, 26),

	-- States
	good = Color3.fromRGB(88, 180, 112),
	warn = Color3.fromRGB(214, 150, 60),
	disabled = Color3.fromRGB(70, 74, 86),

	-- Sizes
	buttonHeight = 48, -- minimum touch height is 44 px on phones
	buttonHeightSmall = 44,
	padding = 12,
	corner = 6,
}

Theme.fontBold = Enum.Font.GothamBold
Theme.fontBody = Enum.Font.Gotham
Theme.fontMono = Enum.Font.Code

-- Formats money with a $ sign and no decimals. Uses plain grouping safe on all clients.
function Theme.money(amount: number): string
	local text = tostring(math.floor(amount))
	local result = ""
	local count = 0
	for index = #text, 1, -1 do
		local char = string.sub(text, index, index)
		if count > 0 and count % 3 == 0 and char ~= "-" then
			result = "," .. result
		end
		result = char .. result
		count += 1
	end
	return "$" .. result
end

return Theme
