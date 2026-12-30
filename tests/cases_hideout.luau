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

test("hideout: fall reset is below the floor but above the destroy height", function()
	local cfg = Config.HIDEOUT
	local floorTop = Hideout.FLOOR.topY
	assertTrue(cfg.FALL_RESET_HEIGHT < floorTop, "reset height is below the floor")
	assertTrue(
		cfg.FALLEN_PARTS_DESTROY_HEIGHT < cfg.FALL_RESET_HEIGHT,
		"destroy height is below reset"
	)
	assertTrue(cfg.FALL_CHECK_SECONDS > 0, "fall check has an interval")
	assertTrue(cfg.PROMPT_MAX_DISTANCE > 0, "prompt distance is set")
	assertTrue(
		cfg.PROMPT_CLOSE_DISTANCE > cfg.PROMPT_MAX_DISTANCE,
		"walk-away close is after prompt range"
	)
	assertTrue(
		Hideout.fallenPartsDestroyHeight() == cfg.FALLEN_PARTS_DESTROY_HEIGHT,
		"destroy height helper"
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
