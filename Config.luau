local Config = {
	StoreName = "VortexPlayerData_v1",
	KeyPrefix = "Player_",
	RemoteName = "DataSystemProfileSync",
	SaveInterval = 120,
	DefaultProfile = {
		Cash = 500,
		StormPoints = 0,
		UnlockedVehicles = { "StarterTruck" },
		Settings = {
			RadarAudio = true,
			CameraShake = true,
		},
	},
}

function Config.deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[Config.deepCopy(k)] = Config.deepCopy(v)
	end
	return copy
end

function Config.reconcile(template, current)
	for key, defaultVal in pairs(template) do
		if current[key] == nil then
			current[key] = Config.deepCopy(defaultVal)
		elseif type(defaultVal) == "table" and type(current[key]) == "table" then
			Config.reconcile(defaultVal, current[key])
		end
	end
	return current
end

return Config
