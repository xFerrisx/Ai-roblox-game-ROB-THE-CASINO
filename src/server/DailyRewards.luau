--!strict
--[[
	DailyRewards.luau

	Pure daily login reward logic. No Roblox APIs here, so it can be tested headlessly.

	Rules (DESIGN.md section 4.6):
	- Claimed once per UTC day per player.
	- Consecutive days increase the reward by Config.DAILY_REWARDS.growthPerDay.
	- A missed day resets the streak to 1.
	- The streak stops growing at Config.DAILY_REWARDS.streakCapDays.
	- Day numbers are UTC day indexes: math.floor(unixTime / 86400).
	- Timestamps are passed in by the server, so the server clock owns the day.
]]

local DailyRewards = {}

local SECONDS_PER_DAY = 86400

function DailyRewards.dayIndex(timestampUTC: number): number
	return math.floor(timestampUTC / SECONDS_PER_DAY)
end

function DailyRewards.rewardForStreak(streak: number, settings: any): number
	local capped = math.clamp(streak, 1, settings.streakCapDays)
	return settings.baseAmount + settings.growthPerDay * (capped - 1)
end

-- Read-only status for the UI. No profile change.
function DailyRewards.getStatus(profile: any, nowTimestamp: number, settings: any): any
	local today = DailyRewards.dayIndex(nowTimestamp)
	local last = profile.lastClaimDay or 0
	local canClaim = last < today
	local currentStreak = profile.dailyStreak or 0
	local nextStreak = 1
	if canClaim and last == today - 1 then
		nextStreak = math.min(currentStreak + 1, settings.streakCapDays)
	end
	local reward = 0
	if canClaim then
		reward = DailyRewards.rewardForStreak(nextStreak, settings)
	end
	return {
		canClaim = canClaim,
		claimedToday = not canClaim,
		streak = currentStreak,
		streakCap = settings.streakCapDays,
		nextStreak = nextStreak,
		reward = reward,
		todayDayIndex = today,
	}
end

-- Claims the reward into the profile. The caller (ProfileService) saves the profile.
function DailyRewards.claim(profile: any, nowTimestamp: number, settings: any): any
	local today = DailyRewards.dayIndex(nowTimestamp)
	local last = profile.lastClaimDay or 0
	if last >= today then
		return {
			ok = false,
			reason = "already_claimed",
			message = "You already claimed today's reward. Come back tomorrow.",
		}
	end
	local newStreak = 1
	if last == today - 1 then
		newStreak = math.min((profile.dailyStreak or 0) + 1, settings.streakCapDays)
	end
	local reward = DailyRewards.rewardForStreak(newStreak, settings)
	profile.dailyStreak = newStreak
	profile.lastClaimDay = today
	profile.money = (profile.money or 0) + reward
	return {
		ok = true,
		reward = reward,
		streak = newStreak,
		money = profile.money,
		message = string.format("Daily reward claimed: $%d. Streak: %d day(s).", reward, newStreak),
	}
end

return DailyRewards
