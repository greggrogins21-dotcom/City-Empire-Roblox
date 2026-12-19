-- GameEvents
-- Location: ServerScriptService > Services > GameEvents (ModuleScript, a helper, not a service)
-- A tiny message board between services. Any service can report "this player just did X"
-- and anyone listening (MissionService) hears it. Used for mission steps like
-- "knock out 5 crew members" or "ride the Texas Star".
--
-- Event names used in the game:
--   CrewKO, Robbery, LostCops, Eat, BuyWeapon, BuyCar, BuyHome, Furnish, Deposit,
--   Enter_<InteriorType> (Enter_Mart, Enter_Bank, Enter_Realty...),
--   ObservationDeck, StadiumField, RideWheel, RideDrop, RideCarousel,
--   SkyDeck, SkyPenthouse, Helipad (Empire Sky Tower),
--   BuyBusiness, Buy_<Id>, Upgrade, Upgrade_<Id>, BusinessStage, Collect, Serve, Serve_<Id>, RushServe

local GameEvents = {}

local listeners = {}

function GameEvents.Fire(player, name, amount, source)
	for _, callback in listeners do
		task.spawn(callback, player, name, amount or 1, source)
	end
end

function GameEvents.Connect(callback)
	table.insert(listeners, callback)
end

return GameEvents
