-- ShopController
-- Location: StarterPlayer > StarterPlayerScripts > Controllers > ShopController (ModuleScript)
-- The SHOP button and Robux store menu. Buying opens Roblox's own purchase window;
-- the server (StoreService) gives the rewards after Roblox confirms the payment.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIKit = require(Shared:WaitForChild("UIKit"))
local ShopData = require(Shared:WaitForChild("ShopData"))

local player = Players.LocalPlayer

local ShopController = {}

local GOLD = Color3.fromRGB(220, 160, 30)
local PURPLE = Color3.fromRGB(130, 60, 200)

local gui
local shopButton
local panel

local function fill()
	panel:Clear()
	for _, pass in ShopData.Passes do
		local owned = player:GetAttribute(pass.Key) == true
		if owned then
			panel:AddRow(pass.Name, pass.Description, "OWNED", PURPLE, nil)
		else
			panel:AddRow(pass.Name, pass.Description, "R$ " .. pass.SuggestedRobux, PURPLE, function()
				if not ShopData.PurchasesEnabled or pass.PassId == 0 then
					panel:SetStatus("Coming soon!")
					return
				end
				MarketplaceService:PromptGamePassPurchase(player, pass.PassId)
			end)
		end
	end
	for _, product in ShopData.Products do
		if product.OneTime and player:GetAttribute("Bought_" .. product.Key) == true then
			panel:AddRow(product.Name, product.Description, "OWNED", GOLD, nil)
			continue
		end
		panel:AddRow(product.Name, product.Description, "R$ " .. product.SuggestedRobux, GOLD, function()
			if not ShopData.PurchasesEnabled or product.ProductId == 0 then
				panel:SetStatus("Coming soon!")
				return
			end
			MarketplaceService:PromptProductPurchase(player, product.ProductId)
		end)
	end
end

function ShopController:Init()
	gui = UIKit.ScreenGui("ShopGui")
	shopButton = UIKit.SideButton(gui, "SHOP", GOLD, 1)
	panel = UIKit.Panel(gui, Color3.fromRGB(255, 210, 90))
end

function ShopController:Start()
	shopButton.Activated:Connect(function()
		if panel:IsOpen() then
			panel:Close()
			return
		end
		panel:Open("SHOP")
		fill()
	end)
end

return ShopController
