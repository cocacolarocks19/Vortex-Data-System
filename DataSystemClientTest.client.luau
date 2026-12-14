local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))
local Client = DataSystem.client

Client.init()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local screenGui = playerGui:WaitForChild("ScreenGui")
local coinsLabel = screenGui:WaitForChild("CoinsLabel")

local function renderCoins(profile)
	if type(profile) == "table" and type(profile.Cash) == "number" then
		coinsLabel.Text = "Coins: " .. tostring(profile.Cash)
	end
end

renderCoins(Client.getProfile())
Client.onProfileChanged(renderCoins)
