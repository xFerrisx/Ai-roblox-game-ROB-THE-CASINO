--!strict
--[[
	World.luau

	Builds the physical crew hideout at server start from the layout data in
	src/shared/Hideout.luau. Every part is anchored. The floor fills the interior,
	the spawn pad sits on the floor, and the walls have no gaps.

	Also holds the fall safety helpers: a character below the map is put back on
	the spawn pad instead of falling forever.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Hideout = require(Shared:WaitForChild("Hideout"))

local World: any = {}
local spawnCFrame: CFrame? = nil

local STATION_MATERIALS: { [string]: Enum.Material } = {
	jobBoard = Enum.Material.WoodPlanks,
	classes = Enum.Material.Metal,
	daily = Enum.Material.Metal,
	cosmetics = Enum.Material.SmoothPlastic,
	startRun = Enum.Material.Metal,
	supply = Enum.Material.Metal,
}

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

-- Adds interactive stations (part, gold glow strip, ProximityPrompt) to a new Stations folder.
local function buildStations(stationsFolder: Folder, stations: { any })
	local palette = Hideout.PALETTE
	for _, station in ipairs(stations) do
		local stationPart = makePart(
			stationsFolder,
			station.name,
			Vector3.new(station.sx, station.sy, station.sz),
			Vector3.new(station.x, station.y, station.z),
			station.rgb,
			STATION_MATERIALS[station.id],
			true
		)
		stationPart:SetAttribute("StationId", station.id)
		makePart(
			stationsFolder,
			station.name .. "Glow",
			Vector3.new(station.sx * 0.8, 0.18, 0.12),
			Vector3.new(
				station.x,
				station.y + station.sy / 2 - 0.3,
				station.z + station.front * (station.sz / 2 + 0.06)
			),
			palette.gold,
			Enum.Material.Neon,
			false
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Prompt"
		prompt.ActionText = station.actionText
		prompt.ObjectText = station.objectText
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = Config.HIDEOUT.PROMPT_HOLD_SECONDS
		prompt.MaxActivationDistance = Config.HIDEOUT.PROMPT_MAX_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Default
		prompt.Parent = stationPart
	end
end

-- Builds the underground tunnel pieces into the model. Used when Config.HIDEOUT.USE_TUNNEL is on.
local function buildTunnel(model: Model): CFrame
	local tunnel = Hideout.TUNNEL
	local palette = Hideout.PALETTE
	local stationsFolder = Instance.new("Folder")
	stationsFolder.Name = Hideout.STATIONS_FOLDER_NAME
	stationsFolder.Parent = model
	for _, piece in ipairs(Hideout.tunnelPieces()) do
		local rgb = palette.charcoal
		local material = Enum.Material.Concrete
		if piece.role == "floor" then
			rgb = palette.blackMarble
			material = Enum.Material.Slate
		elseif piece.role == "door" then
			rgb = palette.charcoalLight
			material = Enum.Material.Metal
		elseif piece.role == "sign" then
			rgb = palette.alarmRedDark
			material = Enum.Material.Neon
		elseif piece.role == "alcove" then
			rgb = palette.deepBlueLight
			material = Enum.Material.Wood
		end
		local part = makePart(
			model,
			piece.name,
			Vector3.new(piece.size[1], piece.size[2], piece.size[3]),
			Vector3.new(piece.pos[1], piece.pos[2], piece.pos[3]),
			rgb,
			material,
			piece.role ~= "sign"
		)
		if piece.role == "door" and string.sub(piece.name, 1, 4) == "Door" then
			-- Lobby door: a prompt that opens the lobby browser, shown as its size.
			local capacity = tonumber(string.sub(piece.name, 5))
			part:SetAttribute("LobbyCapacity", capacity)
			part:SetAttribute("StationId", "jobBoard")
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Prompt"
			prompt.ActionText = "OPEN LOBBIES"
			prompt.ObjectText = "Lobby 0/" .. tostring(capacity)
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.HoldDuration = Config.HIDEOUT.PROMPT_HOLD_SECONDS
			prompt.MaxActivationDistance = Config.HIDEOUT.PROMPT_MAX_DISTANCE
			prompt.RequiresLineOfSight = false
			prompt.Parent = part
			part.Parent = stationsFolder
		elseif piece.role == "sign" then
			-- Live sign: a SurfaceGui label facing down the hall, updated from lobby state.
			local capacity = tonumber(string.sub(piece.name, 5))
			part:SetAttribute("LobbyCapacity", capacity)
			local side = -1
			for _, door in ipairs(tunnel.lobbyDoors) do
				if door.capacity == capacity then
					side = door.side
				end
			end
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Label"
			gui.Face = if side == -1 then Enum.NormalId.Right else Enum.NormalId.Left
			gui.Parent = part
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = "0/" .. tostring(capacity)
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(palette.gold[1], palette.gold[2], palette.gold[3])
			label.Font = Enum.Font.GothamBold
			label.Parent = gui
			part.Parent = stationsFolder
		end
	end
	buildStations(stationsFolder, tunnel.stations)
	for index, lamp in ipairs(tunnel.lamps) do
		local bulb = makePart(
			model,
			"TunnelLamp" .. index,
			Vector3.new(0.6, 0.6, 0.6),
			Vector3.new(lamp.x, lamp.y, lamp.z),
			lamp.rgb,
			Enum.Material.Neon,
			false
		)
		addPointLight(bulb, lamp.rgb, lamp.range, lamp.brightness)
	end
	-- Spawn pad in the hub. Stations are added to the tunnel in a later step.
	local spawnPart = Instance.new("SpawnLocation")
	spawnPart.Name = Hideout.SPAWN_NAME
	spawnPart.Anchored = true
	spawnPart.CanCollide = true
	spawnPart.Neutral = true
	spawnPart.Duration = 0
	spawnPart.Enabled = true
	spawnPart.Size = Vector3.new(4, 0.5, 4)
	spawnPart.Position = Vector3.new(0, 0.25, tunnel.hub.z)
	spawnPart.Color = Color3.fromRGB(palette.goldDark[1], palette.goldDark[2], palette.goldDark[3])
	spawnPart.Material = Enum.Material.SmoothPlastic
	spawnPart.Parent = model
	model.PrimaryPart = spawnPart
	return CFrame.new(0, 4.75, tunnel.hub.z)
end

-- Builds the hideout in Workspace and returns the spawn CFrame for fall resets.
function World.build(): CFrame
	local old = Workspace:FindFirstChild(Hideout.MODEL_NAME)
	if old ~= nil then
		old:Destroy()
	end
	-- Turn off any other spawn so a respawn never lands outside the hideout.
	for _, descendant in ipairs(Workspace:GetDescendants()) do
		if descendant:IsA("SpawnLocation") and descendant.Name ~= Hideout.SPAWN_NAME then
			descendant.Enabled = false
		end
	end
	-- Dim basement lighting. The lamps below are the main light sources.
	Lighting.Ambient = Color3.fromRGB(26, 30, 44)
	Lighting.OutdoorAmbient = Color3.fromRGB(20, 22, 32)
	Lighting.Brightness = 1
	Lighting.ClockTime = 0
	Lighting.GlobalShadows = true

	local model = Instance.new("Model")
	model.Name = Hideout.MODEL_NAME
	model.Parent = Workspace

	if Config.HIDEOUT.USE_TUNNEL then
		spawnCFrame = buildTunnel(model)
		return spawnCFrame
	end

	local floor = Hideout.FLOOR
	local wall = Hideout.WALL
	local palette = Hideout.PALETTE
	local halfWidth = floor.width / 2
	local halfDepth = floor.depth / 2
	local wallHeight = wall.height

	-- Floor. Top surface is at floor.topY (y = 0).
	local floorPart = makePart(
		model,
		"Floor",
		Vector3.new(floor.width, floor.thickness, floor.depth),
		Vector3.new(floor.centerX, floor.topY - floor.thickness / 2, floor.centerZ),
		palette.blackMarble,
		Enum.Material.Slate
	)
	model.PrimaryPart = floorPart

	-- Walls. Inner faces are at x = +-halfWidth and z = +-halfDepth. No gaps at the corners.
	local outerWidth = floor.width + wall.thickness * 2
	local outerDepth = floor.depth + wall.thickness * 2
	makePart(
		model,
		"WallBack",
		Vector3.new(outerWidth, wallHeight, wall.thickness),
		Vector3.new(floor.centerX, wallHeight / 2, floor.centerZ - halfDepth - wall.thickness / 2),
		palette.charcoal,
		Enum.Material.Concrete
	)
	makePart(
		model,
		"WallFront",
		Vector3.new(outerWidth, wallHeight, wall.thickness),
		Vector3.new(floor.centerX, wallHeight / 2, floor.centerZ + halfDepth + wall.thickness / 2),
		palette.charcoal,
		Enum.Material.Concrete
	)
	makePart(
		model,
		"WallLeft",
		Vector3.new(wall.thickness, wallHeight, outerDepth),
		Vector3.new(floor.centerX - halfWidth - wall.thickness / 2, wallHeight / 2, floor.centerZ),
		palette.deepBlue,
		Enum.Material.Concrete
	)
	makePart(
		model,
		"WallRight",
		Vector3.new(wall.thickness, wallHeight, outerDepth),
		Vector3.new(floor.centerX + halfWidth + wall.thickness / 2, wallHeight / 2, floor.centerZ),
		palette.deepBlue,
		Enum.Material.Concrete
	)
	makePart(
		model,
		"Ceiling",
		Vector3.new(outerWidth, Hideout.CEILING_THICKNESS, outerDepth),
		Vector3.new(floor.centerX, wallHeight + Hideout.CEILING_THICKNESS / 2, floor.centerZ),
		palette.blackMarble,
		Enum.Material.Concrete
	)

	-- Parked van decoration, low-poly.
	local van = Hideout.VAN
	local bodyBottom = 1.4
	local bodyCenterY = bodyBottom + van.bodyHeight / 2
	makePart(
		model,
		"VanBody",
		Vector3.new(van.bodyWidth, van.bodyHeight, van.bodyDepth),
		Vector3.new(van.x, bodyCenterY, van.z),
		palette.vanBody,
		Enum.Material.SmoothPlastic
	)
	makePart(
		model,
		"VanWindshield",
		Vector3.new(van.bodyWidth * 0.3, 1.6, van.bodyDepth + 0.1),
		Vector3.new(van.x - van.bodyWidth * 0.34, bodyCenterY + 0.9, van.z),
		palette.vanGlass,
		Enum.Material.Glass
	)
	for _, xOffset in ipairs({ -van.bodyWidth * 0.32, van.bodyWidth * 0.32 }) do
		for _, zOffset in ipairs({ -van.bodyDepth / 2, van.bodyDepth / 2 }) do
			makePart(
				model,
				"VanWheel",
				Vector3.new(2, 1.4, 1),
				Vector3.new(van.x + xOffset, 0.7, van.z + zOffset),
				palette.tyre,
				Enum.Material.Rubber
			)
		end
	end
	for _, zOffset in ipairs({ -van.bodyDepth * 0.32, van.bodyDepth * 0.32 }) do
		-- Headlights (warm gold) at the front, tail lights (alarm red) at the back.
		makePart(
			model,
			"VanHeadlight",
			Vector3.new(0.2, 0.7, 0.7),
			Vector3.new(van.x - van.bodyWidth / 2 - 0.1, bodyCenterY - 0.4, van.z + zOffset),
			palette.gold,
			Enum.Material.Neon,
			false
		)
		makePart(
			model,
			"VanTailLight",
			Vector3.new(0.2, 0.7, 0.7),
			Vector3.new(van.x + van.bodyWidth / 2 + 0.1, bodyCenterY - 0.4, van.z + zOffset),
			palette.alarmRed,
			Enum.Material.Neon,
			false
		)
	end

	-- Crates for mood.
	for index, crate in ipairs(Hideout.CRATES) do
		makePart(
			model,
			"Crate" .. tostring(index),
			Vector3.new(crate.s, crate.s, crate.s),
			Vector3.new(crate.x, crate.y, crate.z),
			palette.charcoalLight,
			Enum.Material.WoodPlanks
		)
	end

	-- Ceiling lamps with a few real-time lights.
	for index, lamp in ipairs(Hideout.LAMPS) do
		local bulb = makePart(
			model,
			"Lamp" .. tostring(index),
			Vector3.new(2.5, 0.4, 2.5),
			Vector3.new(lamp.x, lamp.y, lamp.z),
			lamp.rgb,
			Enum.Material.Neon,
			false
		)
		addPointLight(bulb, lamp.rgb, lamp.range, lamp.brightness)
	end

	-- Red alarm strip over the garage door.
	makePart(
		model,
		"AlarmStrip",
		Vector3.new(10, 0.5, 0.2),
		Vector3.new(0, 12, floor.centerZ + halfDepth - 0.15),
		palette.alarmRed,
		Enum.Material.Neon,
		false
	)

	local stationsFolder = Instance.new("Folder")
	stationsFolder.Name = Hideout.STATIONS_FOLDER_NAME
	stationsFolder.Parent = model
	buildStations(stationsFolder, Hideout.STATIONS)

	-- Spawn pad on the floor.
	local spawnData = Hideout.SPAWN
	local spawnPart = Instance.new("SpawnLocation")
	spawnPart.Name = Hideout.SPAWN_NAME
	spawnPart.Anchored = true
	spawnPart.CanCollide = true
	spawnPart.Neutral = true
	spawnPart.Duration = 0
	spawnPart.Enabled = true
	spawnPart.Size = Vector3.new(spawnData.width, spawnData.height, spawnData.depth)
	spawnPart.Position = Vector3.new(spawnData.x, spawnData.y, spawnData.z)
	spawnPart.Color = Color3.fromRGB(palette.goldDark[1], palette.goldDark[2], palette.goldDark[3])
	spawnPart.Material = Enum.Material.SmoothPlastic
	spawnPart.TopSurface = Enum.SurfaceType.Smooth
	spawnPart.BottomSurface = Enum.SurfaceType.Smooth
	spawnPart.Parent = model

	spawnCFrame = CFrame.new(spawnData.x, spawnData.y + Hideout.SPAWN_RESET_HEIGHT, spawnData.z)
	return spawnCFrame
end

function World.getSpawnCFrame(): CFrame
	if spawnCFrame ~= nil then
		return spawnCFrame
	end
	local spawnData = Hideout.SPAWN
	return CFrame.new(spawnData.x, spawnData.y + Hideout.SPAWN_RESET_HEIGHT, spawnData.z)
end

-- True when the character root is below the map. Roblox's default
-- FallenPartsDestroyHeight (-500) is far below this, so fallen parts are
-- removed only after this reset has already put the character back.
function World.isFallen(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return Hideout.shouldReset(root.Position.Y)
end

-- Puts a fallen character back on the spawn pad and stops its fall speed.
function World.resetCharacter(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	character:PivotTo(World.getSpawnCFrame())
end

return World
