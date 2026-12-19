-- ShopData
-- Location: ReplicatedStorage > Shared > ShopData (ModuleScript)
-- Everything sold for Robux. The OWNER (you) creates each item on the Roblox website and
-- pastes its ID here. While an ID is 0 the item shows "Coming soon" and can't be bought.
--
--   Developer Products (can be bought many times, or once if OneTime = true):
--     create.roblox.com > your game > Monetization > Developer Products > Create
--   Game Passes (bought once, kept forever):
--     create.roblox.com > your game > Monetization > Passes > Create
--
-- Price shown in the shop is only a label: the real price is whatever you set on the website.

local ShopData = {}
ShopData.PurchasesEnabled = false

ShopData.Products = {
	{
		Key = "CashSmall",
		Name = "Stack of Cash",
		Description = "$10,000 cash",
		ProductId = 0,
		SuggestedRobux = 49,
		Rewards = { Cash = 10000 },
	},
	{
		Key = "CashMedium",
		Name = "Briefcase of Cash",
		Description = "$60,000 cash",
		ProductId = 0,
		SuggestedRobux = 199,
		Rewards = { Cash = 60000 },
	},
	{
		Key = "CashLarge",
		Name = "Bank Vault",
		Description = "$400,000 cash",
		ProductId = 0,
		SuggestedRobux = 799,
		Rewards = { Cash = 400000 },
	},
	{
		Key = "StarterBundle",
		Name = "Starter Bundle",
		Description = "$25,000 + City Sedan car",
		ProductId = 0,
		SuggestedRobux = 99,
		OneTime = true,
		Rewards = { Cash = 25000, Vehicle = "Sedan" },
	},
	{
		Key = "EmpireGT",
		Name = "Empire GT",
		Description = "Exclusive purple supercar (shop only)",
		ProductId = 0,
		SuggestedRobux = 699,
		OneTime = true,
		Rewards = { Vehicle = "EmpireGT" },
	},
	{
		Key = "MansionBundle",
		Name = "Mansion Bundle",
		Description = "$250,000 + Luxury Limo + Hilltop Mansion deed (move in when housing opens)",
		ProductId = 0,
		SuggestedRobux = 1499,
		OneTime = true,
		Rewards = { Cash = 250000, Vehicle = "Limo", Unlock = "Mansion" },
	},
}

ShopData.Passes = {
	{
		Key = "DoubleCash",
		Name = "2x Business Income",
		Description = "All your businesses earn double, forever",
		PassId = 0,
		SuggestedRobux = 399,
	},
	{
		Key = "VIP",
		Name = "VIP",
		Description = "VIP tag + 50% bigger mission rewards",
		PassId = 0,
		SuggestedRobux = 249,
	},
}

function ShopData.ProductById(productId)
	for _, product in ShopData.Products do
		if product.ProductId ~= 0 and product.ProductId == productId then
			return product
		end
	end
	return nil
end

return ShopData
