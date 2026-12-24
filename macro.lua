
local players = game:GetService("Players")
local userInputService = game:GetService("UserInputService")

local player = players.LocalPlayer

local checkpoints = {
	{key = Enum.KeyCode.A, reverse = Enum.KeyCode.D, axis = "Z", target = 780.128, direction = 1},
	{key = Enum.KeyCode.W, reverse = Enum.KeyCode.S, axis = "X", target = -821.6, direction = -1},
	{key = Enum.KeyCode.D, reverse = Enum.KeyCode.A, axis = "Z", target = 663.128, direction = -1},
	{key = Enum.KeyCode.S, reverse = Enum.KeyCode.W, axis = "X", target = -804.6, direction = 1}
}

local tolerance = 0.5
local running = false
local closed = false
local movementToken = 0
local heldKeys = {}

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoMovementUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = gethui()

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

local function press(key)
	if heldKeys[key] then
		return
	end

	heldKeys[key] = true
	keypress(key)
end

local function release(key)
	if not heldKeys[key] then
		return
	end

	heldKeys[key] = nil
	keyrelease(key)
end

local function releaseAll()
	for key in pairs(heldKeys) do
		pcall(function()
			keyrelease(key)
		end)

		heldKeys[key] = nil
	end
end

local function stopMovement(message)
	running = false
	movementToken += 1
	releaseAll()
	status.Text = "Status: " .. (message or "Stopped")
end

local function moveToCheckpoint(rootPart, checkpoint, token, character, humanoid)
	local started = os.clock()

	while running and not closed and movementToken == token do
		if not character.Parent or humanoid.Health <= 0 then
			return false
		end

		local current = rootPart.Position[checkpoint.axis]
		local remaining = (checkpoint.target - current) * checkpoint.direction

		if math.abs(remaining) <= tolerance then
			releaseAll()
			return true
		end

		local key = remaining > 0 and checkpoint.key or checkpoint.reverse
		local distance = math.abs(remaining)

		local duration

		if distance > 15 then
			duration = 0.12
		elseif distance > 5 then
			duration = 0.045
		elseif distance > 2 then
			duration = 0.025
		elseif distance > 1 then
			duration = 0.015
		else
			duration = 0.01
		end

		releaseAll()
		press(key)

		task.wait(duration)

		releaseAll()

		task.wait(0.02)

		if os.clock() - started > 120 then
			return false
		end
	end

	releaseAll()
	return false
end

local function startMovement()
	if running or closed then
		return
	end

	if type(keypress) ~= "function" or type(keyrelease) ~= "function" then
		status.Text = "Status: Input unavailable"
		return
	end

	running = true
	movementToken += 1

	local token = movementToken
	status.Text = "Status: Resetting..."

	releaseAll()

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

		if not running or closed or movementToken ~= token then
			return
		end

		local humanoid = character:WaitForChild("Humanoid")
		local rootPart = character:WaitForChild("HumanoidRootPart")

		task.wait(0.75)

		if not running or closed or movementToken ~= token then
			return
		end

		local camera = workspace.CurrentCamera

		if camera then
			camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, math.rad(90), 0)
		end

		task.wait(0.3)

		for index, checkpoint in ipairs(checkpoints) do
			if not running or closed or movementToken ~= token then
				return
			end

			status.Text = "Status: Checkpoint " .. index .. "/4"

			local reached = moveToCheckpoint(
				rootPart,
				checkpoint,
				token,
				character,
				humanoid
			)

			if not reached then
				if running and movementToken == token then
					stopMovement("Movement timed out")
				end
				return
			end

			task.wait(0.15)
		end

		if running and movementToken == token then
			stopMovement("Route completed")
		end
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
	if dragging then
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
