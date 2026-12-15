
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local DataSystem = script.Parent
local Config = require(DataSystem.Config)

local GuiCreator = {}

local initialized = false
local mainFrame = nil

local function formatTable(tbl, indent)
	indent = indent or 0
	local pad = string.rep("  ", indent)
	local lines = {}
	for k, v in pairs(tbl) do
		if type(v) == "table" then
			table.insert(lines, pad .. tostring(k) .. ":")
			table.insert(lines, formatTable(v, indent + 1))
		else
			table.insert(lines, pad .. tostring(k) .. " = " .. tostring(v))
		end
	end
	return table.concat(lines, "\n")
end

local function buildInspectorGui(adminRemote)
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "VortexAdminDataInspector"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleInspector"
	toggleBtn.Size = UDim2.new(0, 145, 0, 32)
	toggleBtn.Position = UDim2.new(1, -160, 0, 12)
	toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
	toggleBtn.TextColor3 = Color3.fromRGB(240, 244, 248)
	toggleBtn.TextSize = 13
	toggleBtn.Text = "Data Inspector [F4]"
	toggleBtn.Parent = screenGui

	mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 560, 0, 360)
	mainFrame.Position = UDim2.new(0.5, -280, 0.5, -180)
	mainFrame.BackgroundColor3 = Color3.fromRGB(22, 25, 31)
	mainFrame.BorderSizePixel = 0
	mainFrame.Visible = false
	mainFrame.Parent = screenGui

	local titleBar = Instance.new("TextLabel")
	titleBar.Size = UDim2.new(1, -100, 0, 34)
	titleBar.Position = UDim2.new(0, 12, 0, 0)
	titleBar.BackgroundTransparency = 1
	titleBar.TextColor3 = Color3.fromRGB(255, 255, 255)
	titleBar.TextSize = 14
	titleBar.TextXAlignment = Enum.TextXAlignment.Left
	titleBar.Text = "Vortex Server Data Inspector"
	titleBar.Parent = mainFrame

	local refreshBtn = Instance.new("TextButton")
	refreshBtn.Size = UDim2.new(0, 80, 0, 26)
	refreshBtn.Position = UDim2.new(1, -90, 0, 4)
	refreshBtn.BackgroundColor3 = Color3.fromRGB(48, 110, 220)
	refreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	refreshBtn.TextSize = 12
	refreshBtn.Text = "Refresh"
	refreshBtn.Parent = mainFrame

	local playerList = Instance.new("ScrollingFrame")
	playerList.Size = UDim2.new(0, 175, 1, -44)
	playerList.Position = UDim2.new(0, 10, 0, 38)
	playerList.BackgroundColor3 = Color3.fromRGB(28, 32, 40)
	playerList.BorderSizePixel = 0
	playerList.CanvasSize = UDim2.new(0, 0, 0, 0)
	playerList.ScrollBarThickness = 4
	playerList.Parent = mainFrame

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = playerList

	local dataScroll = Instance.new("ScrollingFrame")
	dataScroll.Size = UDim2.new(1, -200, 1, -44)
	dataScroll.Position = UDim2.new(0, 190, 0, 38)
	dataScroll.BackgroundColor3 = Color3.fromRGB(16, 18, 23)
	dataScroll.BorderSizePixel = 0
	dataScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	dataScroll.ScrollBarThickness = 5
	dataScroll.Parent = mainFrame

	local dataText = Instance.new("TextLabel")
	dataText.Size = UDim2.new(1, -16, 0, 0)
	dataText.Position = UDim2.new(0, 8, 0, 8)
	dataText.BackgroundTransparency = 1
	dataText.TextColor3 = Color3.fromRGB(190, 235, 200)

	dataText.TextSize = 13
	dataText.TextXAlignment = Enum.TextXAlignment.Left
	dataText.TextYAlignment = Enum.TextYAlignment.Top
	dataText.Text = "Select a player on the left to inspect their live profile."
	dataText.Parent = dataScroll

	local selectedUserId = nil

	local function renderPlayerData(entry)
		if not entry then
			dataText.Text = "No data available for selected player."
			return
		end

		local header = string.format(
			"Player: %s (%s)\nUserId: %d | Loaded: %s\n----------------------------------------\n",
			tostring(entry.Name),
			tostring(entry.DisplayName or entry.Name),
			entry.UserId,
			tostring(entry.Loaded)
		)

		if type(entry.Data) == "table" then
			dataText.Text = header .. formatTable(entry.Data, 0)
		else
			dataText.Text = header .. "<Profile not loaded>"
		end
	end

	local function refreshSnapshot()
		local callOk, snapshot = pcall(function()
			return adminRemote:InvokeServer("GetAll")
		end)

		if not callOk or type(snapshot) ~= "table" then
			dataText.Text = "Failed to fetch player data from server."
			return
		end

		for _, child in ipairs(playerList:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		for _, entry in pairs(snapshot) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -6, 0, 30)
			btn.BackgroundColor3 = (selectedUserId == entry.UserId)
				and Color3.fromRGB(55, 115, 215)
				or Color3.fromRGB(38, 43, 54)
			btn.TextColor3 = Color3.fromRGB(245, 245, 245)
			btn.TextSize = 12
			btn.Text = string.format(" %s (%d)", entry.Name, entry.UserId)
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.Parent = playerList

			btn.MouseButton1Click:Connect(function()
				selectedUserId = entry.UserId
				renderPlayerData(entry)
				refreshSnapshot()
			end)

			if selectedUserId == entry.UserId then
				renderPlayerData(entry)
			end
		end
	end

	local function toggleInspector()
		mainFrame.Visible = not mainFrame.Visible
		if mainFrame.Visible then
			refreshSnapshot()
		end
	end

	GuiCreator.toggle = toggleInspector

	toggleBtn.MouseButton1Click:Connect(toggleInspector)
	refreshBtn.MouseButton1Click:Connect(refreshSnapshot)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.F4 then
			toggleInspector()
		end
	end)
end

function GuiCreator.init()
	if initialized then
		return
	end
	initialized = true

	local adminRemote = ReplicatedStorage:FindFirstChild(Config.AdminRemoteName)
		or ReplicatedStorage:WaitForChild(Config.AdminRemoteName, 10)

	if not adminRemote or not adminRemote:IsA("RemoteFunction") then
		return
	end

	local ok, isAuthorized = pcall(function()
		return adminRemote:InvokeServer("CheckAccess")
	end)

	if ok and isAuthorized == true then
		buildInspectorGui(adminRemote)
	end
end

return GuiCreator
