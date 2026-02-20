local module = {
	["Maxwell"] = function(Tool, Humanoid, Ammo, MaxAmmo, ShootCounts)
		return ShootCounts <= 1
	end,
}

return module
