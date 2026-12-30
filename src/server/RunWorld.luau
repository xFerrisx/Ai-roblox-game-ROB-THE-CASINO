--!strict
--[[
	RunWorld.luau

	Builds the casino run map from a validated layout (src/shared/RunLayout.luau).

	Replication (Milestone 2, simplest honest version):
	- The server builds the FULL map in ServerStorage, which clients never receive.
	- A room or corridor model is copied into a Workspace folder only when a player
	  in that run is within Config.RUN_LAYOUT.SIGHT_RADIUS of it.
	- Rooms nobody has reached stay in ServerStorage, so clients never receive the
	  full layout.
	- When the run ends, the holder and the Workspace copies are destroyed.

	All parts are anchored, low-poly, and share one materials set. One real-time
	lamp per room, shadows off, for mid-range phones.
]]

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local RunWorld: any = {}

local HOLDER_FOLDER_NAME = "BankORobuxRunLayouts"
local REVEAL_FOLDER_PREFIX = "RunMap_"

-- Per-run data: { layout, origin, holder, revealFolder, revealed }
local runs: { [string]: any } = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	rgb: { number },
	material: Enum.Material?,
	canCollide: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = if canCollide == nil then true else canCollide
	part.Size = size
	part.Position = position
	part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	part.Material = material or Enum.Material.Concrete
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function addPointLight(
	parent: Instance,
	rgb: { number },
	lightRange: number,
	brightness: number
)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	light.Range = lightRange
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = parent
end

local function getHolderFolder(): Folder
	local existing = ServerStorage:FindFirstChild(HOLDER_FOLDER_NAME)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = HOLDER_FOLDER_NAME
	folder.Parent = ServerStorage
	return folder
end

-- Adds one wall along the X axis (north or south side) at zPosition.
-- When hasDoor is true, a centered doorway opening is left.
local function addWallX(
	parent: Instance,
	name: string,
	centerX: number,
	zPosition: number,
	spanX: number,
	thickness: number,
	wallHeight: number,
	doorWidth: number,
	doorHeight: number,
	hasDoor: boolean,
	rgb: { number }
)
	local function piece(pieceName: string, width: number, height: number, x: number, y: number)
		if width <= 0.01 or height <= 0.01 then
			return
		end
		makePart(
			parent,
			pieceName,
			Vector3.new(width, height, thickness),
			Vector3.new(x, y, zPosition),
			rgb,
			Enum.Material.Concrete
		)
	end
	if not hasDoor then
		piece(name, spanX, wallHeight, centerX, wallHeight / 2)
		return
	end
	local half = spanX / 2
	local halfDoor = doorWidth / 2
	local sideWidth = half - halfDoor
	piece(name .. "Left", sideWidth, wallHeight, centerX - halfDoor - sideWidth / 2, wallHeight / 2)
	piece(
		name .. "Right",
		sideWidth,
		wallHeight,
		centerX + halfDoor + sideWidth / 2,
		wallHeight / 2
	)
	piece(
		name .. "Lintel",
		doorWidth,
		wallHeight - doorHeight,
		centerX,
		doorHeight + (wallHeight - doorHeight) / 2
	)
end

-- Adds one wall along the Z axis (east or west side) at xPosition.
local function addWallZ(
	parent: Instance,
	name: string,
	centerZ: number,
	xPosition: number,
	spanZ: number,
	thickness: number,
	wallHeight: number,
	doorWidth: number,
	doorHeight: number,
	hasDoor: boolean,
	rgb: { number }
)
	local function piece(pieceName: string, depth: number, height: number, z: number, y: number)
		if depth <= 0.01 or height <= 0.01 then
			return
		end
		makePart(
			parent,
			pieceName,
			Vector3.new(thickness, height, depth),
			Vector3.new(xPosition, y, z),
			rgb,
			Enum.Material.Concrete
		)
	end
	if not hasDoor then
		piece(name, spanZ, wallHeight, centerZ, wallHeight / 2)
		return
	end
	local half = spanZ / 2
	local halfDoor = doorWidth / 2
	local sideDepth = half - halfDoor
	piece(
		name .. "North",
		sideDepth,
		wallHeight,
		centerZ - halfDoor - sideDepth / 2,
		wallHeight / 2
	)
	piece(
		name .. "South",
		sideDepth,
		wallHeight,
		centerZ + halfDoor + sideDepth / 2,
		wallHeight / 2
	)
	piece(
		name .. "Lintel",
		doorWidth,
		wallHeight - doorHeight,
		centerZ,
		doorHeight + (wallHeight - doorHeight) / 2
	)
end

local function doorSet(zone: any): any
	local set: any = {}
	local doors: any = zone.doors or {}
	for _, door in ipairs(doors) do
		set[door.side] = door
	end
	return set
end

local function buildVan(parent: Instance, layout: any, offset: any, palette: any)
	local van = layout.van
	local bodyBottom = 1.2
	local bodyCenterY = bodyBottom + van.height / 2
	local vx = offset.x + van.x
	local vz = offset.z + van.z
	makePart(
		parent,
		"VanBody",
		Vector3.new(van.width, van.height, van.depth),
		Vector3.new(vx, bodyCenterY, vz),
		palette.vanBody,
		Enum.Material.SmoothPlastic
	)
	makePart(
		parent,
		"VanWindshield",
		Vector3.new(0.2, 1.6, van.depth * 0.55),
		Vector3.new(vx - van.width / 2 - 0.1, bodyCenterY + 0.7, vz),
		palette.vanGlass,
		Enum.Material.Glass,
		false
	)
	for _, xSign in ipairs({ -1, 1 }) do
		for _, zSign in ipairs({ -1, 1 }) do
			makePart(
				parent,
				"VanWheel",
				Vector3.new(0.6, 1.4, 2.2),
				Vector3.new(vx + xSign * (van.width / 2), 0.7, vz + zSign * van.depth * 0.3),
				palette.tyre,
				Enum.Material.Rubber,
				false
			)
		end
	end
	for _, zSign in ipairs({ -1, 1 }) do
		makePart(
			parent,
			"VanHeadlight",
			Vector3.new(0.2, 0.6, 0.8),
			Vector3.new(vx - van.width / 2 - 0.1, bodyCenterY - 0.5, vz + zSign * van.depth * 0.32),
			palette.gold,
			Enum.Material.Neon,
			false
		)
		makePart(
			parent,
			"VanTailLight",
			Vector3.new(0.2, 0.6, 0.8),
			Vector3.new(vx + van.width / 2 + 0.1, bodyCenterY - 0.5, vz + zSign * van.depth * 0.32),
			palette.alarmRed,
			Enum.Material.Neon,
			false
		)
	end
end

local function buildZone(
	parent: Instance,
	zone: any,
	layout: any,
	offset: any,
	config: any,
	RunLayout: any
): any
	local cfg = config.RUN_LAYOUT
	local palette = RunLayout.PALETTE
	local model = Instance.new("Model")
	model.Name = zone.id
	model.Parent = parent

	local thickness = cfg.WALL_THICKNESS
	local wallHeight = cfg.WALL_HEIGHT
	local doorWidth = cfg.DOOR_WIDTH
	local doorHeight = cfg.DOOR_HEIGHT

	local rect = {
		minX = zone.x - zone.width / 2,
		maxX = zone.x + zone.width / 2,
		minZ = zone.z - zone.depth / 2,
		maxZ = zone.z + zone.depth / 2,
	}
	local cx = offset.x + zone.x
	local cz = offset.z + zone.z

	-- Floor. Top surface is at y = 0.
	local floorPart = makePart(
		model,
		"Floor",
		Vector3.new(zone.width, thickness, zone.depth),
		Vector3.new(cx, -thickness / 2, cz),
		zone.floorColor,
		Enum.Material.Slate
	)
	model.PrimaryPart = floorPart

	-- Walls with doorway openings.
	local doors = doorSet(zone)
	addWallX(
		model,
		"WallNorth",
		cx,
		offset.z + rect.minZ - thickness / 2,
		zone.width + thickness * 2,
		thickness,
		wallHeight,
		doorWidth,
		doorHeight,
		doors.N ~= nil,
		zone.wallColor
	)
	addWallX(
		model,
		"WallSouth",
		cx,
		offset.z + rect.maxZ + thickness / 2,
		zone.width + thickness * 2,
		thickness,
		wallHeight,
		doorWidth,
		doorHeight,
		doors.S ~= nil,
		zone.wallColor
	)
	addWallZ(
		model,
		"WallWest",
		cz,
		offset.x + rect.minX - thickness / 2,
		zone.depth,
		thickness,
		wallHeight,
		doorWidth,
		doorHeight,
		doors.W ~= nil,
		zone.wallColor
	)
	addWallZ(
		model,
		"WallEast",
		cz,
		offset.x + rect.maxX + thickness / 2,
		zone.depth,
		thickness,
		wallHeight,
		doorWidth,
		doorHeight,
		doors.E ~= nil,
		zone.wallColor
	)

	-- Props on the floor.
	local props: any = zone.props or {}
	for index, prop in ipairs(props) do
		makePart(
			model,
			"Prop" .. tostring(index),
			Vector3.new(prop.sx, prop.sy, prop.sz),
			Vector3.new(offset.x + prop.x, prop.sy / 2, offset.z + prop.z),
			prop.color,
			Enum.Material.SmoothPlastic
		)
	end

	-- One real-time lamp per room.
	local lamp = RunLayout.LAMPS[zone.id]
	if lamp ~= nil then
		local lampRgb = palette[lamp.color]
		local bulb = makePart(
			model,
			"Lamp",
			Vector3.new(2.2, 0.3, 2.2),
			Vector3.new(cx, wallHeight - 0.6, cz),
			lampRgb,
			Enum.Material.Neon,
			false
		)
		addPointLight(bulb, lampRgb, lamp.range, lamp.brightness)
	end

	-- Zone details.
	if zone.id == "entrance" then
		-- Outside pad in front of the entrance (south, +Z).
		local padZ = offset.z + rect.maxZ + thickness + cfg.OUTSIDE_PAD_DEPTH / 2
		makePart(
			model,
			"OutsidePad",
			Vector3.new(cfg.OUTSIDE_PAD_WIDTH, thickness, cfg.OUTSIDE_PAD_DEPTH),
			Vector3.new(offset.x + zone.x, -thickness / 2, padZ),
			palette.charcoalLight,
			Enum.Material.Concrete
		)
		-- Gold casino sign and red alarm strip over the front door.
		local facadeZ = offset.z + rect.maxZ + thickness + 0.2
		makePart(
			model,
			"CasinoSign",
			Vector3.new(doorWidth + 2, 1.4, 0.3),
			Vector3.new(cx, doorHeight + 1.3, facadeZ),
			palette.gold,
			Enum.Material.Neon,
			false
		)
		makePart(
			model,
			"AlarmStrip",
			Vector3.new(doorWidth + 1.6, 0.35, 0.25),
			Vector3.new(cx, doorHeight + 0.4, facadeZ),
			palette.alarmRed,
			Enum.Material.Neon,
			false
		)
		-- Exit sign near the spawn point: walking back here leaves the run.
		local sign = makePart(
			model,
			"LeaveRunSign",
			Vector3.new(3, 3, 0.6),
			Vector3.new(offset.x + zone.x - 7, 2.5, offset.z + layout.spawn.z - 1.5),
			palette.charcoalLight,
			Enum.Material.Metal
		)
		sign:SetAttribute("RunAction", "leaveRun")
		makePart(
			model,
			"LeaveRunGlow",
			Vector3.new(2.4, 0.25, 0.14),
			Vector3.new(sign.Position.X, sign.Position.Y + 1.2, sign.Position.Z + 0.38),
			palette.gold,
			Enum.Material.Neon,
			false
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Prompt"
		prompt.ActionText = "LEAVE RUN"
		prompt.ObjectText = "Exit to Hideout"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Default
		prompt.Parent = sign
	elseif zone.id == "vaultWing" then
		-- Warm gold vault door on the north wall.
		local doorFaceZ = offset.z + rect.minZ + 0.3
		makePart(
			model,
			"VaultDoor",
			Vector3.new(6, 8, 0.5),
			Vector3.new(cx, 4, doorFaceZ),
			palette.goldDark,
			Enum.Material.Metal
		)
		makePart(
			model,
			"VaultDoorTrim",
			Vector3.new(6.8, 0.4, 0.3),
			Vector3.new(cx, 8.4, doorFaceZ + 0.1),
			palette.gold,
			Enum.Material.Neon,
			false
		)
	elseif zone.id == "loadingDock" then
		buildVan(model, layout, offset, palette)
	end

	return model
end

local function buildCorridor(
	parent: Instance,
	corridor: any,
	offset: any,
	config: any,
	RunLayout: any
): any
	local cfg = config.RUN_LAYOUT
	local palette = RunLayout.PALETTE
	local model = Instance.new("Model")
	model.Name = corridor.id
	model.Parent = parent

	local thickness = cfg.WALL_THICKNESS
	local wallHeight = cfg.WALL_HEIGHT
	local width = corridor.maxX - corridor.minX
	local depth = corridor.maxZ - corridor.minZ
	local cx = offset.x + (corridor.minX + corridor.maxX) / 2
	local cz = offset.z + (corridor.minZ + corridor.maxZ) / 2

	local floorPart = makePart(
		model,
		"Floor",
		Vector3.new(width, thickness, depth),
		Vector3.new(cx, -thickness / 2, cz),
		palette.charcoal,
		Enum.Material.Slate
	)
	model.PrimaryPart = floorPart

	if corridor.axis == "Z" then
		for _, xPosition in ipairs({
			offset.x + corridor.minX - thickness / 2,
			offset.x + corridor.maxX + thickness / 2,
		}) do
			makePart(
				model,
				"CorridorWall",
				Vector3.new(thickness, wallHeight, depth + thickness * 2),
				Vector3.new(xPosition, wallHeight / 2, cz),
				palette.deepBlue,
				Enum.Material.Concrete
			)
		end
	else
		for _, zPosition in ipairs({
			offset.z + corridor.minZ - thickness / 2,
			offset.z + corridor.maxZ + thickness / 2,
		}) do
			makePart(
				model,
				"CorridorWall",
				Vector3.new(width + thickness * 2, wallHeight, thickness),
				Vector3.new(cx, wallHeight / 2, zPosition),
				palette.deepBlue,
				Enum.Material.Concrete
			)
		end
	end
	return model
end

-- Builds the full map in ServerStorage for a run. Returns the run handle.
function RunWorld.build(runId: string, layout: any, origin: any, config: any, RunLayout: any): any
	RunWorld.clear(runId)
	local offset = { x = origin.x, z = origin.z }
	local holder = Instance.new("Model")
	holder.Name = "Run_" .. runId
	holder.Parent = getHolderFolder()

	for _, zoneId in ipairs(layout.zoneOrder) do
		local zone = layout.zones[zoneId]
		buildZone(holder, zone, layout, offset, config, RunLayout)
	end
	for _, corridor in ipairs(layout.corridors or {}) do
		buildCorridor(holder, corridor, offset, config, RunLayout)
	end

	-- Empty Workspace folder. Only nearby rooms are copied into it over time.
	local revealFolder = Instance.new("Folder")
	revealFolder.Name = REVEAL_FOLDER_PREFIX .. runId
	revealFolder.Parent = Workspace

	local handle = {
		runId = runId,
		layout = layout,
		origin = offset,
		holder = holder,
		revealFolder = revealFolder,
		revealed = {},
	}
	runs[runId] = handle
	return handle
end

-- Copies any not-yet-revealed room or corridor near the given world positions
-- from ServerStorage into the Workspace folder for this run.
function RunWorld.reveal(runId: string, positions: { any }, config: any, RunLayout: any): number
	local handle = runs[runId]
	if handle == nil or handle.holder == nil or handle.revealFolder == nil then
		return 0
	end
	local localPositions = {}
	for _, position in ipairs(positions) do
		table.insert(localPositions, {
			x = position.x - handle.origin.x,
			z = position.z - handle.origin.z,
		})
	end
	local nearby =
		RunLayout.spacesWithin(handle.layout, localPositions, config.RUN_LAYOUT.SIGHT_RADIUS)
	local copied = 0
	for _, spaceId in ipairs(nearby) do
		if handle.revealed[spaceId] ~= true then
			local source = handle.holder:FindFirstChild(spaceId)
			if source ~= nil then
				local copy = source:Clone()
				copy.Parent = handle.revealFolder
				handle.revealed[spaceId] = true
				copied += 1
			end
		end
	end
	return copied
end

-- Destroys the server-only holder and the revealed parts in Workspace.
function RunWorld.clear(runId: string)
	local handle = runs[runId]
	if handle == nil then
		return
	end
	runs[runId] = nil
	if handle.holder ~= nil then
		handle.holder:Destroy()
	end
	if handle.revealFolder ~= nil then
		handle.revealFolder:Destroy()
	end
end

function RunWorld.isRevealed(runId: string, spaceId: string): boolean
	local handle = runs[runId]
	if handle == nil then
		return false
	end
	return handle.revealed[spaceId] == true
end

function RunWorld.clearAll()
	for runId in pairs(runs) do
		RunWorld.clear(runId)
	end
end

return RunWorld
