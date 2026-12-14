local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))
local Server = DataSystem.server

Server.init({ kickOnLoadError = false })

-- Example 1: Trigger a tampering kick (sets loaded[userId] = false and kicks)
local function testTamperKick(player)
	Server.loadProfile(player)
	Server.flagTampering(player, "Simulated client tamper attempt")
end

-- Example 2: Trigger an invalid profile state kick (e.g., negative Cash)
local function testInvalidStateKick(player)
	Server.loadProfile(player)
	Server.updateProfile(player, function(profile)
		profile.Cash = -50
	end)
end

-- Uncomment one during a playtest to verify the kick message appears
-- Players.PlayerAdded:Connect(testTamperKick)
-- Players.PlayerAdded:Connect(testInvalidStateKick)
