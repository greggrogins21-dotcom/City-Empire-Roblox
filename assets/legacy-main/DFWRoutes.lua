local Routes = {}

local function p(x, z)
	return Vector3.new(x, 0.6, z)
end

function Routes.Exchange(x, v, y)
	return Vector3.new(85 + x, y or 0.6, -3800 - v)
end

Routes.List = {
	{
		Id = "MetroSurvey", Name = "Metro Market Survey", Minutes = 16, Cash = 3200, XP = 650,
		Description = "Survey demand across the metro before opening a shop.",
		Stops = {
			{ "City Plaza", p(0, 24) }, { "Plano market", p(85, -1720) },
			{ "Trinity Exchange south", Routes.Exchange(16, 35) },
			{ "Exchange waterfront", Routes.Exchange(15, 640) },
			{ "Exchange terminal", Routes.Exchange(15, 1030) },
		},
	},
	{
		Id = "RegionalDelivery", Name = "Regional Delivery Circuit", Minutes = 20, Cash = 5200, XP = 950,
		Description = "Visit regional distribution stops and finish at the exchange.",
		Stops = {
			{ "Irving depot", p(-1720, -85) }, { "City Plaza", p(0, 24) },
			{ "Mesquite depot", p(1720, 85) }, { "Plano depot", p(85, -1720) },
			{ "Exchange terminal", Routes.Exchange(15, 1030) },
		},
	},
	{
		Id = "PropertyAtlas", Name = "Property Appraisal Tour", Minutes = 18, Cash = 4400, XP = 800,
		Description = "Inspect residential markets and the new waterfront district.",
		Stops = {
			{ "City Plaza", p(0, 24) }, { "Arlington center", p(-85, 1720) },
			{ "Irving center", p(-1720, -85) }, { "Exchange offices", Routes.Exchange(16, 300) },
			{ "Exchange waterfront", Routes.Exchange(15, 640) },
		},
	},
	{
		Id = "VisitorCircuit", Name = "Visitor Guide Circuit", Minutes = 17, Cash = 3900, XP = 750,
		Description = "Tour the metro's visitor stops and the new river crossing.",
		Stops = {
			{ "City Plaza", p(0, 24) }, { "Mesquite center", p(1720, 85) },
			{ "Plano center", p(85, -1720) }, { "Exchange waterfront", Routes.Exchange(15, 640) },
			{ "Exchange terminal", Routes.Exchange(15, 1030) },
		},
	},
}
return Routes
