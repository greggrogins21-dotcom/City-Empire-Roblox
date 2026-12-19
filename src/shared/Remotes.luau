-- Remotes
-- Location: ReplicatedStorage > Shared > Remotes (ModuleScript)
-- The master list of every RemoteEvent / RemoteFunction in the game.
-- To add a new remote later, just add its name to a list below.
-- The server creates them automatically on startup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

Remotes.FOLDER_NAME = "RemoteEvents"

-- RemoteEvents: one-way messages
Remotes.Events = {
	"ClientReady", -- client -> server: "I finished loading"
	"Notify", -- server -> client: show a message on screen
	"MoneyChanged", -- server -> client: (cash, bank) after any money change
	"OpenATM", -- server -> client: open the ATM screen
	"ProgressChanged", -- server -> client: (level, xp, xpNeeded)
	"MissionUpdated", -- server -> client: mission tracker state
	"OpenDialogue", -- server -> client: show an NPC conversation
	"CollectItem", -- client -> server: (itemIndex) "I picked up this mission item"
	"GoToPlot", -- client -> server: "take me to my plot"
	"OpenDealership", -- server -> client: open the Empire Motors menu
	"CollectToken", -- client -> server: (tokenIndex) "I walked into this Lone Star Token"
	"TokensUpdated", -- server -> client: ({ Collected = {indexes}, Total }) which tokens you have
	"FireWeapon", -- client -> server: (weaponId, aimPosition) "I pulled the trigger"
	"ReloadWeapon", -- client -> server: (weaponId)
	"ShotFx", -- server -> all clients: (origin, hitPosition, color) draw a bullet tracer
	"OpenGunShop", -- server -> client: open the Lone Star Outfitters menu
	"WantedChanged", -- server -> client: (stars 0-5)
	"InteriorEntered", -- server -> client: (storeName, typeName) or (nil, nil) when you leave
	"OpenRealty", -- server -> client: open the Lone Star Realty menu
	"RaceUpdate", -- server -> client: race offer / countdown / checkpoint / finish ({ Kind = ... })
	"OpenHustle", -- server -> client: (traderId) open the trade screen
	"SideQuestUpdate", -- server -> client: side quest offer / progress / done ({ Kind = ... })
	"OpenProperty", -- server -> client: (propertyId) open the city property menu
	"OpenFurniture", -- server -> client: (spotIndex) open the furniture menu for an empty spot
	"CareerUpdated", -- server -> client: career board and current shift
	"OnboardingUpdated", -- server -> client: tutorial progress
	"DFWCircuit",
	"MotorWorksUpdate",
	"DowntownUpdate",
}

-- RemoteFunctions: client asks, server answers
Remotes.Functions = {
	"BankTransaction", -- client -> server: (action, amount) returns (success, message)
	"MissionAction", -- client -> server: ("Accept" | "Abandon", missionId) returns (success, message)
	"VehicleAction", -- client -> server: ("List" | "Buy" | "Spawn" | "Despawn", vehicleId) returns (success, result)
	"WeaponAction", -- client -> server: ("List" | "Buy", weaponId) returns (success, result)
	"RaceAction", -- client -> server: ("Start", raceId) | ("Quit") returns (success, message)
	"HustleAction", -- client -> server: ("Info" | "Buy" | "Sell", traderId, itemId, amount) returns (success, result)
	"TycoonAction", -- client -> server: ("Info" | "HireWorker" | "HireManager" | "BuyUpgrade" | "Franchise", arg) returns (success, result)
	"SideQuestAction", -- client -> server: ("Accept" | "Quit" | "State", questId) returns (success, result)
	"PropertyAction", -- client -> server: ("List" | "Buy" | "Collect" | "Upgrade", propertyId) returns (success, result)
	"HomeAction", -- client -> server: ("List" | "BuyHome" | "MoveIn" | "GoHome" | "Furnish", a, b) returns (success, result)
	"CareerAction", -- client -> server: career board and work shift requests
	"OnboardingAction", -- client -> server: pause, resume or acknowledge using the map
}

local function getRemote(name)
	local folder = ReplicatedStorage:WaitForChild(Remotes.FOLDER_NAME, 10)
	if not folder then
		error("[Remotes] RemoteEvents folder never appeared. Is ServerMain running?")
	end
	local remote = folder:WaitForChild(name, 10)
	if not remote then
		error("[Remotes] Remote '" .. name .. "' not found. Is it listed in Shared > Remotes?")
	end
	return remote
end

-- Used by CLIENT code to get a RemoteEvent
function Remotes.GetEvent(name)
	return getRemote(name)
end

-- Used by CLIENT code to get a RemoteFunction
function Remotes.GetFunction(name)
	return getRemote(name)
end

return Remotes
