
local players = game:GetService("Players")
local userInputService = game:GetService("UserInputService")

local player = players.LocalPlayer

local checkpoints = {
	Vector2.new(-631.6, 780.128),
	Vector2.new(-821.6, 780.128),
	Vector2.new(-821.6, 663.128),
	Vector2.new(-804.6, 663.128)
}

local running = false
local closed = false
local movementToken = 0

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

local titleBar = Instance.new("TextButton")
titleBar.Size = UDim2.new(1, -40, 0, 40)
titleBar.BackgroundTransparency = 1
titleBar.Text = "Auto Movement"
titleBar.TextColor3 = Color3.new(1, 1, 1)
titleBar.TextSize = 17
titleBar.Font = Enum.Font.GothamBold
titleBar.TextXAlignment = Enum.TextXAlignment.Left
titleBar.Parent = frame

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(30, 30)
closeButton.Position = UDim2.new(1, -35, 0, 5)
closeButton.BackgroundColor3 = Color3.fromRGB(180, 55, 55)
closeButton.Text = "X"
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.TextSize = 16
closeButton.Font = Enum.Font.GothamBold
closeButton.Parent = frame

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

local playButton = createButton("PLAY", UDim2.fromOffset(15, 45), Color3.fromRGB(55, 155, 85))
local stopButton = createButton("STOP", UDim2.fromOffset(15, 84), Color3.fromRGB(180, 65, 65))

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
	movementToken += 1

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if humanoid then
		humanoid:MoveTo(character:GetPivot().Position)
	end

	status.Text = "Status: " .. (message or "Stopped")
end

local function startMovement()
	if running or closed then
		return
	end

	running = true
	movementToken += 1

	local currentToken = movementToken
	status.Text = "Status: Resetting..."

	local oldCharacter = player.Character

	if oldCharacter then
		local humanoid = oldCharacter:FindFirstChildOfClass("Humanoid")

		if humanoid then
			humanoid.Health = 0
		end
	else
		player:LoadCharacter()
	end

	task.spawn(function()
		local character = player.Character

		if character == oldCharacter or not character then
			character = player.CharacterAdded:Wait()
		end

		if not running or closed or currentToken ~= movementToken then
			return
		end

		local humanoid = character:WaitForChild("Humanoid")
		local rootPart = character:WaitForChild("HumanoidRootPart")

		for index, checkpoint in ipairs(checkpoints) do
			if not running or closed or currentToken ~= movementToken then
				return
			end

			status.Text = "Status: Checkpoint " .. index .. "/4"

			local target = Vector3.new(
				checkpoint.X,
				rootPart.Position.Y,
				checkpoint.Y
			)

			humanoid:MoveTo(target)

			local reached = false
			local finishedConnection

			finishedConnection = humanoid.MoveToFinished:Connect(function(success)
				reached = true
			end)

			local startTime = os.clock()

			while running and not closed and currentToken == movementToken do
				local difference = Vector3.new(
					target.X - rootPart.Position.X,
					0,
					target.Z - rootPart.Position.Z
				)

				if difference.Magnitude <= 2 then
					break
				end

				if reached then
					break
				end

				if os.clock() - startTime > 8 then
					humanoid:MoveTo(target)
					startTime = os.clock()
				end

				task.wait(0.1)
			end

			if finishedConnection then
				finishedConnection:Disconnect()
			end

			if not running or closed or currentToken ~= movementToken then
				return
			end
		end

		stopMovement("Route completed")
	end)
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
	end
end)

titleBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

userInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		local delta = input.Position - dragStart

		frame.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end
end)

userInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)
