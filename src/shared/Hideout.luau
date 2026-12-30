--!strict
--[[
	Hideout.luau

	Layout data for the physical crew hideout. Pure data and pure functions only,
	so it can be tested headlessly. The server builds the parts from this data in
	src/server/World.luau.

	The hideout is the only physical area for now. Milestone 2 adds the casino run.
	Palette from docs/DESIGN.md section 2: charcoal, deep blue, black marble,
	red alarm accents, warm gold for money and loot.
]]

local Config = require(script.Parent.Config)

local PALETTE = {
	blackMarble = { 14, 15, 19 },
	charcoal = { 24, 27, 35 },
	charcoalLight = { 40, 44, 54 },
	deepBlue = { 16, 28, 52 },
	deepBlueLight = { 26, 44, 82 },
	alarmRed = { 196, 38, 44 },
	alarmRedDark = { 120, 22, 28 },
	gold = { 236, 190, 92 },
	goldDark = { 138, 104, 44 },
	vanBody = { 22, 36, 64 },
	vanGlass = { 58, 78, 108 },
	tyre = { 20, 20, 22 },
}

local Hideout: any = {}

Hideout.MODEL_NAME = "Hideout"
Hideout.SPAWN_NAME = "HideoutSpawn"
Hideout.STATIONS_FOLDER_NAME = "Stations"
Hideout.PALETTE = PALETTE

-- Floor top is at y = 0. The floor fills the whole interior between the walls.
Hideout.FLOOR = {
	centerX = 0,
	centerZ = 0,
	width = 64,
	depth = 48,
	topY = 0,
	thickness = 2,
}

Hideout.WALL = {
	thickness = 2,
	height = 16,
}

Hideout.CEILING_THICKNESS = 2

-- Spawn pad sits on the floor in the open center-front of the hideout.
-- y is the center of the pad; the bottom of the pad is on the floor top.
Hideout.SPAWN = {
	x = 0,
	y = 0.25,
	z = 12,
	width = 8,
	height = 0.5,
	depth = 8,
}

-- Character root height above the spawn pad when a fallen character is put back.
Hideout.SPAWN_RESET_HEIGHT = 4.5

-- Interactive stations. Each one gets a ProximityPrompt and opens a UI screen.
-- front = 1 means the usable face points toward +Z (back wall stations).
-- front = -1 means the usable face points toward -Z (front wall garage door).
Hideout.STATIONS = {
	{
		id = "jobBoard",
		name = "JobBoardTable",
		objectText = "Job Board",
		actionText = "OPEN LOBBIES",
		x = -20,
		y = 1.5,
		z = -20.5,
		sx = 6,
		sy = 3,
		sz = 2.5,
		front = 1,
		rgb = PALETTE.charcoalLight,
	},
	{
		id = "classes",
		name = "ClassTerminal",
		objectText = "Class Terminal",
		actionText = "OPEN CLASSES",
		x = -7,
		y = 2,
		z = -22,
		sx = 2.5,
		sy = 4,
		sz = 1.5,
		front = 1,
		rgb = PALETTE.deepBlueLight,
	},
	{
		id = "daily",
		name = "DailySafe",
		objectText = "Daily Safe",
		actionText = "OPEN DAILY REWARD",
		x = 7,
		y = 1.75,
		z = -21,
		sx = 3,
		sy = 3.5,
		sz = 3,
		front = 1,
		rgb = PALETTE.charcoalLight,
	},
	{
		id = "cosmetics",
		name = "CosmeticsRack",
		objectText = "Cosmetics Rack",
		actionText = "OPEN COSMETICS",
		x = 20,
		y = 2.5,
		z = -22,
		sx = 4,
		sy = 5,
		sz = 1,
		front = 1,
		rgb = PALETTE.deepBlue,
	},
	{
		id = "startRun",
		name = "GarageDoor",
		objectText = "Start Run (Milestone 2)",
		actionText = "CHECK",
		x = 0,
		y = 5,
		z = 23.75,
		sx = 12,
		sy = 10,
		sz = 0.5,
		front = -1,
		rgb = PALETTE.charcoalLight,
	},
}

-- Parked van decoration near the left side. Clear floor stays open in the middle.
Hideout.VAN = {
	x = -18,
	z = 4,
	bodyWidth = 12,
	bodyHeight = 4.5,
	bodyDepth = 5.5,
}

-- Crate piles for mood. Each entry is a cube centered at x, y, z with size s.
Hideout.CRATES = {
	{ x = 17, y = 1.25, z = 6, s = 2.5 },
	{ x = 19.8, y = 1.25, z = 6.4, s = 2.5 },
	{ x = 18.4, y = 3.75, z = 6.2, s = 2.5 },
	{ x = 15, y = 1, z = -6, s = 2 },
}

-- Ceiling lamps. Kept to three real-time lights for mid-range phones.
Hideout.LAMPS = {
	{ x = 0, y = 14.5, z = 0, rgb = PALETTE.gold, range = 40, brightness = 1.6 },
	{ x = 0, y = 13.5, z = 20, rgb = PALETTE.alarmRed, range = 24, brightness = 1.4 },
	{ x = -16, y = 14, z = -14, rgb = PALETTE.gold, range = 28, brightness = 1.0 },
}

-- True when the point (x, z) is over the interior floor.
function Hideout.isOnFloor(x: number, z: number): boolean
	local halfWidth = Hideout.FLOOR.width / 2
	local halfDepth = Hideout.FLOOR.depth / 2
	return x >= -halfWidth and x <= halfWidth and z >= -halfDepth and z <= halfDepth
end

-- True when a character at height y has fallen below the map.
function Hideout.shouldReset(y: number): boolean
	return y < Config.HIDEOUT.FALL_RESET_HEIGHT
end

-- Roblox removes parts below this height. Must stay far below the floor and reset height.
function Hideout.fallenPartsDestroyHeight(): number
	return Config.HIDEOUT.FALLEN_PARTS_DESTROY_HEIGHT
end

return Hideout
