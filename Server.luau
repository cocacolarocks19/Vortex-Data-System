local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = script.Parent
local Config = require(DataSystem.Config)

local store = DataStoreService:GetDataStore(Config.StoreName)
local profiles = {}
local loaded = {}
local onProfileUpdated = nil
local syncRemote = nil
local initialized = false

local function getOrCreateRemote()
	local existing = ReplicatedStorage:FindFirstChild(Config.RemoteName)
	if existing then
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = Config.RemoteName
	remote.Parent = ReplicatedStorage
	return remote
end

local function kickPlayer(player, reason)
	if not player or not player.Parent then
		return
	end

	local message = "[DataSystem]: " .. tostring(reason or "Session integrity error")
	local ok, err = pcall(function()
		player:Kick(message)
	end)
	if not ok then
		warn("[DataSystem.server]: Failed to kick " .. player.Name .. ": " .. tostring(err))
	end
end

local function validateProfileShape(data)
	if type(data) ~= "table" then
		return false, "Profile is not a table"
	end
	if type(data.Cash) ~= "number" or data.Cash ~= data.Cash or data.Cash < 0 then
		return false, "Invalid Cash value"
	end
	if type(data.StormPoints) ~= "number" or data.StormPoints ~= data.StormPoints or data.StormPoints < 0 then
		return false, "Invalid StormPoints value"
	end
	if type(data.UnlockedVehicles) ~= "table" then
		return false, "Invalid UnlockedVehicles table"
	end
	if type(data.Settings) ~= "table" then
		return false, "Invalid Settings table"
	end
	return true
end

local function replicateToPlayer(player, profile)
	if syncRemote and player and player.Parent then
		local ok, err = pcall(function()
			syncRemote:FireClient(player, Config.deepCopy(profile))
		end)
		if not ok then
			warn("[DataSystem.server]: Failed to replicate profile to " .. player.Name .. ": " .. tostring(err))
		end
	end
end

local function notifyUpdate(player, profile)
	replicateToPlayer(player, profile)

	if type(onProfileUpdated) == "function" then
		local ok, err = pcall(onProfileUpdated, player, profile)
		if not ok then
			warn("[DataSystem.server]: onProfileUpdated error: " .. tostring(err))
		end
	end
end

local Server = {}

function Server.setOnProfileUpdated(callback)
	onProfileUpdated = callback
end

function Server.flagTampering(player, reason)
	warn("[DataSystem.server]: Tampering detected for " .. tostring(player and player.Name) .. ": " .. tostring(reason))
	local userId = player and player.UserId
	if userId then
		-- Prevent saving potentially compromised session mutations
		loaded[userId] = false
	end
	kickPlayer(player, "Invalid or tampered data detected (" .. tostring(reason or "security check failed") .. ")")
end

function Server.loadProfile(player, kickOnError)
	local userId = player.UserId
	local key = Config.KeyPrefix .. tostring(userId)

	local ok, rawData = pcall(function()
		return store:GetAsync(key)
	end)

	if not ok then
		warn("[DataSystem.server]: Failed to load profile for " .. player.Name .. ": " .. tostring(rawData))
		loaded[userId] = false
		profiles[userId] = Config.deepCopy(Config.DefaultProfile)
		if kickOnError then
			kickPlayer(player, "Could not load your saved data. Please rejoin.")
		end
		return profiles[userId]
	end

	local profile
	if rawData == nil then
		profile = Config.deepCopy(Config.DefaultProfile)
	elseif type(rawData) == "table" then
		profile = Config.reconcile(Config.DefaultProfile, Config.deepCopy(rawData))
		local valid, reason = validateProfileShape(profile)
		if not valid then
			Server.flagTampering(player, reason)
			return nil
		end
	else
		Server.flagTampering(player, "Corrupted saved data type")
		return nil
	end

	profiles[userId] = profile
	loaded[userId] = true
	notifyUpdate(player, profile)
	return profile
end

function Server.saveProfile(player)
	local userId = player.UserId
	if not loaded[userId] then
		warn("[DataSystem.server]: Skipped saving " .. player.Name .. " because data is not safely loaded")
		return false
	end

	local profile = profiles[userId]
	if type(profile) ~= "table" then
		return false
	end

	local valid, reason = validateProfileShape(profile)
	if not valid then
		Server.flagTampering(player, reason)
		return false
	end

	local key = Config.KeyPrefix .. tostring(userId)
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(_old)
			return Config.deepCopy(profile)
		end)
	end)

	if not ok then
		warn("[DataSystem.server]: Failed to save profile for " .. player.Name .. ": " .. tostring(err))
		return false
	end

	return true
end

function Server.getProfile(player)
	return profiles[player.UserId]
end

function Server.updateProfile(player, mutator)
	local profile = profiles[player.UserId]
	if type(profile) ~= "table" or type(mutator) ~= "function" then
		return false
	end

	local ok, err = pcall(mutator, profile)
	if not ok then
		warn("[DataSystem.server]: Mutator error for " .. player.Name .. ": " .. tostring(err))
		kickPlayer(player, "A data update error occurred. Please rejoin.")
		return false
	end

	local valid, reason = validateProfileShape(profile)
	if not valid then
		Server.flagTampering(player, reason)
		return false
	end

	notifyUpdate(player, profile)
	return true
end

function Server.removeProfile(player)
	local userId = player.UserId
	Server.saveProfile(player)
	profiles[userId] = nil
	loaded[userId] = nil
end

function Server.init(options)
	if initialized then
		return
	end
	initialized = true

	local kickOnLoadError = type(options) == "table" and options.kickOnLoadError == true
	syncRemote = getOrCreateRemote()

	for _, player in ipairs(Players:GetPlayers()) do
		local loadFn = function(plr)
			Server.loadProfile(plr, kickOnLoadError)
		end
		if task and task.spawn then
			task.spawn(loadFn, player)
		else
			loadFn(player)
		end
	end

	Players.PlayerAdded:Connect(function(player)
		Server.loadProfile(player, kickOnLoadError)
	end)
	Players.PlayerRemoving:Connect(Server.removeProfile)

	if task and task.spawn then
		task.spawn(function()
			while true do
				task.wait(Config.SaveInterval)
				for _, player in ipairs(Players:GetPlayers()) do
					Server.saveProfile(player)
				end
			end
		end)
	end

	if game.BindToClose then
		game:BindToClose(function()
			for _, player in ipairs(Players:GetPlayers()) do
				Server.saveProfile(player)
			end
		end)
	end
end

return Server
