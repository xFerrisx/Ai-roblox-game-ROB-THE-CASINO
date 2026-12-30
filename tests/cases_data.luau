--[[
	tests/cases_data.luau

	Tests for profiles, DataStore persistence, schema migration, session locks,
	retry and backoff, daily rewards, classes, and cosmetics.
]]

-- Profiles and persistence

test("profile: new player starts with money 0 and Robber only", function()
	local h = newProfileHarness()
	local profile, reason = h.service:loadProfile(101)
	assertTrue(profile ~= nil, "load failed: " .. tostring(reason))
	assertEqual(profile.money, 0, "money")
	assertEqual(profile.selectedClass, "Robber", "selected class")
	assertTrue(profile.ownedClasses.Robber == true, "Robber owned")
	local ownedCount = 0
	for _ in pairs(profile.ownedClasses) do
		ownedCount += 1
	end
	assertEqual(ownedCount, 1, "owned class count")
	assertEqual(next(profile.ownedCosmetics), nil, "no cosmetics owned")
	assertEqual(profile.dailyStreak, 0, "streak")
	assertEqual(profile.lastClaimDay, 0, "last claim day")
	assertEqual(profile.schemaVersion, Config.DATA.PROFILE_SCHEMA_VERSION, "schema version")
end)

test("profile: save and reload keeps money and daily state", function()
	local ds = newFakeDataStoreService()
	local clock = { now = dayTimestamp(1000) }
	local h1 = newProfileHarness({ dataStoreService = ds, clock = clock })
	assertTrue(h1.service:loadProfile(102) ~= nil)
	giveMoney(h1, 102, 1234)
	local claim = h1.service:claimDaily(102, dayTimestamp(1000))
	assertTrue(claim.ok, tostring(claim.reason))
	h1.service:releaseProfile(102)

	local h2 = newProfileHarness({ dataStoreService = ds, clock = clock })
	local profile, reason = h2.service:loadProfile(102)
	assertTrue(profile ~= nil, "reload failed: " .. tostring(reason))
	assertEqual(profile.money, 1334, "money after reload")
	assertEqual(profile.dailyStreak, 1, "streak after reload")
	assertEqual(
		profile.lastClaimDay,
		DailyRewards.dayIndex(dayTimestamp(1000)),
		"claim day after reload"
	)
end)

test("profile: session lock blocks a second session and releases on exit", function()
	local ds = newFakeDataStoreService()
	local clock = { now = dayTimestamp(1000) }
	local h1 = newProfileHarness({ dataStoreService = ds, clock = clock })
	local h2 = newProfileHarness({ dataStoreService = ds, clock = clock })
	assertTrue(h1.service:loadProfile(103) ~= nil)
	local secondProfile, reason = h2.service:loadProfile(103)
	assertEqual(secondProfile, nil, "second load must fail")
	assertEqual(reason, "session_locked", "lock reason")
	assertTrue(#h2.waits > 0, "lock waits happened")
	h1.service:releaseProfile(103)
	local thirdProfile, thirdReason = h2.service:loadProfile(103)
	assertTrue(thirdProfile ~= nil, "load after release failed: " .. tostring(thirdReason))
end)

test("profile: expired session lock can be taken over", function()
	local ds = newFakeDataStoreService()
	local clock = { now = 1000000 }
	local h1 = newProfileHarness({ dataStoreService = ds, clock = clock })
	local h2 = newProfileHarness({ dataStoreService = ds, clock = clock })
	assertTrue(h1.service:loadProfile(104) ~= nil)
	clock.now += Config.DATA.SESSION_LOCK_TTL_SECONDS + 1
	local profile, reason = h2.service:loadProfile(104)
	assertTrue(profile ~= nil, "stale lock blocked load: " .. tostring(reason))
	-- The old session must not release the new session's lock.
	h1.service:releaseProfile(104)
	assertTrue(lockStore(h1).data["lock_104"].token ~= "", "new lock must remain")
end)

test("profile: DataStore retry uses exponential backoff", function()
	local h = newProfileHarness()
	local store = profileStore(h)
	store.failGet = 2
	local profile, reason = h.service:loadProfile(105)
	assertTrue(profile ~= nil, "load with retries failed: " .. tostring(reason))
	assertEqual(#h.waits, 2, "wait count")
	assertEqual(h.waits[1], Config.DATA.RETRY_BASE_DELAY_SECONDS, "first delay")
	assertEqual(h.waits[2], Config.DATA.RETRY_BASE_DELAY_SECONDS * 2, "second delay")
	assertEqual(store.getCalls, 3, "get calls")
end)

test("profile: retry gives up and releases the lock", function()
	local h = newProfileHarness()
	local store = profileStore(h)
	store.failGet = 99
	local profile, reason = h.service:loadProfile(106)
	assertEqual(profile, nil, "load must fail")
	assertEqual(reason, "datastore_error", "reason")
	assertEqual(lockStore(h).data["lock_106"].expiresAt, 0, "lock released after failed load")
	assertEqual(#h.waits, Config.DATA.RETRY_ATTEMPTS - 1, "retry wait count")
end)

test("profile: failed save rolls back the change", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(111) ~= nil)
	local store = profileStore(h)
	store.failUpdate = 99
	local result = h.service:claimDaily(111, dayTimestamp(1000))
	assertFalse(result.ok, "claim must fail")
	assertEqual(result.reason, "datastore_error", "reason")
	local profile = h.service:getProfile(111)
	assertEqual(profile.money, 0, "money rolled back")
	assertEqual(profile.dailyStreak, 0, "streak rolled back")
	assertEqual(profile.lastClaimDay, 0, "claim day rolled back")
end)

-- Schema versioning and migration

test("schema: v1 save migrates to current version and keeps data", function()
	local ds = newFakeDataStoreService()
	local store = ds:GetDataStore(Config.DATA.PROFILE_STORE_NAME)
	store.data["profile_107"] = {
		schemaVersion = 1,
		money = 2500,
		ownedClasses = { Robber = true, Hacker = true },
		selectedClass = "Hacker",
		dailyStreak = 4,
		lastClaimDay = 900,
	}
	local h = newProfileHarness({ dataStoreService = ds, clock = { now = dayTimestamp(1000) } })
	local profile, reason = h.service:loadProfile(107)
	assertTrue(profile ~= nil, "load failed: " .. tostring(reason))
	assertEqual(profile.money, 2500, "money kept")
	assertEqual(profile.dailyStreak, 4, "streak kept")
	assertEqual(profile.lastClaimDay, 900, "claim day kept")
	assertTrue(profile.ownedClasses.Hacker == true, "owned class kept")
	assertEqual(profile.selectedClass, "Hacker", "selected class kept")
	assertEqual(next(profile.ownedCosmetics), nil, "new cosmetics field added")
	assertEqual(profile.schemaVersion, Config.DATA.PROFILE_SCHEMA_VERSION, "profile version")
	local stored = store.data["profile_107"]
	assertEqual(stored.schemaVersion, Config.DATA.PROFILE_SCHEMA_VERSION, "migrated save written")
	assertEqual(stored.money, 2500, "stored money kept")
	assertEqual(stored.dailyStreak, 4, "stored streak kept")
end)

test("schema: legacy save without version migrates and keeps money", function()
	local ds = newFakeDataStoreService()
	local store = ds:GetDataStore(Config.DATA.PROFILE_STORE_NAME)
	store.data["profile_108"] = { money = 900, dailyStreak = 2, lastClaimDay = 950 }
	local h = newProfileHarness({ dataStoreService = ds })
	local profile, reason = h.service:loadProfile(108)
	assertTrue(profile ~= nil, "load failed: " .. tostring(reason))
	assertEqual(profile.money, 900, "money kept")
	assertEqual(profile.dailyStreak, 2, "streak kept")
	assertEqual(profile.lastClaimDay, 950, "claim day kept")
	assertTrue(profile.ownedClasses.Robber == true, "Robber added")
	assertEqual(profile.selectedClass, "Robber", "selected class default")
	assertTrue(type(profile.ownedCosmetics) == "table", "cosmetics field added")
	assertEqual(profile.schemaVersion, Config.DATA.PROFILE_SCHEMA_VERSION, "migrated version")
end)

test("schema: newer save is refused and never overwritten", function()
	local ds = newFakeDataStoreService()
	local store = ds:GetDataStore(Config.DATA.PROFILE_STORE_NAME)
	local newer = {
		schemaVersion = 99,
		money = 777,
		ownedClasses = { Robber = true },
		selectedClass = "Robber",
		dailyStreak = 5,
		lastClaimDay = 900,
		ownedCosmetics = {},
		futureField = "keep me",
	}
	store.data["profile_109"] = newer
	local h = newProfileHarness({ dataStoreService = ds })
	local profile, reason = h.service:loadProfile(109)
	assertEqual(profile, nil, "newer save must not load")
	assertEqual(reason, "schema_too_new", "reason")
	local stored = store.data["profile_109"]
	assertEqual(stored.schemaVersion, 99, "version untouched")
	assertEqual(stored.money, 777, "money untouched")
	assertEqual(stored.futureField, "keep me", "future field untouched")
	assertEqual(lockStore(h).data["lock_109"].expiresAt, 0, "lock released")
end)

test("schema: save refuses to overwrite a newer save written mid-session", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(110) ~= nil)
	local store = profileStore(h)
	store.data["profile_110"] = {
		schemaVersion = 99,
		money = 4242,
		ownedClasses = { Robber = true },
		selectedClass = "Robber",
		dailyStreak = 0,
		lastClaimDay = 0,
		ownedCosmetics = {},
	}
	local result = h.service:claimDaily(110, dayTimestamp(1000))
	assertFalse(result.ok, "claim must be refused")
	assertEqual(result.reason, "schema_too_new", "reason")
	local stored = store.data["profile_110"]
	assertEqual(stored.schemaVersion, 99, "newer save version kept")
	assertEqual(stored.money, 4242, "newer save money kept")
	local profile = h.service:getProfile(110)
	assertEqual(profile.money, 0, "memory rolled back")
	assertEqual(profile.dailyStreak, 0, "streak rolled back")
	local savedAgain, saveReason = h.service:saveProfile(110)
	assertFalse(savedAgain, "later saves stay refused")
	assertEqual(saveReason, "schema_too_new", "later save reason")
end)

-- Daily rewards

test("daily: first claim gives base reward and starts a 1 day streak", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(201) ~= nil)
	local result = h.service:claimDaily(201, dayTimestamp(1000))
	assertTrue(result.ok, tostring(result.reason))
	assertEqual(result.reward, Config.DAILY_REWARDS.baseAmount, "reward")
	assertEqual(result.streak, 1, "streak")
	local profile = h.service:getProfile(201)
	assertEqual(profile.money, Config.DAILY_REWARDS.baseAmount, "money")
	assertEqual(profile.dailyStreak, 1, "profile streak")
	assertEqual(profile.lastClaimDay, 1000, "claim day")
	local stored = profileStore(h).data["profile_201"]
	assertEqual(stored.money, Config.DAILY_REWARDS.baseAmount, "saved money")
	assertEqual(stored.dailyStreak, 1, "saved streak")
end)

test("daily: second claim on the same UTC day is refused", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(202) ~= nil)
	assertTrue(h.service:claimDaily(202, dayTimestamp(1000)).ok)
	local before = profileStore(h).updateCalls
	local again = h.service:claimDaily(202, dayTimestamp(1000) + 60)
	assertFalse(again.ok, "second claim must fail")
	assertEqual(again.reason, "already_claimed", "reason")
	local profile = h.service:getProfile(202)
	assertEqual(profile.money, Config.DAILY_REWARDS.baseAmount, "money unchanged")
	assertEqual(profileStore(h).updateCalls, before, "no save on refused claim")
end)

test("daily: consecutive UTC days raise the reward by growthPerDay", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(203) ~= nil)
	local base = Config.DAILY_REWARDS.baseAmount
	local growth = Config.DAILY_REWARDS.growthPerDay
	local expectedMoney = 0
	for offset = 0, 2 do
		local result = h.service:claimDaily(203, dayTimestamp(1000 + offset))
		assertTrue(result.ok, tostring(result.reason))
		assertEqual(result.streak, offset + 1, "streak")
		assertEqual(result.reward, base + growth * offset, "reward")
		expectedMoney += base + growth * offset
	end
	assertEqual(h.service:getProfile(203).money, expectedMoney, "total money")
end)

test("daily: streak and reward stop growing at the streak cap", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(204) ~= nil)
	local base = Config.DAILY_REWARDS.baseAmount
	local growth = Config.DAILY_REWARDS.growthPerDay
	local cap = Config.DAILY_REWARDS.streakCapDays
	local expectedMoney = 0
	for offset = 0, cap + 2 do
		local result = h.service:claimDaily(204, dayTimestamp(2000 + offset))
		assertTrue(result.ok, tostring(result.reason))
		local expectedStreak = math.min(offset + 1, cap)
		assertEqual(result.streak, expectedStreak, "streak at day " .. (offset + 1))
		assertEqual(
			result.reward,
			base + growth * (expectedStreak - 1),
			"reward at day " .. (offset + 1)
		)
		expectedMoney += result.reward
	end
	assertEqual(h.service:getProfile(204).dailyStreak, cap, "final streak is capped")
	assertEqual(h.service:getProfile(204).money, expectedMoney, "total money")
end)

test("daily: missed day resets the streak to 1", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(205) ~= nil)
	assertTrue(h.service:claimDaily(205, dayTimestamp(1000)).ok)
	assertEqual(h.service:claimDaily(205, dayTimestamp(1001)).streak, 2, "second day streak")
	-- Day 1002 is missed.
	local afterGap = h.service:claimDaily(205, dayTimestamp(1003))
	assertTrue(afterGap.ok, tostring(afterGap.reason))
	assertEqual(afterGap.streak, 1, "streak reset")
	assertEqual(afterGap.reward, Config.DAILY_REWARDS.baseAmount, "reward reset")
	assertEqual(h.service:getProfile(205).dailyStreak, 1, "profile streak reset")
end)

test("daily: day changes at UTC midnight", function()
	assertEqual(DailyRewards.dayIndex(1000 * 86400), 1000, "start of day 1000")
	assertEqual(DailyRewards.dayIndex(1000 * 86400 - 1), 999, "last second of day 999")
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(206) ~= nil)
	local late = h.service:claimDaily(206, 1001 * 86400 - 1)
	assertTrue(late.ok, tostring(late.reason))
	assertEqual(late.streak, 1, "late claim streak")
	local early = h.service:claimDaily(206, 1001 * 86400)
	assertTrue(early.ok, tostring(early.reason))
	assertEqual(early.streak, 2, "next UTC day is consecutive")
	assertEqual(
		early.reward,
		Config.DAILY_REWARDS.baseAmount + Config.DAILY_REWARDS.growthPerDay,
		"reward"
	)
	local sameDay = h.service:claimDaily(206, 1001 * 86400 + 86399)
	assertFalse(sameDay.ok, "last second of same UTC day must be refused")
	assertEqual(sameDay.reason, "already_claimed", "same day reason")
end)

test("daily: claimed reward and streak persist across sessions", function()
	local ds = newFakeDataStoreService()
	local clock = { now = dayTimestamp(1000) }
	local h1 = newProfileHarness({ dataStoreService = ds, clock = clock })
	assertTrue(h1.service:loadProfile(207) ~= nil)
	assertTrue(h1.service:claimDaily(207, dayTimestamp(1000)).ok)
	assertTrue(h1.service:claimDaily(207, dayTimestamp(1001)).ok)
	h1.service:releaseProfile(207)

	local h2 = newProfileHarness({ dataStoreService = ds, clock = clock })
	local profile, reason = h2.service:loadProfile(207)
	assertTrue(profile ~= nil, "reload failed: " .. tostring(reason))
	assertEqual(profile.money, 250, "money after reload")
	assertEqual(profile.dailyStreak, 2, "streak after reload")
	assertEqual(profile.lastClaimDay, 1001, "claim day after reload")
	local status = h2.service:getDailyStatus(207, dayTimestamp(1002))
	assertTrue(status.canClaim, "claimable on day 1002")
	assertEqual(status.streak, 2, "status streak")
	assertEqual(status.nextStreak, 3, "status next streak")
	assertEqual(status.reward, 200, "status next reward")
	local claim = h2.service:claimDaily(207, dayTimestamp(1002))
	assertTrue(claim.ok, tostring(claim.reason))
	assertEqual(claim.reward, 200, "third day reward")
	assertEqual(h2.service:getProfile(207).money, 450, "money after third claim")
end)

test("daily: status shows claimed state for the rest of the day", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(208) ~= nil)
	local before = h.service:getDailyStatus(208, dayTimestamp(1000))
	assertTrue(before.canClaim, "claimable before claim")
	assertFalse(before.claimedToday, "not claimed before claim")
	assertEqual(before.reward, Config.DAILY_REWARDS.baseAmount, "reward before claim")
	assertTrue(h.service:claimDaily(208, dayTimestamp(1000)).ok)
	local after = h.service:getDailyStatus(208, dayTimestamp(1000))
	assertFalse(after.canClaim, "not claimable after claim")
	assertTrue(after.claimedToday, "claimed today")
	assertEqual(after.reward, 0, "no reward while claimed")
	assertEqual(after.streak, 1, "streak after claim")
	assertEqual(after.streakCap, Config.DAILY_REWARDS.streakCapDays, "streak cap shown")
end)

-- Classes

test("classes: config has full roster with prices and zero Robux IDs", function()
	local expected = {
		"Robber",
		"Hacker",
		"Lock Picker",
		"Climber",
		"Dress Artist",
		"Brute",
		"Runner",
		"Spotter",
		"Medic",
		"Demolition",
	}
	assertEqual(#Config.CLASS_ORDER, #expected, "class count")
	for index, classId in ipairs(expected) do
		assertEqual(Config.CLASS_ORDER[index], classId, "class order")
		local info = Config.CLASSES[classId]
		assertTrue(info ~= nil, "missing class info: " .. classId)
		assertTrue(type(info.moneyPrice) == "number", "money price type: " .. classId)
		assertTrue(type(info.robuxPrice) == "number", "Robux price type: " .. classId)
		assertEqual(info.robuxProductId, 0, "Robux product ID must stay 0: " .. classId)
	end
	assertEqual(Config.CLASSES.Robber.moneyPrice, 0, "Robber is free")
	assertEqual(Config.CLASSES.Robber.robuxPrice, 0, "Robber has no Robux price")
	assertTrue(Config.CLASSES.Hacker.moneyPrice > 0, "Hacker has a money price")
	assertTrue(Config.CLASSES.Hacker.robuxPrice > 0, "Hacker has a placeholder Robux price")
	assertTrue(Config.CLASSES.Spotter.suggested == true, "Spotter is suggested")
	assertTrue(Config.CLASSES.Medic.suggested == true, "Medic is suggested")
	assertTrue(Config.CLASSES.Demolition.suggested == true, "Demolition is suggested")
	assertTrue(Config.CLASSES.Hacker.suggested == false, "Hacker is not suggested")
end)

test("classes: buy with money deducts and unlocks", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(301) ~= nil)
	giveMoney(h, 301, 6000)
	local result = h.service:buyClassWithMoney(301, "Hacker")
	assertTrue(result.ok, tostring(result.reason))
	local price = Config.CLASSES.Hacker.moneyPrice
	assertEqual(result.spent, price, "spent")
	local profile = h.service:getProfile(301)
	assertEqual(profile.money, 6000 - price, "money after buy")
	assertTrue(profile.ownedClasses.Hacker == true, "Hacker owned")
	assertEqual(profile.selectedClass, "Robber", "buy must not select the class")
	local stored = profileStore(h).data["profile_301"]
	assertEqual(stored.money, 6000 - price, "saved money")
	assertTrue(stored.ownedClasses.Hacker == true, "saved ownership")

	assertTrue(h.service:releaseProfile(301))
	local h2 = newProfileHarness({ dataStoreService = h.dataStoreService })
	local reloaded = h2.service:loadProfile(301)
	assertTrue(reloaded ~= nil, "reload failed")
	assertTrue(reloaded.ownedClasses.Hacker == true, "ownership after reload")
	assertEqual(reloaded.money, 6000 - price, "money after reload")
end)

test("classes: not enough money is refused", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(302) ~= nil)
	local price = Config.CLASSES.Hacker.moneyPrice
	giveMoney(h, 302, price - 1)
	local before = profileStore(h).updateCalls
	local result = h.service:buyClassWithMoney(302, "Hacker")
	assertFalse(result.ok, "buy must fail")
	assertEqual(result.reason, "not_enough_money", "reason")
	assertContains(result.message, "Not enough money", "message")
	local profile = h.service:getProfile(302)
	assertEqual(profile.money, price - 1, "money unchanged")
	assertFalse(profile.ownedClasses.Hacker == true, "class not owned")
	assertEqual(profileStore(h).updateCalls, before, "no save on refused buy")
end)

test("classes: buying twice is refused and does not double charge", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(303) ~= nil)
	giveMoney(h, 303, 20000)
	assertTrue(h.service:buyClassWithMoney(303, "Hacker").ok)
	local moneyAfterFirst = h.service:getProfile(303).money
	local again = h.service:buyClassWithMoney(303, "Hacker")
	assertFalse(again.ok, "second buy must fail")
	assertEqual(again.reason, "already_owned", "reason")
	assertEqual(h.service:getProfile(303).money, moneyAfterFirst, "no second charge")
end)

test("classes: Robber is already owned", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(304) ~= nil)
	giveMoney(h, 304, 5000)
	local result = h.service:buyClassWithMoney(304, "Robber")
	assertFalse(result.ok, "Robber buy must fail")
	assertEqual(result.reason, "already_owned", "reason")
	assertEqual(h.service:getProfile(304).money, 5000, "money unchanged")
end)

test("classes: Robux purchase is refused while product ID is 0", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(305) ~= nil)
	giveMoney(h, 305, 10000)
	local before = profileStore(h).updateCalls
	for _, classId in ipairs(Config.CLASS_ORDER) do
		local info = Config.CLASSES[classId]
		assertEqual(info.robuxProductId, 0, "placeholder ID must stay 0: " .. classId)
		if classId ~= "Robber" then
			local result = h.service:buyClassWithRobux(305, classId)
			assertFalse(result.ok, "Robux buy must fail: " .. classId)
			assertEqual(result.reason, "robux_unavailable", "reason: " .. classId)
			assertContains(result.message, "product ID", "message: " .. classId)
		end
	end
	local profile = h.service:getProfile(305)
	assertEqual(profile.money, 10000, "money unchanged")
	for classId in pairs(profile.ownedClasses) do
		assertEqual(classId, "Robber", "only Robber owned")
	end
	assertEqual(profileStore(h).updateCalls, before, "no save on refused Robux buy")
end)

test("classes: unknown class is refused", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(306) ~= nil)
	giveMoney(h, 306, 10000)
	assertEqual(h.service:buyClassWithMoney(306, "Wizard").reason, "unknown_class", "money buy")
	assertEqual(h.service:buyClassWithRobux(306, "Wizard").reason, "unknown_class", "Robux buy")
	assertEqual(h.service:buyClassWithMoney(306, nil).reason, "unknown_class", "nil class")
	assertEqual(h.service:getProfile(306).money, 10000, "money unchanged")
end)

test("classes: class selection requires a lobby", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(307) ~= nil)
	giveMoney(h, 307, 5000)
	assertTrue(h.service:buyClassWithMoney(307, "Hacker").ok)
	local outside = h.service:selectClass(307, "Hacker", false)
	assertFalse(outside.ok, "selection outside a lobby must fail")
	assertEqual(outside.reason, "not_in_lobby", "reason")
	assertEqual(h.service:getProfile(307).selectedClass, "Robber", "selection unchanged")
end)

test("classes: changing to an owned class in a lobby is free", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(308) ~= nil)
	giveMoney(h, 308, 5000)
	assertTrue(h.service:buyClassWithMoney(308, "Hacker").ok)
	local moneyBefore = h.service:getProfile(308).money
	local selected = h.service:selectClass(308, "Hacker", true)
	assertTrue(selected.ok, tostring(selected.reason))
	assertEqual(h.service:getProfile(308).selectedClass, "Hacker", "selected class")
	assertEqual(h.service:getProfile(308).money, moneyBefore, "selection is free")
	assertEqual(profileStore(h).data["profile_308"].selectedClass, "Hacker", "selection saved")

	local unowned = h.service:selectClass(308, "Runner", true)
	assertFalse(unowned.ok, "unowned class must fail")
	assertEqual(unowned.reason, "not_owned", "reason")
	assertEqual(h.service:getProfile(308).selectedClass, "Hacker", "selection stays")

	local back = h.service:selectClass(308, "Robber", true)
	assertTrue(back.ok, tostring(back.reason))
	assertEqual(h.service:getProfile(308).selectedClass, "Robber", "back to Robber")
	assertEqual(h.service:getProfile(308).money, moneyBefore, "still free")
end)

-- Cosmetics placeholder shop

test("cosmetics: config items are Robux only with zero product IDs", function()
	assertEqual(#Config.COSMETICS.CATEGORIES, 3, "category count")
	assertEqual(Config.COSMETICS.CATEGORIES[1], "Outfits", "first category")
	assertEqual(Config.COSMETICS.CATEGORIES[2], "Skins", "second category")
	assertEqual(Config.COSMETICS.CATEGORIES[3], "Van Decals", "third category")
	assertTrue(#Config.COSMETICS.ITEMS > 0, "placeholder items exist")
	local seen = {}
	for _, item in ipairs(Config.COSMETICS.ITEMS) do
		assertTrue(type(item.id) == "string" and item.id ~= "", "item id")
		assertTrue(type(item.name) == "string" and item.name ~= "", "item name")
		assertTrue(item.robuxPrice > 0, "placeholder Robux price: " .. item.id)
		assertEqual(item.robuxProductId, 0, "product ID must stay 0: " .. item.id)
		seen[item.category] = true
	end
	for _, category in ipairs(Config.COSMETICS.CATEGORIES) do
		assertTrue(seen[category] == true, "no placeholder item in category " .. category)
	end
end)

test("cosmetics: Robux and money purchases are refused with a reason", function()
	local h = newProfileHarness()
	assertTrue(h.service:loadProfile(401) ~= nil)
	giveMoney(h, 401, 999999)
	local item = Config.COSMETICS.ITEMS[1]
	local robuxResult = h.service:buyCosmeticWithRobux(401, item.id)
	assertFalse(robuxResult.ok, "Robux buy must fail")
	assertEqual(robuxResult.reason, "robux_unavailable", "Robux reason")
	assertContains(robuxResult.message, "product ID", "Robux message")
	local moneyResult = h.service:buyCosmeticWithMoney(401, item.id)
	assertFalse(moneyResult.ok, "money buy must fail")
	assertEqual(moneyResult.reason, "robux_only", "money reason")
	assertContains(moneyResult.message, "Robux", "money message")
	local unknown = h.service:buyCosmeticWithRobux(401, "not_a_real_item")
	assertEqual(unknown.reason, "unknown_item", "unknown item reason")
	local profile = h.service:getProfile(401)
	assertEqual(profile.money, 999999, "money unchanged")
	assertEqual(next(profile.ownedCosmetics), nil, "nothing owned")
end)

-- Studio Play without a published place: never call GetDataStore there.

test("profile: unpublished Studio decides memory-only before any DataStore call", function()
	assertTrue(ProfileServiceModule.useMemoryOnly(true, 0), "Studio with GameId 0 is memory-only")
	assertFalse(ProfileServiceModule.useMemoryOnly(true, 123), "published Studio uses DataStore")
	assertFalse(ProfileServiceModule.useMemoryOnly(false, 0), "live server uses DataStore")
	assertFalse(ProfileServiceModule.useMemoryOnly(false, 123), "live server uses DataStore")
end)

test("profile: unavailable DataStore does not call GetDataStore and fails cleanly", function()
	local calls = 0
	local brokenService = {
		GetDataStore = function(_self: any, _name: string): any
			calls += 1
			error("You must publish this place to the web to access DataStore.")
		end,
	}
	local service = ProfileServiceModule.new({
		config = Config,
		dataStoreService = brokenService,
		dataStoreAvailable = false,
	})
	assertEqual(calls, 0, "GetDataStore must not be called")
	local profile, reason = service:loadProfile(501)
	assertEqual(profile, nil, "no profile without a store")
	assertEqual(reason, "datastore_unavailable", "store error reason")
	local saveOk, saveReason = service:saveProfile(501)
	assertFalse(saveOk, "save must fail without a store")
	assertEqual(saveReason, "not_loaded", "save without a loaded session")
end)

test("profile: memoryOnly store loads, saves, and claims daily", function()
	local service = ProfileServiceModule.new({
		config = Config,
		dataStoreService = nil,
		memoryOnly = true,
		now = function()
			return dayTimestamp(1000)
		end,
	})
	local profile, reason = service:loadProfile(502)
	assertTrue(profile ~= nil, "load failed: " .. tostring(reason))
	local claim = service:claimDaily(502, dayTimestamp(1000))
	assertTrue(claim.ok, "claim failed: " .. tostring(claim.reason))
	assertEqual(service:getProfile(502).money, Config.DAILY_REWARDS.baseAmount, "money after claim")
	local saved, saveReason = service:releaseProfile(502)
	assertTrue(saved, "release save failed: " .. tostring(saveReason))
end)
