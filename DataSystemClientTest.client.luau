local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))
local Client = DataSystem.client

Client.init()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local screenGui = playerGui:WaitForChild("ScreenGui", 10)
local coinsLabel = screenGui and screenGui:WaitForChild("CoinsLabel", 10)

local function renderCoins(profile)
	if not coinsLabel then
		return
	end
	if type(profile) == "table" and type(profile.Cash) == "number" then
		coinsLabel.Text = "Coins: " .. tostring(profile.Cash)
	end
end

renderCoins(Client.getProfile())
Client.onProfileChanged(renderCoins)
