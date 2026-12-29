--!strict
--[[
	CosmeticShop.luau

	Pure cosmetic shop rules. No Roblox APIs here.

	Rules (DESIGN.md sections 4.5 and 4.7):
	- Cosmetics are Robux only. Money never buys cosmetics.
	- Placeholder items all have product ID 0, so nothing is purchasable yet.
	- A Robux purchase is never faked. When real product IDs exist, the grant must come
	  from a Roblox purchase receipt (MarketplaceService.ProcessReceipt).
]]

local CosmeticShop = {}

function CosmeticShop.findItem(itemId: any, config: any): any
	if type(itemId) ~= "string" then
		return nil
	end
	for _, item in ipairs(config.COSMETICS.ITEMS) do
		if item.id == itemId then
			return item
		end
	end
	return nil
end

function CosmeticShop.isPurchasable(item: any): boolean
	return type(item) == "table"
		and type(item.robuxProductId) == "number"
		and item.robuxProductId > 0
end

function CosmeticShop.purchaseWithRobux(profile: any, itemId: any, config: any): any
	local item = CosmeticShop.findItem(itemId, config)
	if item == nil then
		return { ok = false, reason = "unknown_item", message = "Unknown cosmetic item." }
	end
	if profile.ownedCosmetics[itemId] == true then
		return {
			ok = false,
			reason = "already_owned",
			message = "You already own " .. item.name .. ".",
		}
	end
	if not CosmeticShop.isPurchasable(item) then
		return {
			ok = false,
			reason = "robux_unavailable",
			message = item.name .. " cannot be bought yet. The product ID is not set.",
		}
	end
	return {
		ok = false,
		reason = "robux_receipt_required",
		message = item.name
			.. " needs a Roblox purchase receipt. Robux purchases are not connected yet.",
	}
end

-- Money never buys cosmetics. This always refuses and returns the reason.
function CosmeticShop.purchaseWithMoney(_profile: any, itemId: any, config: any): any
	local item = CosmeticShop.findItem(itemId, config)
	if item == nil then
		return { ok = false, reason = "unknown_item", message = "Unknown cosmetic item." }
	end
	return {
		ok = false,
		reason = "robux_only",
		message = "Cosmetics can only be bought with Robux, never with money.",
	}
end

return CosmeticShop
