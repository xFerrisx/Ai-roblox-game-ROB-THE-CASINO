--!strict
--[[
	RunLayout.luau

	Pure layout data and rules for a casino run (Milestone 2). No Roblox APIs here,
	so every rule can be tested headlessly. The server builds the parts from this
	data in src/server/RunWorld.luau.

	Template (docs/DESIGN.md section 5.2):
	- Fixed zones and fixed connections:
	  entrance -> lobby -> gamingFloor -> backOfHouse -> vaultWing
	  backOfHouse -> loadingDock (with the van)
	- The vault wing is always the deepest room from the entrance.
	- Each zone has two or three room variants (size and low-poly props).
	- A run seed picks one variant per zone. Same seed gives the same layout.

	All numbers are placeholders for the prototype.
]]

local PALETTE: any = {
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
	carpet = { 52, 22, 26 },
	marbleGreen = { 18, 42, 36 },
}

local ZONE_ORDER: any = {
	"entrance",
	"lobby",
	"gamingFloor",
	"backOfHouse",
	"vaultWing",
	"loadingDock",
}

-- Fixed template connections. Order is south to north, then the dock branch.
local BASE_EDGES: any = {
	{ "entrance", "lobby" },
	{ "lobby", "gamingFloor" },
	{ "gamingFloor", "backOfHouse" },
	{ "backOfHouse", "vaultWing" },
	{ "backOfHouse", "loadingDock" },
}

-- Which walls of each zone have a doorway.
local ZONE_DOORS: any = {
	entrance = { "S", "N" },
	lobby = { "S", "N" },
	gamingFloor = { "S", "N" },
	backOfHouse = { "S", "N", "E" },
	vaultWing = { "S" },
	loadingDock = { "W" },
}

-- One real-time lamp per room. Shadows stay off for mid-range phones.
local LAMPS: any = {
	entrance = { color = "gold", brightness = 1.1, range = 34 },
	lobby = { color = "gold", brightness = 1.2, range = 40 },
	gamingFloor = { color = "deepBlueLight", brightness = 1.3, range = 44 },
	backOfHouse = { color = "alarmRed", brightness = 1.0, range = 36 },
	vaultWing = { color = "gold", brightness = 1.4, range = 38 },
	loadingDock = { color = "alarmRedDark", brightness = 1.0, range = 34 },
}

-- Room variants. width and depth are interior sizes in studs, centered on (0, 0)
-- in room space. props are boxes: px, pz from room center, sx, sy, sz in studs,
-- color is a PALETTE key. Props sit on the floor (y = sy / 2).
local ZONES: any = {
	entrance = {
		displayName = "Entrance",
		variants = {
			{
				id = "glassDoors",
				name = "Glass Doors",
				width = 28,
				depth = 22,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -10, pz = -7, sx = 4, sy = 4, sz = 3, color = "charcoalLight" },
					{ px = 10, pz = -7, sx = 4, sy = 4, sz = 3, color = "charcoalLight" },
					{ px = -10, pz = 7, sx = 3, sy = 3, sz = 3, color = "deepBlueLight" },
					{ px = 10, pz = 7, sx = 3, sy = 3, sz = 3, color = "deepBlueLight" },
				},
			},
			{
				id = "marbleSteps",
				name = "Marble Steps",
				width = 32,
				depth = 24,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -12, pz = -8, sx = 4, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 12, pz = -8, sx = 4, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -11, pz = 8, sx = 5, sy = 3, sz = 3, color = "charcoalLight" },
					{ px = 11, pz = 8, sx = 5, sy = 3, sz = 3, color = "charcoalLight" },
				},
			},
			{
				id = "serviceAlley",
				name = "Service Alley",
				width = 26,
				depth = 20,
				wall = "deepBlue",
				floor = "charcoal",
				props = {
					{ px = -9, pz = -6, sx = 3, sy = 4, sz = 3, color = "charcoalLight" },
					{ px = 9, pz = -6, sx = 3, sy = 4, sz = 3, color = "charcoalLight" },
				},
			},
		},
	},
	lobby = {
		displayName = "Lobby",
		variants = {
			{
				id = "redCarpet",
				name = "Red Carpet",
				width = 36,
				depth = 26,
				wall = "deepBlue",
				floor = "carpet",
				props = {
					{ px = -13, pz = -8, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 13, pz = -8, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -13, pz = 8, sx = 4, sy = 3, sz = 4, color = "goldDark" },
					{ px = 13, pz = 8, sx = 4, sy = 3, sz = 4, color = "goldDark" },
				},
			},
			{
				id = "marbleHall",
				name = "Marble Hall",
				width = 40,
				depth = 28,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -15, pz = -9, sx = 5, sy = 5, sz = 5, color = "deepBlueLight" },
					{ px = 15, pz = -9, sx = 5, sy = 5, sz = 5, color = "deepBlueLight" },
					{ px = -14, pz = 9, sx = 6, sy = 3, sz = 3, color = "charcoalLight" },
					{ px = 14, pz = 9, sx = 6, sy = 3, sz = 3, color = "charcoalLight" },
				},
			},
			{
				id = "blueLounge",
				name = "Blue Lounge",
				width = 34,
				depth = 24,
				wall = "deepBlueLight",
				floor = "deepBlue",
				props = {
					{ px = -11, pz = -7, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 11, pz = -7, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 11, pz = 7, sx = 3, sy = 3, sz = 4, color = "goldDark" },
				},
			},
		},
	},
	gamingFloor = {
		displayName = "Gaming Floor",
		variants = {
			{
				id = "slotRows",
				name = "Slot Rows",
				width = 44,
				depth = 34,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -16, pz = -11, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 16, pz = -11, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -16, pz = 11, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 16, pz = 11, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -10, pz = 0, sx = 4, sy = 3, sz = 6, color = "marbleGreen" },
					{ px = 10, pz = 0, sx = 4, sy = 3, sz = 6, color = "marbleGreen" },
				},
			},
			{
				id = "cardTables",
				name = "Card Tables",
				width = 48,
				depth = 36,
				wall = "charcoal",
				floor = "carpet",
				props = {
					{ px = -18, pz = -12, sx = 6, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 18, pz = -12, sx = 6, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -18, pz = 12, sx = 6, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 18, pz = 12, sx = 6, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -11, pz = 0, sx = 5, sy = 3, sz = 7, color = "charcoalLight" },
					{ px = 11, pz = 0, sx = 5, sy = 3, sz = 7, color = "charcoalLight" },
				},
			},
			{
				id = "rouletteRow",
				name = "Roulette Row",
				width = 40,
				depth = 30,
				wall = "deepBlue",
				floor = "blackMarble",
				props = {
					{ px = -14, pz = -9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 14, pz = -9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -14, pz = 9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 14, pz = 9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -9, pz = 0, sx = 4, sy = 3, sz = 5, color = "goldDark" },
					{ px = 9, pz = 0, sx = 4, sy = 3, sz = 5, color = "goldDark" },
				},
			},
		},
	},
	backOfHouse = {
		displayName = "Back of House",
		variants = {
			{
				id = "securityHub",
				name = "Security Hub",
				width = 34,
				depth = 26,
				wall = "charcoal",
				floor = "charcoal",
				props = {
					{ px = -12, pz = -8, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 12, pz = -8, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -11, pz = 8, sx = 4, sy = 4, sz = 4, color = "alarmRedDark" },
					{ px = 11, pz = 8, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
				},
			},
			{
				id = "staffHall",
				name = "Staff Hall",
				width = 30,
				depth = 24,
				wall = "charcoalLight",
				floor = "charcoal",
				props = {
					{ px = -10, pz = -7, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 10, pz = -7, sx = 4, sy = 4, sz = 4, color = "deepBlueLight" },
					{ px = -10, pz = 7, sx = 4, sy = 3, sz = 4, color = "alarmRedDark" },
					{ px = 10, pz = 7, sx = 4, sy = 3, sz = 4, color = "charcoalLight" },
				},
			},
			{
				id = "cameraRoom",
				name = "Camera Room",
				width = 38,
				depth = 28,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -14, pz = -9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = 14, pz = -9, sx = 5, sy = 5, sz = 4, color = "deepBlueLight" },
					{ px = -13, pz = 9, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 13, pz = 9, sx = 5, sy = 4, sz = 4, color = "alarmRedDark" },
				},
			},
		},
	},
	vaultWing = {
		displayName = "Vault Wing",
		variants = {
			{
				id = "goldVault",
				name = "Gold Vault",
				width = 28,
				depth = 22,
				wall = "deepBlue",
				floor = "blackMarble",
				props = {
					{ px = -9, pz = -6, sx = 4, sy = 5, sz = 4, color = "goldDark" },
					{ px = 9, pz = -6, sx = 4, sy = 5, sz = 4, color = "goldDark" },
					{ px = -9, pz = 6, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 9, pz = 6, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
				},
			},
			{
				id = "deepVault",
				name = "Deep Vault",
				width = 32,
				depth = 24,
				wall = "deepBlueLight",
				floor = "blackMarble",
				props = {
					{ px = -11, pz = -7, sx = 5, sy = 5, sz = 4, color = "goldDark" },
					{ px = 11, pz = -7, sx = 5, sy = 5, sz = 4, color = "goldDark" },
					{ px = -11, pz = 7, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = 11, pz = 7, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
				},
			},
			{
				id = "depositBoxes",
				name = "Deposit Boxes",
				width = 26,
				depth = 20,
				wall = "charcoal",
				floor = "blackMarble",
				props = {
					{ px = -8, pz = -5, sx = 3, sy = 5, sz = 4, color = "goldDark" },
					{ px = 8, pz = -5, sx = 3, sy = 5, sz = 4, color = "goldDark" },
				},
			},
		},
	},
	loadingDock = {
		displayName = "Loading Dock",
		variants = {
			{
				id = "openBay",
				name = "Open Bay",
				width = 34,
				depth = 26,
				wall = "charcoal",
				floor = "charcoal",
				props = {
					{ px = -14, pz = -9, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -14, pz = 9, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -2, pz = -10, sx = 4, sy = 3, sz = 3, color = "goldDark" },
				},
			},
			{
				id = "tightDock",
				name = "Tight Dock",
				width = 38,
				depth = 28,
				wall = "deepBlue",
				floor = "blackMarble",
				props = {
					{ px = -16, pz = -10, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -16, pz = 10, sx = 5, sy = 4, sz = 4, color = "charcoalLight" },
				},
			},
			{
				id = "crateDock",
				name = "Crate Dock",
				width = 32,
				depth = 24,
				wall = "charcoal",
				floor = "charcoal",
				props = {
					{ px = -13, pz = -8, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -13, pz = 8, sx = 4, sy = 4, sz = 4, color = "charcoalLight" },
					{ px = -4, pz = -9, sx = 4, sy = 3, sz = 3, color = "goldDark" },
				},
			},
		},
	},
}

local RunLayout: any = {}

RunLayout.PALETTE = PALETTE
RunLayout.ZONE_ORDER = ZONE_ORDER
RunLayout.BASE_EDGES = BASE_EDGES
RunLayout.ZONE_DOORS = ZONE_DOORS
RunLayout.LAMPS = LAMPS
RunLayout.ZONES = ZONES

local EPSILON = 0.001

local function gcd(a: number, b: number): number
	while b ~= 0 do
		a, b = b, a % b
	end
	return a
end

-- Number of possible variant combinations across all zones.
local function totalCombinations(): number
	local total = 1
	for _, zoneId in ipairs(ZONE_ORDER) do
		total *= #ZONES[zoneId].variants
	end
	return total
end

-- Picks one variant index per zone from a seed. The seed is mapped through an
-- affine step (mod the number of combinations) that is coprime to the total, so
-- neighboring seeds always give different combinations. Same seed, same layout.
local function pickVariants(seed: number): { number }
	local total = totalCombinations()
	local multiplier = 7919
	while gcd(multiplier, total) ~= 1 do
		multiplier += 2
	end
	local mix = (math.floor((seed % 100000007) * multiplier) + 104729) % total
	local picks: { number } = {}
	for _, zoneId in ipairs(ZONE_ORDER) do
		local count = #ZONES[zoneId].variants
		local index = (mix % count) + 1
		picks[zoneId] = index
		mix = math.floor(mix / count)
	end
	return picks
end

local function rectFromZone(zone: any): any
	return {
		minX = zone.x - zone.width / 2,
		maxX = zone.x + zone.width / 2,
		minZ = zone.z - zone.depth / 2,
		maxZ = zone.z + zone.depth / 2,
	}
end

local function rectsOverlap(a: any, b: any): boolean
	return a.minX < b.maxX - EPSILON
		and a.maxX > b.minX + EPSILON
		and a.minZ < b.maxZ - EPSILON
		and a.maxZ > b.minZ + EPSILON
end

local function insideRect(inner: any, outer: any, margin: number): boolean
	return inner.minX >= outer.minX + margin - EPSILON
		and inner.maxX <= outer.maxX - margin + EPSILON
		and inner.minZ >= outer.minZ + margin - EPSILON
		and inner.maxZ <= outer.maxZ - margin + EPSILON
end

-- Door clearance rectangle inside a room, just in front of one doorway.
local function doorClearance(rect: any, side: string, cfg: any): any
	local half = cfg.DOOR_WIDTH / 2
	local clear = cfg.PROP_DOOR_CLEARANCE
	if side == "N" then
		return { minX = -half, maxX = half, minZ = rect.minZ, maxZ = rect.minZ + clear }
	elseif side == "S" then
		return { minX = -half, maxX = half, minZ = rect.maxZ - clear, maxZ = rect.maxZ }
	elseif side == "W" then
		return { minX = rect.minX, maxX = rect.minX + clear, minZ = -half, maxZ = half }
	end
	return { minX = rect.maxX - clear, maxX = rect.maxX, minZ = -half, maxZ = half }
end

local function propsOverlap(a: any, b: any): boolean
	return rectsOverlap(a, b)
end

-- Builds one layout from a seed. Always validates before returning.
function RunLayout._build(seed: number, config: any): any
	local cfg = config.RUN_LAYOUT
	local thickness = cfg.WALL_THICKNESS
	local gap = cfg.CORRIDOR_LENGTH + thickness * 2
	local doorWidth = cfg.DOOR_WIDTH
	local doorHeight = cfg.DOOR_HEIGHT

	-- Pick one variant per zone.
	local chosen: any = {}
	local picks = pickVariants(seed)
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zoneDef = ZONES[zoneId]
		local variantIndex = picks[zoneId]
		chosen[zoneId] = { variantIndex = variantIndex, variant = zoneDef.variants[variantIndex] }
	end

	local zones: any = {}

	-- Column rooms: entrance, lobby, gamingFloor, backOfHouse, vaultWing.
	local column: any = { "entrance", "lobby", "gamingFloor", "backOfHouse", "vaultWing" }
	local cursor: number? = nil
	for _, zoneId in ipairs(column) do
		local variant = chosen[zoneId].variant
		local zone: any = {
			id = zoneId,
			variantId = variant.id,
			variantIndex = chosen[zoneId].variantIndex,
			variantCount = #ZONES[zoneId].variants,
			name = variant.name,
			x = 0,
			width = variant.width,
			depth = variant.depth,
			wallColor = PALETTE[variant.wall],
			floorColor = PALETTE[variant.floor],
			props = {},
			doors = {},
		}
		if cursor == nil then
			zone.z = 0
		else
			local maxZ = cursor - gap
			zone.z = maxZ - variant.depth / 2
		end
		cursor = zone.z - variant.depth / 2
		zones[zoneId] = zone
	end

	-- Loading dock sits east of the widest column room so it never overlaps.
	local widestRight = 0
	for _, zoneId in ipairs(column) do
		local zone = zones[zoneId]
		widestRight = math.max(widestRight, zone.x + zone.width / 2)
	end
	local dockVariant = chosen.loadingDock.variant
	local dockMinX = widestRight + gap
	zones.loadingDock = {
		id = "loadingDock",
		variantId = dockVariant.id,
		variantIndex = chosen.loadingDock.variantIndex,
		variantCount = #ZONES.loadingDock.variants,
		name = dockVariant.name,
		x = dockMinX + dockVariant.width / 2,
		z = zones.backOfHouse.z,
		width = dockVariant.width,
		depth = dockVariant.depth,
		wallColor = PALETTE[dockVariant.wall],
		floorColor = PALETTE[dockVariant.floor],
		props = {},
		doors = {},
	}

	-- Doors, prop world positions, and rectangles for every zone.
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = zones[zoneId]
		local variant = chosen[zoneId].variant
		for _, side in ipairs(ZONE_DOORS[zoneId]) do
			table.insert(zone.doors, { side = side, width = doorWidth, height = doorHeight })
		end
		for _, localProp in ipairs(variant.props) do
			local sx, sy, sz = localProp.sx, localProp.sy, localProp.sz
			table.insert(zone.props, {
				x = zone.x + localProp.px,
				z = zone.z + localProp.pz,
				sx = sx,
				sy = sy,
				sz = sz,
				color = PALETTE[localProp.color],
			})
		end
		zone.rect = rectFromZone(zone)
	end

	-- Corridors: one per fixed template edge.
	local corridors = {}
	local function addCorridor(fromId: string, toId: string, axis: string, corridor: any)
		corridor.id = "corridor_" .. fromId .. "_" .. toId
		corridor.from = fromId
		corridor.to = toId
		corridor.axis = axis
		table.insert(corridors, corridor)
	end
	for index = 1, #column - 1 do
		local southId = column[index]
		local northId = column[index + 1]
		local south = zones[southId]
		local north = zones[northId]
		local maxX = doorWidth / 2
		addCorridor(southId, northId, "Z", {
			minX = -maxX,
			maxX = maxX,
			minZ = north.rect.maxZ + thickness,
			maxZ = south.rect.minZ - thickness,
		})
	end
	local back = zones.backOfHouse
	local dock = zones.loadingDock
	addCorridor("backOfHouse", "loadingDock", "X", {
		minX = back.rect.maxX + thickness,
		maxX = dock.rect.minX - thickness,
		minZ = back.z - doorWidth / 2,
		maxZ = back.z + doorWidth / 2,
	})

	-- Spawn point: outside, in front of the entrance south door. North is -Z,
	-- so outside is at +Z.
	local spawn = {
		x = 0,
		y = cfg.SPAWN_HEIGHT,
		z = zones.entrance.rect.maxZ + thickness + cfg.OUTSIDE_PAD_DEPTH / 2,
	}

	-- Van on the loading dock, toward the east wall, clear of the west door.
	local van = {
		x = dock.rect.maxX - 7,
		z = dock.z,
		width = cfg.VAN_WIDTH,
		height = cfg.VAN_HEIGHT,
		depth = cfg.VAN_DEPTH,
	}
	van.minX = van.x - van.width / 2
	van.maxX = van.x + van.width / 2
	van.minZ = van.z - van.depth / 2
	van.maxZ = van.z + van.depth / 2

	local signatureParts = {}
	for _, zoneId in ipairs(ZONE_ORDER) do
		table.insert(signatureParts, zoneId .. "=" .. zones[zoneId].variantId)
	end

	local seedWidth = cfg.SEED_LENGTH
	local seedText = string.format("%0" .. tostring(seedWidth) .. "d", seed)

	return {
		seed = seed,
		seedText = seedText,
		signature = table.concat(signatureParts, "|"),
		zones = zones,
		zoneOrder = table.clone(ZONE_ORDER),
		edges = table.clone(BASE_EDGES),
		corridors = corridors,
		spawn = spawn,
		van = van,
	}
end

-- BFS depth from the entrance over the layout edges. Returns depths and parents.
local function computeDepths(layout: any): (any, any)
	local depths: any = { entrance = 0 }
	local parent: any = {}
	local queue: any = { "entrance" }
	local head = 1
	local edges: any = layout.edges or {}
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, edge in ipairs(edges) do
			local a = edge[1]
			local b = edge[2]
			local nextZone = nil
			if a == current then
				nextZone = b
			elseif b == current then
				nextZone = a
			end
			if nextZone ~= nil and depths[nextZone] == nil then
				depths[nextZone] = depths[current] + 1
				parent[nextZone] = current
				table.insert(queue, nextZone)
			end
		end
	end
	return depths, parent
end

local function hasPath(parent: any, target: string): boolean
	local current: any = target
	local guard = 0
	while current ~= nil and guard < 100 do
		if current == "entrance" then
			return true
		end
		current = parent[current]
		guard += 1
	end
	return false
end

local function sameEdges(layout: any): boolean
	local expected: any = {}
	for _, edge in ipairs(BASE_EDGES) do
		expected[edge[1] .. "|" .. edge[2]] = true
	end
	local seen: any = {}
	if type(layout.edges) ~= "table" or #layout.edges ~= #BASE_EDGES then
		return false
	end
	local edges: any = layout.edges
	for _, edge in ipairs(edges) do
		if type(edge) ~= "table" or type(edge[1]) ~= "string" or type(edge[2]) ~= "string" then
			return false
		end
		local key = edge[1] .. "|" .. edge[2]
		if expected[key] ~= true or seen[key] == true then
			return false
		end
		seen[key] = true
	end
	return true
end

-- Checks every rule that must always hold. Returns ok and a list of errors.
function RunLayout.validate(layout: any, config: any): (boolean, { string })
	local cfg = config.RUN_LAYOUT
	local errors: { string } = {}
	local function addError(message: string)
		table.insert(errors, message)
	end

	if type(layout) ~= "table" or type(layout.zones) ~= "table" then
		return false, { "layout is missing" }
	end

	-- Zones: every zone present exactly once, nothing extra.
	local zoneCount = 0
	local vaultCount = 0
	for zoneId in pairs(layout.zones) do
		zoneCount += 1
		if zoneId == "vaultWing" then
			vaultCount += 1
		end
	end
	if zoneCount ~= #ZONE_ORDER then
		addError(string.format("expected %d zones, found %d", #ZONE_ORDER, zoneCount))
	end
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		if zone == nil then
			addError("missing zone: " .. zoneId)
		else
			local def = ZONES[zoneId]
			local variants: any = def.variants
			local variant = nil
			for _, entry in ipairs(variants) do
				if entry.id == zone.variantId then
					variant = entry
				end
			end
			if variant == nil then
				addError(zoneId .. " has an unknown variant: " .. tostring(zone.variantId))
			else
				if zone.width ~= variant.width or zone.depth ~= variant.depth then
					addError(zoneId .. " size does not match its variant")
				end
			end
			if type(zone.x) ~= "number" or type(zone.z) ~= "number" then
				addError(zoneId .. " has no position")
			end
			if variant ~= nil and #variant.props ~= #(zone.props or {}) then
				addError(zoneId .. " prop count does not match its variant")
			end
		end
	end
	if vaultCount ~= 1 then
		addError("exactly one vault wing is required")
	end

	if #errors > 0 then
		return false, errors
	end

	-- Recompute rectangles from positions so tampering is caught.
	local rects: any = {}
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		rects[zoneId] = rectFromZone(zone)
		zone.rect = rects[zoneId]
	end

	-- No two rooms overlap.
	for i = 1, #ZONE_ORDER do
		for j = i + 1, #ZONE_ORDER do
			local a = ZONE_ORDER[i]
			local b = ZONE_ORDER[j]
			if rectsOverlap(rects[a], rects[b]) then
				addError("zones overlap: " .. a .. " and " .. b)
			end
		end
	end

	-- Corridors must not overlap any room, and must be wide enough to walk.
	local allCorridors: any = layout.corridors or {}
	for _, corridor in ipairs(allCorridors) do
		if corridor.maxX - corridor.minX < cfg.MIN_DOOR_WIDTH and corridor.axis == "Z" then
			addError("corridor too narrow: " .. tostring(corridor.id))
		end
		if corridor.maxZ - corridor.minZ < cfg.MIN_DOOR_WIDTH and corridor.axis == "X" then
			addError("corridor too narrow: " .. tostring(corridor.id))
		end
		for _, zoneId in ipairs(ZONE_ORDER) do
			if rectsOverlap(corridor, rects[zoneId]) then
				addError("corridor overlaps room " .. zoneId)
			end
		end
	end
	for _, edge in ipairs(BASE_EDGES) do
		local id = "corridor_" .. edge[1] .. "_" .. edge[2]
		local found = false
		for _, corridor in ipairs(allCorridors) do
			if corridor.id == id then
				found = true
			end
		end
		if not found then
			addError("missing corridor for edge " .. edge[1] .. " - " .. edge[2])
		end
	end

	-- Connections are the fixed template. All zones must be reachable.
	if not sameEdges(layout) then
		addError("connections do not match the fixed template")
	end
	local depths, parent = computeDepths(layout)
	for _, zoneId in ipairs(ZONE_ORDER) do
		if depths[zoneId] == nil then
			addError("zone not reachable from entrance: " .. zoneId)
		end
	end
	if not hasPath(parent, "vaultWing") then
		addError("no walkable path from entrance to vault wing")
	end
	if not hasPath(parent, "loadingDock") then
		addError("no walkable path from entrance to loading dock")
	end

	-- Vault is at maximum depth from the entrance, and deep enough.
	local maxDepth = 0
	for _, zoneId in ipairs(ZONE_ORDER) do
		if depths[zoneId] ~= nil and depths[zoneId] > maxDepth then
			maxDepth = depths[zoneId]
		end
	end
	if depths.vaultWing ~= nil then
		if depths.vaultWing ~= maxDepth then
			addError("vault wing is not at maximum depth")
		end
		if depths.vaultWing < cfg.MIN_VAULT_DEPTH then
			addError("vault wing is not deep enough")
		end
	end

	-- Doorways exist and are walkable.
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		local doors: any = zone.doors or {}
		local seen: any = {}
		for _, door in ipairs(doors) do
			seen[door.side] = true
			if door.width < cfg.MIN_DOOR_WIDTH or door.height < cfg.MIN_DOOR_HEIGHT then
				addError(zoneId .. " has a doorway that is too small")
			end
		end
		for _, side in ipairs(ZONE_DOORS[zoneId]) do
			if seen[side] ~= true then
				addError(zoneId .. " is missing its " .. side .. " doorway")
			end
		end
	end

	-- Dock and van exist. Van sits inside the dock and does not block a doorway.
	local van = layout.van
	if type(van) ~= "table" then
		addError("loading dock van is missing")
	else
		local vanRect = {
			minX = van.x - van.width / 2,
			maxX = van.x + van.width / 2,
			minZ = van.z - van.depth / 2,
			maxZ = van.z + van.depth / 2,
		}
		if not insideRect(vanRect, rects.loadingDock, 1) then
			addError("van is not inside the loading dock")
		end
		for _, side in ipairs(ZONE_DOORS.loadingDock) do
			local clearance = doorClearance(rects.loadingDock, side, cfg)
			if rectsOverlap(vanRect, clearance) then
				addError("van blocks the dock doorway")
			end
		end
	end

	-- Props sit inside their room and never block a doorway.
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		local rect = rects[zoneId]
		local seenProps: { any } = {}
		local props: any = zone.props or {}
		for _, prop in ipairs(props) do
			local propRect = {
				minX = prop.x - prop.sx / 2,
				maxX = prop.x + prop.sx / 2,
				minZ = prop.z - prop.sz / 2,
				maxZ = prop.z + prop.sz / 2,
			}
			if not insideRect(propRect, rect, 0.5) then
				addError(zoneId .. " has a prop outside the room")
			end
			for _, side in ipairs(ZONE_DOORS[zoneId]) do
				local clearance = doorClearance(rect, side, cfg)
				if propsOverlap(propRect, clearance) then
					addError(zoneId .. " has a prop blocking the " .. side .. " doorway")
				end
			end
			for _, otherRect in ipairs(seenProps) do
				if propsOverlap(propRect, otherRect) then
					addError(zoneId .. " has overlapping props")
				end
			end
			table.insert(seenProps, propRect)
		end
	end

	-- Spawn point is outside, in front of the entrance.
	local spawn = layout.spawn
	if type(spawn) ~= "table" then
		addError("spawn point is missing")
	else
		for _, zoneId in ipairs(ZONE_ORDER) do
			local r = rects[zoneId]
			if spawn.x > r.minX and spawn.x < r.maxX and spawn.z > r.minZ and spawn.z < r.maxZ then
				addError("spawn point is inside " .. zoneId)
			end
		end
		if spawn.z <= rects.entrance.maxZ then
			addError("spawn point is not outside the entrance")
		end
	end

	-- Keep real-time lights low for mid-range phones.
	local lampCount = 0
	for _ in pairs(LAMPS) do
		lampCount += 1
	end
	if lampCount > cfg.MAX_REALTIME_LIGHTS then
		addError("too many real-time lights")
	end

	return #errors == 0, errors
end

-- Generates a layout for a seed and validates it. Retries with derived seeds if a
-- layout ever fails validation. Returns the layout, or nil and errors.
function RunLayout.generate(seed: number, config: any): (any, { string })
	if type(seed) ~= "number" or seed ~= math.floor(seed) or seed < 0 then
		seed = 1
	end
	local cfg = config.RUN_LAYOUT
	local attempts = math.max(1, cfg.GENERATE_ATTEMPTS or 1)
	local lastErrors: { string } = {}
	for attempt = 0, attempts - 1 do
		local usedSeed = seed + attempt * 7919
		local layout = RunLayout._build(usedSeed, config)
		local ok, errors = RunLayout.validate(layout, config)
		if ok then
			layout.validated = true
			return layout, errors
		end
		lastErrors = errors
	end
	return nil, lastErrors
end

-- A short text that changes when any zone variant changes.
function RunLayout.signature(layout: any): string
	if type(layout) ~= "table" or type(layout.zones) ~= "table" then
		return ""
	end
	local parts = {}
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		table.insert(parts, zoneId .. "=" .. tostring(if zone ~= nil then zone.variantId else "?"))
	end
	return table.concat(parts, "|")
end

-- True when (x, z) is within radius of the rectangle edge.
local function rectInRange(rect: any, x: number, z: number, radius: number): boolean
	local dx = 0
	if x < rect.minX then
		dx = rect.minX - x
	elseif x > rect.maxX then
		dx = x - rect.maxX
	end
	local dz = 0
	if z < rect.minZ then
		dz = rect.minZ - z
	elseif z > rect.maxZ then
		dz = z - rect.maxZ
	end
	return dx * dx + dz * dz <= radius * radius
end

-- Space ids (zone ids and corridor ids) whose edge is within radius of any of the
-- given points. Used by the server to reveal only the nearby parts to clients.
-- Points are in layout space (before the world origin offset).
function RunLayout.spacesWithin(layout: any, positions: { any }, radius: number): { string }
	local result: { string } = {}
	if type(layout) ~= "table" or type(positions) ~= "table" then
		return result
	end
	for _, zoneId in ipairs(ZONE_ORDER) do
		local zone = layout.zones[zoneId]
		if zone ~= nil then
			local rect = rectFromZone(zone)
			for _, point in ipairs(positions) do
				if rectInRange(rect, point.x, point.z, radius) then
					table.insert(result, zoneId)
					break
				end
			end
		end
	end
	local corridors: any = layout.corridors or {}
	for _, corridor in ipairs(corridors) do
		local hit = false
		for _, point in ipairs(positions) do
			if rectInRange(corridor, point.x, point.z, radius) then
				hit = true
				break
			end
		end
		if hit then
			table.insert(result, corridor.id)
		end
	end
	return result
end

-- Returns the world position of the entrance spawn for a layout placed at an origin.
function RunLayout.spawnPosition(layout: any, origin: any): any
	local spawn = layout.spawn
	return {
		x = origin.x + spawn.x,
		y = spawn.y,
		z = origin.z + spawn.z,
	}
end

return RunLayout
