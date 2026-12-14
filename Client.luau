local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = script.Parent
local Config = require(DataSystem.Config)
local GuiCreator = require(DataSystem.GuiCreator)

local Client = {}

local currentProfile = Config.deepCopy(Config.DefaultProfile)
local listeners = {}
local initialized = false

local function fireListeners()
	local snapshot = Config.deepCopy(currentProfile)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, snapshot)
	end
end

function Client.getProfile()
	return Config.deepCopy(currentProfile)
end

function Client.setProfile(newProfile)
	if type(newProfile) ~= "table" then
		return
	end
	currentProfile = Config.reconcile(Config.DefaultProfile, Config.deepCopy(newProfile))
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

	local syncRemote = ReplicatedStorage:FindFirstChild(Config.RemoteName)
		or ReplicatedStorage:WaitForChild(Config.RemoteName, 10)

	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote.OnClientEvent:Connect(function(profileSnapshot)
			Client.setProfile(profileSnapshot)
		end)
	end

	task.spawn(function()
		GuiCreator.init()
	end)
end

return Client
