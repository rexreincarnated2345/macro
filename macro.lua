
local players = game:GetService("Players")
local userInputService = game:GetService("UserInputService")
local soundService = game:GetService("SoundService")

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
local resetRequested = false
local token = 0
local heldKeys = {}
local connections = {}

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
	pcall(function()
		keyrelease(key)
	end)
end

local function releaseAll()
	for key in pairs(heldKeys) do
		pcall(function()
			keyrelease(key)
		end)
		heldKeys[key] = nil
	end
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoMovementUI"
screenGui.ResetOnSpawn = false

local guiParent = gethui and gethui() or game:GetService("CoreGui")
screenGui.Parent = guiParent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(250, 170)
frame.Position = UDim2.new(0.5, -125, 0.5, -85)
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
status.Size = UDim2.new(1, -20, 0, 35)
status.Position = UDim2.fromOffset(10, 124)
status.BackgroundTransparency = 1
status.Text = "Status: Idle"
status.TextColor3 = Color3.fromRGB(180, 180, 190)
status.TextSize = 11
status.Font = Enum.Font.Gotham
status.Parent = frame

local function setStatus(message)
	status.Text = "Status: " .. message
end

local function pressOne()
	press(Enum.KeyCode.One)
	task.wait(0.12)
	release(Enum.KeyCode.One)
	task.wait(0.2)
end

local function setCamera()
	local camera = workspace.CurrentCamera

	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame =
			CFrame.new(camera.CFrame.Position)
			* CFrame.Angles(0, math.rad(90), 0)
	end
end

local function enterFirstPerson()
	player.CameraMode = Enum.CameraMode.LockFirstPerson

	local camera = workspace.CurrentCamera

	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end

	userInputService.MouseBehavior = Enum.MouseBehavior.LockCenter

	if type(mousemoveabs) == "function" and camera then
		local center = camera.ViewportSize / 2
		pcall(function()
			mousemoveabs(center.X, center.Y)
		end)
	end
end

local function clickOnce()
	if type(mouse1click) == "function" then
		mouse1click()
	elseif type(mouse1press) == "function" and type(mouse1release) == "function" then
		mouse1press()
		task.wait(0.1)
		mouse1release()
	else
		setStatus("Mouse click unavailable")
		return
	end

	task.wait(0.2)
end

local function soundPlayed(sound)
	if sound.Name == "ResetSound" or sound.Name == "CakeCoreSpecialReset" then
		resetRequested = true
	end
end

local function watchSound(sound)
	if not sound:IsA("Sound") then
		return
	end

	if sound.Name == "ResetSound" or sound.Name == "CakeCoreSpecialReset" then
		table.insert(connections, sound.Played:Connect(function()
			soundPlayed(sound)
		end))
	end
end

for _, sound in ipairs(soundService:GetDescendants()) do
	watchSound(sound)
end

table.insert(connections, soundService.DescendantAdded:Connect(watchSound))

local function waitForCharacter(oldCharacter, currentToken)
	if player.Character ~= oldCharacter and player.Character then
		return player.Character
	end

	local result

	local connection = player.CharacterAdded:Connect(function(character)
		result = character
	end)

	local started = os.clock()

	while running and not closed and token == currentToken and not result do
		if os.clock() - started > 20 then
			break
		end

		task.wait(0.05)
	end

	connection:Disconnect()

	return result
end

local function resetCharacter(currentToken)
	releaseAll()

	local oldCharacter = player.Character
	local humanoid = oldCharacter and oldCharacter:FindFirstChildOfClass("Humanoid")

	if humanoid then
		humanoid.Health = 0
	else
		player:LoadCharacter()
	end

	return waitForCharacter(oldCharacter, currentToken)
end

local function moveToCheckpoint(character, humanoid, rootPart, checkpoint, index, currentToken)
	setStatus("Checkpoint " .. index .. "/4")

	while running and not closed and token == currentToken and not resetRequested do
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

		if distance > 30 then
			duration = 0.10
		elseif distance > 15 then
			duration = 0.06
		elseif distance > 5 then
			duration = 0.035
		elseif distance > 2 then
			duration = 0.02
		elseif distance > 1 then
			duration = 0.012
		else
			duration = 0.008
		end

		releaseAll()
		press(key)

		task.wait(duration)

		releaseAll()
		task.wait(0.025)
	end

	releaseAll()
	return false
end

local function runRoute(character, currentToken)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	task.wait(0.75)

	if not running or closed or token ~= currentToken or resetRequested then
		return false
	end

	setCamera()
	task.wait(0.3)

	for index, checkpoint in ipairs(checkpoints) do
		if resetRequested or not running or token ~= currentToken then
			return false
		end

		local reached = moveToCheckpoint(
			character,
			humanoid,
			rootPart,
			checkpoint,
			index,
			currentToken
		)

		if not reached then
			return false
		end

		task.wait(0.15)
	end

	return true
end

local function stopEverything(message)
	running = false
	token += 1
	releaseAll()

	setStatus(message or "Stopped")
end

local function startAutomation()
	if running or closed then
		return
	end

	if type(keypress) ~= "function" or type(keyrelease) ~= "function" then
		setStatus("Keyboard functions unavailable")
		return
	end

	running = true
	resetRequested = false
	token += 1

	local currentToken = token

	task.spawn(function()
		local character

		setStatus("Resetting")

		character = resetCharacter(currentToken)

		if not character or not running or token ~= currentToken then
			return
		end

		while running and not closed and token == currentToken do
			resetRequested = false

			local completed = runRoute(character, currentToken)

			if not running or closed or token ~= currentToken then
				break
			end

			if resetRequested then
				releaseAll()
				setStatus("Reset detected")

				pressOne()
				releaseAll()

				character = resetCharacter(currentToken)

				if not character then
					break
				end

				continue
			end

			if not completed then
				stopEverything("Route interrupted")
				break
			end

			setStatus("Equipping item")
			pressOne()

			if not running or token ~= currentToken then
				break
			end

			enterFirstPerson()
			task.wait(0.3)

			clickOnce()

			if not running or token ~= currentToken then
				break
			end

			setStatus("Holding W")

			press(Enum.KeyCode.W)

			while running and not closed and token == currentToken and not resetRequested do
				task.wait(0.05)
			end

			release(Enum.KeyCode.W)

			if not running or closed or token ~= currentToken then
				break
			end

			if resetRequested then
				setStatus("Reset detected")

				pressOne()
				releaseAll()

				character = resetCharacter(currentToken)

				if not character then
					break
				end
			end
		end

		releaseAll()
	end)
end

playButton.MouseButton1Click:Connect(startAutomation)

stopButton.MouseButton1Click:Connect(function()
	stopEverything()
end)

closeButton.MouseButton1Click:Connect(function()
	closed = true
	stopEverything("Closed")

	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	userInputService.MouseBehavior = Enum.MouseBehavior.Default
	player.CameraMode = Enum.CameraMode.Classic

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

titleBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

userInputService.InputChanged:Connect(function(input)
	if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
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
		dragInput = nil
	end
end)
