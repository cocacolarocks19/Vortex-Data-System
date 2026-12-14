local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = script.Parent
local Config = require(DataSystem.Config)

local store = DataStoreService:GetDataStore(Config.StoreName)
local profiles = {}
local loaded = {}
local adminIds = {}
local onProfileUpdated = nil
local syncRemote = nil
local adminRemote = nil
local initialized = false

local function getOrCreateInstance(className, name)
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end

	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = ReplicatedStorage
	return inst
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

function Server.isAdmin(player)
	if not player then
		return false
	end
	return adminIds[player.UserId] == true
end

function Server.setAdminIds(idList)
	adminIds = {}
	if type(idList) == "table" then
		for _, id in ipairs(idList) do
			if type(id) == "number" then
				adminIds[id] = true
			end
		end
	end
end

function Server.addAdminId(userId)
	if type(userId) == "number" then
		adminIds[userId] = true
	end
end

function Server.setOnProfileUpdated(callback)
	onProfileUpdated = callback
end

function Server.flagTampering(player, reason)
	warn("[DataSystem.server]: Tampering detected for " .. tostring(player and player.Name) .. ": " .. tostring(reason))
	local userId = player and player.UserId
	if userId then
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
		local valid, reason = Config.validateAgainstTemplate(Config.DefaultProfile, profile)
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

	local valid, reason = Config.validateAgainstTemplate(Config.DefaultProfile, profile)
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

function Server.getAllProfilesSnapshot()
	local snapshot = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local data = profiles[plr.UserId]
		snapshot[tostring(plr.UserId)] = {
			Name = plr.Name,
			DisplayName = plr.DisplayName,
			UserId = plr.UserId,
			Loaded = loaded[plr.UserId] == true,
			Data = data and Config.deepCopy(data) or nil,
		}
	end
	return snapshot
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

	local valid, reason = Config.validateAgainstTemplate(Config.DefaultProfile, profile)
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

	options = type(options) == "table" and options or {}

	-- 1. Apply custom template if provided in setup
	if type(options.defaultProfile) == "table" then
		Config.setDefaultProfile(options.defaultProfile)
	end

	-- 2. Register authorized admin UserIds
	if type(options.adminIds) == "table" then
		Server.setAdminIds(options.adminIds)
	end

	local kickOnLoadError = options.kickOnLoadError == true
	syncRemote = getOrCreateInstance("RemoteEvent", Config.RemoteName)
	adminRemote = getOrCreateInstance("RemoteFunction", Config.AdminRemoteName)

	-- 3. Secure server-side endpoint for Admin Inspector GUI
	adminRemote.OnServerInvoke = function(requestingPlayer, action, targetUserId)
		if not Server.isAdmin(requestingPlayer) then
			Server.flagTampering(requestingPlayer, "Unauthorized admin data inspect request")
			return nil
		end

		if action == "CheckAccess" then
			return true
		elseif action == "GetAll" then
			return Server.getAllProfilesSnapshot()
		elseif action == "GetPlayer" and type(targetUserId) == "number" then
			local target = Players:GetPlayerByUserId(targetUserId)
			if target and profiles[targetUserId] then
				return {
					Name = target.Name,
					UserId = target.UserId,
					Loaded = loaded[targetUserId] == true,
					Data = Config.deepCopy(profiles[targetUserId]),
				}
			end
		end

		return nil
	end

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
