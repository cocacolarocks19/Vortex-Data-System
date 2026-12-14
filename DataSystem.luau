local RunService = game:GetService("RunService")

local module = {
	config = require(script.Config),
}

if RunService:IsServer() then
	module.server = require(script.Server)
else
	module.client = require(script.Client)
end

return module
