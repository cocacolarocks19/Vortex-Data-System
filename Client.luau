local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = script.Parent
local Config = require(DataSystem.Config)

local currentProfile = Config.deepCopy(Config.DefaultProfile)
local listeners = {}
local initialized = false

local function fireListeners()
	for _, callback in ipairs(listeners) do
		local ok, err = pcall(callback, currentProfile)
		if not ok then
			warn("[DataSystem.client]: Listener error: " .. tostring(err))
		end
	end
end

local Client = {}

function Client.getProfile()
	return currentProfile
end

function Client.setProfile(newProfile)
	if type(newProfile) == "table" then
		currentProfile = Config.reconcile(Config.DefaultProfile, Config.deepCopy(newProfile))
	else
		currentProfile = Config.deepCopy(Config.DefaultProfile)
	end

	fireListeners()
end

function Client.onProfileChanged(callback)
	if type(callback) == "function" then
		table.insert(listeners, callback)
	end
end

function Client.init()
	if initialized then
		return
	end
	initialized = true

	local remote = ReplicatedStorage:WaitForChild(Config.RemoteName)
	remote.OnClientEvent:Connect(function(profilePayload)
		Client.setProfile(profilePayload)
	end)
end

return Client
