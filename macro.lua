
local players = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")

local player = players.LocalPlayer

local checkpoints = {
	Vector3.new(-631.6, 5324.261, 780.128),
	Vector3.new(-821.6, 5324.261, 780.128),
	Vector3.new(-821.6, 5324.261, 663.128),
	Vector3.new(-804.6, 5324.261, 663.128)
}

local running = false
local closed = false
local movementConnection

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoMovementUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(250, 155)
frame.Position = UDim2.new(0.5, -125, 0.5, -77)
frame.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 40)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -45, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "Auto Movement"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextSize = 17
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = titleBar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(30, 30)
closeButton.Position = UDim2.new(1, -35, 0, 5)
closeButton.BackgroundColor3 = Color3.fromRGB(180, 55, 55)
closeButton.Text = "X"
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.TextSize = 16
closeButton.Font = Enum.Font.GothamBold
closeButton.Parent = titleBar

local function createButton(name, position, color)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -30, 0, 32)
	button.Position = position
	button.BackgroundColor3 = color
	button.Text = name
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 14
	button.Font = Enum.Font.GothamBold
	button.Parent = frame

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 6)
	buttonCorner.Parent = button

	return button
end

local playButton = createButton(
	"PLAY",
	UDim2.fromOffset(15, 45),
	Color3.fromRGB(55, 155, 85)
)

local stopButton = createButton(
	"STOP",
	UDim2.fromOffset(15, 84),
	Color3.fromRGB(180, 65, 65)
)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 20)
status.Position = UDim2.fromOffset(10, 124)
status.BackgroundTransparency = 1
status.Text = "Status: Idle"
status.TextColor3 = Color3.fromRGB(180, 180, 190)
status.TextSize = 11
status.Font = Enum.Font.Gotham
status.Parent = frame

local function stopMovement(message)
	running = false

	if movementConnection then
		movementConnection:Disconnect()
		movementConnection = nil
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if humanoid then
		humanoid:Move(Vector3.zero, false)
	end

	status.Text = "Status: " .. (message or "Stopped")
end

local function startMovement()
	if running or closed then
		return
	end

	running = true
	status.Text = "Status: Resetting..."

	local oldCharacter = player.Character
	local respawnConnection

	respawnConnection = player.CharacterAdded:Connect(function(character)
		if not running or closed then
			respawnConnection:Disconnect()
			return
		end

		respawnConnection:Disconnect()

		task.spawn(function()
			local humanoid = character:WaitForChild("Humanoid")
			local rootPart = character:WaitForChild("HumanoidRootPart")

			if not running or closed then
				return
			end

			local checkpointIndex = 1

			status.Text = "Status: Checkpoint 1/4"

			movementConnection = runService.Heartbeat:Connect(function()
				if not running or closed then
					return
				end

				if not character.Parent or humanoid.Health <= 0 then
					stopMovement()
					return
				end

				local target = checkpoints[checkpointIndex]

				local difference = target - rootPart.Position

				local horizontalDifference = Vector3.new(
					difference.X,
					0,
					difference.Z
				)

				if horizontalDifference.Magnitude <= 2 then
					checkpointIndex += 1

					if checkpointIndex > #checkpoints then
						stopMovement("Route completed")
						return
					end

					status.Text = "Status: Checkpoint " .. checkpointIndex .. "/4"
					return
				end

				humanoid:Move(horizontalDifference.Unit, false)
			end)
		end)
	end)

	if oldCharacter then
		local humanoid = oldCharacter:FindFirstChildOfClass("Humanoid")

		if humanoid then
			humanoid.Health = 0
		else
			player.CharacterAdded:Wait()
		end
	else
		player:LoadCharacter()
	end
end

playButton.MouseButton1Click:Connect(startMovement)

stopButton.MouseButton1Click:Connect(function()
	stopMovement()
end)

closeButton.MouseButton1Click:Connect(function()
	closed = true
	stopMovement()

	screenGui:Destroy()
	script:Destroy()
end)

local dragging = false
local dragStart
local startPosition
local dragInput

titleBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then

		dragging = true
		dragStart = input.Position
		startPosition = frame.Position

		dragInput = input
	end
end)

userInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then

		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart

			frame.Position = UDim2.new(
				startPosition.X.Scale,
				startPosition.X.Offset + delta.X,
				startPosition.Y.Scale,
				startPosition.Y.Offset + delta.Y
			)
		end
	end
end)

userInputService.InputEnded:Connect(function(input)
	if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
		dragInput = nil
	end
end)
