--[[
	tests/cases_run.luau

	Tests for the Milestone 2 run layout (src/shared/RunLayout.luau) and the
	headless run rules (src/server/RunService.luau).

	- The template has fixed zones and connections and two or three variants per zone.
	- Many seeds all produce valid layouts: vault deepest, dock and van present,
	  walkable paths, no overlaps, doorways wide enough, every zone reachable.
	- Seeds differ from each other in at least one variant.
	- Validation rejects broken layouts.
	- Reveal only returns nearby spaces.
	- RunService: solo start, lobby host start, non-host refused, shared layout,
	  leave returns to hideout, last leave clears the world.
]]

local RunLayout = loadModule("src/shared/RunLayout.luau")
local RunServiceModule = loadModule("src/server/RunService.luau")

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in pairs(value) do
		result[key] = deepCopy(item)
	end
	return result
end

local function findZone(layout, zoneId)
	return layout.zones[zoneId]
end

test("run layout: template zones, order, connections, and variants", function()
	assertEqual(#RunLayout.ZONE_ORDER, 6, "six zones")
	local expectedZones = {
		entrance = true,
		lobby = true,
		gamingFloor = true,
		backOfHouse = true,
		vaultWing = true,
		loadingDock = true,
	}
	for _, zoneId in ipairs(RunLayout.ZONE_ORDER) do
		assertTrue(expectedZones[zoneId] == true, "zone present: " .. zoneId)
		local def = RunLayout.ZONES[zoneId]
		assertTrue(def ~= nil, "zone defined: " .. zoneId)
		local count = #def.variants
		assertTrue(count == 2 or count == 3, zoneId .. " has two or three variants")
		local seen = {}
		for _, variant in ipairs(def.variants) do
			assertTrue(variant.id ~= nil and variant.id ~= "", "variant id")
			assertTrue(seen[variant.id] == nil, "unique variant id in " .. zoneId)
			seen[variant.id] = true
			assertTrue(variant.width > 0 and variant.depth > 0, "variant size")
		end
	end
	local layout = RunLayout.generate(42, Config)
	assertTrue(layout ~= nil, "seed 42 generates")
	local edges = {}
	for _, edge in ipairs(layout.edges) do
		edges[edge[1] .. "|" .. edge[2]] = true
	end
	assertTrue(edges["entrance|lobby"], "entrance leads to lobby")
	assertTrue(edges["lobby|gamingFloor"], "lobby leads to gaming floor")
	assertTrue(edges["gamingFloor|backOfHouse"], "gaming floor leads to back of house")
	assertTrue(edges["backOfHouse|vaultWing"], "back of house leads to vault wing")
	assertTrue(edges["backOfHouse|loadingDock"], "back of house leads to loading dock")
	assertEqual(#layout.edges, 5, "fixed connections only")
end)

test("run layout: 150 seeds all produce valid, walkable layouts", function()
	for seed = 1, 150 do
		local layout, errors = RunLayout.generate(seed, Config)
		assertTrue(
			layout ~= nil,
			"seed " .. seed .. " failed: " .. table.concat(errors or {}, "; ")
		)
		local ok, checkErrors = RunLayout.validate(layout, Config)
		assertTrue(ok, "seed " .. seed .. " invalid: " .. table.concat(checkErrors, "; "))
		-- Vault wing and dock exist, van is inside the dock.
		local vault = findZone(layout, "vaultWing")
		local dock = findZone(layout, "loadingDock")
		assertTrue(vault ~= nil, "vault wing exists")
		assertTrue(dock ~= nil, "loading dock exists")
		assertTrue(layout.van ~= nil, "van exists")
		assertTrue(layout.van.minX >= dock.x - dock.width / 2, "van inside dock (left)")
		assertTrue(layout.van.maxX <= dock.x + dock.width / 2, "van inside dock (right)")
		-- Spawn is outside the entrance.
		assertTrue(
			layout.spawn.z > layout.zones.entrance.z + layout.zones.entrance.depth / 2,
			"spawn outside"
		)
		-- Doorways are walkable.
		for _, zoneId in ipairs(RunLayout.ZONE_ORDER) do
			for _, door in ipairs(layout.zones[zoneId].doors) do
				assertTrue(door.width >= Config.RUN_LAYOUT.MIN_DOOR_WIDTH, "door width")
				assertTrue(door.height >= Config.RUN_LAYOUT.MIN_DOOR_HEIGHT, "door height")
			end
		end
	end
end)

test("run layout: 100 seeds differ from each other in a variant", function()
	local signatures = {}
	for seed = 101, 200 do
		local layout = RunLayout.generate(seed, Config)
		assertTrue(layout ~= nil, "seed " .. seed .. " generates")
		local sig = RunLayout.signature(layout)
		assertTrue(signatures[sig] == nil, "seed " .. seed .. " repeats signature " .. sig)
		signatures[sig] = seed
	end
	local count = 0
	for _ in pairs(signatures) do
		count += 1
	end
	assertEqual(count, 100, "100 different layouts")
end)

test("run layout: same seed gives the same layout", function()
	local a = RunLayout.generate(777, Config)
	local b = RunLayout.generate(777, Config)
	assertTrue(a ~= nil and b ~= nil, "both generate")
	assertEqual(RunLayout.signature(a), RunLayout.signature(b), "same signature")
	for _, zoneId in ipairs(RunLayout.ZONE_ORDER) do
		assertEqual(a.zones[zoneId].x, b.zones[zoneId].x, zoneId .. " x")
		assertEqual(a.zones[zoneId].z, b.zones[zoneId].z, zoneId .. " z")
	end
end)

test("run layout: vault is at maximum depth from the entrance", function()
	local layout = RunLayout.generate(5, Config)
	assertTrue(layout ~= nil, "layout")
	-- With the fixed template, the vault is four rooms deep.
	local ok = RunLayout.validate(layout, Config)
	assertTrue(ok, "valid")
	local vault = layout.zones.vaultWing
	local entrance = layout.zones.entrance
	-- Vault is the farthest room north from the entrance.
	for _, zoneId in ipairs(RunLayout.ZONE_ORDER) do
		if zoneId ~= "vaultWing" then
			local zone = layout.zones[zoneId]
			assertTrue(
				entrance.z - vault.z >= entrance.z - zone.z,
				"vault is deeper than " .. zoneId
			)
		end
	end
end)

test("run layout: validation rejects broken layouts", function()
	local base = RunLayout.generate(11, Config)
	assertTrue(base ~= nil, "base layout")

	-- Missing zone.
	local missing = deepCopy(base)
	missing.zones.vaultWing = nil
	local okMissing = RunLayout.validate(missing, Config)
	assertFalse(okMissing, "missing vault wing is invalid")

	-- Overlapping rooms.
	local overlap = deepCopy(base)
	overlap.zones.lobby.z = overlap.zones.entrance.z
	local okOverlap, overlapErrors = RunLayout.validate(overlap, Config)
	assertFalse(okOverlap, "overlapping rooms are invalid")
	assertContains(table.concat(overlapErrors, "; "), "overlap", "overlap error")

	-- Broken connection (extra shortcut edge).
	local badEdge = deepCopy(base)
	table.insert(badEdge.edges, { "entrance", "vaultWing" })
	assertFalse(RunLayout.validate(badEdge, Config), "extra connection is invalid")

	-- Missing van.
	local noVan = deepCopy(base)
	noVan.van = nil
	assertFalse(RunLayout.validate(noVan, Config), "missing van is invalid")

	-- Van moved outside the dock.
	local vanOut = deepCopy(base)
	vanOut.van.x = vanOut.zones.loadingDock.x + 500
	assertFalse(RunLayout.validate(vanOut, Config), "van outside dock is invalid")

	-- Too small doorway.
	local smallDoor = deepCopy(base)
	smallDoor.zones.entrance.doors[1].width = 1
	assertFalse(RunLayout.validate(smallDoor, Config), "small doorway is invalid")

	-- Prop blocking a doorway.
	local blocked = deepCopy(base)
	local entrance = blocked.zones.entrance
	local northDoorProp = {
		x = entrance.x,
		z = entrance.z - entrance.depth / 2 + 2,
		sx = 3,
		sy = 3,
		sz = 3,
		color = { 1, 1, 1 },
	}
	table.insert(entrance.props, northDoorProp)
	assertFalse(RunLayout.validate(blocked, Config), "doorway blocker is invalid")
end)

test("run layout: reveal lists only spaces near the player", function()
	local layout = RunLayout.generate(23, Config)
	assertTrue(layout ~= nil, "layout")
	local entrance = layout.zones.entrance
	local spawn = layout.spawn
	local nearby = RunLayout.spacesWithin(
		layout,
		{ { x = spawn.x, z = spawn.z } },
		Config.RUN_LAYOUT.SIGHT_RADIUS
	)
	local found = {}
	for _, id in ipairs(nearby) do
		found[id] = true
	end
	assertTrue(found.entrance == true, "entrance is near the spawn")
	assertTrue(found.vaultWing ~= true, "vault wing is not sent at spawn")
	assertTrue(found.loadingDock ~= true, "loading dock is not sent at spawn")
	assertTrue(found.backOfHouse ~= true, "back of house is not sent at spawn")
	assertTrue(found["corridor_entrance_lobby"] ~= true, "lobby corridor is not sent at spawn")

	-- Walking to the entrance north door reveals the corridor to the lobby.
	local northDoor = { x = entrance.x, z = entrance.z - entrance.depth / 2 }
	local atDoor = RunLayout.spacesWithin(layout, { northDoor }, Config.RUN_LAYOUT.SIGHT_RADIUS)
	local corridorFound = false
	for _, id in ipairs(atDoor) do
		if id == "corridor_entrance_lobby" then
			corridorFound = true
		end
	end
	assertTrue(corridorFound, "lobby corridor is revealed at the entrance north door")

	-- Standing in the vault wing reveals it.
	local vault = layout.zones.vaultWing
	local atVault = RunLayout.spacesWithin(
		layout,
		{ { x = vault.x, z = vault.z } },
		Config.RUN_LAYOUT.SIGHT_RADIUS
	)
	local vaultFound = false
	for _, id in ipairs(atVault) do
		if id == "vaultWing" then
			vaultFound = true
		end
	end
	assertTrue(vaultFound, "vault wing is revealed when the player is inside it")
	-- And no far-away room like the dock is included from the vault.
	local dockFound = false
	for _, id in ipairs(atVault) do
		if id == "loadingDock" then
			dockFound = true
		end
	end
	assertFalse(dockFound, "dock stays hidden from the vault")

	-- Spawn position helper adds the origin.
	local pos = RunLayout.spawnPosition(layout, { x = 1000, z = 0 })
	assertEqual(pos.x, 1000 + spawn.x, "world spawn x")
	assertEqual(pos.z, spawn.z, "world spawn z")
	assertEqual(pos.y, spawn.y, "world spawn y")
end)

-- RunService headless tests.

local function newRunHarness(options)
	options = options or {}
	local lobby = newLobby()
	local state = {
		built = {},
		cleared = {},
		revealed = {},
		teleports = {},
		positions = {},
	}
	local randomCounter = options.startSeed or 1
	local service = RunServiceModule.new({
		config = Config,
		layoutModule = RunLayout,
		lobbyService = lobby,
		random = function(_min, _max)
			local value = randomCounter
			randomCounter += 1000003
			return value % (10 ^ Config.RUN_LAYOUT.SEED_LENGTH)
		end,
		now = function()
			return 1000
		end,
		buildWorld = function(runId, layout, origin)
			table.insert(state.built, { runId = runId, layout = layout, origin = origin })
		end,
		clearWorld = function(runId)
			table.insert(state.cleared, runId)
		end,
		revealWorld = function(runId, positions)
			table.insert(state.revealed, { runId = runId, positions = positions })
		end,
		teleport = function(userId, destination)
			table.insert(state.teleports, { userId = userId, destination = destination })
		end,
		getPlayerPosition = function(userId)
			return state.positions[userId]
		end,
	})
	return { service = service, lobby = lobby, state = state }
end

test("run service: solo start builds a valid layout and leave clears it", function()
	local h = newRunHarness()
	local result = h.service:startRun(10)
	assertTrue(result.ok, "solo start works: " .. tostring(result.reason))
	assertEqual(result.phase, "loading", "starts in loading phase")
	assertEqual(#result.members, 1, "one member")
	assertEqual(#h.state.built, 1, "world built once")
	local layout = h.state.built[1].layout
	local ok = RunLayout.validate(layout, Config)
	assertTrue(ok, "built layout is valid")
	assertTrue(result.layout == nil, "start result does not expose the layout")
	local run = h.service:getRunForPlayer(10)
	assertTrue(run ~= nil, "player is in a run")
	assertEqual(run.signature, RunLayout.signature(layout), "signature stored")

	-- Starting again is refused.
	local again = h.service:startRun(10)
	assertFalse(again.ok, "double start refused")
	assertEqual(again.reason, "already_in_run", "already in run reason")

	-- Leaving teleports back to the hideout and clears the world.
	local leave = h.service:leaveRun(10, true)
	assertTrue(leave.ok, "leave works")
	assertTrue(leave.cleared, "run cleared when empty")
	assertEqual(h.state.cleared[1], result.runId, "cleared world id")
	assertEqual(#h.state.teleports, 1, "one teleport")
	assertTrue(h.state.teleports[1].destination.hideout == true, "teleported to hideout")
	assertTrue(h.service:getRunForPlayer(10) == nil, "player no longer in a run")
	assertTrue(h.service:getSpawnForPlayer(10) == nil, "no run spawn after leaving")
end)

test("run service: lobby host starts for the whole crew, others are refused", function()
	local h = newRunHarness()
	local created = h.lobby.createLobby(20, {
		maxPlayers = 3,
		visibility = "Public",
		difficulty = "Normal",
		name = "Host",
	})
	assertTrue(created.ok, "lobby created")
	assertTrue(h.lobby.joinLobby(21, created.lobby.id, nil, "Crew").ok, "crew joined")
	assertTrue(h.lobby.joinLobby(22, created.lobby.id, nil, "Crew2").ok, "crew2 joined")

	-- Non-host cannot start.
	local refused = h.service:startRun(21)
	assertFalse(refused.ok, "non-host refused")
	assertEqual(refused.reason, "not_host", "not host reason")
	assertTrue(h.service:getRunForPlayer(20) == nil, "host not in a run yet")

	-- Host starts; all three enter the same run and layout.
	local started = h.service:startRun(20)
	assertTrue(started.ok, "host starts: " .. tostring(started.reason))
	assertEqual(#started.members, 3, "all crew members")
	local hostRun = h.service:getRunForPlayer(20)
	local crewRun = h.service:getRunForPlayer(21)
	local crew2Run = h.service:getRunForPlayer(22)
	assertTrue(hostRun ~= nil and crewRun ~= nil and crew2Run ~= nil, "all in run")
	assertEqual(hostRun.runId, crewRun.runId, "same run")
	assertEqual(hostRun.layout.signature, crewRun.layout.signature, "same layout")
	-- Spawn position is the same for all members.
	local spawnHost = h.service:getSpawnForPlayer(20)
	local spawnCrew = h.service:getSpawnForPlayer(21)
	assertEqual(spawnHost.x, spawnCrew.x, "shared spawn x")
	assertEqual(spawnHost.z, spawnCrew.z, "shared spawn z")

	-- One member leaves; the run stays for the others.
	local leaveOne = h.service:leaveRun(21, true)
	assertTrue(leaveOne.ok, "member leaves")
	assertFalse(leaveOne.cleared, "run not cleared with members left")
	assertTrue(h.service:getRunForPlayer(20) ~= nil, "host still in run")
	assertTrue(h.service:getRunForPlayer(21) == nil, "leaver out")
	assertEqual(#h.state.cleared, 0, "world not cleared yet")

	-- Last two leave; the world is cleared.
	h.service:leaveRun(20, true)
	local last = h.service:leaveRun(22, true)
	assertTrue(last.cleared, "run cleared on last leave")
	assertEqual(#h.state.cleared, 1, "world cleared once")
end)

test(
	"run service: reveal uses only run members, phase changes, and states differ by seed",
	function()
		local h = newRunHarness()
		local first = h.service:startRun(30)
		local second = h.service:startRun(31)
		assertTrue(first.ok and second.ok, "both solo runs start")
		local run1 = h.state.built[1]
		local run2 = h.state.built[2]
		assertTrue(run1.layout.signature ~= run2.layout.signature, "two runs differ")
		assertTrue(run1.origin.x ~= run2.origin.x, "two runs have separate map origins")

		-- Only member 30 has a position; reveal only runs for run 1.
		h.state.positions[30] = { x = run1.origin.x, z = run1.origin.z + 10 }
		h.service:updateReveal()
		assertEqual(#h.state.revealed, 1, "one run revealed")
		assertEqual(h.state.revealed[1].runId, run1.runId, "run 1 revealed")
		assertEqual(#h.state.revealed[1].positions, 1, "one viewer position")

		-- Phase switch.
		assertTrue(h.service:setPhase(first.runId, "playing"), "phase set")
		assertEqual(h.service:getRunForPlayer(30).phase, "playing", "phase playing")
		assertFalse(h.service:setPhase("missing", "playing"), "unknown run phase fails")

		-- Player removal clears the run without a teleport.
		h.service:handlePlayerRemoving(30)
		assertTrue(
			h.service:getRun(30) == nil or h.service:getRunForPlayer(30) == nil,
			"removed from run"
		)
		assertEqual(#h.state.teleports, 0, "no teleport on removal")
		assertEqual(#h.state.cleared, 1, "run 1 cleared")
	end
)
