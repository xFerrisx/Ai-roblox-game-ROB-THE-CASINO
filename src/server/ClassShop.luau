--!strict
--[[
	ClassShop.luau

	Pure class purchase and selection rules. No Roblox APIs here.
	The server calls these functions and saves the profile.

	Rules (DESIGN.md section 4.4):
	- Robber is free and owned by everyone.
	- Other classes unlock with money (server deducts) or Robux.
	- Robux purchases need a real developer product ID. All IDs are 0 right now, so every
	  Robux purchase is refused with a reason. A Robux purchase is never faked.
	- Class selection happens in a lobby only. Changing to an owned class is free.
]]

local ClassShop = {}

local function getInfo(classId: any, config: any): any
	if type(classId) ~= "string" then
		return nil
	end
	return config.CLASSES[classId]
end

function ClassShop.isOwned(profile: any, classId: string): boolean
	if classId == "Robber" then
		return true
	end
	return profile.ownedClasses ~= nil and profile.ownedClasses[classId] == true
end

function ClassShop.purchaseWithMoney(profile: any, classId: any, config: any): any
	local info = getInfo(classId, config)
	if info == nil then
		return { ok = false, reason = "unknown_class", message = "Unknown class." }
	end
	if ClassShop.isOwned(profile, classId) then
		return {
			ok = false,
			reason = "already_owned",
			message = "You already own " .. info.displayName .. ".",
		}
	end
	local price = info.moneyPrice
	if type(price) ~= "number" or price < 0 then
		return { ok = false, reason = "invalid_price", message = "This class has no valid price." }
	end
	if profile.money < price then
		return {
			ok = false,
			reason = "not_enough_money",
			message = string.format("Not enough money. %s costs $%d.", info.displayName, price),
		}
	end
	profile.money = profile.money - price
	profile.ownedClasses[classId] = true
	return {
		ok = true,
		classId = classId,
		spent = price,
		money = profile.money,
		message = string.format("Bought %s for $%d.", info.displayName, price),
	}
end

-- Robux purchase path. Product IDs are placeholders set to 0, so nothing is purchasable
-- with Robux yet. When real IDs exist, the purchase must be granted from a Roblox purchase
-- receipt (MarketplaceService.ProcessReceipt), never from a client request alone.
function ClassShop.purchaseWithRobux(profile: any, classId: any, config: any): any
	local info = getInfo(classId, config)
	if info == nil then
		return { ok = false, reason = "unknown_class", message = "Unknown class." }
	end
	if ClassShop.isOwned(profile, classId) then
		return {
			ok = false,
			reason = "already_owned",
			message = "You already own " .. info.displayName .. ".",
		}
	end
	if type(info.robuxProductId) ~= "number" or info.robuxProductId <= 0 then
		return {
			ok = false,
			reason = "robux_unavailable",
			message = string.format(
				"%s cannot be bought with Robux yet. The product ID is not set.",
				info.displayName
			),
		}
	end
	return {
		ok = false,
		reason = "robux_receipt_required",
		message = string.format(
			"%s needs a Roblox purchase receipt. Robux purchases are not connected yet.",
			info.displayName
		),
	}
end

function ClassShop.selectClass(profile: any, classId: any, config: any, inLobby: boolean): any
	local info = getInfo(classId, config)
	if info == nil then
		return { ok = false, reason = "unknown_class", message = "Unknown class." }
	end
	if not inLobby then
		return {
			ok = false,
			reason = "not_in_lobby",
			message = "Join a lobby to change your class.",
		}
	end
	if not ClassShop.isOwned(profile, classId) then
		return {
			ok = false,
			reason = "not_owned",
			message = "You do not own " .. info.displayName .. " yet.",
		}
	end
	profile.selectedClass = classId
	return {
		ok = true,
		classId = classId,
		selectedClass = classId,
		message = "Class changed to " .. info.displayName .. ".",
	}
end

return ClassShop
