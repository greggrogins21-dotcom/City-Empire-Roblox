--!strict

local Environment = {}
export type Settings = {
	ProductionUniverseId: number,
	ProductionPlaceId: number,
	ProductionEnabled: boolean,
	StagingUniverseId: number,
	StagingPlaceId: number,
}
export type Selection = {
	Name: "Development" | "Staging" | "Production" | "Blocked",
	StoreName: string?,
}

function Environment.select(isStudio: boolean, universe: number, place: number, config: Settings): Selection
	if config.StagingUniverseId > 0 and config.StagingPlaceId > 0
		and config.StagingUniverseId ~= config.ProductionUniverseId
		and config.StagingPlaceId ~= config.ProductionPlaceId
		and universe == config.StagingUniverseId and place == config.StagingPlaceId
	then
		return { Name = "Staging", StoreName = "PlayerData_Staging_v1" }
	end
	if isStudio then
		return { Name = "Development" }
	end
	if config.ProductionEnabled and universe > 0 and place > 0
		and universe == config.ProductionUniverseId and place == config.ProductionPlaceId
	then
		return { Name = "Production", StoreName = "PlayerData_v1" }
	end
	return { Name = "Blocked" }
end

return Environment
