--[[
	tests/cases_lobby.luau

	Tests for the in-memory server lobby system:
	create, browse, join, private codes, capacity, host transfer, and closing.
]]

test("lobby: create works for every max size 1 to 5", function()
	for maxPlayers = 1, 5 do
		local svc = newLobby()
		local res = svc.createLobby(501, {
			maxPlayers = maxPlayers,
			visibility = "Public",
			difficulty = "Normal",
			name = "Host",
		})
		assertTrue(res.ok, "create failed for max " .. maxPlayers .. ": " .. tostring(res.reason))
		assertEqual(res.lobby.maxPlayers, maxPlayers, "max players")
		assertEqual(res.lobby.capacity, "1/" .. maxPlayers, "capacity badge")
		assertEqual(res.lobby.memberCount, 1, "member count")
		assertEqual(res.lobby.hostId, 501, "host id")
		assertEqual(res.lobby.difficulty, "Normal", "difficulty")
		assertEqual(res.lobby.visibility, "Public", "visibility")
		assertEqual(res.lobby.members[1].userId, 501, "host is first member")
		assertEqual(res.lobby.members[1].name, "Host", "host name")
		assertTrue(res.lobby.members[1].isHost == true, "host flag")
		assertEqual(res.lobby.joinCode, nil, "public lobby has no join code")
	end
end)

test("lobby: invalid max players, visibility, and difficulty are refused", function()
	local svc = newLobby()
	local cases = {
		{
			opts = { maxPlayers = 0, visibility = "Public", difficulty = "Normal" },
			reason = "invalid_max_players",
		},
		{
			opts = { maxPlayers = 6, visibility = "Public", difficulty = "Normal" },
			reason = "invalid_max_players",
		},
		{
			opts = { maxPlayers = 2.5, visibility = "Public", difficulty = "Normal" },
			reason = "invalid_max_players",
		},
		{
			opts = { maxPlayers = "3", visibility = "Public", difficulty = "Normal" },
			reason = "invalid_max_players",
		},
		{ opts = { visibility = "Public", difficulty = "Normal" }, reason = "invalid_max_players" },
		{
			opts = { maxPlayers = 3, visibility = "Secret", difficulty = "Normal" },
			reason = "invalid_visibility",
		},
		{
			opts = { maxPlayers = 3, visibility = "Public", difficulty = "Nightmare" },
			reason = "invalid_difficulty",
		},
		{ opts = { maxPlayers = 3, visibility = "Public" }, reason = "invalid_difficulty" },
	}
	for _, entry in ipairs(cases) do
		local res = svc.createLobby(510, entry.opts)
		assertFalse(res.ok, "create must fail: " .. entry.reason)
		assertEqual(res.reason, entry.reason, "reason")
		assertTrue(type(res.message) == "string" and res.message ~= "", "message")
	end
	local nilOptions = svc.createLobby(510, nil)
	assertFalse(nilOptions.ok, "nil options must fail")
	assertEqual(nilOptions.reason, "invalid_max_players", "nil options reason")
	assertEqual(svc.getLobbyCount(), 0, "no lobbies were created")
	assertEqual(svc.getPlayerLobbyId(510), nil, "player not bound to a lobby")
end)

test("lobby: public browser shows capacity badge and difficulty", function()
	local svc = newLobby()
	local first = svc.createLobby(520, {
		maxPlayers = 3,
		visibility = "Public",
		difficulty = "Hard",
		name = "Alice",
	})
	local second = svc.createLobby(521, {
		maxPlayers = 5,
		visibility = "Public",
		difficulty = "Easy",
		name = "Bob",
	})
	assertTrue(first.ok and second.ok, "both lobbies created")
	local firstId = first.lobby.id
	local list = svc.listPublicLobbies()
	assertEqual(#list, 2, "public lobby count")
	local found = nil
	for _, entry in ipairs(list) do
		if entry.id == firstId then
			found = entry
		end
	end
	assertTrue(found ~= nil, "first lobby in browser")
	assertEqual(found.capacity, "1/3", "capacity badge")
	assertEqual(found.difficulty, "Hard", "difficulty shown")
	assertEqual(found.hostId, 520, "host id shown")
	assertEqual(found.joinCode, nil, "no join code in browser")
	assertEqual(found.members[1].name, "Alice", "host name shown")

	local joined = svc.joinLobby(522, firstId, nil, "Cara")
	assertTrue(joined.ok, tostring(joined.reason))
	assertEqual(joined.lobby.capacity, "2/3", "badge after join")
	local updated = nil
	for _, entry in ipairs(svc.listPublicLobbies()) do
		if entry.id == firstId then
			updated = entry
		end
	end
	assertTrue(updated ~= nil, "lobby still listed")
	assertEqual(updated.capacity, "2/3", "browser badge updated")
	assertEqual(updated.memberCount, 2, "browser member count")
end)

test("lobby: private lobbies are hidden from the browser and need a code", function()
	local svc = newLobby()
	local created = svc.createLobby(530, {
		maxPlayers = 2,
		visibility = "Private",
		difficulty = "Insane",
		name = "Cara",
	})
	assertTrue(created.ok, tostring(created.reason))
	local lobbyId = created.lobby.id
	local code = created.lobby.joinCode
	assertTrue(type(code) == "string", "private lobby has a code")
	assertEqual(#code, Config.LOBBY.JOIN_CODE_LENGTH, "join code length")
	assertEqual(created.lobby.visibility, "Private", "visibility")
	assertEqual(#svc.listPublicLobbies(), 0, "private lobby must not be listed")

	local noCode = svc.joinLobby(531, lobbyId, nil, "Dan")
	assertFalse(noCode.ok, "join without code must fail")
	assertEqual(noCode.reason, "invalid_code", "no code reason")
	local wrongCode = svc.joinLobby(531, lobbyId, "ZZZZZ", "Dan")
	assertFalse(wrongCode.ok, "join with wrong code must fail")
	assertEqual(wrongCode.reason, "invalid_code", "wrong code reason")
	assertEqual(svc.getPlayerLobbyId(531), nil, "refused player not bound")

	local outsider = svc.getLobbySnapshot(lobbyId, 532)
	assertTrue(outsider ~= nil, "snapshot exists")
	assertEqual(outsider.joinCode, nil, "outsider must not see the join code")

	local joined = svc.joinLobby(531, lobbyId, code, "Dan")
	assertTrue(joined.ok, tostring(joined.reason))
	assertEqual(joined.lobby.capacity, "2/2", "capacity after join")
	assertEqual(joined.lobby.joinCode, code, "member sees the join code")

	local third = svc.joinLobby(532, lobbyId, code, "Eve")
	assertFalse(third.ok, "join into full private lobby must fail")
	assertEqual(third.reason, "lobby_full", "full reason")

	local memberSnap = svc.getLobbySnapshot(lobbyId, 531)
	assertEqual(memberSnap.joinCode, code, "member snapshot has code")
	local unknownCode = svc.joinByCode(533, "NOPE1", "Fay")
	assertFalse(unknownCode.ok, "unknown code must fail")
	assertEqual(unknownCode.reason, "invalid_code", "unknown code reason")
end)

test("lobby: join by code works and ignores case and spaces", function()
	local svc = newLobby()
	local created = svc.createLobby(550, {
		maxPlayers = 3,
		visibility = "Private",
		difficulty = "Hard",
		name = "Host",
	})
	local code = created.lobby.joinCode
	local lower = string.lower(code)
	local padded = "  " .. string.sub(lower, 1, 2) .. " " .. string.sub(lower, 3) .. "  "
	local joined = svc.joinByCode(551, padded, "Guest")
	assertTrue(joined.ok, tostring(joined.reason))
	assertEqual(joined.lobby.id, created.lobby.id, "joined right lobby")
	assertEqual(joined.lobby.capacity, "2/3", "capacity")

	-- A public lobby ignores the code field.
	local public = svc.createLobby(552, {
		maxPlayers = 2,
		visibility = "Public",
		difficulty = "Easy",
		name = "Pub",
	})
	local publicJoin = svc.joinLobby(553, public.lobby.id, "WRONG", "Guest")
	assertTrue(publicJoin.ok, tostring(publicJoin.reason))
	assertEqual(publicJoin.lobby.capacity, "2/2", "public join capacity")
end)

test("lobby: join into a full lobby is refused", function()
	local svc = newLobby()
	local created = svc.createLobby(540, {
		maxPlayers = 2,
		visibility = "Public",
		difficulty = "Normal",
		name = "A",
	})
	local id = created.lobby.id
	assertTrue(svc.joinLobby(541, id, nil, "B").ok, "second member joins")
	local full = svc.joinLobby(542, id, nil, "C")
	assertFalse(full.ok, "join into full lobby must fail")
	assertEqual(full.reason, "lobby_full", "reason")
	assertContains(full.message, "full", "message")
	assertEqual(svc.getLobbySnapshot(id, 540).capacity, "2/2", "capacity unchanged")
	assertEqual(#svc.getLobbyMemberIds(id), 2, "member list unchanged")
	assertEqual(svc.getPlayerLobbyId(542), nil, "refused player not bound")

	local single = svc.createLobby(543, {
		maxPlayers = 1,
		visibility = "Public",
		difficulty = "Normal",
		name = "Solo",
	})
	local soloJoin = svc.joinLobby(544, single.lobby.id, nil, "SoloJoin")
	assertFalse(soloJoin.ok, "max 1 lobby must refuse a second player")
	assertEqual(soloJoin.reason, "lobby_full", "max 1 reason")
end)

test("lobby: one player can be in one lobby at a time", function()
	local svc = newLobby()
	local first = svc.createLobby(560, {
		maxPlayers = 2,
		visibility = "Public",
		difficulty = "Normal",
		name = "A",
	})
	local second = svc.createLobby(561, {
		maxPlayers = 2,
		visibility = "Public",
		difficulty = "Normal",
		name = "B",
	})
	assertTrue(first.ok and second.ok, "both lobbies created")

	local again = svc.createLobby(560, {
		maxPlayers = 2,
		visibility = "Public",
		difficulty = "Normal",
	})
	assertFalse(again.ok, "second create must fail")
	assertEqual(again.reason, "already_in_lobby", "create reason")

	local joinOther = svc.joinLobby(560, second.lobby.id, nil, "A")
	assertFalse(joinOther.ok, "join into another lobby must fail")
	assertEqual(joinOther.reason, "already_in_lobby", "join reason")

	local byCode = svc.joinByCode(560, "ABCDE", "A")
	assertFalse(byCode.ok, "join by code must fail")
	assertEqual(byCode.reason, "already_in_lobby", "join by code reason")

	assertEqual(svc.getPlayerLobbyId(560), first.lobby.id, "player stays in first lobby")
	assertEqual(#svc.getLobbyMemberIds(second.lobby.id), 1, "second lobby unchanged")
	assertEqual(svc.getLobbyCount(), 2, "lobby count")
end)

test("lobby: leaving removes the member and keeps the host", function()
	local svc = newLobby()
	local created = svc.createLobby(570, {
		maxPlayers = 3,
		visibility = "Public",
		difficulty = "Normal",
		name = "Host",
	})
	local id = created.lobby.id
	assertTrue(svc.joinLobby(571, id, nil, "A").ok)
	assertTrue(svc.joinLobby(572, id, nil, "B").ok)
	local result = svc.leaveLobby(571)
	assertTrue(result.ok, tostring(result.reason))
	assertEqual(result.closed, false, "lobby stays open")
	assertEqual(result.hostId, 570, "host unchanged")
	local snap = svc.getLobbySnapshot(id, 570)
	assertEqual(snap.capacity, "2/3", "capacity after leave")
	assertEqual(snap.hostId, 570, "snapshot host")
	assertEqual(snap.memberCount, 2, "member count")
	assertEqual(svc.getPlayerLobbyId(571), nil, "player unbound")
	local leftAgain = svc.leaveLobby(571)
	assertFalse(leftAgain.ok, "leave twice must fail")
	assertEqual(leftAgain.reason, "not_in_lobby", "reason")
end)

test("lobby: host leaving transfers host to the next member", function()
	local svc = newLobby()
	local created = svc.createLobby(580, {
		maxPlayers = 3,
		visibility = "Public",
		difficulty = "Normal",
		name = "Host",
	})
	local id = created.lobby.id
	assertTrue(svc.joinLobby(581, id, nil, "Second").ok)
	assertTrue(svc.joinLobby(582, id, nil, "Third").ok)

	local firstLeave = svc.leaveLobby(580)
	assertTrue(firstLeave.ok, tostring(firstLeave.reason))
	assertEqual(firstLeave.closed, false, "lobby stays open")
	assertEqual(firstLeave.newHostId, 581, "new host id")
	assertEqual(firstLeave.hostId, 581, "host id field")
	assertEqual(svc.getLobbyHostId(id), 581, "service host id")
	local snap = svc.getLobbySnapshot(id, 581)
	assertEqual(snap.hostId, 581, "snapshot host")
	assertEqual(snap.capacity, "2/3", "capacity")
	assertEqual(snap.members[1].userId, 581, "next member first")
	assertTrue(snap.members[1].isHost == true, "next member is host")
	assertEqual(snap.members[2].userId, 582, "third member second")
	assertFalse(snap.members[2].isHost == true, "third member not host")

	local secondLeave = svc.leaveLobby(581)
	assertTrue(secondLeave.ok, tostring(secondLeave.reason))
	assertEqual(secondLeave.newHostId, 582, "host moves again")
	assertEqual(secondLeave.hostId, 582, "host id field")
	assertEqual(svc.getLobbyHostId(id), 582, "service host id")
	assertEqual(svc.getLobbyCount(), 1, "lobby still open")

	-- A non-host leaving must not change the host.
	assertTrue(svc.joinLobby(583, id, nil, "Fourth").ok)
	local nonHostLeave = svc.leaveLobby(583)
	assertTrue(nonHostLeave.ok, tostring(nonHostLeave.reason))
	assertEqual(nonHostLeave.hostId, 582, "host unchanged by member leave")
	assertEqual(nonHostLeave.newHostId, nil, "no host transfer")
end)

test("lobby: last member leaving closes the lobby", function()
	local svc = newLobby()
	local created = svc.createLobby(590, {
		maxPlayers = 2,
		visibility = "Private",
		difficulty = "Easy",
		name = "Solo",
	})
	local id = created.lobby.id
	local code = created.lobby.joinCode
	local result = svc.leaveLobby(590)
	assertTrue(result.ok, tostring(result.reason))
	assertEqual(result.closed, true, "lobby closed")
	assertEqual(result.newHostId, nil, "no new host")
	assertEqual(svc.getLobbyCount(), 0, "lobby removed")
	assertEqual(svc.getLobbySnapshot(id, 590), nil, "snapshot gone")
	assertEqual(svc.getPlayerLobbyId(590), nil, "player unbound")
	local reuse = svc.joinByCode(591, code, "Late")
	assertFalse(reuse.ok, "closed lobby code must not work")
	assertEqual(reuse.reason, "invalid_code", "closed lobby code reason")
end)

test("lobby: private lobby code works after the host leaves", function()
	local svc = newLobby()
	local created = svc.createLobby(600, {
		maxPlayers = 3,
		visibility = "Private",
		difficulty = "Hard",
		name = "Host",
	})
	local id = created.lobby.id
	local code = created.lobby.joinCode
	assertTrue(svc.joinByCode(601, code, "Guest").ok, "guest joins by code")
	local result = svc.leaveLobby(600)
	assertTrue(result.ok, tostring(result.reason))
	assertEqual(result.newHostId, 601, "guest becomes host")
	local joined = svc.joinByCode(602, code, "Late")
	assertTrue(joined.ok, tostring(joined.reason))
	assertEqual(joined.lobby.id, id, "joined the same lobby")
	assertEqual(joined.lobby.capacity, "2/3", "capacity")
	assertEqual(joined.lobby.difficulty, "Hard", "difficulty kept")
	assertEqual(svc.getLobbyHostId(id), 601, "host id kept")
end)

test("lobby: difficulty is locked when the lobby is created", function()
	local svc = newLobby()
	for _, tier in ipairs(Config.LOBBY.DIFFICULTY_ORDER) do
		local created = svc.createLobby(610, {
			maxPlayers = 2,
			visibility = "Public",
			difficulty = tier,
			name = "Host",
		})
		assertTrue(created.ok, "create " .. tier .. ": " .. tostring(created.reason))
		assertEqual(created.lobby.difficulty, tier, "created difficulty")
		local joined = svc.joinLobby(611, created.lobby.id, nil, "Guest")
		assertTrue(joined.ok, tostring(joined.reason))
		assertEqual(joined.lobby.difficulty, tier, "difficulty unchanged after join")
		local snap = svc.getLobbySnapshot(created.lobby.id, 611)
		assertEqual(snap.difficulty, tier, "snapshot difficulty")
		assertTrue(svc.leaveLobby(610).ok, "host leaves")
		assertTrue(svc.leaveLobby(611).ok, "guest leaves")
	end
	-- There is no API to change difficulty after creation.
	assertEqual(svc.setDifficulty, nil, "no difficulty change API exists")
	assertTrue(
		Config.DIFFICULTY.Easy.guardCount < Config.DIFFICULTY.Insane.guardCount,
		"tiers come from Config"
	)
end)

test("lobby: join errors for a missing lobby", function()
	local svc = newLobby()
	local missing = svc.joinLobby(620, "L9999", nil, "A")
	assertFalse(missing.ok, "join must fail")
	assertEqual(missing.reason, "lobby_not_found", "join reason")
	local missingCode = svc.joinByCode(620, "ABCDE", "A")
	assertFalse(missingCode.ok, "join by code must fail")
	assertEqual(missingCode.reason, "invalid_code", "join by code reason")
	assertTrue(
		svc.createLobby(621, { maxPlayers = 1, visibility = "Public", difficulty = "Normal" }).ok,
		"create"
	)
	local afterCreate = svc.joinLobby(622, "nope", nil, "B")
	assertFalse(afterCreate.ok, "bad id must fail")
	assertEqual(afterCreate.reason, "lobby_not_found", "bad id reason")
end)
