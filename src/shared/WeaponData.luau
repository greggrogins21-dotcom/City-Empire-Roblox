-- WeaponData
-- Location: ReplicatedStorage > Shared > WeaponData (ModuleScript)
-- Every weapon sold at Lone Star Outfitters (Southside). Weapons only hurt rival crews
-- and police for now (no player-vs-player yet). Numbers are checked on the SERVER;
-- the client copy is only used to show the shop and the ammo counter.
--   Damage = per hit (per pellet for shotguns)   FireRate = seconds between shots
--   Spread = degrees of random aim error         Auto = hold to keep firing

local WeaponData = {}

WeaponData.List = {
	{
		Id = "Bat",
		Name = "Baseball Bat",
		Price = 500,
		RequiredLevel = 1,
		Melee = true,
		Damage = 28,
		FireRate = 0.6,
		Range = 7,
		Color = Color3.fromRGB(170, 120, 70),
	},
	{
		Id = "Crowbar",
		Name = "Steel Crowbar",
		Price = 1800,
		RequiredLevel = 2,
		Melee = true,
		Damage = 36,
		FireRate = 0.75,
		Range = 7.5,
		Color = Color3.fromRGB(180, 40, 40),
	},
	{
		Id = "Pistol",
		Name = "Peacemaker Pistol",
		Price = 3000,
		RequiredLevel = 3,
		Damage = 18,
		FireRate = 0.3,
		MagSize = 12,
		ReloadTime = 1.4,
		Range = 220,
		Spread = 1.5,
		Color = Color3.fromRGB(60, 60, 65),
	},
	{
		Id = "Revolver",
		Name = "Six-Shooter Revolver",
		Price = 8000,
		RequiredLevel = 6,
		Damage = 34,
		FireRate = 0.55,
		MagSize = 6,
		ReloadTime = 2.2,
		Range = 240,
		Spread = 1,
		Color = Color3.fromRGB(150, 152, 158),
	},
	{
		Id = "SMG",
		Name = "Ranger SMG",
		Price = 15000,
		RequiredLevel = 8,
		Damage = 12,
		FireRate = 0.11, -- 9 shots a second (the server allows at most 10 remote calls a second)
		MagSize = 30,
		ReloadTime = 1.8,
		Range = 180,
		Spread = 3.5,
		Auto = true,
		Color = Color3.fromRGB(45, 45, 50),
	},
	{
		Id = "CoachGun",
		Name = "Texas Coach Gun",
		Price = 22000,
		RequiredLevel = 10,
		Damage = 10,
		Pellets = 9,
		FireRate = 0.45,
		MagSize = 2,
		ReloadTime = 2,
		Range = 60,
		Spread = 8,
		Color = Color3.fromRGB(120, 72, 40),
	},
	{
		Id = "Shotgun",
		Name = "Longhorn Shotgun",
		Price = 35000,
		RequiredLevel = 12,
		Damage = 9,
		Pellets = 7,
		FireRate = 0.9,
		MagSize = 6,
		ReloadTime = 2.4,
		Range = 80,
		Spread = 7,
		Color = Color3.fromRGB(110, 75, 45),
	},
	{
		Id = "LeverRifle",
		Name = "Ranch Hand Lever Rifle",
		Price = 55000,
		RequiredLevel = 15,
		Damage = 42,
		FireRate = 0.8,
		MagSize = 8,
		ReloadTime = 2.4,
		Range = 420,
		Spread = 0.5,
		Color = Color3.fromRGB(120, 72, 40),
	},
	{
		Id = "Rifle",
		Name = "Lone Star Rifle",
		Price = 90000,
		RequiredLevel = 18,
		Damage = 24,
		FireRate = 0.13,
		MagSize = 30,
		ReloadTime = 2,
		Range = 320,
		Spread = 1.4,
		Auto = true,
		Color = Color3.fromRGB(70, 75, 60),
	},
	{
		Id = "Marksman",
		Name = "Marshal Marksman Rifle",
		Price = 250000,
		RequiredLevel = 25,
		Damage = 95,
		FireRate = 1.4,
		MagSize = 5,
		ReloadTime = 2.6,
		Range = 600,
		Spread = 0.2,
		Color = Color3.fromRGB(40, 50, 40),
	},
}

local byId = {}
for index, weapon in WeaponData.List do
	weapon.Order = index
	byId[weapon.Id] = weapon
end

function WeaponData.Get(id)
	return byId[id]
end

return WeaponData
