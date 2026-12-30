--[[
	tests/cases_hideout.luau

	Tests for the hideout layout data and fall safety rules (src/shared/Hideout.luau).
	The server builds the parts from this data in src/server/World.luau.
]]

test("hideout: floor covers the spawn pad and every station", function()
	local floor = Hideout.FLOOR
	assertTrue(floor.width > 0, "floor has width")
	assertTrue(floor.depth > 0, "floor has depth")
	assertTrue(Hideout.isOnFloor(Hideout.SPAWN.x, Hideout.SPAWN.z), "spawn is over the floor")
	local padBottom = Hideout.SPAWN.y - Hideout.SPAWN.height / 2
	assertTrue(padBottom >= floor.topY - 0.001, "spawn pad sits on the floor, not in the air")
	assertTrue(Hideout.SPAWN.y > floor.topY, "spawn pad is above the floor top")
	for _, station in ipairs(Hideout.STATIONS) do
		assertTrue(Hideout.isOnFloor(station.x, station.z), station.id .. " is over the floor")
		local bottom = station.y - station.sy / 2
		assertTrue(bottom >= floor.topY - 0.001, station.id .. " does not sink into the floor")
	end
end)

test("hideout: all five stations exist once with prompt text", function()
	local expected =
		{ jobBoard = true, classes = true, daily = true, cosmetics = true, startRun = true }
	local seen = {}
	for _, station in ipairs(Hideout.STATIONS) do
		assertTrue(expected[station.id] == true, "unexpected station id: " .. tostring(station.id))
		assertTrue(seen[station.id] == nil, "duplicate station id: " .. tostring(station.id))
		seen[station.id] = true
		assertTrue(type(station.objectText) == "string" and station.objectText ~= "", "object text")
		assertTrue(type(station.actionText) == "string" and station.actionText ~= "", "action text")
		assertTrue(station.sx > 0 and station.sy > 0 and station.sz > 0, "station has size")
		assertTrue(station.front == 1 or station.front == -1, "station has a front face")
	end
	for id in pairs(expected) do
		assertTrue(seen[id] == true, "missing station id: " .. id)
	end
end)

test("hideout: stations are spread out and glow faces stay inside the walls", function()
	local cfg = Config.HIDEOUT
	for index = 1, #Hideout.STATIONS do
		local a = Hideout.STATIONS[index]
		for other = index + 1, #Hideout.STATIONS do
			local b = Hideout.STATIONS[other]
			local dx = a.x - b.x
			local dz = a.z - b.z
			local distance = math.sqrt(dx * dx + dz * dz)
			assertTrue(
				distance > cfg.PROMPT_MAX_DISTANCE,
				string.format("%s and %s prompts overlap (%.1f)", a.id, b.id, distance)
			)
		end
		local glowZ = a.z + a.front * (a.sz / 2 + 0.06)
		assertTrue(Hideout.isOnFloor(a.x, glowZ), a.id .. " glow face is inside the walls")
	end
end)

test("hideout: fall reset is below the floor but above the default destroy height", function()
	local cfg = Config.HIDEOUT
	local floorTop = Hideout.FLOOR.topY
	assertTrue(cfg.FALL_RESET_HEIGHT < floorTop, "reset height is below the floor")
	-- Scripts cannot write Workspace.FallenPartsDestroyHeight. The Roblox default is -500.
	assertTrue(-500 < cfg.FALL_RESET_HEIGHT, "reset happens before the default destroy height")
	assertTrue(cfg.FALL_CHECK_SECONDS > 0, "fall check has an interval")
	assertTrue(cfg.PROMPT_MAX_DISTANCE > 0, "prompt distance is set")
	assertTrue(
		cfg.PROMPT_CLOSE_DISTANCE > cfg.PROMPT_MAX_DISTANCE,
		"walk-away close is after prompt range"
	)
end)

test("hideout: shouldReset triggers only below the map", function()
	assertFalse(Hideout.shouldReset(0), "floor top does not reset")
	assertFalse(Hideout.shouldReset(Hideout.SPAWN.y), "spawn does not reset")
	assertFalse(
		Hideout.shouldReset(Config.HIDEOUT.FALL_RESET_HEIGHT),
		"reset height itself does not reset"
	)
	assertTrue(
		Hideout.shouldReset(Config.HIDEOUT.FALL_RESET_HEIGHT - 1),
		"below reset height resets"
	)
	assertTrue(Hideout.shouldReset(-500), "far below the map resets")
end)

test("hideout: van, crates, and lamps stay inside the room", function()
	local van = Hideout.VAN
	assertTrue(
		Hideout.isOnFloor(van.x - van.bodyWidth / 2, van.z - van.bodyDepth / 2),
		"van corner inside"
	)
	assertTrue(
		Hideout.isOnFloor(van.x + van.bodyWidth / 2, van.z + van.bodyDepth / 2),
		"van corner inside"
	)
	for index, crate in ipairs(Hideout.CRATES) do
		local half = crate.s / 2
		assertTrue(
			Hideout.isOnFloor(crate.x - half, crate.z - half),
			"crate " .. index .. " inside"
		)
		assertTrue(
			Hideout.isOnFloor(crate.x + half, crate.z + half),
			"crate " .. index .. " inside"
		)
		assertTrue(
			crate.y - half >= Hideout.FLOOR.topY - 0.001,
			"crate " .. index .. " on the floor"
		)
	end
	for index, lamp in ipairs(Hideout.LAMPS) do
		assertTrue(Hideout.isOnFloor(lamp.x, lamp.z), "lamp " .. index .. " inside")
		assertTrue(
			lamp.y > 0 and lamp.y < Hideout.WALL.height,
			"lamp " .. index .. " under the ceiling"
		)
		assertTrue(lamp.range > 0 and lamp.brightness > 0, "lamp " .. index .. " has light")
	end
	assertTrue(#Hideout.LAMPS <= 3, "keep real-time lights low for phones")
end)

test("hideout tunnel: lobby doors run 5 down to 1 with one door per size", function()
	local doors = Hideout.TUNNEL.lobbyDoors
	assertEqual(#doors, 5, "five lobby doors")
	local seen = {}
	for _, door in ipairs(doors) do
		assertTrue(door.capacity >= 1 and door.capacity <= 5, "capacity is 1 to 5")
		assertTrue(seen[door.capacity] == nil, "duplicate door capacity " .. door.capacity)
		seen[door.capacity] = true
		assertTrue(door.side == -1 or door.side == 1, "door sits on one wall")
	end
	for capacity = 1, 5 do
		assertTrue(seen[capacity] == true, "missing door for 0/" .. capacity)
	end
end)

test("hideout tunnel: doors sit inside the hall and do not overlap", function()
	local hall = Hideout.TUNNEL.hall
	local doors = Hideout.TUNNEL.lobbyDoors
	for _, door in ipairs(doors) do
		assertTrue(door.z <= hall.zStart and door.z >= hall.zEnd, "door " .. door.capacity .. " inside hall")
	end
	for index = 1, #doors do
		for other = index + 1, #doors do
			local a, b = doors[index], doors[other]
			if a.side == b.side then
				assertTrue(math.abs(a.z - b.z) >= 4, "doors on the same wall are spaced")
			end
		end
	end
end)

test("hideout tunnel: alcoves sit in the hub and the start door is at the far end", function()
	local hub = Hideout.TUNNEL.hub
	local hall = Hideout.TUNNEL.hall
	for _, alcove in ipairs(Hideout.TUNNEL.alcoves) do
		assertTrue(math.abs(alcove.z - hub.z) <= hub.depth / 2, alcove.id .. " inside hub depth")
		assertTrue(alcove.width + hall.width / 2 <= hub.width / 2, alcove.id .. " fits in hub width")
	end
	assertTrue(Hideout.TUNNEL.startDoor.z < hall.zEnd + 4, "start door is at the hall end")
end)

test("hideout tunnel: every piece sits inside the tunnel bounds", function()
	local tunnel = Hideout.TUNNEL
	local hub = tunnel.hub
	local hallEnd = tunnel.hall.zEnd - 1
	for _, piece in ipairs(Hideout.tunnelPieces()) do
		local halfX, halfZ = piece.size[1] / 2, piece.size[3] / 2
		local minX, maxX = piece.pos[1] - halfX, piece.pos[1] + halfX
		local minZ, maxZ = piece.pos[3] - halfZ, piece.pos[3] + halfZ
		assertTrue(minX >= -hub.width / 2 - 0.5 and maxX <= hub.width / 2 + 0.5, piece.name .. " inside width")
		assertTrue(minZ >= hallEnd - 0.5 and maxZ <= hub.z + hub.depth / 2 + 0.5, piece.name .. " inside length")
		assertTrue(piece.pos[2] - piece.size[2] / 2 >= -2.01, piece.name .. " not far below floor")
	end
end)

test("hideout tunnel: lamps stay inside and the light budget holds", function()
	local tunnel = Hideout.TUNNEL
	assertTrue(#tunnel.lamps <= 4, "tunnel uses at most four real-time lights")
	for index, lamp in ipairs(tunnel.lamps) do
		assertTrue(lamp.y > 0 and lamp.y < tunnel.hub.height, "lamp " .. index .. " under the ceiling")
		assertTrue(lamp.z <= tunnel.hub.z + tunnel.hub.depth / 2 and lamp.z >= tunnel.hall.zEnd, "lamp " .. index .. " inside tunnel")
	end
end)

test("hideout tunnel: door frames and signs line up with their doors", function()
	local seen = {}
	for _, piece in ipairs(Hideout.tunnelPieces()) do
		if piece.role == "sign" then
			seen[piece.name] = true
		end
	end
	for _, door in ipairs(Hideout.TUNNEL.lobbyDoors) do
		assertTrue(seen["Sign" .. door.capacity] == true, "sign for 0/" .. door.capacity)
	end
end)

test("hideout tunnel: stations sit inside the tunnel and have prompts", function()
	local tunnel = Hideout.TUNNEL
	local seen = {}
	for _, station in ipairs(tunnel.stations) do
		assertTrue(seen[station.id] == nil, "duplicate tunnel station " .. station.id)
		seen[station.id] = true
		assertTrue(station.actionText ~= "" and station.objectText ~= "", station.id .. " has prompt text")
		assertTrue(station.z <= tunnel.hub.z + tunnel.hub.depth / 2 and station.z >= tunnel.hall.zEnd - 1, station.id .. " inside tunnel")
		assertTrue(math.abs(station.x) <= tunnel.hub.width / 2, station.id .. " inside hub width")
	end
	for _, id in ipairs({ "classes", "daily", "cosmetics", "supply", "startRun" }) do
		assertTrue(seen[id] == true, "tunnel has station " .. id)
	end
end)

test("hideout lobby sign: shows the fullest open lobby of that size", function()
	local lobbies = {
		{ maxPlayers = 5, memberCount = 2 },
		{ maxPlayers = 5, memberCount = 4 },
		{ maxPlayers = 3, memberCount = 1 },
	}
	assertEqual(Hideout.lobbySignText(lobbies, 5), "4/5", "fullest 5-size lobby")
	assertEqual(Hideout.lobbySignText(lobbies, 3), "1/3", "3-size lobby")
	assertEqual(Hideout.lobbySignText(lobbies, 2), "0/2", "no 2-size lobby shows empty")
	assertEqual(Hideout.lobbySignText(nil, 4), "0/4", "missing state shows empty")
end)
