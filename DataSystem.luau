local RunService = game:GetService("RunService")

local module = {
	config = require(script.Config),
}

if RunService:IsServer() then
	module.server = require(script.Server)
else
	local guiManager = require(script.GuiCreator)
	module.client = require(script.Client)
	module.Gui_Manager = guiManager
end

return module
