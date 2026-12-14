local Config = {
	StoreName = "DefaultDataTemplate",
	KeyPrefix = "Player_",
	RemoteName = "DataSystemProfileSync",
	AdminRemoteName = "DataSystemAdminInspect",
	SaveInterval = 120,
	DefaultProfile = {},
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

function Config.setDefaultProfile(customTemplate)
	if type(customTemplate) == "table" then
		Config.DefaultProfile = Config.deepCopy(customTemplate)
	end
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

function Config.validateAgainstTemplate(template, data)
	if type(data) ~= "table" then
		return false, "Profile is not a table"
	end

	for key, expectedVal in pairs(template) do
		local actualVal = data[key]
		local expectedType = type(expectedVal)

		if type(actualVal) ~= expectedType then
			return false, "Invalid type for key '" .. tostring(key) .. "' (expected " .. expectedType .. ")"
		end

		if expectedType == "number" then
			if actualVal ~= actualVal or actualVal == math.huge or actualVal == -math.huge or actualVal < 0 then
				return false, "Invalid numeric value for '" .. tostring(key) .. "'"
			end
		elseif expectedType == "table" then
			-- Validate nested dictionary keys if template defines named keys
			local isDict = false
			for subKey in pairs(expectedVal) do
				if type(subKey) == "string" then
					isDict = true
					break
				end
			end
			if isDict then
				local ok, reason = Config.validateAgainstTemplate(expectedVal, actualVal)
				if not ok then
					return false, reason
				end
			end
		end
	end

	return true
end

return Config
