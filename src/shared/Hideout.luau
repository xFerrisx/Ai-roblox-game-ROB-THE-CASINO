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
		objectText = "Garage Door",
		actionText = "START RUN",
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

-- Physical pieces of the tunnel as plain boxes. Each piece is centered at pos and sized by size.
-- role tells World which material and color to use. Pure data so tests can check the geometry.
-- Coordinates: hub floor top at y = 0. Hub walls are 8 high, hall walls 6 high.
function Hideout.tunnelPieces(): { { name: string, role: string, size: { number }, pos: { number } } }
	local tunnel = Hideout.TUNNEL
	local hub = tunnel.hub
	local hall = tunnel.hall
	local hubHalf = hub.width / 2
	local hubFront = hub.z - hub.depth / 2
	local hubBack = hub.z + hub.depth / 2
	local hallHalf = hall.width / 2
	local wallT = 0.5
	local pieces = {}

	local function add(name: string, role: string, sx: number, sy: number, sz: number, px: number, py: number, pz: number)
		table.insert(pieces, { name = name, role = role, size = { sx, sy, sz }, pos = { px, py, pz } })
	end

	local hallLength = hall.zStart - hall.zEnd
	local hallMidZ = (hall.zStart + hall.zEnd) / 2

	-- Floors. The hub floor and the hall floor sit at the same height.
	add("HubFloor", "floor", hub.width, 2, hub.depth, 0, -1, hub.z)
	add("HallFloor", "floor", hall.width, 2, hallLength, 0, -1, hallMidZ)

	-- Ceilings.
	add("HubCeiling", "ceiling", hub.width, wallT, hub.depth, 0, hub.height + wallT / 2, hub.z)
	add("HallCeiling", "ceiling", hall.width, wallT, hallLength, 0, hall.height + wallT / 2, hallMidZ)

	-- Hub outer walls (left, right, back) at full hub height.
	add("HubWallLeft", "wall", wallT, hub.height, hub.depth, -hubHalf, hub.height / 2, hub.z)
	add("HubWallRight", "wall", wallT, hub.height, hub.depth, hubHalf, hub.height / 2, hub.z)
	add("HubWallBack", "wall", hub.width, hub.height, wallT, 0, hub.height / 2, hubBack)

	-- Hub front wall with a gap in the middle where the hall starts.
	local gapHalf = hallHalf
	local sideWidth = hubHalf - gapHalf
	add("HubFrontLeft", "wall", sideWidth, hub.height, wallT, -(gapHalf + sideWidth / 2), hub.height / 2, hubFront)
	add("HubFrontRight", "wall", sideWidth, hub.height, wallT, gapHalf + sideWidth / 2, hub.height / 2, hubFront)

	-- Hall walls at hall height, running the full hall length.
	add("HallWallLeft", "wall", wallT, hall.height, hallLength, -hallHalf, hall.height / 2, hallMidZ)
	add("HallWallRight", "wall", wallT, hall.height, hallLength, hallHalf, hall.height / 2, hallMidZ)

	-- Hall end wall behind the start door.
	add("HallEnd", "wall", hall.width, hall.height, wallT, 0, hall.height / 2, hall.zEnd)

	-- Alcove frames: a counter and two posts on the hub side walls, at the alcove depth.
	for _, alcove in ipairs(tunnel.alcoves) do
		local faceX = alcove.side * hubHalf
		local inward = -alcove.side * (alcove.depth / 2)
		add(alcove.id .. "Counter", "alcove", alcove.depth, 1.2, alcove.width, faceX + inward, 1.2 / 2, alcove.z)
		add(alcove.id .. "PostA", "alcove", 0.4, alcove.height, 0.4, faceX + inward, alcove.height / 2, alcove.z - alcove.width / 2)
		add(alcove.id .. "PostB", "alcove", 0.4, alcove.height, 0.4, faceX + inward, alcove.height / 2, alcove.z + alcove.width / 2)
	end

	-- Lobby doors on the hall walls, each with a sign above showing 0/capacity.
	for _, door in ipairs(tunnel.lobbyDoors) do
		local faceX = door.side * hallHalf
		add("Door" .. door.capacity, "door", 0.4, 4, 3, faceX, 2, door.z)
		add("Sign" .. door.capacity, "sign", 0.3, 1, 2.4, faceX, 4.8, door.z)
	end

	-- Start Run door at the hall end.
	add("StartDoor", "door", hall.width - 0.6, 5, 0.4, 0, 2.5, tunnel.startDoor.z)

	return pieces
end

-- Text for a lobby door sign, such as "2/4" or "0/5", from the public lobby list.
-- Shows the fullest open lobby of that size so a forming crew is visible from the hall.
function Hideout.lobbySignText(publicLobbies: { any }?, capacity: number): string
	local best = 0
	if publicLobbies ~= nil then
		for _, lobby in ipairs(publicLobbies) do
			if lobby.maxPlayers == capacity and type(lobby.memberCount) == "number" then
				if lobby.memberCount > best then
					best = lobby.memberCount
				end
			end
		end
	end
	return string.format("%d/%d", best, capacity)
end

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

-- Underground tunnel layout (planned replacement for the single room above).
-- Data only for now: src/server/World.luau still builds the room. Later steps wire this in.
-- The tunnel runs along -Z from the spawn hub toward the garage door at the far end.
Hideout.TUNNEL = {
	hub = { x = 0, z = 12, width = 16, depth = 10, height = 8 },
	hall = { x = 0, zStart = 6, zEnd = -40, width = 6, height = 6 },
	-- Recessed alcoves in the hub walls. side = -1 is left (-X), side = 1 is right (+X).
	alcoves = {
		{ id = "cosmetics", side = -1, z = 12, width = 4, height = 4, depth = 2, actionText = "OPEN COSMETICS" },
		{ id = "supply", side = 1, z = 12, width = 4, height = 4, depth = 2, actionText = "OPEN SUPPLY" },
	},
	-- Lobby doors on both hall walls. capacity is the max crew size shown as 0/capacity.
	lobbyDoors = {
		{ capacity = 5, side = -1, z = -6 },
		{ capacity = 4, side = 1, z = -14 },
		{ capacity = 3, side = -1, z = -22 },
		{ capacity = 2, side = 1, z = -30 },
		{ capacity = 1, side = -1, z = -38 },
	},
	startDoor = { id = "startRun", z = -39.4, actionText = "START RUN" },
	-- Stations in the tunnel. Lobby doors are separate: they open the lobby browser.
	-- The cosmetics and supply stations sit in the alcoves; the rest are on the hub back wall.
	stations = {
		{ id = "classes", name = "ClassTerminal", objectText = "Class Terminal", actionText = "OPEN CLASSES", x = -5, y = 2, z = 16.5, sx = 2.5, sy = 4, sz = 1.5, front = -1, rgb = PALETTE.deepBlueLight },
		{ id = "daily", name = "DailySafe", objectText = "Daily Safe", actionText = "OPEN DAILY REWARD", x = 5, y = 1.75, z = 16.5, sx = 3, sy = 3.5, sz = 3, front = -1, rgb = PALETTE.charcoalLight },
		{ id = "cosmetics", name = "CosmeticsRack", objectText = "Cosmetics Rack", actionText = "OPEN COSMETICS", x = -6.5, y = 1.6, z = 12, sx = 1.5, sy = 3.2, sz = 3.5, front = 1, rgb = PALETTE.deepBlue },
		{ id = "supply", name = "SupplyCrate", objectText = "Supply Shop", actionText = "OPEN SUPPLY", x = 6.5, y = 1.6, z = 12, sx = 1.5, sy = 3.2, sz = 3.5, front = 1, rgb = PALETTE.charcoalLight },
		{ id = "startRun", name = "StartRunDoor", objectText = "Garage Door", actionText = "START RUN", x = 0, y = 2.5, z = -39.4, sx = 5.4, sy = 5, sz = 0.5, front = 1, rgb = PALETTE.charcoalLight },
	},
}

-- Lamps for the tunnel. Kept at four so phones stay within the real-time light budget.
Hideout.TUNNEL.lamps = {
	{ x = 0, y = 7, z = 12, rgb = PALETTE.gold, range = 22, brightness = 1.4 },
	{ x = 0, y = 5.5, z = -4, rgb = PALETTE.alarmRed, range = 16, brightness = 1.0 },
	{ x = 0, y = 5.5, z = -20, rgb = PALETTE.gold, range = 16, brightness = 1.0 },
	{ x = 0, y = 5.5, z = -36, rgb = PALETTE.alarmRed, range = 14, brightness = 1.0 },
}

return Hideout
